import SwiftUI

/// Single shared stage for Ready ↔ Active transitions (ZERO navigation push).
/// Coordinates:
/// - AmbientMistBackground (4-phase drifting orbs + 560ms crossfade)
/// - Single unified Apple Crisp spring contraction (`132pt -> 70pt`, bottom padding `28pt -> 14pt`, hero expands `+76pt`)
/// - 60/120fps monotonic frame ticking without state mutation during `body`
/// - Depth-of-field backdrop blur/scale when decoupled wheel sheet opens
/// - Floating frosted Preset dropdown & Settings drawer presentation
public struct MainStageView: View {
    let container: AppContainer

    @State private var isPresetMenuOpen: Bool = false
    @State private var activeHomeWheel: HomeWheelDimension? = nil
    @State private var isSettingsPresented: Bool = false

    private var engine: BoutTimerEngine { container.engine }
    private var isActive: Bool { engine.phase.isActiveStage }
    private var isWheelOpen: Bool { activeHomeWheel != nil }

    public var body: some View {
        ZStack {
            // 1. Ambient semantic mist backdrop
            AmbientMistBackground(phase: engine.phase, isPaused: engine.isPaused)

            // 2. Main shared stage (scales/blurs cleanly when Decoupled Wheel Sheet opens)
            VStack(spacing: 0) {
                TopBarView(
                    engine: engine,
                    isPresetMenuOpen: $isPresetMenuOpen,
                    onOpenSettings: {
                        container.haptics.selectionTick()
                        isPresetMenuOpen = false
                        isSettingsPresented = true
                    }
                )
                .padding(.top, RingTokens.Layout.topBarTopSpacer)

                HeroTimerCardView(
                    engine: engine,
                    shockwaveEvent: container.latestShockwave,
                    onGloveCardTap: {
                        withAnimation(.easeOut(duration: 0.18)) {
                            engine.togglePause()
                        }
                    },
                    onCompleteReturnHome: {
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            engine.endAndReset()
                        }
                    },
                    onCompleteTrainAgain: {
                        container.haptics.mediumConfirm()
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            engine.startBout()
                        }
                    }
                )
                .padding(.vertical, 16)

                BottomDockView(
                    engine: engine,
                    onOpenWheel: { dimension in
                        container.haptics.selectionTick()
                        isPresetMenuOpen = false
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            activeHomeWheel = dimension
                        }
                    },
                    onStartBout: {
                        container.haptics.mediumConfirm()
                        isPresetMenuOpen = false
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            engine.startBout()
                        }
                    },
                    onRedoPhase: {
                        container.haptics.mediumConfirm()
                        engine.redoCurrentPhase()
                    },
                    onShortTapPause: {
                        withAnimation(.easeOut(duration: 0.18)) {
                            engine.togglePause()
                        }
                    },
                    onHoldChargeTick: { progress in
                        container.playHoldChargeTick(progress: progress)
                    },
                    onHoldCompleteEndBout: {
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            engine.endAndReset()
                        }
                    },
                    onSkipPhase: {
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            engine.skipCurrentPhase()
                        }
                    }
                )
            }
            .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
            .padding(.bottom, isActive ? RingTokens.Layout.stageBottomPaddingActive : RingTokens.Layout.stageBottomPaddingReady)
            .scaleEffect(isWheelOpen ? RingTokens.Motion.wheelBackgroundScale : 1.0, anchor: .top)
            .blur(radius: isWheelOpen ? RingTokens.Motion.wheelBackgroundBlur : 0)
            .opacity(isWheelOpen ? RingTokens.Motion.wheelBackgroundOpacity : 1.0)
            .animation(RingTokens.Motion.sheetSpring, value: isWheelOpen)

            // 3. Acoustic Glass Shockwave Overlay
            ShockwaveOverlay(event: container.latestShockwave)

            // 4. Floating Frosted Preset Dropdown (non-fullscreen)
            if isPresetMenuOpen && !isActive {
                PresetDropdownMenuView(
                    presets: engine.allPresets,
                    selectedPresetId: engine.selectedPresetId,
                    onSelect: { preset in
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            engine.selectPreset(preset)
                            isPresetMenuOpen = false
                        }
                    },
                    onDismiss: {
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            isPresetMenuOpen = false
                        }
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .topLeading)))
                .zIndex(20)
            }

            // 5. Decoupled Single-Dimension Wheel Sheet Overlay (Screen 2)
            if let wheel = activeHomeWheel {
                homeWheelOverlay(for: wheel)
                    .transition(.opacity)
                    .zIndex(30)
            }
        }
        // Monotonic frame driver (paused automatically when idle/paused)
        .overlay {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !engine.phase.isTickablePhase || engine.isPaused)) { context in
                Color.clear
                    .frame(width: 0, height: 0)
                    .onChange(of: context.date) { _, _ in
                        engine.tick()
                    }
            }
            .allowsHitTesting(false)
        }
        .fullScreenCover(isPresented: $isSettingsPresented) {
            SettingsDrawerView(
                container: container,
                onDismiss: {
                    isSettingsPresented = false
                }
            )
        }
    }

    @ViewBuilder
    private func homeWheelOverlay(for dimension: HomeWheelDimension) -> some View {
        switch dimension {
        case .rounds:
            let options: [WheelOption] = TimerRuleOptions.finiteRounds.map { count in
                WheelOption(id: "r_\(count)", label: L10n.roundsOptionLabel(count), intValue: count)
            } + [
                WheelOption(id: "r_inf", label: "∞ \(L10n.infiniteLabel)", intValue: -1)
            ]
            let currentId = engine.isInfinite ? "r_inf" : "r_\(engine.totalRoundsCount)"
            DecoupledWheelSheet(
                title: L10n.selectRoundsTitle,
                options: options,
                selectedId: currentId,
                onSelectionChanged: { option in
                    container.playWheelDetent()
                    if option.intValue < 0 {
                        engine.setUniformRounds(nil, infinite: true)
                    } else {
                        engine.setUniformRounds(option.intValue, infinite: false)
                    }
                },
                onDone: {
                    container.haptics.selectionTick()
                    withAnimation(RingTokens.Motion.sheetSpring) {
                        activeHomeWheel = nil
                    }
                }
            )

        case .work:
            let options = TimerRuleOptions.workSeconds.map { sec in
                WheelOption(id: "w_\(sec)", label: TimeFormat.mmss(sec), intValue: sec)
            }
            let currentId = "w_\(closestOption(value: engine.firstRoundWorkSeconds, in: TimerRuleOptions.workSeconds))"
            DecoupledWheelSheet(
                title: L10n.selectWorkTitle,
                options: options,
                selectedId: currentId,
                onSelectionChanged: { option in
                    container.playWheelDetent()
                    engine.setUniformWorkSeconds(option.intValue)
                },
                onDone: {
                    container.haptics.selectionTick()
                    withAnimation(RingTokens.Motion.sheetSpring) {
                        activeHomeWheel = nil
                    }
                }
            )

        case .rest:
            let options = TimerRuleOptions.restSeconds.map { sec in
                WheelOption(id: "rest_\(sec)", label: TimeFormat.mmss(sec), intValue: sec)
            }
            let currentId = "rest_\(closestOption(value: engine.firstRoundRestSeconds, in: TimerRuleOptions.restSeconds))"
            DecoupledWheelSheet(
                title: L10n.selectRestTitle,
                options: options,
                selectedId: currentId,
                onSelectionChanged: { option in
                    container.playWheelDetent()
                    engine.setUniformRestSeconds(option.intValue)
                },
                onDone: {
                    container.haptics.selectionTick()
                    withAnimation(RingTokens.Motion.sheetSpring) {
                        activeHomeWheel = nil
                    }
                }
            )
        }
    }

    private func closestOption(value: Int, in options: [Int]) -> Int {
        options.min(by: { abs($0 - value) < abs($1 - value) }) ?? value
    }
}
