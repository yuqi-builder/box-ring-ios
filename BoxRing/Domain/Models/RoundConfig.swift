import Foundation

public struct RoundConfig: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var workSeconds: Int
    public var restSeconds: Int
    public var tag: String
    public var dotHex: String

    public init(
        id: UUID = UUID(),
        workSeconds: Int,
        restSeconds: Int,
        tag: String = "",
        dotHex: String = "#C7C6CB"
    ) {
        self.id = id
        self.workSeconds = max(1, workSeconds)
        self.restSeconds = max(0, restSeconds)
        self.tag = tag
        self.dotHex = dotHex
    }

    public static let quickTags: [String] = [
        "Warmup",
        "Jab Only",
        "Heavy Bag",
        "Combos",
        "Defense",
        "Counter",
        "Footwork",
        "Burnout"
    ]

    public func nextQuickTag() -> String {
        guard let idx = Self.quickTags.firstIndex(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) else {
            return Self.quickTags[0]
        }
        return Self.quickTags[(idx + 1) % Self.quickTags.count]
    }
}

public enum TimeFormat {
    /// Strict `MM:SS` display format (zero-padded minutes and seconds, never milliseconds).
    public static func mmss(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    /// Compact `M:SS` format used on parameter pills and per-round chips (e.g., `3:00`, `0:45`).
    public static func short(_ totalSeconds: Int) -> String {
        let clamped = max(0, totalSeconds)
        let mins = clamped / 60
        let secs = clamped % 60
        return String(format: "%d:%02d", mins, secs)
    }

    /// Computes total session duration: sum of all work durations + sum of rests excluding the final round.
    public static func totalSessionSeconds(for plan: [RoundConfig]) -> Int {
        guard !plan.isEmpty else { return 0 }
        let totalWork = plan.reduce(0) { $0 + $1.workSeconds }
        let totalRest = plan.dropLast().reduce(0) { $0 + $1.restSeconds }
        return totalWork + totalRest
    }
}
