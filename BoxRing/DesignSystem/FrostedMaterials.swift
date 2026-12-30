import SwiftUI

// MARK: - Frosted Hero Card (28pt Continuous Squircle + 1px Top Highlight + Dual Soft Shadows)
public struct FrostedHeroCardModifier: ViewModifier {
    let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = RingTokens.Layout.heroCardRadius) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(RingTokens.Colors.heroCardSurface)
                }
            }
            .overlay {
                // Top 1px ceramic inner highlight
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                RingTokens.Colors.innerHighlight,
                                RingTokens.Colors.hairlineBorder.opacity(0.45),
                                Color.white.opacity(0.25)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.08), radius: 24, x: 0, y: 16)
            .shadow(color: Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(0.03), radius: 6, x: 0, y: 3)
    }
}

// MARK: - Frosted Pill / Card Surface
public struct FrostedPillSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let surfaceColor: Color
    let shadowOpacity: Double
    let shadowRadius: CGFloat
    let shadowY: CGFloat

    public init(
        shape: S,
        surfaceColor: Color = RingTokens.Colors.pillSurface,
        shadowOpacity: Double = 0.08,
        shadowRadius: CGFloat = 12,
        shadowY: CGFloat = 6
    ) {
        self.shape = shape
        self.surfaceColor = surfaceColor
        self.shadowOpacity = shadowOpacity
        self.shadowRadius = shadowRadius
        self.shadowY = shadowY
    }

    public func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(surfaceColor)
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            RingTokens.Colors.innerHighlight,
                            RingTokens.Colors.hairlineBorder.opacity(0.6)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
            }
            .shadow(
                color: Color(red: 24 / 255, green: 26 / 255, blue: 32 / 255).opacity(shadowOpacity),
                radius: shadowRadius,
                x: 0,
                y: shadowY
            )
    }
}

// MARK: - Glossy Obsidian Surface (CTA Buttons & Featured Dark Card)
public struct GlossyObsidianSurface<S: InsettableShape>: View {
    let shape: S

    public init(shape: S) {
        self.shape = shape
    }

    public var body: some View {
        ZStack {
            shape.fill(
                LinearGradient(
                    colors: [RingTokens.Colors.obsidianTop, RingTokens.Colors.obsidianBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            // Specular inner top highlight
            shape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            RingTokens.Colors.obsidianTopHighlight,
                            Color.clear
                        ],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
                .padding(0.5)
            shape
                .strokeBorder(RingTokens.Colors.obsidianBorder, lineWidth: 1)
        }
        .shadow(color: RingTokens.Colors.obsidianShadowPrimary, radius: 18, x: 0, y: 12)
        .shadow(color: RingTokens.Colors.obsidianShadowSecondary, radius: 5, x: 0, y: 3)
    }
}

public struct ObsidianCapsuleButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(RingTokens.Colors.onDark)
            .background(GlossyObsidianSurface(shape: Capsule()))
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

public struct TactilePressButtonStyle: ButtonStyle {
    let pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.96) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.easeOut(duration: 0.10), value: configuration.isPressed)
    }
}

// MARK: - Obsidian iOS Toggle Style
public struct ObsidianToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 12)
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    configuration.isOn.toggle()
                }
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? RingTokens.Colors.obsidianBottom : Color(hex: "#D5D8E0"))
                        .frame(width: 50, height: 30)
                        .overlay {
                            Capsule()
                                .strokeBorder(
                                    configuration.isOn
                                        ? RingTokens.Colors.obsidianTopHighlight
                                        : Color.black.opacity(0.06),
                                    lineWidth: 0.75
                                )
                        }
                    Circle()
                        .fill(Color.white)
                        .frame(width: 24, height: 24)
                        .shadow(color: Color.black.opacity(0.16), radius: 3, x: 0, y: 1.5)
                        .padding(3)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isButton)
        }
    }
}

// MARK: - View Extensions
public extension View {
    func frostedHeroCard(cornerRadius: CGFloat = RingTokens.Layout.heroCardRadius) -> some View {
        modifier(FrostedHeroCardModifier(cornerRadius: cornerRadius))
    }

    func frostedPill(surfaceColor: Color = RingTokens.Colors.pillSurface) -> some View {
        modifier(FrostedPillSurfaceModifier(shape: Capsule(), surfaceColor: surfaceColor))
    }

    func frostedCard(
        cornerRadius: CGFloat = RingTokens.Layout.settingsCardRadius,
        surfaceColor: Color = RingTokens.Colors.pillSurface
    ) -> some View {
        modifier(
            FrostedPillSurfaceModifier(
                shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
                surfaceColor: surfaceColor,
                shadowOpacity: 0.06,
                shadowRadius: 14,
                shadowY: 6
            )
        )
    }

    func frostedActiveDock() -> some View {
        modifier(
            FrostedPillSurfaceModifier(
                shape: Capsule(),
                surfaceColor: RingTokens.Colors.activeDockSurface,
                shadowOpacity: 0.13,
                shadowRadius: 18,
                shadowY: 10
            )
        )
    }
}
