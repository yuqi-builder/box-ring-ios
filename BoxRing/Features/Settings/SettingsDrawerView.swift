import SwiftUI

/// Screen 6: Settings Full-Screen Drawer containing strictly 5 modular cards:
/// 1. Featured Glossy Obsidian Per-Round Plan entry card
/// 2. Prep Buffer 5-chip selector (Off / 3s / 5s / 10s / 15s)
/// 3. Independent Alert Volume slider + Test Bell preview + 3 Sound Styles
/// 4. Smart Music Ducking + Bypass Silent Switch toggles
/// 5. Final Warning cycle chip (10s -> 30s -> Off) + Glove Mode toggle
public struct SettingsDrawerView: View {
    let container: AppContainer
    let onDismiss: () -> Void

    @State private var navigateToPerRound: Bool = false

    private var engine: BoutTimerEngine { container.engine }

    public var body: some View {
        NavigationStack {
            ZStack {
                RingTokens.Colors.canvasBase.ignoresSafeArea()

                VStack(spacing: 0) {
                    // Header
                    HStack {
                        Text(L10n.settings)
                            .font(.system(size: 24, weight: .bold))
                            .tracking(-0.48)
                            .foregroundStyle(RingTokens.Colors.primaryInk)

                        Spacer()

                        Button {
                            container.haptics.selectionTick()
                            onDismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(RingTokens.Colors.primaryInk)
                                .frame(width: 44, height: 44)
                                .frostedPill()
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .accessibilityIdentifier("settings_close_button")
                    }
                    .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
                    .padding(.top, 14)
                    .padding(.bottom, 16)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 16) {
                            perRoundEntryCard
                            prepBufferCard
                            acousticAlertCard
                            mixingSwitchesCard
                            combatControlsCard
                        }
                        .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
                        .padding(.bottom, 32)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $navigateToPerRound) {
                PerRoundPlanView(
                    container: container,
                    onClose: {
                        navigateToPerRound = false
                    }
                )
            }
        }
    }

    // MARK: - Card 1: Featured Glossy Obsidian Per-Round Entry Card
    private var perRoundEntryCard: some View {
        Button {
            container.haptics.selectionTick()
            navigateToPerRound = true
        } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(engine.useCustomPlan ? RingTokens.Colors.workAccent : RingTokens.Colors.readyDot)
                            .frame(width: 8, height: 8)
                        Text(L10n.perRoundPlan)
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(RingTokens.Colors.onDark)
                    }

                    Text(
                        engine.useCustomPlan
                            ? L10n.perRoundEnabledSubtitle(engine.totalRoundsCount)
                            : L10n.perRoundUniformSubtitle
                    )
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(RingTokens.Colors.onDarkMuted)
                    .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(RingTokens.Colors.onDarkMuted)
            }
            .padding(20)
            .background(
                GlossyObsidianSurface(
                    shape: RoundedRectangle(cornerRadius: RingTokens.Layout.featuredCardRadius, style: .continuous)
                )
            )
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.98))
        .accessibilityIdentifier("per_round_plan_card")
    }

    // MARK: - Card 2: Prep Buffer 5-Chip Selector
    private var prepBufferCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.prepBufferTitle)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(RingTokens.Colors.primaryInk)

            HStack(spacing: 8) {
                ForEach(AppSettings.prepOptions, id: \.self) { sec in
                    let isSelected = engine.settings.prepSeconds == sec
                    Button {
                        container.haptics.selectionTick()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            engine.updateSettings { $0.prepSeconds = sec }
                        }
                    } label: {
                        Text(sec == 0 ? L10n.offLabel : "\(sec)s")
                            .font(RingTokens.Typography.slashedMonoFont(size: 13, weight: .semibold))
                            .foregroundStyle(isSelected ? RingTokens.Colors.onDark : RingTokens.Colors.primaryInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background {
                                if isSelected {
                                    GlossyObsidianSurface(shape: Capsule())
                                } else {
                                    Capsule().fill(RingTokens.Colors.softPillBg)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frostedCard()
    }

    // MARK: - Card 3: Independent Alert Volume + Preview Bell + 3 Sound Styles
    private var acousticAlertCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.alertVolumeTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                    Text("\(Int(round(engine.settings.alertVolume * 100)))%")
                        .font(RingTokens.Typography.slashedMonoFont(size: 12, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.mutedInk)
                }

                Spacer()

                Button {
                    container.playSettingsPreviewBell()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bell.and.waves.left.and.right.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text(L10n.previewBell)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(RingTokens.Colors.primaryInk)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(RingTokens.Colors.softPillBg, in: Capsule())
                }
                .buttonStyle(TactilePressButtonStyle())
            }

            Slider(
                value: Binding(
                    get: { engine.settings.alertVolume },
                    set: { newVal in
                        engine.updateSettings { $0.alertVolume = newVal }
                    }
                ),
                in: AppSettings.alertVolumeRange,
                step: 0.05
            )
            .tint(RingTokens.Colors.obsidianBottom)

            HStack(spacing: 8) {
                ForEach(SoundStyle.allCases) { style in
                    let isSelected = engine.settings.soundStyle == style
                    Button {
                        container.haptics.selectionTick()
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            engine.updateSettings { $0.soundStyle = style }
                        }
                        container.playSettingsPreviewBell()
                    } label: {
                        Text(label(for: style))
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(isSelected ? RingTokens.Colors.onDark : RingTokens.Colors.primaryInk)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background {
                                if isSelected {
                                    GlossyObsidianSurface(shape: Capsule())
                                } else {
                                    Capsule().fill(RingTokens.Colors.softPillBg)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frostedCard()
    }

    // MARK: - Card 4: Smart Ducking + Silent Bypass
    private var mixingSwitchesCard: some View {
        VStack(spacing: 14) {
            Toggle(
                isOn: Binding(
                    get: { engine.settings.smartDucking },
                    set: { newVal in
                        container.haptics.selectionTick()
                        engine.updateSettings { $0.smartDucking = newVal }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.smartDuckingTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                    Text(L10n.smartDuckingSubtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RingTokens.Colors.mutedInk)
                }
            }
            .toggleStyle(ObsidianToggleStyle())

            Rectangle()
                .fill(RingTokens.Colors.divider)
                .frame(height: 1)

            Toggle(
                isOn: Binding(
                    get: { engine.settings.silentBypass },
                    set: { newVal in
                        container.haptics.selectionTick()
                        engine.updateSettings { $0.silentBypass = newVal }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.silentBypassTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                    Text(L10n.silentBypassSubtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RingTokens.Colors.mutedInk)
                }
            }
            .toggleStyle(ObsidianToggleStyle())
        }
        .padding(18)
        .frostedCard()
    }

    // MARK: - Card 5: Final Warning Cycle + Glove Mode
    private var combatControlsCard: some View {
        VStack(spacing: 14) {
            HStack {
                Text(L10n.finalWarningTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.primaryInk)

                Spacer()

                Button {
                    container.haptics.selectionTick()
                    engine.updateSettings { $0.cycleFinalWarning() }
                } label: {
                    Text(
                        engine.settings.finalWarningSeconds == 0
                            ? L10n.offLabel
                            : "\(engine.settings.finalWarningSeconds)s"
                    )
                    .font(RingTokens.Typography.slashedMonoFont(size: 13, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.primaryInk)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(RingTokens.Colors.softPillBg, in: Capsule())
                }
                .buttonStyle(TactilePressButtonStyle())
            }

            Rectangle()
                .fill(RingTokens.Colors.divider)
                .frame(height: 1)

            Toggle(
                isOn: Binding(
                    get: { engine.settings.gloveMode },
                    set: { newVal in
                        container.haptics.selectionTick()
                        engine.updateSettings { $0.gloveMode = newVal }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.gloveModeTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.primaryInk)
                    Text(L10n.gloveModeSubtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(RingTokens.Colors.mutedInk)
                }
            }
            .toggleStyle(ObsidianToggleStyle())
        }
        .padding(18)
        .frostedCard()
    }

    private func label(for style: SoundStyle) -> String {
        switch style {
        case .bell: return L10n.soundBell
        case .buzzer: return L10n.soundBuzzer
        case .clapper: return L10n.soundClapper
        }
    }
}
