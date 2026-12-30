import Foundation
import Observation
import SwiftUI
import UIKit

/// Root dependency container binding `BoutTimerEngine`, `AcousticEngine`, `HapticsEngine`,
/// `LocalConfigStore`, `BoutLiveActivityManager`, and visual `ShockwaveEvent` pulses.
@MainActor
@Observable
public final class AppContainer {
    public let engine: BoutTimerEngine
    public let acoustic: AcousticEngine
    public let haptics: HapticsEngine
    public let store: LocalConfigStore
    public let liveActivity: BoutLiveActivityManager

    public private(set) var latestShockwave: ShockwaveEvent?

    public init(
        store: LocalConfigStore = LocalConfigStore(),
        clock: MonotonicClock = SystemUptimeClock()
    ) {
        self.store = store
        let initialState = store.load()
        self.engine = BoutTimerEngine(initialState: initialState, clock: clock)
        self.acoustic = AcousticEngine()
        self.haptics = HapticsEngine()
        self.liveActivity = BoutLiveActivityManager()

        acoustic.configureSession(settings: engine.settings)
        bindCallbacks()
    }

    public func handleScenePhaseChange(_ phase: ScenePhase) {
        switch phase {
        case .active:
            haptics.prepareForForeground()
            liveActivity.drainPendingWidgetCommands()
            engine.tick()
            syncIdleTimer()
            if engine.phase.isActiveStage {
                liveActivity.sync(with: engine)
            }
        case .inactive:
            break
        case .background:
            if engine.phase.isActiveStage {
                liveActivity.sync(with: engine)
            }
        @unknown default:
            break
        }
    }

    public func syncIdleTimer() {
        UIApplication.shared.isIdleTimerDisabled = engine.shouldKeepScreenAwake
    }

    public func playWheelDetent() {
        haptics.selectionTick()
        acoustic.playTick(settings: engine.settings, intensity: 0.42)
    }

    public func playHoldChargeTick(progress: Double) {
        haptics.holdChargeTick(progress: progress)
        acoustic.playTick(settings: engine.settings, intensity: Float(0.38 + progress * 0.36))
    }

    public func playSettingsPreviewBell() {
        haptics.roundStartBell()
        acoustic.playPreview(settings: engine.settings)
    }

    // MARK: - Bindings
    private func bindCallbacks() {
        engine.onStateDidChange = { [weak self] state in
            guard let self else { return }
            self.store.save(state)
            self.acoustic.configureSession(settings: state.settings)
        }

        engine.onEvent = { [weak self] event in
            guard let self else { return }
            self.handleEngineEvent(event)
        }

        liveActivity.onRemoteCommand = { [weak self] command in
            guard let self else { return }
            switch command {
            case .pauseResume:
                self.engine.togglePause()
            case .skipPhase:
                self.engine.skipCurrentPhase()
            }
        }
    }

    private func handleEngineEvent(_ event: BoutEngineEvent) {
        let settings = engine.settings
        switch event {
        case .roundStartBell(let phase):
            acoustic.playRoundStart(settings: settings)
            haptics.roundStartBell()
            latestShockwave = ShockwaveEvent(phase: phase)
            syncIdleTimer()

        case .finalWarningClapper:
            acoustic.playFinalWarningClapper(settings: settings)
            haptics.finalWarningClapper()
            latestShockwave = ShockwaveEvent(phase: .final)

        case .roundEndRestBell:
            acoustic.playRoundEndRest(settings: settings)
            haptics.roundEndRest()
            latestShockwave = ShockwaveEvent(phase: .rest)

        case .boutCompleteBell:
            acoustic.playBoutComplete(settings: settings)
            haptics.boutComplete()
            latestShockwave = ShockwaveEvent(phase: .complete)
            syncIdleTimer()

        case .countdownTick:
            acoustic.playTick(settings: settings, intensity: 0.72)
            haptics.countdownTick()

        case .softSkipHaptic:
            haptics.selectionTick()
            syncIdleTimer()

        case .pauseToggled:
            haptics.mediumConfirm()
            syncIdleTimer()

        case .boutEndedAndReset:
            acoustic.stopPendingSequencesAndUnduck(settings: settings)
            haptics.mediumConfirm()
            syncIdleTimer()

        case .liveActivitySyncNeeded:
            liveActivity.sync(with: engine)
            syncIdleTimer()
        }
    }
}
