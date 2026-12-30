import SwiftUI

/// Central Frosted Hero Timer Card spanning Ready, Prep, Work, Final 10s, Rest, and Complete overlay.
/// Strictly enforces:
/// - R-02: Pure `MM:SS` seconds-only display (never milliseconds).
/// - R-03: Zero mechanical digit roll animation (NO `.contentTransition(.numericText())`).
/// - R-06: Phase + round theme badge strictly anchored to top-left corner, keeping center pure.
public struct HeroTimerCardView: View {
    let engine: BoutTimerEngine
    let shockwaveEvent: ShockwaveEvent?
    let onGloveCardTap: () -> Void
    let onCompleteReturnHome: () -> Void
    let onCompleteTrainAgain: () -> Void

    private var isActive: Bool { engine.phase.isActiveStage }

    public var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Top Header Region inside Hero Card
                ZStack {
                    // Ready top-centered status badge
                    readyStatusBadge
                        .opacity(isActive ? 0 : 1)
                        .offset(y: isActive ? -8 : 0)

                    // Active top-left Phase · Tag badge + top-right PAUSED chip (R-06)
                    HStack(alignment: .center, spacing: 8) {
                        activePhaseBadge
                            .offset(x: isActive ? 0 : -12)

                        Spacer(minLength: 8)

                        if engine.isPaused && engine.phase.isTickablePhase {
                            Text(L10n.pausedBadge)
                                .font(.system(size: 11, weight: .bold))
                                .tracking(0.8)
                                .foregroundStyle(RingTokens.Colors.pausedBadgeText)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(RingTokens.Colors.pausedBadgeBg, in: Capsule())
                                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                        }
                    }
                    .opacity(isActive && engine.phase != .complete ? 1 : 0)
                }
                .frame(height: 34)
                .padding(.top, 20)
                .padding(.horizontal, 20)

                Spacer(minLength: 16)

                // Center Pure Static Monospaced MM:SS Digits (NO numericText roll!)
                PureCountdownDigitsView(
                    formattedTime: engine.formattedRemaining,
                    phase: engine.phase,
                    isActive: isActive,
                    isPaused: engine.isPaused
                )
                .padding(.horizontal, 12)

                Spacer(minLength: 16)

                // Bottom Region: Ready 6/12-dash bar ↔ Active striped/solid progress bar + Rest NEXT pill
                ZStack {
                    readySegmentBar
                        .opacity(isActive ? 0 : 1)
                        .offset(y: isActive ? 10 : 0)

                    VStack(spacing: 12) {
                        ActivePhaseProgressBar(
                            progress: engine.phaseProgress,
                            phase: engine.phase,
                            isPaused: engine.isPaused
                        )

                        if engine.phase == .rest, let next = engine.nextRoundConfig {
                            nextRoundPreviewPill(nextRound: next)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                    }
                    .opacity(isActive && engine.phase != .complete ? 1 : 0)
                    .offset(y: isActive ? 0 : 16)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 22)
            }
            .contentShape(RoundedRectangle(cornerRadius: RingTokens.Layout.heroCardRadius, style: .continuous))
            .onTapGesture {
                if engine.settings.gloveMode && engine.phase.isTickablePhase {
                    onGloveCardTap()
                }
            }

            // Complete Overlay inside Hero Card
            if engine.phase == .complete {
                completeOverlay
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frostedHeroCard()
        .acousticCardRecoil(event: shockwaveEvent)
    }

    // MARK: - Subviews
    private var readyStatusBadge: some View {
        let roundTitle = L10n.roundNumberLabel(1)
        let suffix = engine.firstRoundTag.isEmpty ? L10n.readyLabel : engine.firstRoundTag
        return HStack(spacing: 7) {
            Circle()
                .fill(RingTokens.Colors.readyDot)
                .frame(width: 7, height: 7)
            Text("\(roundTitle) · \(suffix)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(RingTokens.Colors.secondaryInk)
                .lineLimit(1)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.76), in: Capsule())
        .overlay {
            Capsule().strokeBorder(RingTokens.Colors.hairlineBorder, lineWidth: 1)
        }
    }

