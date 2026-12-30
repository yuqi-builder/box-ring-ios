import Foundation

/// Monotonic time source immune to wall-clock adjustments (NTP, timezone, manual clock edits).
public protocol MonotonicClock: Sendable {
    func now() -> TimeInterval
}

public struct SystemUptimeClock: MonotonicClock {
    public init() {}

    public func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}
