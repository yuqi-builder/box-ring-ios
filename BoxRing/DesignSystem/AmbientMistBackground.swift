import SwiftUI

/// Four-theme Semantic Ambient Mist background with 560ms opacity crossfade and slow sinusoidal orb drift (7.5s / 9.0s).
public struct AmbientMistBackground: View {
    let phase: BoutPhase
    let isPaused: Bool

    public init(phase: BoutPhase, isPaused: Bool) {
        self.phase = phase
        self.isPaused = isPaused
    }

    private var activeTheme: MistTheme {
        switch phase {
        case .ready, .prep: return .neutral
        case .work, .complete: return .work
        case .final: return .finalWarning
        case .rest: return .rest
        }
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: isPaused)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let driftTopX = CGFloat(sin(t * (2 * .pi / 7.5))) * 14
            let driftTopY = CGFloat(cos(t * (2 * .pi / 7.5))) * 10
            let driftMidX = CGFloat(cos(t * (2 * .pi / 9.0))) * 14
            let driftMidY = CGFloat(sin(t * (2 * .pi / 9.0))) * 12
            let scaleTop = 1.04 + CGFloat(sin(t * (2 * .pi / 7.5))) * 0.04
            let scaleMid = 1.04 + CGFloat(cos(t * (2 * .pi / 9.0))) * 0.04

            GeometryReader { geo in
                ZStack {
                    RingTokens.Colors.canvasBase

                    ForEach(MistTheme.allCases, id: \.self) { theme in
                        mistLayer(
                            for: theme,
                            size: geo.size,
                            driftTop: CGSize(width: driftTopX, height: driftTopY),
                            driftMid: CGSize(width: driftMidX, height: driftMidY),
                            scaleTop: scaleTop,
                            scaleMid: scaleMid
                        )
                        .opacity(activeTheme == theme ? 1.0 : 0.0)
                        .animation(.easeInOut(duration: RingTokens.Motion.mistCrossfadeDuration), value: activeTheme)
                    }
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func mistLayer(
        for theme: MistTheme,
        size: CGSize,
        driftTop: CGSize,
        driftMid: CGSize,
        scaleTop: CGFloat,
        scaleMid: CGFloat
    ) -> some View {
        let orbSize = max(size.width, 320) * 0.92
        ZStack {
            // Top-left atmospheric orb
            Circle()
                .fill(theme.topColor)
                .frame(width: orbSize, height: orbSize)
                .scaleEffect(scaleTop)
                .position(x: size.width * 0.28 + driftTop.width, y: size.height * 0.14 + driftTop.height)

            // Center-right atmospheric orb
            Circle()
                .fill(theme.centerColor)
                .frame(width: orbSize * 0.86, height: orbSize * 0.86)
                .scaleEffect(scaleMid)
                .position(x: size.width * 0.78 + driftMid.width, y: size.height * 0.48 + driftMid.height)

            // Bottom soft grounding orb
            Circle()
                .fill(theme.bottomColor)
                .frame(width: orbSize * 0.95, height: orbSize * 0.95)
                .position(x: size.width * 0.45 - driftTop.width * 0.5, y: size.height * 0.92)
        }
        .blur(radius: 64)
    }
}

private enum MistTheme: CaseIterable, Hashable {
    case neutral
    case work
    case finalWarning
    case rest

    var topColor: Color {
        switch self {
        case .neutral:
            return Color(red: 220 / 255, green: 226 / 255, blue: 236 / 255).opacity(0.72)
        case .work:
            return Color(hex: "#B7F0D8").opacity(0.90)
        case .finalWarning:
            return Color(hex: "#FDE0B6").opacity(0.92)
        case .rest:
            return Color(hex: "#C7DCFE").opacity(0.92)
        }
    }

    var centerColor: Color {
        switch self {
        case .neutral:
            return Color(red: 220 / 255, green: 226 / 255, blue: 236 / 255).opacity(0.45)
        case .work:
            return Color(hex: "#B7F0D8").opacity(0.65)
        case .finalWarning:
            return Color(hex: "#FDE0B6").opacity(0.72)
        case .rest:
            return Color(hex: "#C7DCFE").opacity(0.70)
        }
    }

    var bottomColor: Color {
        switch self {
        case .neutral:
            return Color.white.opacity(0.90)
        case .work:
            return Color(hex: "#B7F0D8").opacity(0.50)
        case .finalWarning:
            return Color(hex: "#FDE0B6").opacity(0.55)
        case .rest:
            return Color(hex: "#C7DCFE").opacity(0.52)
        }
    }
}
