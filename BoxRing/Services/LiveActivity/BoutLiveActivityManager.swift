import ActivityKit
import CoreFoundation
import Foundation

/// Coordinates ActivityKit Live Activity start/update/end lifecycle and listens to `AppIntent` commands
/// triggered from Dynamic Island or Lock Screen via Darwin notifications + App Group UserDefaults.
@MainActor
public final class BoutLiveActivityManager {
    private var currentActivity: Activity<BoutActivityAttributes>?
    private var lastProcessedCommandId: String?
    public var onRemoteCommand: ((BoutWidgetCommand) -> Void)?

    public init() {
        registerDarwinObserver()
    }

    deinit {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        CFNotificationCenterRemoveObserver(
            center,
            Unmanaged.passUnretained(self).toOpaque(),
            CFNotificationName(BoutCommandBridge.darwinNotificationName as CFString),
            nil
        )
    }

    public func sync(with engine: BoutTimerEngine) {
        let phase = engine.phase

        if phase == .ready {
            endActivity(immediate: true)
            return
        }

        let state = BoutActivityAttributes.ContentState(
            phase: phase,
            roundIndex: engine.roundIndex,
            totalRounds: engine.totalRoundsCount,
            isInfinite: engine.isInfinite,
            roundTag: engine.currentRoundConfig.tag,
            isPaused: engine.isPaused,
            phaseEndDate: engine.currentPhaseEndDate,
            pausedRemainingSeconds: engine.displaySeconds,
            finalWarningSeconds: engine.settings.finalWarningSeconds
        )

        if phase == .complete {
            let finalContent = ActivityContent(state: state, staleDate: nil)
            if let activity = currentActivity {
                Task {
                    await activity.end(finalContent, dismissalPolicy: .after(Date().addingTimeInterval(30)))
                }
                currentActivity = nil
            }
            return
        }

        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let content = ActivityContent(
            state: state,
            staleDate: engine.isPaused ? nil : state.phaseEndDate.addingTimeInterval(5)
        )

        if let activity = currentActivity {
            Task {
                await activity.update(content)
            }
        } else {
            // Reattach if an activity is already running from a prior launch
            if let existing = Activity<BoutActivityAttributes>.activities.first {
                currentActivity = existing
                Task {
                    await existing.update(content)
                }
            } else {
                let attributes = BoutActivityAttributes(presetName: engine.selectedPreset.name)
                do {
                    currentActivity = try Activity.request(
                        attributes: attributes,
                        content: content,
                        pushType: nil
                    )
                } catch {
                    // Non-fatal on unsupported hardware/simulator states
                }
            }
        }
    }

    public func endActivity(immediate: Bool) {
        let activitiesToEnd: [Activity<BoutActivityAttributes>]
        if let currentActivity {
            activitiesToEnd = [currentActivity]
            self.currentActivity = nil
        } else {
            activitiesToEnd = Activity<BoutActivityAttributes>.activities
        }

        guard !activitiesToEnd.isEmpty else { return }
        let policy: ActivityUIDismissalPolicy = immediate ? .immediate : .default
        for activity in activitiesToEnd {
            Task {
                await activity.end(nil, dismissalPolicy: policy)
            }
        }
    }

    /// Consumes any queued Live Activity button command (invoked on Darwin notification or foreground wake).
    public func drainPendingWidgetCommands() {
        if let command = BoutCommandBridge.consumePendingCommand(lastProcessedId: &lastProcessedCommandId) {
            onRemoteCommand?(command)
        }
    }

    private func registerDarwinObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let manager = Unmanaged<BoutLiveActivityManager>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in
                    manager.drainPendingWidgetCommands()
                }
            },
            BoutCommandBridge.darwinNotificationName as CFString,
            nil,
            .deliverImmediately
        )
    }
}
