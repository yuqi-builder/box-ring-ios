import CoreHaptics
import Foundation
import UIKit

/// Native CoreHaptics choreography with automatic `UIFeedbackGenerator` fallback on unsupported devices/simulators.
@MainActor
public final class HapticsEngine {
    private var hapticEngine: CHHapticEngine?
    private var supportsCoreHaptics: Bool = false

    private let selectionGenerator = UISelectionFeedbackGenerator()
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private let notificationGenerator = UINotificationFeedbackGenerator()

    public init() {
        supportsCoreHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        prepareCoreHaptics()
    }

    public func prepareForForeground() {
        selectionGenerator.prepare()
        mediumImpact.prepare()
        if supportsCoreHaptics {
            try? hapticEngine?.start()
        }
    }

    /// Wheel detent / switch toggle / manual skip.
    public func selectionTick() {
        selectionGenerator.selectionChanged()
        selectionGenerator.prepare()
    }

    /// Start bout / short-tap pause-resume / redo / hold-complete reset.
    public func mediumConfirm() {
        mediumImpact.impactOccurred()
        mediumImpact.prepare()
    }

    /// Subtle 3-2-1 prep/rest tick.
    public func countdownTick() {
        lightImpact.impactOccurred(intensity: 0.65)
        lightImpact.prepare()
    }

    /// Hold-to-end escalating heartbeat tick (`progress` in `0...1` -> intensity `0.35...0.95`).
    public func holdChargeTick(progress: Double) {
        let clamped = min(1.0, max(0.0, progress))
        let intensity = CGFloat(0.35 + clamped * 0.60)
        rigidImpact.impactOccurred(intensity: intensity)
        rigidImpact.prepare()
    }

    /// Round start metallic bell strike + 180ms decaying resonance.
    public func roundStartBell() {
        guard supportsCoreHaptics else {
            heavyImpact.impactOccurred()
            return
        }
        let strike = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
            ],
            relativeTime: 0
        )
        let decay = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35)
            ],
            relativeTime: 0.02,
            duration: 0.18
        )
        let fadeCurve = CHHapticParameterCurve(
            parameterID: .hapticIntensityControl,
            controlPoints: [
                CHHapticParameterCurve.ControlPoint(relativeTime: 0.02, value: 1.0),
                CHHapticParameterCurve.ControlPoint(relativeTime: 0.20, value: 0.0)
            ],
            relativeTime: 0
        )
        playPattern(events: [strike, decay], curves: [fadeCurve])
    }

    /// Final 10s / 30s urgent triple wood clapper (`0ms / 130ms / 260ms`).
    public func finalWarningClapper() {
        guard supportsCoreHaptics else {
            playFallbackImpacts(style: .rigid, offsets: [0.0, 0.13, 0.26], intensity: 0.85)
            return
        }
        let offsets: [TimeInterval] = [0.0, 0.13, 0.26]
        let events = offsets.map { offset in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.85),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.80)
                ],
                relativeTime: offset
            )
        }
        playPattern(events: events)
    }

    /// Round end -> Rest double strike.
    public func roundEndRest() {
        notificationGenerator.notificationOccurred(.success)
        guard supportsCoreHaptics else { return }
        let events: [CHHapticEvent] = [0.0, 0.24].map { offset in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.90),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.65)
                ],
                relativeTime: offset
            )
        }
        playPattern(events: events)
    }

    /// All rounds complete triple celebratory bell feel.
    public func boutComplete() {
        notificationGenerator.notificationOccurred(.success)
        guard supportsCoreHaptics else { return }
        let events: [CHHapticEvent] = [0.0, 0.24, 0.48].map { offset in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.78)
                ],
                relativeTime: offset
            )
        }
        playPattern(events: events)
    }

    // MARK: - Private
    private func prepareCoreHaptics() {
        guard supportsCoreHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.isAutoShutdownEnabled = true
            engine.resetHandler = { [weak self] in
                Task { @MainActor in
                    try? self?.hapticEngine?.start()
                }
            }
            engine.stoppedHandler = { _ in }
            hapticEngine = engine
            try engine.start()
        } catch {
            supportsCoreHaptics = false
        }
    }

    private func playPattern(events: [CHHapticEvent], curves: [CHHapticParameterCurve] = []) {
        guard let hapticEngine else { return }
        do {
            try hapticEngine.start()
            let pattern = try CHHapticPattern(events: events, parameterCurves: curves)
            let player = try hapticEngine.makePlayer(withPattern: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            mediumImpact.impactOccurred()
        }
    }

    private func playFallbackImpacts(style: UIImpactFeedbackGenerator.FeedbackStyle, offsets: [TimeInterval], intensity: CGFloat) {
        for offset in offsets {
            if offset <= 0.001 {
                UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
            } else {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(offset * 1_000_000_000))
                    UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
                }
            }
        }
    }
}
