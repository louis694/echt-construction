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
            .background(Color(uiColor: .systemBackground))
            .navigationDestination(for: Screen.self) { screen in
                TaskListView(screen: screen)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .fullScreenCover(isPresented: $showVoice) { VoiceFlowView() }
    }

    private var tiles: some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(spacing: 12) {
                    NavigationLink(value: Screen.today) { TodayTile() }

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
                .buttonStyle(.plain)
                .padding(.horizontal)
                .padding(.top, 8)
            }

            HStack(spacing: 12) {
                TalkButton { showVoice = true }
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 28, weight: .bold))
                        .frame(width: 84, height: 84)
                        .foregroundStyle(.primary)
                        .background(Color(uiColor: .secondarySystemBackground), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }
}

// MARK: - Tiles

struct TodayTile: View {
    @EnvironmentObject private var store: ReminderStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Today", systemImage: "sun.max.fill")
                    .font(.system(size: 30, weight: .heavy))
                Spacer()
                Text("\(store.todayOpenCount)")
                    .font(.system(size: 56, weight: .black, design: .rounded))
            }

            let top = store.todayTopThree
            if top.isEmpty {
                Text("All clear")
                    .font(.system(size: 22, weight: .semibold))
                    .opacity(0.7)
            } else {
                ForEach(top) { item in
                    HStack(spacing: 8) {
                        Image(systemName: item.isTopThree ? "star.fill" : "alarm.fill")
                            .font(.system(size: 18, weight: .bold))
                        Text(item.title)
                            .font(.system(size: 22, weight: .bold))
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if let due = item.due {
                            Text(When.short(due).replacingOccurrences(of: "Today ", with: ""))
                                .font(.system(size: 18, weight: .semibold))
                        }
                    }
                }
            }
        }
        .foregroundStyle(.black)
        .padding(18)
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .background(Color.hiVis, in: RoundedRectangle(cornerRadius: 22))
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
                HStack {
                    name
                    Spacer()
                    number
                }
                .frame(maxWidth: .infinity, minHeight: 52)
            } else {
                VStack(alignment: .leading) {
                    name
                    Spacer(minLength: 0)
                    HStack { Spacer(); number }
                }
                .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(category.color, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Label(category.name, systemImage: category.icon)
            .font(.system(size: 24, weight: .heavy))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var number: some View {
        Text("\(count)")
            .font(.system(size: 48, weight: .black, design: .rounded))
    }
}

struct TalkButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("Talk", systemImage: "mic.fill")
                .font(.system(size: 30, weight: .heavy))
                .frame(maxWidth: .infinity, minHeight: 84)
                .foregroundStyle(Color(uiColor: .systemBackground))
                .background(Color.primary, in: Capsule())
        }
        .buttonStyle(.plain)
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
