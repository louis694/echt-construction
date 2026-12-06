import SwiftUI

struct TaskListView: View {
    let screen: Screen
    @EnvironmentObject private var store: ReminderStore
    @State private var moving: TaskItem?
    @State private var tickCount = 0

    private var category: Category? {
        if case .category(let c) = screen { return c }
        return nil
    }

    private var title: String { category?.name ?? "Today" }
    private var barColor: Color { category?.color ?? .hiVis }
    private var items: [TaskItem] {
        if let category { return store.items(in: category) }
        return store.todayItems()
    }

    var body: some View {
        List {
            ForEach(items) { item in
                TaskRow(item: item, showTile: category == nil) {
                    tickCount += 1
                    Task { await store.toggleDone(item) }
                }
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    Button {
                        Task { await store.toggleTopThree(item) }
                    } label: {
                        Label(item.isTopThree ? "Unstar" : "Top 3", systemImage: item.isTopThree ? "star.slash.fill" : "star.fill")
                    }
                    .tint(.orange)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button { moving = item } label: {
                        Label("Move", systemImage: "arrow.right.square.fill")
                    }
                    .tint(.blue)
                }
                .contextMenu {
                    Button {
                        Task { await store.toggleTopThree(item) }
                    } label: {
                        Label(item.isTopThree ? "Remove from Top 3" : "Top 3 today", systemImage: "star.fill")
                    }
                    Menu {
                        ForEach(Category.allCases.filter { $0 != item.category }) { cat in
                            Button(cat.name) { Task { await store.move(item, to: cat) } }
                        }
                    } label: {
                        Label("Move to…", systemImage: "arrow.right.square")
                    }
                }
            }
        }
        .listStyle(.plain)
        .overlay {
            if items.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 70, weight: .bold))
                    Text("All clear")
                        .font(.system(size: 28, weight: .heavy))
                }
                .foregroundStyle(.secondary)
            }
        }
        .safeAreaInset(edge: .bottom) {
            AddBar(category: category ?? .jobs, makeTopThree: category == nil)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbarBackground(barColor, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(category == nil ? .light : .dark, for: .navigationBar)
        .toolbar {
            if store.hasTicked(in: category) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await store.clearTicked(in: category) }
                    } label: {
                        Text("Clear ticked")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(category == nil ? Color.white : Color.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(category == nil ? Color.black : Color.hiVis, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sensoryFeedback(.success, trigger: tickCount)
        .confirmationDialog("Move to", isPresented: Binding(
            get: { moving != nil },
            set: { if !$0 { moving = nil } }
        ), titleVisibility: .visible) {
            if let item = moving {
                ForEach(Category.allCases.filter { $0 != item.category }) { cat in
                    Button(cat.name) { Task { await store.move(item, to: cat) } }
                }
            }
        }
    }
}

struct TaskRow: View {
    let item: TaskItem
    let showTile: Bool
    let onTick: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: onTick) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(item.isDone ? Color.green : Color.primary)
                    .frame(width: 56, height: 56)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isDone ? "Ticked" : "Tick")

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.system(size: 22, weight: .semibold))
                    .strikethrough(item.isDone)
                    .foregroundStyle(item.isDone ? .secondary : .primary)

                HStack(spacing: 10) {
                    if let due = item.due {
                        let late = !item.isDone && due < Date()
                        Label(When.short(due), systemImage: "alarm.fill")
                            .foregroundStyle(late ? Color.red : Color.primary)
                    }
                    if showTile {
                        Text(item.category.name)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .foregroundStyle(.white)
                            .background(item.category.color, in: Capsule())
                    }
                }
                .font(.system(size: 16, weight: .bold))
            }

            Spacer(minLength: 0)

            if item.isTopThree {
                Image(systemName: "star.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(.orange)
                    .accessibilityLabel("Top 3")
            }
        }
        .padding(.vertical, 4)
    }
}

/// Type a task at the bottom of any list. Bell = give it a time (makes it a reminder).
struct AddBar: View {
    let category: Category
    let makeTopThree: Bool
    @EnvironmentObject private var store: ReminderStore
    @State private var text = ""
    @State private var askTime = false
    @FocusState private var focused: Bool

    private var hasText: Bool { !text.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        HStack(spacing: 10) {
            TextField("Add task", text: $text)
                .font(.system(size: 22, weight: .semibold))
                .padding(.horizontal, 16)
                .frame(minHeight: 56)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(addTask)

            Button { askTime = true } label: {
                Image(systemName: "alarm.fill")
                    .font(.system(size: 26, weight: .bold))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(.black)
                    .background(Color.hiVis, in: RoundedRectangle(cornerRadius: 16))
            }
            .disabled(!hasText)
            .opacity(hasText ? 1 : 0.4)
            .accessibilityLabel("Add as reminder with a time")

            Button(action: addTask) {
                Image(systemName: "plus")
                    .font(.system(size: 28, weight: .heavy))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(Color(uiColor: .systemBackground))
                    .background(Color.primary, in: RoundedRectangle(cornerRadius: 16))
            }
            .disabled(!hasText)
            .opacity(hasText ? 1 : 0.4)
            .accessibilityLabel("Add task")
        }
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
        .sheet(isPresented: $askTime) {
            TimePickerSheet(title: text) { date in
                let title = text
                text = ""
                Task { await store.addReminder(title: title, to: category, at: date) }
            }
        }
    }

    private func addTask() {
        guard hasText else { return }
        let title = text
        text = ""
        Task { await store.addTask(title: title, to: category, makeTopThree: makeTopThree) }
    }
}

/// "What time?" Used whenever a reminder has no time yet. Nothing saves without one.
struct TimePickerSheet: View {
    let title: String
    var initial: Date = TimePickerSheet.nextHour()
    let onSave: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date = Date()

    var body: some View {
        VStack(spacing: 16) {
            Text("What time?")
                .font(.system(size: 32, weight: .heavy))
                .padding(.top, 24)
            Text(title)
                .font(.system(size: 22, weight: .semibold))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            DatePicker("", selection: $date, in: Date()..., displayedComponents: [.date, .hourAndMinute])
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "en_AU"))

            Spacer(minLength: 0)

            BigSaveButton(label: "Save – \(When.short(date))") {
                onSave(date)
                dismiss()
            }
            Button("Cancel") { dismiss() }
                .font(.system(size: 20, weight: .bold))
                .padding(.bottom, 8)
        }
        .padding(.horizontal)
        .presentationDetents([.large])
        .onAppear { date = initial }
    }

    /// Next whole hour from now, e.g. 2:10pm -> 3:00pm.
    static func nextHour(from now: Date = Date()) -> Date {
        let cal = Calendar.current
        let hour = cal.dateInterval(of: .hour, for: now)?.start ?? now
        return hour.addingTimeInterval(3600)
    }
}

struct BigSaveButton: View {
    let label: String
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 26, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: 76)
                .foregroundStyle(.black)
                .background(Color.hiVis, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.4)
    }
}
