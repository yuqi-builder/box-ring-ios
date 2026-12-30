import SwiftUI

/// Screen 1 & Active Top Bar (44pt fixed height):
/// - Ready: Left Preset Pill (`● Heavy Bag ▾`) + Right SINGLE Settings button (`44×44pt`).
/// - Active: Centered Round Progress Pill (`● R01 / 06` or `● R01` for infinite) with live phase dot.
public struct TopBarView: View {
    let engine: BoutTimerEngine
    @Binding var isPresetMenuOpen: Bool
    let onOpenSettings: () -> Void

    private var isActive: Bool { engine.phase.isActiveStage }

    private var activeRoundLabel: String {
        let current = String(format: "R%02d", engine.roundIndex + 1)
        if engine.isInfinite {
            return current
        }
        return String(format: "%@ / %02d", current, engine.totalRoundsCount)
    }

    public var body: some View {
        ZStack {
            // Ready Top Bar (Left Preset + Right Single Settings Button)
            HStack {
                Button {
                    withAnimation(RingTokens.Motion.sheetSpring) {
                        isPresetMenuOpen.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color(hex: engine.selectedPreset.dotHex))
                            .frame(width: 8, height: 8)
                        Text(engine.selectedPreset.name)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(RingTokens.Colors.primaryInk)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(RingTokens.Colors.mutedInk)
                            .rotationEffect(.degrees(isPresetMenuOpen ? 180 : 0))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: RingTokens.Layout.topBarHeight)
                    .frostedPill()
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityIdentifier("preset_selector_pill")

                Spacer(minLength: 12)

                // Single Settings icon button (R-04: no extra top-bar icons)
                Button(action: onOpenSettings) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                        .frame(width: RingTokens.Layout.topBarHeight, height: RingTokens.Layout.topBarHeight)
                        .frostedPill()
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel(L10n.settings)
                .accessibilityIdentifier("settings_button")
            }
            .opacity(isActive ? 0 : 1)
            .offset(y: isActive ? -12 : 0)
            .allowsHitTesting(!isActive)

            // Active Centered Round Pill (`● R01 / 06`)
            HStack(spacing: 8) {
                Circle()
                    .fill(engine.phase.accentColor)
                    .frame(width: 8, height: 8)
                Text(activeRoundLabel)
                    .font(RingTokens.Typography.slashedMonoFont(size: 14, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.primaryInk)
                    .monospacedDigit()
            }
            .padding(.horizontal, 16)
            .frame(height: 36)
            .frostedPill()
            .opacity(isActive ? 1 : 0)
            .offset(y: isActive ? 0 : -12)
            .allowsHitTesting(false)
        }
        .frame(height: RingTokens.Layout.topBarHeight)
    }
}

/// Floating frosted dropdown menu anchored below the top-left preset pill (non-fullscreen).
public struct PresetDropdownMenuView: View {
    let presets: [TrainingPreset]
    let selectedPresetId: String
    let onSelect: (TrainingPreset) -> Void
    let onDismiss: () -> Void

    public var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.opacity(0.001)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.presetsSectionBuiltIn.uppercased())
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(RingTokens.Colors.mutedInk)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .padding(.bottom, 6)

                ForEach(presets) { preset in
                    let isSelected = preset.id == selectedPresetId
                    Button {
                        onSelect(preset)
                    } label: {
                        HStack(spacing: 10) {
                            Circle()
                                .fill(Color(hex: preset.dotHex))
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(preset.name)
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(RingTokens.Colors.primaryInk)
                                Text(presetSubtitle(preset))
                                    .font(RingTokens.Typography.slashedMonoFont(size: 11, weight: .medium))
                                    .foregroundStyle(RingTokens.Colors.mutedInk)
                            }

                            Spacer(minLength: 8)

                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(RingTokens.Colors.primaryInk)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            isSelected ? RingTokens.Colors.softPillBg : Color.clear,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .frame(width: 248)
            .frostedCard(cornerRadius: 20, surfaceColor: RingTokens.Colors.sheetSurface)
            .padding(.top, RingTokens.Layout.topBarTopSpacer + RingTokens.Layout.topBarHeight + 8)
            .padding(.leading, RingTokens.Layout.screenHorizontalPadding)
        }
    }

    private func presetSubtitle(_ preset: TrainingPreset) -> String {
        if let custom = preset.customPlan, !custom.isEmpty {
            let total = TimeFormat.short(TimeFormat.totalSessionSeconds(for: custom))
            return "\(custom.count)R · \(total)"
        }
        let roundsStr = preset.isInfinite ? "∞" : "\(preset.rounds)R"
        return "\(roundsStr) · \(TimeFormat.short(preset.workSeconds)) / \(TimeFormat.short(preset.restSeconds))"
    }
}
