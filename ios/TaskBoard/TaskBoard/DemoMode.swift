import Foundation

/// Launch switches used only to take screenshots on the build machine.
/// In a normal (or Release) build these are always off.
enum DemoMode {
    static var isOn: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-demo")
        #else
        return false
        #endif
    }

    /// "-open today" or "-open jobs" etc. opens that screen at launch.
    static var startScreen: Screen? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-open"), i + 1 < args.count else { return nil }
        let name = args[i + 1]
        if name == "today" { return .today }
        return Category(rawValue: name).map(Screen.category)
        #else
        return nil
        #endif
    }

    /// "-confirm time" or "-confirm notime" opens the voice confirm screen with a sample.
    static var confirmSample: String? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-confirm"), i + 1 < args.count else { return nil }
        return args[i + 1]
        #else
        return nil
        #endif
    }
}
