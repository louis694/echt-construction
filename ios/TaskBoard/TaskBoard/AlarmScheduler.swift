import Foundation
import SwiftUI
#if canImport(AlarmKit)
import AlarmKit
#endif

/// Sets a real alarm-clock alarm (AlarmKit) for each reminder.
/// AlarmKit needs iOS 26. On older iOS this does nothing; the Reminders
/// alert still fires, so the reminder is never silent.
enum AlarmScheduler {
    /// Maps reminder id -> alarm id, so we can cancel the alarm when a reminder is ticked.
    private static let mapKey = "alarmIDs"

    static var isAvailable: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    /// Ask once, at app start. Safe to call every launch.
    static func requestPermission() async {
        if DemoMode.isOn { return }
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            if AlarmManager.shared.authorizationState == .notDetermined {
                _ = try? await AlarmManager.shared.requestAuthorization()
            }
        }
        #endif
    }

    /// Schedule (or replace) the alarm for a reminder.
    static func schedule(reminderID: String, title: String, at date: Date) async {
        cancel(reminderID: reminderID)
        guard date > Date(), !DemoMode.isOn else { return }
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            await requestPermission()
            guard AlarmManager.shared.authorizationState == .authorized else { return }
            let alarmID = UUID()
            let stop = AlarmButton(text: "Done", textColor: .black, systemImageName: "checkmark")
            let alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title), stopButton: stop)
            let attributes = AlarmAttributes<TaskAlarmData>(
                presentation: AlarmPresentation(alert: alert),
                metadata: TaskAlarmData(),
                tintColor: Color.hiVis
            )
            let config = AlarmManager.AlarmConfiguration<TaskAlarmData>(
                schedule: .fixed(date),
                attributes: attributes
            )
            do {
                _ = try await AlarmManager.shared.schedule(id: alarmID, configuration: config)
                var map = loadMap()
                map[reminderID] = alarmID.uuidString
                saveMap(map)
            } catch {
                print("Alarm failed: \(error)")
            }
        }
        #endif
    }

    static func cancel(reminderID: String) {
        var map = loadMap()
        guard let raw = map.removeValue(forKey: reminderID) else { return }
        saveMap(map)
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *), let id = UUID(uuidString: raw) {
            try? AlarmManager.shared.cancel(id: id)
        }
        #endif
    }

    private static func loadMap() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: mapKey) as? [String: String] ?? [:]
    }

    private static func saveMap(_ map: [String: String]) {
        UserDefaults.standard.set(map, forKey: mapKey)
    }
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct TaskAlarmData: AlarmMetadata {}
#endif
