import CoreText
import SwiftUI
import UIKit

/// 1:1 Swift token registry matching `docs/tokens/design-tokens.json`.
public enum RingTokens {
    // MARK: - Colors
    public enum Colors {
        public static let canvasBase = Color(hex: "#ECEEF2")
        public static let secondaryTrack = Color(hex: "#E6E8EC")
        public static let softPillBg = Color(hex: "#F2F4F8")
        public static let divider = Color(red: 199 / 255, green: 198 / 255, blue: 203 / 255).opacity(0.35)

        public static let heroCardSurface = Color.white.opacity(0.68)
        public static let pillSurface = Color.white.opacity(0.86)
        public static let activeDockSurface = Color.white.opacity(0.88)
        public static let sheetSurface = Color.white.opacity(0.96)
        public static let innerHighlight = Color.white.opacity(0.96)
        public static let hairlineBorder = Color.white.opacity(0.92)

        public static let primaryInk = Color(hex: "#191C1F")
        public static let secondaryInk = Color(hex: "#46464B")
        public static let mutedInk = Color(hex: "#585E6B")
        public static let inactiveSegment = Color(red: 199 / 255, green: 198 / 255, blue: 203 / 255).opacity(0.48)
        public static let onDark = Color.white
        public static let onDarkMuted = Color(red: 226 / 255, green: 226 / 255, blue: 234 / 255).opacity(0.85)

        public static let obsidianTop = Color(hex: "#2E3037")
        public static let obsidianBottom = Color(hex: "#181A20")
        public static let obsidianBorder = Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.92)
        public static let obsidianTopHighlight = Color.white.opacity(0.24)
        public static let obsidianShadowPrimary = Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.38)
        public static let obsidianShadowSecondary = Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.18)

        public static let pausedBadgeBg = Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255).opacity(0.14)
        public static let pausedBadgeText = Color(hex: "#B45309")

        public static let readyDot = Color(hex: "#DC3A20")
        public static let prepAccent = Color(hex: "#585E6B")
        public static let workAccent = Color(hex: "#0F9D68")
        public static let finalAccent = Color(hex: "#D97706")
        public static let restAccent = Color(hex: "#2563EB")
    }

    // MARK: - Layout
    public enum Layout {
        public static let screenHorizontalPadding: CGFloat = 20
        public static let topBarHeight: CGFloat = 44
        public static let topBarTopSpacer: CGFloat = 12
        public static let stageBottomPaddingReady: CGFloat = 28
        public static let stageBottomPaddingActive: CGFloat = 14
        public static let footerHeightReady: CGFloat = 132
        public static let footerHeightActive: CGFloat = 70

        public static let heroCardRadius: CGFloat = 28
        public static let settingsCardRadius: CGFloat = 24
        public static let featuredCardRadius: CGFloat = 26
        public static let wheelSheetTopRadius: CGFloat = 30
        public static let wheelHighlightRadius: CGFloat = 16
        public static let wheelRowHeight: CGFloat = 52

        public static let activeDockMaxWidth: CGFloat = 304
        public static let activeDockPaddingH: CGFloat = 8
        public static let activeDockPaddingV: CGFloat = 6
        public static let activeDockGap: CGFloat = 8
        public static let sideButtonWidth: CGFloat = 76
        public static let sideButtonHeight: CGFloat = 40
        public static let centerPauseHeight: CGFloat = 58
        public static let centerPauseMinWidth: CGFloat = 116
    }

    // MARK: - Motion
    public enum Motion {
        /// Default Apple Crisp spring used as the single unified dock-contraction & stage morph curve.
        public static let appleCrispSpring = Animation.spring(response: 0.44, dampingFraction: 0.84)
        public static let sheetSpring = Animation.spring(response: 0.36, dampingFraction: 0.86)
        public static let holdElasticCancel = Animation.spring(response: 0.26, dampingFraction: 0.72)
        public static let cardRecoilSpring = Animation.spring(response: 0.38, dampingFraction: 0.64)

        public static let pauseTapDeadzoneSeconds: TimeInterval = 0.135
        public static let pauseHoldEndTotalSeconds: TimeInterval = 0.800
        public static let wheelBackgroundScale: CGFloat = 0.955
        public static let wheelBackgroundBlur: CGFloat = 6
        public static let wheelBackgroundOpacity: Double = 0.62
        public static let mistCrossfadeDuration: TimeInterval = 0.56
        public static let shockwaveDuration: TimeInterval = 0.72
        public static let cardRecoilPeakScale: CGFloat = 1.018
        public static let finalHeartbeatScale: CGFloat = 1.028
        public static let pausedDigitsOpacityMin: Double = 0.42
        public static let pausedDigitsOpacityMax: Double = 0.62
        public static let roundCardStaggerSeconds: TimeInterval = 0.045
    }

    // MARK: - Typography
    public enum Typography {
        /// Monospaced SemiBold font with OpenType `tabular-nums` + `slashed-zero` (`0` with slash) for zero-jitter MM:SS.
        public static func slashedMonoFont(size: CGFloat, weight: UIFont.Weight = .semibold) -> Font {
            let base = UIFont.monospacedSystemFont(ofSize: size, weight: weight)
            let featureSettings: [[UIFontDescriptor.FeatureKey: Int]] = [
                [
                    .type: kTypographicExtrasType,
                    .selector: kSlashedZeroOnSelector
                ],
                [
                    .type: kNumberSpacingType,
                    .selector: kMonospacedNumbersSelector
                ]
            ]
            let descriptor = base.fontDescriptor.addingAttributes([
                .featureSettings: featureSettings
            ])
            return Font(UIFont(descriptor: descriptor, size: size))
        }

        public static let displayDigitsReadySize: CGFloat = 88
        public static let displayDigitsActiveScale: CGFloat = 1.10
    }
}

// MARK: - Phase Semantic Colors
public extension BoutPhase {
    var accentColor: Color {
        switch self {
        case .ready: return RingTokens.Colors.readyDot
        case .prep: return RingTokens.Colors.prepAccent
        case .work, .complete: return RingTokens.Colors.workAccent
        case .final: return RingTokens.Colors.finalAccent
        case .rest: return RingTokens.Colors.restAccent
        }
    }

    var holdRingColor: Color {
        switch self {
        case .ready, .prep:
            return Color(hex: "#CBD5E1")
        case .work, .complete:
            return Color(hex: "#34D399")
        case .final:
            return Color(hex: "#FBBF24")
        case .rest:
            return Color(hex: "#60A5FA")
        }
    }

    var holdWashColors: [Color] {
        switch self {
        case .ready, .prep:
            return [
                Color(red: 148 / 255, green: 163 / 255, blue: 184 / 255).opacity(0.36),
                Color(red: 203 / 255, green: 213 / 255, blue: 225 / 255).opacity(0.48)
            ]
        case .work, .complete:
            return [
                Color(red: 15 / 255, green: 157 / 255, blue: 104 / 255).opacity(0.44),
                Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255).opacity(0.58)
            ]
        case .final:
            return [
                Color(red: 217 / 255, green: 119 / 255, blue: 6 / 255).opacity(0.46),
                Color(red: 251 / 255, green: 191 / 255, blue: 36 / 255).opacity(0.58)
            ]
        case .rest:
            return [
                Color(red: 37 / 255, green: 99 / 255, blue: 235 / 255).opacity(0.46),
                Color(red: 96 / 255, green: 165 / 255, blue: 250 / 255).opacity(0.58)
            ]
        }
    }
}

// MARK: - Hex Color Extension
public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b, a) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (24, 26, 32, 255)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
