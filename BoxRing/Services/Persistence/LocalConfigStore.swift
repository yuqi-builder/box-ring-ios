import Foundation

/// Pure local JSON persistence shared via App Group (`group.com.boxring.timer`) with graceful fallback
/// to standard `UserDefaults` so unit tests and unsigned simulator runs work seamlessly.
public final class LocalConfigStore: Sendable {
    public static let appGroupIdentifier = "group.com.boxring.timer"
    private static let stateKey = "boxring.persisted.state.v1"
    private static let stateFileName = "boxring_state_v1.json"

    private let suiteName: String?

    public init(suiteName: String? = LocalConfigStore.appGroupIdentifier) {
        self.suiteName = suiteName
    }

    public func load() -> PersistedAppState {
        let decoder = JSONDecoder()

        if let fileURL = appGroupStateFileURL(),
           let data = try? Data(contentsOf: fileURL),
           let decoded = try? decoder.decode(PersistedAppState.self, from: data) {
            return decoded
        }

        if let defaults = resolvedDefaults(),
           let data = defaults.data(forKey: Self.stateKey),
           let decoded = try? decoder.decode(PersistedAppState.self, from: data) {
            return decoded
        }

        return .default
    }

    public func save(_ state: PersistedAppState) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(state) else { return }

        if let fileURL = appGroupStateFileURL() {
            try? data.write(to: fileURL, options: [.atomic])
        }
        resolvedDefaults()?.set(data, forKey: Self.stateKey)
    }

    private func appGroupStateFileURL() -> URL? {
        guard let suiteName,
              let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suiteName) else {
            return nil
        }
        return container.appendingPathComponent(Self.stateFileName)
    }

    private func resolvedDefaults() -> UserDefaults? {
        if let suiteName, let grouped = UserDefaults(suiteName: suiteName) {
            return grouped
        }
        return UserDefaults.standard
    }
}
