import Foundation

public enum BoutPhase: String, Codable, Hashable, Sendable, CaseIterable {
    case ready
    case prep
    case work
    case final
    case rest
    case complete

    /// True whenever the app has transitioned out of the Ready home layout into the expanded Active stage.
    public var isActiveStage: Bool {
        self != .ready
    }

    /// True while a countdown phase is actively ticking (or paused mid-countdown).
    public var isTickablePhase: Bool {
        switch self {
        case .prep, .work, .final, .rest:
            return true
        case .ready, .complete:
            return false
        }
    }

    /// Work and Final 10s use animated -45° diagonal white highlight stripes; Rest uses a pure solid bar.
    public var usesStripedProgress: Bool {
        self == .work || self == .final
    }
}
