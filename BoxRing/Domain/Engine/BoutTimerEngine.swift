import Foundation
import Observation

public enum BoutEngineEvent: Equatable, Sendable {
    case roundStartBell(phase: BoutPhase)
    case finalWarningClapper
    case roundEndRestBell
    case boutCompleteBell
    case countdownTick(secondsLeft: Int, phase: BoutPhase)
    case softSkipHaptic
    case pauseToggled(isPaused: Bool)
    case boutEndedAndReset
    case liveActivitySyncNeeded
}

@MainActor
@Observable
public final class BoutTimerEngine {
    // MARK: - Observable State
    public private(set) var phase: BoutPhase = .ready
    public private(set) var roundIndex: Int = 0
    public private(set) var isPaused: Bool = false
    public private(set) var remainingTime: TimeInterval = 120
    public private(set) var phaseDuration: TimeInterval = 120

    public var selectedPresetId: String
    public var isInfinite: Bool
    public var uniformRounds: Int
    public var uniformWorkSeconds: Int
    public var uniformRestSeconds: Int
    public var useCustomPlan: Bool
    public var customPlan: [RoundConfig]
    public var userPresets: [TrainingPreset]
    public var settings: AppSettings

    // MARK: - Monotonic Anchors
    private let clock: MonotonicClock
    private var phaseEndUptime: TimeInterval = 0
    private var finalTriggeredInRound: Bool = false
    private var lastCountdownTickSecond: Int? = nil
    private var pausedAtUptime: TimeInterval? = nil

    /// Side-effect hook consumed by AppContainer (Audio, Haptics, Shockwave, LiveActivity) and unit tests.
    public var onEvent: ((BoutEngineEvent) -> Void)?

    /// Persistence hook invoked whenever configuration or settings change.
    public var onStateDidChange: ((PersistedAppState) -> Void)?

    /// Maximum overflow tolerance (seconds) before a phase transition is considered historical background catchup.
    private let liveEventGraceWindow: TimeInterval = 1.5

    // MARK: - Init
    public init(
        initialState: PersistedAppState = .default,
        clock: MonotonicClock = SystemUptimeClock()
    ) {
        self.clock = clock
        self.selectedPresetId = initialState.selectedPresetId
        self.isInfinite = initialState.isInfinite
        self.uniformRounds = initialState.uniformRounds
        self.uniformWorkSeconds = initialState.uniformWorkSeconds
        self.uniformRestSeconds = initialState.uniformRestSeconds
        self.useCustomPlan = initialState.useCustomPlan
        self.customPlan = initialState.customPlan
        self.userPresets = initialState.userPresets
        self.settings = initialState.settings

        let initialWork = TimeInterval(Self.computeFirstRoundWorkSeconds(
            useCustomPlan: initialState.useCustomPlan,
            customPlan: initialState.customPlan,
            uniformWorkSeconds: initialState.uniformWorkSeconds
        ))
        self.remainingTime = initialWork
        self.phaseDuration = initialWork
    }

    // MARK: - Derived Configuration
    public var allPresets: [TrainingPreset] {
        TrainingPreset.builtInPresets + userPresets
    }

    public var selectedPreset: TrainingPreset {
        allPresets.first(where: { $0.id == selectedPresetId }) ?? TrainingPreset.builtInPresets[0]
    }

    public var activePlan: [RoundConfig] {
        if useCustomPlan, !customPlan.isEmpty {
            return customPlan
        }
        return (0..<max(1, uniformRounds)).map { _ in
            RoundConfig(
                workSeconds: uniformWorkSeconds,
                restSeconds: uniformRestSeconds,
                tag: "",
                dotHex: selectedPreset.dotHex
            )
        }
    }

    public var totalRoundsCount: Int {
        if useCustomPlan, !customPlan.isEmpty {
            return customPlan.count
        }
        return max(1, uniformRounds)
    }

    public var currentRoundConfig: RoundConfig {
        if useCustomPlan, !customPlan.isEmpty {
            let index = isInfinite ? (roundIndex % customPlan.count) : min(roundIndex, customPlan.count - 1)
            return customPlan[index]
        }
        return RoundConfig(
            workSeconds: uniformWorkSeconds,
            restSeconds: uniformRestSeconds,
            tag: "",
            dotHex: selectedPreset.dotHex
        )
    }

    public var nextRoundConfig: RoundConfig? {
        if isInfinite {
            if useCustomPlan, !customPlan.isEmpty {
                return customPlan[(roundIndex + 1) % customPlan.count]
            }
            return RoundConfig(
                workSeconds: uniformWorkSeconds,
                restSeconds: uniformRestSeconds,
                tag: "",
                dotHex: selectedPreset.dotHex
            )
        }
        let plan = activePlan
        let nextIdx = roundIndex + 1
        guard nextIdx < plan.count else { return nil }
        return plan[nextIdx]
    }

