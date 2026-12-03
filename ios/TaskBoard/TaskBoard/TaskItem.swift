import Foundation

/// One line on a list. Backed by an EKReminder in Apple Reminders.
struct TaskItem: Identifiable, Equatable {
    let id: String           // EKReminder.calendarItemIdentifier
    var title: String
    var category: Category
    var isDone: Bool
    var due: Date?           // nil = plain task (no time, no alarm)
    var isTopThree: Bool

    var isReminder: Bool { due != nil }
}

enum When {
    /// "Tue 8:00am", or "Today 8:00am" / "Tmrw 8:00am".
    static func short(_ date: Date) -> String {
        let cal = Calendar.current
        let time = timeFormatter.string(from: date).lowercased()
        if cal.isDateInToday(date) { return "Today \(time)" }
        if cal.isDateInTomorrow(date) { return "Tmrw \(time)" }
        let daysAway = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 99
        if daysAway > 0 && daysAway < 7 { return "\(dayFormatter.string(from: date)) \(time)" }
        return "\(dateFormatter.string(from: date)) \(time)"
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_AU")
        f.dateFormat = "h:mma"
        f.amSymbol = "am"
        f.pmSymbol = "pm"
        return f
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_AU")
        f.dateFormat = "EEE"
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_AU")
        f.dateFormat = "EEE d MMM"
        return f
    }()
}
