import EventKit
import SwiftUI

/// Everything lives in Apple Reminders: one list per tile.
/// This class reads those lists and makes every change through EventKit,
/// so the Reminders app always matches what you see here.
@MainActor
final class ReminderStore: ObservableObject {
    enum Access { case unknown, granted, denied }

    @Published private(set) var access: Access = .unknown
    @Published private(set) var allItems: [TaskItem] = []
    @Published var lastError: String?

    private let store = EKEventStore()
    private var calendars: [Category: EKCalendar] = [:]
    private var reminders: [String: EKReminder] = [:]
    private let defaults = UserDefaults.standard

    /// Ids of the starred "top 3", oldest first.
    private var topThree: [String] {
        get { defaults.stringArray(forKey: "topThree") ?? [] }
        set { defaults.set(Array(newValue.suffix(3)), forKey: "topThree") }
    }

    init() {
        if defaults.object(forKey: "installedAt") == nil {
            defaults.set(Date(), forKey: "installedAt")
        }
        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.reload() }
        }
    }

    // MARK: - Setup

    func start() async {
        do {
            let granted = try await store.requestFullAccessToReminders()
            access = granted ? .granted : .denied
        } catch {
            access = .denied
        }
        guard access == .granted else { return }
        setUpLists()
        await reload()
        #if DEBUG
        if DemoMode.isOn, allItems.isEmpty { await seedDemo() }
        #endif
    }

    #if DEBUG
    /// Sample tasks for screenshots on the build machine. Debug builds only.
    private func seedDemo() async {
        let cal = Calendar.current
        let today8 = cal.date(bySettingHour: 8, minute: 0, second: 0, of: Date())!
        await addTask(title: "Order timber – Smith deck", to: .jobs, makeTopThree: true)
        await addReminder(title: "Call Marie", to: .jobs, at: today8.addingTimeInterval(86_400))
        await addTask(title: "Pick up hinges", to: .jobs)
        await addTask(title: "Quote bathroom reno", to: .quotes, makeTopThree: true)
        await addReminder(title: "Chase Jones invoice", to: .money, at: Date().addingTimeInterval(7_200))
        await addTask(title: "Lodge BAS", to: .money)
        await addTask(title: "Renew ute rego", to: .admin, makeTopThree: true)
        await addReminder(title: "Kids footy", to: .personal, at: cal.date(bySettingHour: 16, minute: 0, second: 0, of: today8.addingTimeInterval(2 * 86_400))!)
        if let done = allItems.first(where: { $0.title == "Pick up hinges" }) { await toggleDone(done) }
    }
    #endif

    /// Finds or creates one Reminders list per tile.
    private func setUpLists() {
        let existing = store.calendars(for: .reminder)
        for cat in Category.allCases {
            let key = "list.\(cat.rawValue)"
            if let id = defaults.string(forKey: key), let cal = store.calendar(withIdentifier: id) {
                calendars[cat] = cal
                continue
            }
            if let cal = existing.first(where: { $0.title == cat.name && $0.allowsContentModifications }) {
                calendars[cat] = cal
                defaults.set(cal.calendarIdentifier, forKey: key)
                continue
            }
            let cal = EKCalendar(for: .reminder, eventStore: store)
            cal.title = cat.name
            cal.cgColor = cat.cgColor
            cal.source = store.defaultCalendarForNewReminders()?.source
                ?? store.sources.first(where: { $0.sourceType == .local })
            do {
                try store.saveCalendar(cal, commit: true)
                calendars[cat] = cal
                defaults.set(cal.calendarIdentifier, forKey: key)
            } catch {
                lastError = "Couldn't make the \(cat.name) list in Reminders."
            }
        }
    }

    // MARK: - Reading

    func reload() async {
        guard access == .granted, !calendars.isEmpty else { return }
        let cals = Array(calendars.values)
        let since = earliestClear()

        let open = await fetch(store.predicateForIncompleteReminders(
            withDueDateStarting: nil, ending: nil, calendars: cals))
        let done = await fetch(store.predicateForCompletedReminders(
            withCompletionDateStarting: since, ending: nil, calendars: cals))

        var map: [String: EKReminder] = [:]
        var list: [TaskItem] = []
        let stars = Set(topThree)

        for r in open + done {
            guard let cat = category(of: r) else { continue }
            if r.isCompleted {
                let cleared = clearedAt(cat)
                guard let finished = r.completionDate, finished > cleared else { continue }
            }
            let id = r.calendarItemIdentifier
            map[id] = r
            list.append(TaskItem(
                id: id,
                title: r.title ?? "",
                category: cat,
                isDone: r.isCompleted,
                due: r.dueDateComponents.flatMap { Calendar.current.date(from: $0) },
                isTopThree: stars.contains(id)
            ))
        }
        reminders = map
        allItems = list
    }

    private func fetch(_ predicate: NSPredicate) async -> [EKReminder] {
        await withCheckedContinuation { cont in
            _ = store.fetchReminders(matching: predicate) { result in
                cont.resume(returning: result ?? [])
            }
        }
    }

    private func category(of r: EKReminder) -> Category? {
        calendars.first(where: { $0.value.calendarIdentifier == r.calendar?.calendarIdentifier })?.key
    }

    // MARK: - What the screens show

    /// Open first (reminders by time, then tasks), ticked ones at the bottom.
    func items(in cat: Category) -> [TaskItem] {
        sorted(allItems.filter { $0.category == cat })
    }

    func openCount(_ cat: Category) -> Int {
        allItems.filter { $0.category == cat && !$0.isDone }.count
    }

    /// Today = your starred top 3, plus anything due today (or overdue).
    func todayItems() -> [TaskItem] {
        let endOfToday = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400)
        let todayCleared = defaults.object(forKey: "cleared.today") as? Date ?? .distantPast
        let order = topThree
        let starred = order.compactMap { id in allItems.first { $0.id == id } }
        let due = allItems.filter { item in
            guard !item.isTopThree, let d = item.due, d < endOfToday else { return false }
            if item.isDone {
                // Only keep ticked ones from today that haven't been cleared.
                guard let r = reminders[item.id], let finished = r.completionDate else { return false }
                return finished > todayCleared && Calendar.current.isDateInToday(d)
            }
            return true
        }
        return starred.sorted { !$0.isDone && $1.isDone } + sorted(due)
    }

    var todayOpenCount: Int { todayItems().filter { !$0.isDone }.count }
    var todayDoneCount: Int { todayItems().filter { $0.isDone }.count }
    var todayTotalCount: Int { todayItems().count }

    /// The three lines on the Today tile.
    var todayTopThree: [TaskItem] { Array(todayItems().filter { !$0.isDone }.prefix(3)) }

    func hasTicked(in cat: Category?) -> Bool {
        if let cat { return items(in: cat).contains { $0.isDone } }
        return todayItems().contains { $0.isDone }
    }

    private func sorted(_ list: [TaskItem]) -> [TaskItem] {
        list.sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            switch (a.due, b.due) {
            case let (x?, y?): return x < y
            case (_?, nil): return true
            case (nil, _?): return false
            default:
                let ca = reminders[a.id]?.creationDate ?? .distantPast
                let cb = reminders[b.id]?.creationDate ?? .distantPast
                return ca < cb
            }
        }
    }

    // MARK: - Changes

    /// A plain task: no time, no alarm.
    func addTask(title: String, to cat: Category, makeTopThree: Bool = false) async {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let cal = calendars[cat] else { return }
        let r = EKReminder(eventStore: store)
        r.title = clean
        r.calendar = cal
        guard save(r) else { return }
        if makeTopThree { topThree = topThree + [r.calendarItemIdentifier] }
        await reload()
    }

    /// A reminder. The time is required (not optional) on purpose:
    /// a reminder can never be created without an alarm.
    func addReminder(title: String, to cat: Category, at due: Date) async {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let cal = calendars[cat] else { return }
        let r = EKReminder(eventStore: store)
        r.title = clean
        r.calendar = cal
        r.priority = 1 // high (!!! in Reminders)
        var comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: due)
        comps.timeZone = TimeZone.current
        r.dueDateComponents = comps
        r.addAlarm(EKAlarm(absoluteDate: due))
        guard save(r) else { return }
        await AlarmScheduler.schedule(reminderID: r.calendarItemIdentifier, title: clean, at: due)
        await reload()
    }

    func toggleDone(_ item: TaskItem) async {
        guard let r = reminders[item.id] else { return }
        r.isCompleted.toggle()
        guard save(r) else { return }
        if r.isCompleted {
            AlarmScheduler.cancel(reminderID: item.id)
        } else if let due = item.due, due > Date() {
            await AlarmScheduler.schedule(reminderID: item.id, title: item.title, at: due)
        }
        await reload()
    }

    func move(_ item: TaskItem, to cat: Category) async {
        guard let r = reminders[item.id], let cal = calendars[cat] else { return }
        r.calendar = cal
        guard save(r) else { return }
        await reload()
    }

    /// Star / unstar. Starring a 4th pushes the oldest one off.
    func toggleTopThree(_ item: TaskItem) async {
        // Drop stars for anything that no longer exists.
        var list = topThree.filter { reminders[$0] != nil }
        if let i = list.firstIndex(of: item.id) {
            list.remove(at: i)
        } else {
            list.append(item.id)
        }
        topThree = list
        await reload()
    }

    /// Hides ticked items from this screen. They stay in Reminders as completed.
    func clearTicked(in cat: Category?) async {
        let now = Date()
        if let cat {
            defaults.set(now, forKey: "cleared.\(cat.rawValue)")
        } else {
            defaults.set(now, forKey: "cleared.today")
            let doneIDs = Set(allItems.filter { $0.isDone }.map(\.id))
            topThree = topThree.filter { !doneIDs.contains($0) }
        }
        await reload()
    }

    private func clearedAt(_ cat: Category) -> Date {
        defaults.object(forKey: "cleared.\(cat.rawValue)") as? Date
            ?? defaults.object(forKey: "installedAt") as? Date
            ?? .distantPast
    }

    private func earliestClear() -> Date {
        Category.allCases.map { clearedAt($0) }.min() ?? .distantPast
    }

    private func save(_ r: EKReminder) -> Bool {
        do {
            try store.save(r, commit: true)
            return true
        } catch {
            lastError = "Couldn't save to Reminders."
            return false
        }
    }
}