    public var firstRoundWorkSeconds: Int {
        Self.computeFirstRoundWorkSeconds(
            useCustomPlan: useCustomPlan,
            customPlan: customPlan,
            uniformWorkSeconds: uniformWorkSeconds
        )
    }

    public var firstRoundRestSeconds: Int {
        if useCustomPlan, let first = customPlan.first {
            return first.restSeconds
        }
        return uniformRestSeconds
    }

    public var firstRoundTag: String {
        if useCustomPlan, let first = customPlan.first {
            return first.tag
        }
        return ""
    }

    public var totalSessionDurationSeconds: Int {
        TimeFormat.totalSessionSeconds(for: activePlan)
    }

    /// Integer seconds displayed on screen via `ceil(remainingTime)` so `03:00` stays `03:00` for its first second and never shows milliseconds.
    public var displaySeconds: Int {
        switch phase {
        case .ready:
            return firstRoundWorkSeconds
        case .complete:
            return 0
        case .prep, .work, .final, .rest:
            return max(0, Int(ceil(remainingTime)))
        }
    }

    /// Strictly formatted `MM:SS` countdown string (no milliseconds).
    public var formattedRemaining: String {
        TimeFormat.mmss(displaySeconds)
    }

    /// Elapsed fraction `0.0...1.0` for the current phase progress bar.
    public var phaseProgress: Double {
        guard phase.isTickablePhase, phaseDuration > 0 else {
            return phase == .complete ? 1.0 : 0.0
        }
        let elapsed = phaseDuration - remainingTime
        return min(1.0, max(0.0, elapsed / phaseDuration))
    }

    /// Estimated wall-clock Date when the current phase finishes (used for ActivityKit `Text(timerInterval:countsDown:true)`).
    public var currentPhaseEndDate: Date {
        Date().addingTimeInterval(max(0, remainingTime))
    }

    /// Per PRD §4.3.6: Keep screen awake while actively ticking, or within 60 seconds of pausing.
    public var shouldKeepScreenAwake: Bool {
        guard phase.isTickablePhase else { return false }
        if !isPaused { return true }
        guard let pausedAt = pausedAtUptime else { return false }
        return (clock.now() - pausedAt) < 60.0
    }

    public var persistedState: PersistedAppState {
        PersistedAppState(
            selectedPresetId: selectedPresetId,
            isInfinite: isInfinite,
            uniformRounds: uniformRounds,
            uniformWorkSeconds: uniformWorkSeconds,
            uniformRestSeconds: uniformRestSeconds,
            useCustomPlan: useCustomPlan,
            customPlan: customPlan,
            userPresets: userPresets,
            settings: settings
        )
    }

    // MARK: - Preset & Config Mutations (Ready / Settings / Per-Round)
    public func selectPreset(_ preset: TrainingPreset) {
        guard phase == .ready else { return }
        selectedPresetId = preset.id
        isInfinite = preset.isInfinite
        uniformRounds = preset.rounds
        uniformWorkSeconds = preset.workSeconds
        uniformRestSeconds = preset.restSeconds
        if let plan = preset.customPlan, !plan.isEmpty {
            useCustomPlan = true
            customPlan = plan
        } else {
            useCustomPlan = false
            customPlan = []
        }
        syncReadyDisplay()
        persist()
    }

    /// Updates uniform rounds from the Home decoupled wheel; disables custom-plan override per PRD §3.2.
    public func setUniformRounds(_ rounds: Int?, infinite: Bool) {
        isInfinite = infinite
        if let rounds {
            uniformRounds = max(1, rounds)
        }
        useCustomPlan = false
        syncReadyDisplay()
        persist()
    }

    /// Updates uniform work duration from the Home decoupled wheel; disables custom-plan override per PRD §3.2.
    public func setUniformWorkSeconds(_ seconds: Int) {
        uniformWorkSeconds = max(1, seconds)
        useCustomPlan = false
        syncReadyDisplay()
        persist()
    }

    /// Updates uniform rest duration from the Home decoupled wheel; disables custom-plan override per PRD §3.2.
    public func setUniformRestSeconds(_ seconds: Int) {
        uniformRestSeconds = max(0, seconds)
        useCustomPlan = false
        syncReadyDisplay()
        persist()
    }

    /// Saves a customized per-round plan from Screen 7.
    public func applyCustomPlan(_ rounds: [RoundConfig]) {
        guard !rounds.isEmpty else { return }
        customPlan = rounds
        useCustomPlan = true
        isInfinite = false
        uniformRounds = rounds.count
        if let first = rounds.first {
            uniformWorkSeconds = first.workSeconds
            uniformRestSeconds = first.restSeconds
        }
        syncReadyDisplay()
        persist()
    }

