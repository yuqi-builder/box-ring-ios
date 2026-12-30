import SwiftUI

/// UE #2 Dual-Action Central Pause Button (strictly full-size 58pt height, never shrinks):
/// - `<= 135ms` tap deadzone: instant Pause / Resume with zero red/color flash or Stop icon flicker.
/// - `> 135ms` hold: morphs to Stop square, animates phase-matched outer perimeter ring (`Capsule().trim`)
///   + inner left-to-right gradient wash + escalating ticks/haptics (`220ms -> 80ms`).
/// - `>= 800ms` total: triggers End & Reset back to Ready home.
/// - Early release (`135ms..<800ms`): elastic spring cancel (`260ms`) without toggling Pause state.
public struct DualActionPauseButton: View {
    let phase: BoutPhase
    let isPaused: Bool
    let onShortTapTogglePause: () -> Void
    let onHoldChargeTick: (Double) -> Void
    let onHoldCompleteEndBout: () -> Void

    @State private var isPressed: Bool = false
    @State private var isCharging: Bool = false
    @State private var chargeProgress: Double = 0.0
    @State private var pressStartUptime: TimeInterval? = nil
    @State private var didCompleteHold: Bool = false
    @State private var holdLoopTask: Task<Void, Never>? = nil

    private var buttonScale: CGFloat {
        if isCharging {
            return CGFloat(0.96 - chargeProgress * 0.03)
        }
        return isPressed ? 0.96 : 1.0
    }

    public var body: some View {
        ZStack {
            // Base Glossy Obsidian Capsule
            GlossyObsidianSurface(shape: Capsule())

            // Inner phase-colored left-to-right gradient wash (active only after 135ms deadzone)
            if chargeProgress > 0.001 {
                GeometryReader { geo in
                    LinearGradient(
                        colors: phase.holdWashColors,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * chargeProgress)
                }
                .clipShape(Capsule())
                .allowsHitTesting(false)
            }

            // Perimeter charging stroke ring matched to active phase background theme
            if chargeProgress > 0.001 {
                Capsule()
                    .trim(from: 0, to: chargeProgress)
                    .stroke(
                        phase.holdRingColor,
                        style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
                    )
                    .padding(1.5)
                    .allowsHitTesting(false)
            }

            // Center Icon: Pause / Play -> Rounded Stop Square while charging
            Group {
                if isCharging {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 18, weight: .bold))
                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                } else {
                    Image(systemName: isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 20, weight: .bold))
                        .offset(x: isPaused ? 1.5 : 0)
                        .transition(.scale(scale: 0.72).combined(with: .opacity))
                }
            }
            .foregroundStyle(RingTokens.Colors.onDark)
            .animation(.easeOut(duration: 0.12), value: isCharging)
        }
        .frame(
            minWidth: RingTokens.Layout.centerPauseMinWidth,
            maxWidth: .infinity,
            minHeight: RingTokens.Layout.centerPauseHeight,
            maxHeight: RingTokens.Layout.centerPauseHeight
        )
        .scaleEffect(buttonScale)
        .animation(.easeOut(duration: 0.09), value: isPressed)
        .contentShape(Capsule())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if pressStartUptime == nil {
                        beginPress()
                    }
                }
                .onEnded { _ in
                    endPress()
                }
        )
        .onDisappear {
            cancelHoldTask()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isPaused ? "Resume" : "Pause")
        .accessibilityHint("Tap to pause or resume. Press and hold to end and reset.")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("dual_action_pause_button")
    }

    // MARK: - Hold State Machine
    private func beginPress() {
        let start = ProcessInfo.processInfo.systemUptime
        pressStartUptime = start
        didCompleteHold = false
        isPressed = true

        let deadzone = RingTokens.Motion.pauseTapDeadzoneSeconds
        let total = RingTokens.Motion.pauseHoldEndTotalSeconds
        let chargeWindow = max(0.05, total - deadzone)

        holdLoopTask?.cancel()
        holdLoopTask = Task { @MainActor in
            var nextTickUptime: TimeInterval = start + deadzone

            while !Task.isCancelled {
                let now = ProcessInfo.processInfo.systemUptime
                let elapsed = now - start

                if elapsed >= deadzone {
                    let progress = min(1.0, max(0.0, (elapsed - deadzone) / chargeWindow))
                    if !isCharging {
                        isCharging = true
                    }
                    chargeProgress = progress

                    if now >= nextTickUptime && progress < 1.0 {
                        onHoldChargeTick(progress)
                        let interval = 0.220 - progress * 0.140
                        nextTickUptime = now + max(0.075, interval)
                    }

                    if elapsed >= total {
                        didCompleteHold = true
                        isPressed = false
                        isCharging = false
                        chargeProgress = 0.0
                        pressStartUptime = nil
                        holdLoopTask = nil
                        onHoldCompleteEndBout()
                        return
                    }
                }

                try? await Task.sleep(nanoseconds: 8_000_000) // ~120Hz smooth ring update
            }
        }
    }

    private func endPress() {
        guard let start = pressStartUptime else { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - start
        let wasCompleted = didCompleteHold
        let wasCharging = isCharging

        cancelHoldTask()
        pressStartUptime = nil
        isPressed = false

        if wasCompleted {
            return
        }

        if elapsed <= RingTokens.Motion.pauseTapDeadzoneSeconds && !wasCharging {
            // Crisp short tap -> instant Pause / Resume with zero charging flash
            chargeProgress = 0.0
            isCharging = false
            onShortTapTogglePause()
        } else {
            // Early release during hold charge -> elastic spring cancel, NEVER toggle pause
            withAnimation(RingTokens.Motion.holdElasticCancel) {
                chargeProgress = 0.0
                isCharging = false
            }
        }
    }

    private func cancelHoldTask() {
        holdLoopTask?.cancel()
        holdLoopTask = nil
    }
}
