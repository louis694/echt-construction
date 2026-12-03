import SwiftUI

@main
struct TaskBoardApp: App {
    @StateObject private var store = ReminderStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .task {
                    await store.start()
                    await AlarmScheduler.requestPermission()
                }
                .onChange(of: scenePhase) { _, phase in
                    // Coming back to the app: refresh, so "Today" is really today.
                    if phase == .active { Task { await store.reload() } }
                }
        }
    }
}
