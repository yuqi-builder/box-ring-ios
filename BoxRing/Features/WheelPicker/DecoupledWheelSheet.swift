import SwiftUI

public struct WheelOption: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let intValue: Int

    public init(id: String, label: String, intValue: Int) {
        self.id = id
        self.label = label
        self.intValue = intValue
    }
}

/// Screen 2: Strictly Decoupled Single-Dimension Wheel Picker Sheet (R-05).
/// - Displays ONLY the tapped dimension (Rounds, Work, or Rest) — never a multi-tab dialog.
/// - 5-row visible viewport (`52pt` per row) with smooth continuous distance-based scale & opacity.
/// - Real-time updates + tick sound + selection haptic on every detent crossing.
public struct DecoupledWheelSheet: View {
    let title: String
    let options: [WheelOption]
    let selectedId: String
    let onSelectionChanged: (WheelOption) -> Void
    let onDone: () -> Void

    @State private var scrolledId: String?
    @State private var hasMounted: Bool = false

    private let rowHeight: CGFloat = RingTokens.Layout.wheelRowHeight
    private var viewportHeight: CGFloat { rowHeight * 5 }

    public var body: some View {
        ZStack(alignment: .bottom) {
            // Subtle translucent scrim
            Color(red: 25 / 255, green: 28 / 255, blue: 31 / 255)
                .opacity(0.15)
                .ignoresSafeArea()
                .onTapGesture(perform: onDone)

            // Frosted White Bottom Sheet
            VStack(spacing: 0) {
                // Grabber handle (40 x 4pt)
                Capsule()
                    .fill(Color.black.opacity(0.14))
                    .frame(width: 40, height: 4)
                    .padding(.top, 10)
                    .padding(.bottom, 14)

                // Header: Single-dimension title + Glossy Obsidian Done pill
                HStack {
                    Text(title)
                        .font(.system(size: 18, weight: .bold))
                        .tracking(-0.3)
                        .foregroundStyle(RingTokens.Colors.primaryInk)

                    Spacer()

                    Button(action: onDone) {
                        Text(L10n.done)
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 18)
                            .frame(height: 36)
                    }
                    .buttonStyle(ObsidianCapsuleButtonStyle())
                    .accessibilityIdentifier("wheel_done_button")
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 12)

                // Single-column wheel viewport
                ZStack {
                    // Center soft selection slot (16pt continuous corner)
                    RoundedRectangle(cornerRadius: RingTokens.Layout.wheelHighlightRadius, style: .continuous)
                        .fill(RingTokens.Colors.softPillBg.opacity(0.92))
                        .frame(height: rowHeight)
                        .padding(.horizontal, 18)
                        .allowsHitTesting(false)

                    let rowH = rowHeight
                    let viewH = viewportHeight

                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 0) {
                            ForEach(options) { option in
                                Button {
                                    withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                        scrolledId = option.id
                                    }
                                } label: {
                                    Text(option.label)
                                        .font(RingTokens.Typography.slashedMonoFont(size: 22, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(RingTokens.Colors.primaryInk)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: rowH)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .visualEffect { content, proxy in
                                    let frame = proxy.frame(in: .named("wheelViewport"))
                                    let centerDistance = abs(frame.midY - viewH / 2) / rowH
                                    let scale = max(0.76, 1.06 - centerDistance * 0.14)
                                    let opacity = max(0.25, 1.0 - centerDistance * 0.30)
                                    return content
                                        .scaleEffect(scale)
                                        .opacity(opacity)
                                }
                                .id(option.id)
                            }
                        }
                        .scrollTargetLayout()
                        .padding(.vertical, rowH * 2)
                    }
                    .coordinateSpace(name: "wheelViewport")
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $scrolledId, anchor: .center)
                    .frame(height: viewportHeight)
                }
                .padding(.bottom, 18)
            }
            .background {
                UnevenRoundedRectangle(
                    topLeadingRadius: RingTokens.Layout.wheelSheetTopRadius,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: RingTokens.Layout.wheelSheetTopRadius,
                    style: .continuous
                )
                .fill(.ultraThinMaterial)
                .overlay(
                    UnevenRoundedRectangle(
                        topLeadingRadius: RingTokens.Layout.wheelSheetTopRadius,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: RingTokens.Layout.wheelSheetTopRadius,
                        style: .continuous
                    )
                    .fill(RingTokens.Colors.sheetSurface)
                )
                .ignoresSafeArea(edges: .bottom)
            }
            .shadow(color: Color.black.opacity(0.12), radius: 28, x: 0, y: -8)
            .transition(.move(edge: .bottom))
        }
        .onAppear {
            scrolledId = selectedId
            // Allow initial scroll positioning to settle before firing live detent audio
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 80_000_000)
                hasMounted = true
            }
        }
        .onChange(of: scrolledId) { _, newId in
            guard hasMounted,
                  let newId,
                  let matched = options.first(where: { $0.id == newId }) else {
                return
            }
            onSelectionChanged(matched)
        }
    }
}
