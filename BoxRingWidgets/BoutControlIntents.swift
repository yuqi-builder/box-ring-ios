import AppIntents
import CoreFoundation
import Foundation

/// Shared App Group + Darwin notification bridge for Live Activity `AppIntent` controls.
public enum BoutWidgetCommand: String, Sendable {
    case pauseResume
    case skipPhase
}

public enum BoutCommandBridge {
    public static let appGroupSuite = "group.com.boxring.timer"
    public static let darwinNotificationName = "com.boxring.timer.widgetCommand"
    private static let commandKey = "boxring.widget.pendingCommand"
    private static let commandIdKey = "boxring.widget.pendingCommandId"

    public static func post(_ command: BoutWidgetCommand) {
        let defaults = UserDefaults(suiteName: appGroupSuite) ?? .standard
        defaults.set(command.rawValue, forKey: commandKey)
        defaults.set(UUID().uuidString, forKey: commandIdKey)
        defaults.synchronize()

        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterPostNotification(
            center,
            CFNotificationName(darwinNotificationName as CFString),
            nil,
            nil,
            true
        )
    }

    public static func consumePendingCommand(lastProcessedId: inout String?) -> BoutWidgetCommand? {
        let defaults = UserDefaults(suiteName: appGroupSuite) ?? .standard
        guard let id = defaults.string(forKey: commandIdKey),
              id != lastProcessedId,
              let raw = defaults.string(forKey: commandKey),
              let command = BoutWidgetCommand(rawValue: raw) else {
            return nil
        }
        lastProcessedId = id
        defaults.removeObject(forKey: commandKey)
        return command
    }
}

public struct PauseResumeBoutIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Pause or Resume Round"
    public static let description = IntentDescription("Toggles pause state for the active Box Ring round.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        BoutCommandBridge.post(.pauseResume)
        return .result()
    }
}

public struct SkipPhaseBoutIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "Skip Phase"
    public static let description = IntentDescription("Skips to the next round or rest phase in Box Ring.")

    public init() {}

    public func perform() async throws -> some IntentResult {
        BoutCommandBridge.post(.skipPhase)
        return .result()
    }
}
