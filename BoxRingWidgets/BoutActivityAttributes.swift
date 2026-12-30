import ActivityKit
import Foundation

/// Shared Live Activity attributes compiled into both `BoxRing` and `BoxRingWidgets`.
public struct BoutActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var phase: BoutPhase
        public var roundIndex: Int
        public var totalRounds: Int
        public var isInfinite: Bool
        public var roundTag: String
        public var isPaused: Bool
        public var phaseEndDate: Date
        public var pausedRemainingSeconds: Int
        public var finalWarningSeconds: Int

        public init(
            phase: BoutPhase,
            roundIndex: Int,
            totalRounds: Int,
            isInfinite: Bool,
            roundTag: String,
            isPaused: Bool,
            phaseEndDate: Date,
            pausedRemainingSeconds: Int,
            finalWarningSeconds: Int
        ) {
            self.phase = phase
            self.roundIndex = roundIndex
            self.totalRounds = totalRounds
            self.isInfinite = isInfinite
            self.roundTag = roundTag
            self.isPaused = isPaused
            self.phaseEndDate = phaseEndDate
            self.pausedRemainingSeconds = pausedRemainingSeconds
            self.finalWarningSeconds = finalWarningSeconds
        }

        public var formattedRoundBadge: String {
            let current = String(format: "R%02d", roundIndex + 1)
            if isInfinite {
                return current
            }
            return String(format: "%@ / %02d", current, max(1, totalRounds))
        }

        public var formattedPausedTime: String {
            let clamped = max(0, pausedRemainingSeconds)
            return String(format: "%02d:%02d", clamped / 60, clamped % 60)
        }
    }

    public var presetName: String

    public init(presetName: String) {
        self.presetName = presetName
    }
}
