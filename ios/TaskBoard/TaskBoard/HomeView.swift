import SwiftUI

/// Where a tile takes you.
enum Screen: Hashable {
    case today
    case category(Category)
}

struct HomeView: View {
    @EnvironmentObject private var store: ReminderStore
    @State private var showSettings = false
    @State private var showVoice = DemoMode.confirmSample != nil
    @State private var path: [Screen] = DemoMode.startScreen.map { [$0] } ?? []

    private let grid = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if store.access == .denied {
                    NoAccessView()
                } else {
                    tiles
                }
            }
            .navigationDestination(for: Screen.self) { screen in
                TaskListView(screen: screen)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $showVoice) { VoiceFlowView() }
    }

    private var tiles: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header

                    NavigationLink(value: Screen.today) { TodayCard() }

                    LazyVGrid(columns: grid, spacing: 12) {
                        ForEach([Category.jobs, .quotes, .money, .admin]) { cat in
                            NavigationLink(value: Screen.category(cat)) {
                                CategoryTile(category: cat, count: store.openCount(cat))
                            }
                        }
                    }

                    NavigationLink(value: Screen.category(.personal)) {
                        CategoryTile(category: .personal, count: store.openCount(.personal), wide: true)
                    }
                }
                .buttonStyle(PressableStyle())
                .padding(.horizontal, 18)
                .padding(.top, 6)
                .padding(.bottom, 12)
            }

            TalkButton { showVoice = true }
                .padding(.horizontal, 18)
                .padding(.top, 6)
                .padding(.bottom, 8)
        }
        .background(Theme.background)
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.greeting())
                    .font(.system(size: 32, weight: .heavy))
                Text(Self.dateLine())
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 46, height: 46)
                    .background(Theme.card, in: Circle())
                    .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.vertical, 4)
    }

    static func greeting(_ now: Date = Date()) -> String {
        switch Calendar.current.component(.hour, from: now) {
        case ..<12: return "Morning"
        case ..<17: return "Arvo"
        default: return "Evening"
        }
    }

    static func dateLine(_ now: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_AU")
        f.dateFormat = "EEEE d MMMM"
        return f.string(from: now)
    }
}

/// Cards shrink a touch when pressed, so taps feel solid.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

// MARK: - Tiles

struct TodayCard: View {
    @EnvironmentObject private var store: ReminderStore

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    IconBadge(systemName: "sun.max.fill", color: .black, wash: .hiVis)
                    Text("Today")
                        .font(.system(size: 24, weight: .heavy))
                }

                let top = store.todayTopThree
                if top.isEmpty {
                    Text(store.todayTotalCount > 0 ? "All done. Nice work." : "Nothing on yet")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(top) { item in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(item.category.color)
                                    .frame(width: 9, height: 9)
                                Text(item.title)
                                    .font(.system(size: 17, weight: .semibold))
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if let due = item.due {
                                    Text(When.short(due).replacingOccurrences(of: "Today ", with: ""))
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(.secondary)
                                } else if item.isTopThree {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
            }
            ProgressRing(done: store.todayDoneCount, total: store.todayTotalCount)
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 18)
        .overlay(alignment: .leading) {
            // Hi-vis strip down the left edge.
            UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, style: .continuous)
                .fill(Color.hiVis)
                .frame(width: 6)
        }
        .accessibilityElement(children: .combine)
    }
}

struct CategoryTile: View {
    let category: Category
    let count: Int
    var wide = false

    var body: some View {
        Group {
            if wide {
                HStack(spacing: 12) {
                    IconBadge(systemName: category.icon, color: category.color, wash: category.wash)
                    Text(category.name)
                        .font(.system(size: 19, weight: .bold))
                    Spacer()
                    countText
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    IconBadge(systemName: category.icon, color: category.color, wash: category.wash)
                    Spacer(minLength: 0)
                    countText
                    Text(category.name)
                        .font(.system(size: 18, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, minHeight: 108, alignment: .leading)
            }
        }
        .foregroundStyle(.primary)
        .card(padding: 16)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(category.name), \(count) open")
    }

    private var countText: some View {
        Text("\(count)")
            .font(.system(size: 34, weight: .heavy, design: .rounded))
            .foregroundStyle(count == 0 ? .secondary : .primary)
            .contentTransition(.numericText())
            .animation(.spring, value: count)
    }
}

struct TalkButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 46, height: 46)
                    .background(Color.hiVis, in: Circle())
                Text("Talk")
                    .font(.system(size: 24, weight: .heavy))
            }
            .frame(maxWidth: .infinity, minHeight: 72)
            .foregroundStyle(Color(uiColor: .systemBackground))
            .background(Color.primary, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("Talk to add a task or reminder")
    }
}

struct NoAccessView: View {
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "checklist")
                .font(.system(size: 70, weight: .bold))
            Text("Allow Reminders")
                .font(.system(size: 32, weight: .heavy))
            Text("This app keeps everything in Apple Reminders.")
                .font(.title3)
                .multilineTextAlignment(.center)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("Open Settings")
                    .font(.system(size: 24, weight: .heavy))
                    .frame(maxWidth: .infinity, minHeight: 70)
                    .foregroundStyle(.black)
                    .background(Color.hiVis, in: Capsule())
            }
        }
        .padding(24)
        .frame(maxHeight: .infinity)
    }
}
