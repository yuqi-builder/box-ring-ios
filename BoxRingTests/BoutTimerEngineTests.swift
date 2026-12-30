import XCTest
@testable import BoxRing

/// Deterministic controllable monotonic clock for zero-drift unit testing.
private final class MockMonotonicClock: MonotonicClock, @unchecked Sendable {
    private var currentUptime: TimeInterval

    init(start: TimeInterval = 1_000.0) {
        self.currentUptime = start
    }

    func now() -> TimeInterval {
        currentUptime
    }

    func advance(by seconds: TimeInterval) {
        currentUptime += seconds
    }
}

@MainActor
final class BoutTimerEngineTests: XCTestCase {

    private func makeEngine(
        rounds: Int = 3,
        work: Int = 180,
        rest: Int = 60,
        prep: Int = 5,
        warn: Int = 10,
        infinite: Bool = false,
        customPlan: [RoundConfig]? = nil,
        clock: MockMonotonicClock
    ) -> (BoutTimerEngine, () -> [BoutEngineEvent]) {
        var events: [BoutEngineEvent] = []
        let state = PersistedAppState(
            selectedPresetId: "sparring",
            isInfinite: infinite,
            uniformRounds: rounds,
            uniformWorkSeconds: work,
            uniformRestSeconds: rest,
            useCustomPlan: customPlan != nil,
            customPlan: customPlan ?? [],
            userPresets: [],
            settings: AppSettings(
                prepSeconds: prep,
                alertVolume: 0.85,
                soundStyle: .bell,
                smartDucking: true,
                silentBypass: true,
                finalWarningSeconds: warn,
                gloveMode: true
            )
        )
        let engine = BoutTimerEngine(initialState: state, clock: clock)
        engine.onEvent = { event in
            events.append(event)
        }
        return (engine, { events })
    }

