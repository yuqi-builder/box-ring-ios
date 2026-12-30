import SwiftUI

public enum HomeWheelDimension: Identifiable, Equatable {
    case rounds
    case work
    case rest

    public var id: String {
        switch self {
        case .rounds: return "rounds"
        case .work: return "work"
        case .rest: return "rest"
        }
    }
}

/// Bottom Control Zone implementing UE #1:
/// - Single unified fast-in slow-out spring downward contraction (`132pt -> 70pt`).
/// - Ready: 3 decoupled parameter capsules (`Rounds`, `Work`, `Rest`) + Glossy Obsidian `Start Round` CTA.
/// - Active: Compact floating frosted dock (`maxWidth 304pt`) with shrunken `76×40pt` side pills (`Redo`, `Skip`)
///   and FULL-SIZE `58pt` height central `DualActionPauseButton` (R-08).
/// - ZERO bottom hold-to-end text hint (R-07).
public struct BottomDockView: View {
    let engine: BoutTimerEngine
    let onOpenWheel: (HomeWheelDimension) -> Void
    let onStartBout: () -> Void
    let onRedoPhase: () -> Void
    let onShortTapPause: () -> Void
    let onHoldChargeTick: (Double) -> Void
    let onHoldCompleteEndBout: () -> Void
    let onSkipPhase: () -> Void

    private var isActive: Bool { engine.phase.isActiveStage }

    public var body: some View {
        ZStack(alignment: .center) {
            // Ready Control Stack (slides downward cleanly as dock contracts)
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    parameterCapsule(
                        title: L10n.rounds,
                        value: engine.isInfinite ? "∞" : "\(engine.totalRoundsCount)",
                        dimension: .rounds
                    )
                    parameterCapsule(
                        title: L10n.work,
                        value: TimeFormat.short(engine.firstRoundWorkSeconds),
                        dimension: .work
                    )
                    parameterCapsule(
                        title: L10n.rest,
                        value: TimeFormat.short(engine.firstRoundRestSeconds),
                        dimension: .rest
                    )
                }

                Button(action: onStartBout) {
                    Text(L10n.startBout)
                        .font(.system(size: 17, weight: .semibold))
                        .tracking(-0.2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                }
                .buttonStyle(ObsidianCapsuleButtonStyle())
                .accessibilityIdentifier("start_bout_button")
            }
            .opacity(isActive ? 0 : 1)
            .offset(y: isActive ? 18 : 0)
            .allowsHitTesting(!isActive)

            // Active Floating Dock (slides down on single track; NO scale animation on container)
            HStack(spacing: RingTokens.Layout.activeDockGap) {
                compactSidePill(
                    icon: "arrow.counterclockwise",
                    label: L10n.redo,
                    action: onRedoPhase
                )
                .accessibilityIdentifier("redo_phase_button")

                DualActionPauseButton(
                    phase: engine.phase,
                    isPaused: engine.isPaused,
                    onShortTapTogglePause: onShortTapPause,
                    onHoldChargeTick: onHoldChargeTick,
                    onHoldCompleteEndBout: onHoldCompleteEndBout
                )

                compactSidePill(
                    icon: "forward.end.fill",
                    label: L10n.skip,
                    action: onSkipPhase
                )
                .accessibilityIdentifier("skip_phase_button")
            }
            .padding(.horizontal, RingTokens.Layout.activeDockPaddingH)
            .padding(.vertical, RingTokens.Layout.activeDockPaddingV)
            .frame(maxWidth: RingTokens.Layout.activeDockMaxWidth)
            .frostedActiveDock()
            .opacity(isActive && engine.phase != .complete ? 1 : 0)
            .offset(y: isActive ? 0 : -28)
            .allowsHitTesting(isActive && engine.phase.isTickablePhase)
        }
        .frame(height: isActive ? RingTokens.Layout.footerHeightActive : RingTokens.Layout.footerHeightReady)
    }

    private func parameterCapsule(title: String, value: String, dimension: HomeWheelDimension) -> some View {
        Button {
            onOpenWheel(dimension)
        } label: {
            VStack(spacing: 3) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.mutedInk)
                    .lineLimit(1)
                Text(value)
                    .font(RingTokens.Typography.slashedMonoFont(size: 16, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.primaryInk)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 64)
            .frostedPill()
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityIdentifier("param_capsule_\(dimension.id)")
    }

    private func compactSidePill(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(RingTokens.Colors.primaryInk)
            .frame(width: RingTokens.Layout.sideButtonWidth, height: RingTokens.Layout.sideButtonHeight)
            .background(RingTokens.Colors.softPillBg.opacity(0.92), in: Capsule())
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.94))
    }
}