    private var activePhaseBadge: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(engine.phase.accentColor)
                .frame(width: 7, height: 7)
            Text(activePhaseBadgeTitle)
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.72)
                .foregroundStyle(RingTokens.Colors.secondaryInk)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.80), in: Capsule())
        .overlay {
            Capsule().strokeBorder(RingTokens.Colors.hairlineBorder, lineWidth: 1)
        }
    }

    private var activePhaseBadgeTitle: String {
        let base: String
        switch engine.phase {
        case .ready:
            base = L10n.readyLabel.uppercased()
        case .prep:
            base = L10n.getReadyBadge
        case .work:
            base = L10n.workBadge
        case .final:
            base = L10n.finalWarningBadge(max(1, engine.settings.finalWarningSeconds))
        case .rest:
            base = L10n.restBadge
        case .complete:
            base = L10n.allComplete.uppercased()
        }

        let tag = engine.currentRoundConfig.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tag.isEmpty && (engine.phase == .prep || engine.phase == .work || engine.phase == .final) {
            return "\(base) · \(tag.uppercased())"
        }
        return base
    }

    private var readySegmentBar: some View {
        let count = engine.isInfinite ? 6 : min(12, max(1, engine.totalRoundsCount))
        return HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == 0 ? RingTokens.Colors.obsidianBottom : RingTokens.Colors.inactiveSegment)
                    .frame(height: 5)
            }
        }
        .frame(maxWidth: 216)
        .padding(.vertical, 8)
    }

    private func nextRoundPreviewPill(nextRound: RoundConfig) -> some View {
        let nextNumber = String(format: "R%02d", engine.roundIndex + 2)
        let tagPart = nextRound.tag.trimmingCharacters(in: .whitespacesAndNewlines)
        let descriptor = tagPart.isEmpty
            ? "\(L10n.nextRound) · \(nextNumber) · \(TimeFormat.short(nextRound.workSeconds))"
            : "\(L10n.nextRound) · \(nextNumber) \(tagPart.uppercased()) · \(TimeFormat.short(nextRound.workSeconds))"

        return Text(descriptor)
            .font(RingTokens.Typography.slashedMonoFont(size: 12, weight: .semibold))
            .tracking(0.4)
            .foregroundStyle(RingTokens.Colors.secondaryInk)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.76), in: Capsule())
            .overlay {
                Capsule().strokeBorder(RingTokens.Colors.hairlineBorder, lineWidth: 1)
            }
    }

    private var completeOverlay: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(RingTokens.Colors.workAccent.opacity(0.14))
                    .frame(width: 68, height: 68)
                Image(systemName: "checkmark")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(RingTokens.Colors.workAccent)
            }

            VStack(spacing: 6) {
                Text(L10n.allComplete)
                    .font(.system(size: 24, weight: .bold))
                    .tracking(-0.4)
                    .foregroundStyle(RingTokens.Colors.primaryInk)

                Text(
                    L10n.completeSummary(
                        rounds: engine.totalRoundsCount,
                        totalFormatted: TimeFormat.mmss(engine.totalSessionDurationSeconds)
                    )
                )
                .font(RingTokens.Typography.slashedMonoFont(size: 14, weight: .medium))
                .foregroundStyle(RingTokens.Colors.mutedInk)
            }

            HStack(spacing: 12) {
                Button(action: onCompleteReturnHome) {
                    Text(L10n.returnHome)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .frostedPill()
                }
                .buttonStyle(TactilePressButtonStyle())

                Button(action: onCompleteTrainAgain) {
                    Text(L10n.trainAgain)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(ObsidianCapsuleButtonStyle())
            }
            .padding(.top, 6)
        }
        .padding(28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: RingTokens.Layout.heroCardRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: RingTokens.Layout.heroCardRadius, style: .continuous)
                        .fill(Color.white.opacity(0.76))
                )
        }
    }
}