    // MARK: - 1. Full 6-Phase Lifecycle & Strict MM:SS Formatting
    func testFullSixPhaseLifecycleAndCeilFormatting() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 2, work: 60, rest: 30, prep: 5, warn: 10, clock: clock)

        // Phase 1: Ready
        XCTAssertEqual(engine.phase, .ready)
        XCTAssertEqual(engine.formattedRemaining, "01:00")
        XCTAssertFalse(engine.formattedRemaining.contains("."))
        XCTAssertFalse(engine.shouldKeepScreenAwake)

        // Start -> Phase 2: Prep (no start bell yet)
        engine.startBout()
        XCTAssertEqual(engine.phase, .prep)
        XCTAssertEqual(engine.formattedRemaining, "00:05")
        XCTAssertTrue(engine.shouldKeepScreenAwake)
        XCTAssertFalse(events().contains(.roundStartBell(phase: .work)))

        // Prep 3-2-1 countdown ticks (fired at most once per integer second)
        clock.advance(by: 2.1) // remaining 2.9 -> ceil = 3
        engine.tick()
        XCTAssertEqual(engine.formattedRemaining, "00:03")
        clock.advance(by: 0.3) // remaining 2.6 -> still ceil = 3 (no duplicate tick)
        engine.tick()
        clock.advance(by: 0.7) // remaining 1.9 -> ceil = 2
        engine.tick()
        clock.advance(by: 1.0) // remaining 0.9 -> ceil = 1
        engine.tick()

        let prepTicks = events().filter {
            if case .countdownTick(_, .prep) = $0 { return true }
            return false
        }
        XCTAssertEqual(prepTicks, [
            .countdownTick(secondsLeft: 3, phase: .prep),
            .countdownTick(secondsLeft: 2, phase: .prep),
            .countdownTick(secondsLeft: 1, phase: .prep)
        ])

        // Prep completes -> Phase 3: Work
        clock.advance(by: 0.95)
        engine.tick()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 0)
        XCTAssertEqual(engine.formattedRemaining, "01:00") // 59.95 -> ceil 60 -> 01:00
        XCTAssertTrue(events().contains(.roundStartBell(phase: .work)))

        // Enter Final 10s -> Phase 4: Final
        clock.advance(by: 50.0) // remaining 9.95 <= 10
        engine.tick()
        XCTAssertEqual(engine.phase, .final)
        XCTAssertEqual(engine.formattedRemaining, "00:10")
        XCTAssertTrue(events().contains(.finalWarningClapper))

        // Work ends -> Phase 5: Rest (double bell)
        clock.advance(by: 10.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .rest)
        XCTAssertEqual(engine.roundIndex, 0)
        XCTAssertTrue(events().contains(.roundEndRestBell))

        // Rest ends -> Round 2 Work
        clock.advance(by: 30.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 1)

        // Round 2 Final -> Complete (Phase 6)
        clock.advance(by: 51.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .final)

        clock.advance(by: 9.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .complete)
        XCTAssertEqual(engine.formattedRemaining, "00:00")
        XCTAssertFalse(engine.shouldKeepScreenAwake)
        XCTAssertTrue(events().contains(.boutCompleteBell))
    }

    // MARK: - 2. Zero-Drift Monotonic Accuracy over Long Intervals
    func testMonotonicClockZeroDriftOverTenMinutes() {
        let clock = MockMonotonicClock(start: 500.0)
        let (engine, _) = makeEngine(rounds: 4, work: 180, rest: 60, prep: 0, warn: 10, clock: clock)

        engine.startBout()
        XCTAssertEqual(engine.phase, .work)

        // Simulate 600 jittery 1-second frames (10 minutes = 2 full 4-min cycles + 120s into R3 work)
        for _ in 0..<600 {
            clock.advance(by: 1.0)
            engine.tick()
        }

        // R1 work(180) + R1 rest(60) + R2 work(180) + R2 rest(60) = 480s -> 120s elapsed in R3 work -> 60s remaining
        XCTAssertEqual(engine.roundIndex, 2)
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.remainingTime, 60.0, accuracy: 0.001)
        XCTAssertEqual(engine.formattedRemaining, "01:00")
    }

    // MARK: - 3. Prep == 0 Starts Directly in Work with Bell
    func testPrepZeroStartsImmediatelyInWork() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 3, work: 120, rest: 30, prep: 0, clock: clock)

        engine.startBout()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.formattedRemaining, "02:00")
        XCTAssertTrue(events().contains(.roundStartBell(phase: .work)))
    }

    // MARK: - 4. Rest == 0 Transitions Directly to Next Round Work Without Flashing Rest
    func testZeroRestSkipsRestPhaseSeamlessly() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 3, work: 60, rest: 0, prep: 0, warn: 10, clock: clock)

        engine.startBout()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 0)

        clock.advance(by: 60.0)
        engine.tick()

        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 1)
        XCTAssertEqual(engine.formattedRemaining, "01:00")
        XCTAssertFalse(events().contains(.roundEndRestBell))
    }

    // MARK: - 5. Infinite Rounds Never Complete and Cycle Properly
    func testInfiniteModeCyclesIndefinitely() {
        let clock = MockMonotonicClock()
        let (engine, _) = makeEngine(rounds: 1, work: 30, rest: 10, prep: 0, warn: 0, infinite: true, clock: clock)

        engine.startBout()
        // Advance through 5 complete cycles one phase at a time
        for expectedRound in 0..<5 {
            XCTAssertEqual(engine.phase, .work)
            XCTAssertEqual(engine.roundIndex, expectedRound)
            XCTAssertNotNil(engine.nextRoundConfig)

            clock.advance(by: 30.0)
            engine.tick()
            XCTAssertEqual(engine.phase, .rest)

            clock.advance(by: 10.0)
            engine.tick()
        }

        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 5)
    }

    // MARK: - 6. Short Round Conflict: workDuration <= warnSec Never Triggers False Final Warning
    func testShortWorkDurationLessOrEqualWarnSecondsStaysWork() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 2, work: 30, rest: 15, prep: 0, warn: 30, clock: clock)

        engine.startBout()
        clock.advance(by: 1.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .work)

        clock.advance(by: 25.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertFalse(events().contains(.finalWarningClapper))

        clock.advance(by: 4.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .rest)
        XCTAssertFalse(events().contains(.finalWarningClapper))
    }

    // MARK: - 7. Pause & Resume Freezes Monotonic Remaining Time & Releases Screen Awake After 60s
    func testPauseResumeAndIdleTimerReleaseAfter60s() {
        let clock = MockMonotonicClock()
        let (engine, _) = makeEngine(rounds: 2, work: 180, rest: 60, prep: 0, clock: clock)

        engine.startBout()
        clock.advance(by: 45.0)
        engine.tick()
        XCTAssertEqual(engine.remainingTime, 135.0, accuracy: 0.01)

        engine.togglePause()
        XCTAssertTrue(engine.isPaused)
        XCTAssertTrue(engine.shouldKeepScreenAwake)

        // Advance 30s while paused -> still awake (< 60s), time frozen
        clock.advance(by: 30.0)
        engine.tick()
        XCTAssertEqual(engine.remainingTime, 135.0, accuracy: 0.01)
        XCTAssertTrue(engine.shouldKeepScreenAwake)

        // Advance another 35s while paused (65s total paused) -> screen awake released
        clock.advance(by: 35.0)
        XCTAssertFalse(engine.shouldKeepScreenAwake)

        // Resume -> re-anchors phaseEndUptime from current clock
        engine.togglePause()
        XCTAssertFalse(engine.isPaused)
        XCTAssertTrue(engine.shouldKeepScreenAwake)

        clock.advance(by: 15.0)
        engine.tick()
        XCTAssertEqual(engine.remainingTime, 120.0, accuracy: 0.01)
        XCTAssertEqual(engine.formattedRemaining, "02:00")
    }

    // MARK: - 8. Redo Current Phase Resets Timer & Unpauses
    func testRedoCurrentPhaseInFinalReturnsToWork() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 3, work: 60, rest: 30, prep: 0, warn: 10, clock: clock)

        engine.startBout()
        clock.advance(by: 52.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .final)

        engine.togglePause()
        XCTAssertTrue(engine.isPaused)

        let bellCountBefore = events().filter { $0 == .roundStartBell(phase: .work) }.count
        engine.redoCurrentPhase()

        XCTAssertEqual(engine.phase, .work)
        XCTAssertFalse(engine.isPaused)
        XCTAssertEqual(engine.formattedRemaining, "01:00")
        let bellCountAfter = events().filter { $0 == .roundStartBell(phase: .work) }.count
        XCTAssertEqual(bellCountAfter, bellCountBefore + 1)
    }

    // MARK: - 9. Manual Skip Follows Exact State Matrix
    func testSkipTransitionsAndSoftHaptic() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 2, work: 180, rest: 60, prep: 5, clock: clock)

        engine.startBout()
        XCTAssertEqual(engine.phase, .prep)

        // Skip Prep -> Work R1
        engine.skipCurrentPhase()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 0)

        // Skip Work R1 -> Rest R1 (soft haptic, NOT double rest bell)
        engine.skipCurrentPhase()
        XCTAssertEqual(engine.phase, .rest)
        XCTAssertTrue(events().contains(.softSkipHaptic))
        XCTAssertFalse(events().contains(.roundEndRestBell))

        // Skip Rest R1 -> Work R2
        engine.skipCurrentPhase()
        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 1)

        // Skip Final Round Work -> Complete
        engine.skipCurrentPhase()
        XCTAssertEqual(engine.phase, .complete)
        XCTAssertTrue(events().contains(.boutCompleteBell))
    }

    // MARK: - 10. Multi-Phase Background Catchup Without Stacking Historical Audio
    func testBackgroundMultiPhaseCatchupSuppressesStackedBells() {
        let clock = MockMonotonicClock(start: 100.0)
        let (engine, events) = makeEngine(rounds: 6, work: 180, rest: 60, prep: 5, warn: 10, clock: clock)

        engine.startBout()
        XCTAssertEqual(engine.phase, .prep)

        let eventsBeforeSleep = events().count

        // Simulate app sleeping in background for 500 seconds:
        // Prep(5) + R1 Work(180) + R1 Rest(60) + R2 Work(180) + R2 Rest(60) = 485s
        // -> Lands 15s into R3 Work (roundIndex == 2, remaining == 165s)
        clock.advance(by: 500.0)
        engine.tick()

        XCTAssertEqual(engine.phase, .work)
        XCTAssertEqual(engine.roundIndex, 2)
        XCTAssertEqual(engine.remainingTime, 165.0, accuracy: 0.01)
        XCTAssertEqual(engine.formattedRemaining, "02:45")

        // Verify ZERO stacked bells or clappers were fired during background catchup
        let newEvents = Array(events().dropFirst(eventsBeforeSleep))
        let stackedAudio = newEvents.filter { event in
            switch event {
            case .roundStartBell, .finalWarningClapper, .roundEndRestBell, .boutCompleteBell, .countdownTick:
                return true
            default:
                return false
            }
        }
        XCTAssertTrue(stackedAudio.isEmpty, "Background catchup must never stack historical audio events: \(stackedAudio)")
    }

    // MARK: - 11. Built-In Heavy Bag Preset & Total Duration Formula
    func testHeavyBagBuiltInPresetAndTotalDurationFormula() {
        let heavyBag = TrainingPreset.builtInPresets[0]
        XCTAssertEqual(heavyBag.id, "heavy_bag")
        XCTAssertEqual(heavyBag.customPlan?.count, 6)

        // R1 120+45, R2 180+60, R3 180+60, R4 180+60, R5 180+60, R6 210 (last rest ignored)
        // Work: 120 + 180*4 + 210 = 1050s; Rest: 45 + 60*4 = 285s; Total = 1335s = 22:15
        let total = TimeFormat.totalSessionSeconds(for: heavyBag.customPlan ?? [])
        XCTAssertEqual(total, 1335)
        XCTAssertEqual(TimeFormat.mmss(total), "22:15")
    }

    // MARK: - 12. End and Reset Returns Cleanly to Ready
    func testEndAndResetRestoresReadyState() {
        let clock = MockMonotonicClock()
        let (engine, events) = makeEngine(rounds: 4, work: 150, rest: 45, prep: 5, clock: clock)

        engine.startBout()
        engine.skipCurrentPhase()
        clock.advance(by: 30.0)
        engine.tick()
        XCTAssertEqual(engine.phase, .work)

        engine.endAndReset()
        XCTAssertEqual(engine.phase, .ready)
        XCTAssertEqual(engine.roundIndex, 0)
        XCTAssertFalse(engine.isPaused)
        XCTAssertEqual(engine.formattedRemaining, "02:30")
        XCTAssertTrue(events().contains(.boutEndedAndReset))
    }
}