    /// Generates an editable round list seeded from the current configuration for Screen 7.
    public func editableRoundPlan() -> [RoundConfig] {
        if useCustomPlan, !customPlan.isEmpty {
            return customPlan
        }
        return (0..<max(1, uniformRounds)).map { idx in
            let isLast = idx == max(1, uniformRounds) - 1
            return RoundConfig(
                workSeconds: uniformWorkSeconds,
                restSeconds: isLast ? 0 : uniformRestSeconds,
                tag: "",
                dotHex: selectedPreset.dotHex
            )
        }
    }

    public func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&settings)
        persist()
    }

    // MARK: - Bout Lifecycle Controls
    public func startBout() {
        let now = clock.now()
        roundIndex = 0
        isPaused = false
        pausedAtUptime = nil
        finalTriggeredInRound = false
        lastCountdownTickSecond = nil

        if settings.prepSeconds > 0 {
            enterPhase(.prep, duration: TimeInterval(settings.prepSeconds), startTime: now)
        } else {
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: now)
            onEvent?(.roundStartBell(phase: .work))
        }
        onEvent?(.liveActivitySyncNeeded)
    }

    public func togglePause() {
        guard phase.isTickablePhase else { return }
        let now = clock.now()
        if isPaused {
            phaseEndUptime = now + remainingTime
            isPaused = false
            pausedAtUptime = nil
        } else {
            remainingTime = max(0, phaseEndUptime - now)
            isPaused = true
            pausedAtUptime = now
        }
        onEvent?(.pauseToggled(isPaused: isPaused))
        onEvent?(.liveActivitySyncNeeded)
    }

    public func redoCurrentPhase() {
        guard phase.isTickablePhase else { return }
        let now = clock.now()
        isPaused = false
        pausedAtUptime = nil
        lastCountdownTickSecond = nil

        switch phase {
        case .prep:
            enterPhase(.prep, duration: TimeInterval(max(1, settings.prepSeconds)), startTime: now)
        case .work, .final:
            finalTriggeredInRound = false
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: now)
            onEvent?(.roundStartBell(phase: .work))
        case .rest:
            enterPhase(.rest, duration: TimeInterval(max(1, currentRoundConfig.restSeconds)), startTime: now)
        case .ready, .complete:
            break
        }
        onEvent?(.liveActivitySyncNeeded)
    }

    public func skipCurrentPhase() {
        guard phase.isTickablePhase else { return }
        let now = clock.now()
        isPaused = false
        pausedAtUptime = nil
        lastCountdownTickSecond = nil

        switch phase {
        case .prep:
            finalTriggeredInRound = false
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: now)
            onEvent?(.roundStartBell(phase: .work))
        case .work, .final:
            advanceAfterWork(at: now, isManualSkip: true, suppressEffects: false)
        case .rest:
            roundIndex += 1
            finalTriggeredInRound = false
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: now)
            onEvent?(.roundStartBell(phase: .work))
        case .ready, .complete:
            break
        }
        onEvent?(.liveActivitySyncNeeded)
    }

    public func endAndReset() {
        phase = .ready
        roundIndex = 0
        isPaused = false
        pausedAtUptime = nil
        finalTriggeredInRound = false
        lastCountdownTickSecond = nil
        syncReadyDisplay()
        onEvent?(.boutEndedAndReset)
        onEvent?(.liveActivitySyncNeeded)
    }

    // MARK: - Monotonic Frame & Foreground Catchup Tick
    public func tick() {
        guard phase.isTickablePhase, !isPaused else { return }
        let now = clock.now()

        if phaseEndUptime <= now {
            processPhaseCompletions(now: now)
            return
        }

        let remaining = phaseEndUptime - now
        remainingTime = remaining

        // Work -> Final warning check (PRD §4.3.2: only when total workDuration > warnSec)
        if phase == .work,
           settings.finalWarningSeconds > 0,
           !finalTriggeredInRound,
           phaseDuration > TimeInterval(settings.finalWarningSeconds),
           remaining <= TimeInterval(settings.finalWarningSeconds) {
            phase = .final
            finalTriggeredInRound = true
            onEvent?(.finalWarningClapper)
            onEvent?(.liveActivitySyncNeeded)
        }

        // Prep / Rest 3-2-1 countdown ticks (fired at most once per integer second)
        if phase == .prep || phase == .rest {
            let sec = Int(ceil(remaining))
            if (1...3).contains(sec), lastCountdownTickSecond != sec {
                lastCountdownTickSecond = sec
                onEvent?(.countdownTick(secondsLeft: sec, phase: phase))
            }
        }
    }

    // MARK: - Private State Machine Helpers
    private func processPhaseCompletions(now: TimeInterval) {
        var transitions = 0
        var lastEventToEmit: BoutEngineEvent? = nil
        var lastBoundaryUptime: TimeInterval = phaseEndUptime

        // Safety cap against pathological mock clocks in infinite mode while still covering long sleeps
        let maxIterations = 10_000

        while phase.isTickablePhase, phaseEndUptime <= now, transitions < maxIterations {
            let boundary = phaseEndUptime
            lastBoundaryUptime = boundary
            transitions += 1

            switch phase {
            case .prep:
                finalTriggeredInRound = false
                lastCountdownTickSecond = nil
                enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: boundary)
                lastEventToEmit = .roundStartBell(phase: .work)

            case .work, .final:
                lastEventToEmit = advanceAfterWorkAnchored(at: boundary)

            case .rest:
                roundIndex += 1
                finalTriggeredInRound = false
                lastCountdownTickSecond = nil
                enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: boundary)
                lastEventToEmit = .roundStartBell(phase: .work)

            case .ready, .complete:
                break
            }
        }

        if phase.isTickablePhase {
            let remaining = max(0, phaseEndUptime - now)
            remainingTime = remaining

            // If we caught up into the final warning window of a live work round, reflect `.final` silently when multi-phase caught up.
            if phase == .work,
               settings.finalWarningSeconds > 0,
               !finalTriggeredInRound,
               phaseDuration > TimeInterval(settings.finalWarningSeconds),
               remaining <= TimeInterval(settings.finalWarningSeconds) {
                phase = .final
                finalTriggeredInRound = true
                if transitions == 1, (now - lastBoundaryUptime) <= liveEventGraceWindow {
                    onEvent?(.finalWarningClapper)
                }
            }
        } else {
            remainingTime = 0
        }

        // Only fire transition audio/shockwave when this was a real-time single transition (never stack historical audio).
        if transitions == 1,
           (now - lastBoundaryUptime) <= liveEventGraceWindow,
           let event = lastEventToEmit {
            onEvent?(event)
        }
        onEvent?(.liveActivitySyncNeeded)
    }

    private func advanceAfterWork(at startTime: TimeInterval, isManualSkip: Bool, suppressEffects: Bool) {
        let isLastRound = !isInfinite && roundIndex >= totalRoundsCount - 1
        if isLastRound {
            enterComplete()
            if !suppressEffects {
                onEvent?(.boutCompleteBell)
            }
            return
        }

        let restSec = currentRoundConfig.restSeconds
        if restSec > 0 {
            lastCountdownTickSecond = nil
            enterPhase(.rest, duration: TimeInterval(restSec), startTime: startTime)
            if !suppressEffects {
                onEvent?(isManualSkip ? .softSkipHaptic : .roundEndRestBell)
            }
        } else {
            // Zero-rest round: jump seamlessly into next round's Work without flashing 00:00 Rest.
            roundIndex += 1
            finalTriggeredInRound = false
            lastCountdownTickSecond = nil
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: startTime)
            if !suppressEffects {
                onEvent?(.roundStartBell(phase: .work))
            }
        }
    }

    private func advanceAfterWorkAnchored(at boundary: TimeInterval) -> BoutEngineEvent {
        let isLastRound = !isInfinite && roundIndex >= totalRoundsCount - 1
        if isLastRound {
            enterComplete()
            return .boutCompleteBell
        }

        let restSec = currentRoundConfig.restSeconds
        if restSec > 0 {
            lastCountdownTickSecond = nil
            enterPhase(.rest, duration: TimeInterval(restSec), startTime: boundary)
            return .roundEndRestBell
        } else {
            roundIndex += 1
            finalTriggeredInRound = false
            lastCountdownTickSecond = nil
            enterPhase(.work, duration: TimeInterval(currentRoundConfig.workSeconds), startTime: boundary)
            return .roundStartBell(phase: .work)
        }
    }

    private func enterPhase(_ newPhase: BoutPhase, duration: TimeInterval, startTime: TimeInterval) {
        phase = newPhase
        phaseDuration = max(0, duration)
        remainingTime = max(0, duration)
        phaseEndUptime = startTime + max(0, duration)
    }

    private func enterComplete() {
        phase = .complete
        phaseDuration = 0
        remainingTime = 0
        phaseEndUptime = 0
        isPaused = false
        pausedAtUptime = nil
    }

    private func syncReadyDisplay() {
        guard phase == .ready else { return }
        let work = TimeInterval(firstRoundWorkSeconds)
        phaseDuration = work
        remainingTime = work
    }

    private func persist() {
        onStateDidChange?(persistedState)
    }

    private static func computeFirstRoundWorkSeconds(
        useCustomPlan: Bool,
        customPlan: [RoundConfig],
        uniformWorkSeconds: Int
    ) -> Int {
        if useCustomPlan, let first = customPlan.first {
            return first.workSeconds
        }
        return max(1, uniformWorkSeconds)
    }
}