// MARK: - Pure Static Monospaced MM:SS Digits (NO Mechanical Roll, Final Heartbeat, Paused Breathing)
private struct PureCountdownDigitsView: View {
    let formattedTime: String
    let phase: BoutPhase
    let isActive: Bool
    let isPaused: Bool

    private var needsPulseTimeline: Bool {
        (phase == .final && !isPaused) || (isPaused && phase.isTickablePhase)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !needsPulseTimeline)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let heartbeatScale: CGFloat = {
                guard phase == .final && !isPaused else { return 1.0 }
                // 1Hz subtle pulse: 1.0 -> 1.028 -> 1.0
                let wave = (sin(t * 2.0 * .pi) + 1.0) * 0.5
                return 1.0 + CGFloat(wave) * (RingTokens.Motion.finalHeartbeatScale - 1.0)
            }()

            let pausedOpacity: Double = {
                guard isPaused && phase.isTickablePhase else { return 1.0 }
                // 1.8s gentle breathing between 0.42 and 0.62
                let wave = (sin(t * 2.0 * .pi / 1.8) + 1.0) * 0.5
                return RingTokens.Motion.pausedDigitsOpacityMin
                    + wave * (RingTokens.Motion.pausedDigitsOpacityMax - RingTokens.Motion.pausedDigitsOpacityMin)
            }()

            let activeScale = isActive ? RingTokens.Typography.displayDigitsActiveScale : 1.0

            // Strictly NO `.contentTransition(.numericText())` (Red Line R-03)
            Text(formattedTime)
                .font(RingTokens.Typography.slashedMonoFont(size: RingTokens.Typography.displayDigitsReadySize, weight: .semibold))
                .tracking(-3.52)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.68)
                .foregroundStyle(RingTokens.Colors.primaryInk)
                .scaleEffect(activeScale * heartbeatScale)
                .opacity(pausedOpacity)
                .transaction { tx in
                    // Prevent implicit text morphing between second ticks while preserving stage scale animations
                    if tx.animation == nil {
                        tx.disablesAnimations = true
                    }
                }
                .accessibilityIdentifier("hero_countdown_digits")
        }
    }
}

// MARK: - Active Progress Bar (Striped in Work/Final, Pure Solid in Rest, Recessed Track)
private struct ActivePhaseProgressBar: View {
    let progress: Double
    let phase: BoutPhase
    let isPaused: Bool

    var body: some View {
        let clampedFill = max(0.04, min(1.0, progress))

        GeometryReader { geo in
            ZStack(alignment: .leading) {
                // Recessed track with subtle inner top shadow
                Capsule()
                    .fill(RingTokens.Colors.secondaryTrack.opacity(0.88))
                    .overlay {
                        Capsule()
                            .strokeBorder(Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.08), lineWidth: 1)
                    }

                // Active fill bar
                Capsule()
                    .fill(phase.accentColor)
                    .overlay {
                        if phase.usesStripedProgress {
                            DiagonalStripeFlowOverlay(isPaused: isPaused)
                                .clipShape(Capsule())
                        }
                    }
                    .frame(width: max(14, geo.size.width * clampedFill))
            }
        }
        .frame(height: 14)
    }
}

/// Animated -45° semi-transparent white diagonal highlight stripes flowing at 20pt/s (frozen when paused).
private struct DiagonalStripeFlowOverlay: View {
    let isPaused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: isPaused)) { context in
            let period: CGFloat = 20
            let phaseOffset = isPaused
                ? 0
                : CGFloat(context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.0)) * period

            Canvas { ctx, size in
                let stripeWidth: CGFloat = 7
                var x: CGFloat = -size.height - period + phaseOffset
                while x < size.width + size.height + period {
                    var path = Path()
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    path.addLine(to: CGPoint(x: x + size.height + stripeWidth, y: 0))
                    path.addLine(to: CGPoint(x: x + stripeWidth, y: size.height))
                    path.closeSubpath()
                    ctx.fill(path, with: .color(Color.white.opacity(0.24)))
                    x += period
                }
            }
        }
    }
}
