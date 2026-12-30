import SwiftUI
import UniformTypeIdentifiers

private struct PerRoundWheelRequest: Identifiable, Equatable {
    enum Field: Equatable {
        case work
        case rest
    }

    let id = UUID()
    let roundIndex: Int
    let field: Field
}

/// Screen 7: Per-Round Differentiated Plan Orchestration.
/// - 45ms staggered card entrance (`translateY(+22pt) + scale(0.97) + opacity(0) -> identity`).
/// - Tap tag chip to cycle built-in combat drills, or edit button for custom text.
/// - Tap Work / Rest chips to open the decoupled single-dimension wheel sheet.
/// - Drag-to-reorder cards, add rounds up to 20, delete down to 1, and live `Total MM:SS` calculation.
public struct PerRoundPlanView: View {
    let container: AppContainer
    let onClose: () -> Void

    @State private var draftRounds: [RoundConfig] = []
    @State private var didAppearCascade: Bool = false
    @State private var activeWheel: PerRoundWheelRequest? = nil
    @State private var draggingRoundId: UUID? = nil

    @State private var editingTagRoundIndex: Int? = nil
    @State private var customTagDraft: String = ""

    private var engine: BoutTimerEngine { container.engine }
    private var totalSeconds: Int { TimeFormat.totalSessionSeconds(for: draftRounds) }
    private var isWheelOpen: Bool { activeWheel != nil }

    public var body: some View {
        ZStack {
            RingTokens.Colors.canvasBase.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                summaryBar

                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(draftRounds.enumerated()), id: \.element.id) { index, round in
                            let isLast = index == draftRounds.count - 1
                            roundCard(round: round, index: index, isLast: isLast)
                                .opacity(didAppearCascade ? 1 : 0)
                                .offset(y: didAppearCascade ? 0 : 22)
                                .scaleEffect(didAppearCascade ? 1.0 : 0.97)
                                .animation(
                                    RingTokens.Motion.appleCrispSpring
                                        .delay(Double(min(index, 12)) * RingTokens.Motion.roundCardStaggerSeconds),
                                    value: didAppearCascade
                                )
                                .onDrag {
                                    draggingRoundId = round.id
                                    return NSItemProvider(object: round.id.uuidString as NSString)
                                }
                                .onDrop(
                                    of: [UTType.text],
                                    delegate: RoundReorderDropDelegate(
                                        targetRound: round,
                                        rounds: $draftRounds,
                                        draggingRoundId: $draggingRoundId,
                                        onMoved: { container.haptics.selectionTick() }
                                    )
                                )
                        }

                        if draftRounds.count < TimerRuleOptions.maxCustomRounds {
                            addRoundButton
                                .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
                    .padding(.bottom, 36)
                }
            }
            .scaleEffect(isWheelOpen ? RingTokens.Motion.wheelBackgroundScale : 1.0, anchor: .top)
            .blur(radius: isWheelOpen ? RingTokens.Motion.wheelBackgroundBlur : 0)
            .opacity(isWheelOpen ? RingTokens.Motion.wheelBackgroundOpacity : 1.0)
            .animation(RingTokens.Motion.sheetSpring, value: isWheelOpen)

            if let request = activeWheel {
                perRoundWheelOverlay(for: request)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if draftRounds.isEmpty {
                draftRounds = engine.editableRoundPlan()
            }
            if !didAppearCascade {
                didAppearCascade = true
            }
        }
        .alert(
            L10n.customTagTitle,
            isPresented: Binding(
                get: { editingTagRoundIndex != nil },
                set: { isPresented in
                    if !isPresented { editingTagRoundIndex = nil }
                }
            )
        ) {
            TextField(L10n.customTagPlaceholder, text: $customTagDraft)
            Button(L10n.cancel, role: .cancel) {
                editingTagRoundIndex = nil
            }
            Button(L10n.save) {
                if let idx = editingTagRoundIndex, draftRounds.indices.contains(idx) {
                    draftRounds[idx].tag = customTagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                editingTagRoundIndex = nil
            }
        }
    }

    // MARK: - Top Bar & Summary
    private var topBar: some View {
        HStack {
            Button {
                container.haptics.selectionTick()
                onClose()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                    Text(L10n.settings)
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(RingTokens.Colors.primaryInk)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .frostedPill()
            }
            .buttonStyle(TactilePressButtonStyle())

            Spacer()

            Text(L10n.perRoundHeaderTitle)
                .font(.system(size: 17, weight: .bold))
                .tracking(-0.2)
                .foregroundStyle(RingTokens.Colors.primaryInk)

            Spacer()

            Button {
                container.haptics.mediumConfirm()
                var normalized = draftRounds
                if !normalized.isEmpty {
                    normalized[normalized.count - 1].restSeconds = 0
                }
                engine.applyCustomPlan(normalized)
                onClose()
            } label: {
                Text(L10n.save)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.horizontal, 18)
                    .frame(height: 38)
            }
            .buttonStyle(ObsidianCapsuleButtonStyle())
            .accessibilityIdentifier("per_round_save_button")
        }
        .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private var summaryBar: some View {
        HStack {
            Text(L10n.perRoundSummary(draftRounds.count))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(RingTokens.Colors.mutedInk)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(L10n.totalDuration(TimeFormat.mmss(totalSeconds)))
                .font(RingTokens.Typography.slashedMonoFont(size: 13, weight: .semibold))
                .foregroundStyle(RingTokens.Colors.primaryInk)
                .monospacedDigit()
        }
        .padding(.horizontal, RingTokens.Layout.screenHorizontalPadding)
        .padding(.bottom, 12)
    }

    // MARK: - Individual Round Card
    private func roundCard(round: RoundConfig, index: Int, isLast: Bool) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Circle()
                    .fill(dotColor(for: index, isLast: isLast, round: round))
                    .frame(width: 8, height: 8)

                Text(String(format: "R%02d", index + 1))
                    .font(RingTokens.Typography.slashedMonoFont(size: 14, weight: .semibold))
                    .foregroundStyle(RingTokens.Colors.primaryInk)

                // Tap to cycle preset drill tags; long-press to type custom text
                Button {
                    container.haptics.selectionTick()
                    guard draftRounds.indices.contains(index) else { return }
                    draftRounds[index].tag = draftRounds[index].nextQuickTag()
                } label: {
                    Text(round.tag.isEmpty ? RoundConfig.quickTags[0] : round.tag)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(round.tag.isEmpty ? RingTokens.Colors.mutedInk : RingTokens.Colors.secondaryInk)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RingTokens.Colors.softPillBg, in: Capsule())
                }
                .buttonStyle(.plain)
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45).onEnded { _ in
                        container.haptics.selectionTick()
                        customTagDraft = round.tag
                        editingTagRoundIndex = index
                    }
                )

                Button {
                    container.haptics.selectionTick()
                    customTagDraft = round.tag
                    editingTagRoundIndex = index
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(RingTokens.Colors.mutedInk)
                        .frame(width: 26, height: 26)
                        .background(RingTokens.Colors.softPillBg.opacity(0.8), in: Circle())
                }
                .buttonStyle(.plain)

                Spacer()

                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(RingTokens.Colors.mutedInk.opacity(0.65))
                    .padding(.trailing, 4)

                if draftRounds.count > 1 {
                    Button {
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.appleCrispSpring) {
                            draftRounds.remove(at: index)
                        }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(RingTokens.Colors.mutedInk)
                            .frame(width: 30, height: 30)
                            .background(RingTokens.Colors.softPillBg, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 10) {
                Button {
                    container.haptics.selectionTick()
                    withAnimation(RingTokens.Motion.sheetSpring) {
                        activeWheel = PerRoundWheelRequest(roundIndex: index, field: .work)
                    }
                } label: {
                    HStack {
                        Text(L10n.work)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(RingTokens.Colors.mutedInk)
                        Spacer()
                        Text(TimeFormat.short(round.workSeconds))
                            .font(RingTokens.Typography.slashedMonoFont(size: 14, weight: .semibold))
                            .foregroundStyle(RingTokens.Colors.primaryInk)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(RingTokens.Colors.softPillBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(TactilePressButtonStyle())

                if isLast {
                    HStack {
                        Text(L10n.lastRoundNoRest)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(RingTokens.Colors.mutedInk.opacity(0.7))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(
                        RingTokens.Colors.secondaryTrack.opacity(0.65),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                    )
                } else {
                    Button {
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            activeWheel = PerRoundWheelRequest(roundIndex: index, field: .rest)
                        }
                    } label: {
                        HStack {
                            Text(L10n.rest)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(RingTokens.Colors.mutedInk)
                            Spacer()
                            Text(TimeFormat.short(round.restSeconds))
                                .font(RingTokens.Typography.slashedMonoFont(size: 14, weight: .semibold))
                                .foregroundStyle(RingTokens.Colors.primaryInk)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 42)
                        .background(RingTokens.Colors.softPillBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }
        }
        .padding(16)
        .frostedCard()
    }

    private var addRoundButton: some View {
        Button {
            container.haptics.selectionTick()
            withAnimation(RingTokens.Motion.appleCrispSpring) {
                if !draftRounds.isEmpty, draftRounds[draftRounds.count - 1].restSeconds == 0 {
                    draftRounds[draftRounds.count - 1].restSeconds = max(45, engine.uniformRestSeconds)
                }
                let template = draftRounds.last ?? RoundConfig(workSeconds: 180, restSeconds: 60)
                let newRound = RoundConfig(
                    workSeconds: template.workSeconds,
                    restSeconds: 0,
                    tag: template.tag,
                    dotHex: "#C7C6CB"
                )
                draftRounds.append(newRound)
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                Text(L10n.addRound)
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(RingTokens.Colors.primaryInk)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.white.opacity(0.55))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                RingTokens.Colors.mutedInk.opacity(0.32),
                                style: StrokeStyle(lineWidth: 1.25, dash: [6, 5])
                            )
                    }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    // MARK: - Decoupled Wheel Sheet for Single Round Field
    @ViewBuilder
    private func perRoundWheelOverlay(for request: PerRoundWheelRequest) -> some View {
        if draftRounds.indices.contains(request.roundIndex) {
            switch request.field {
            case .work:
                let options = TimerRuleOptions.workSeconds.map { sec in
                    WheelOption(id: "pw_\(sec)", label: TimeFormat.mmss(sec), intValue: sec)
                }
                let current = closestOption(value: draftRounds[request.roundIndex].workSeconds, in: TimerRuleOptions.workSeconds)
                DecoupledWheelSheet(
                    title: L10n.selectWorkTitle,
                    options: options,
                    selectedId: "pw_\(current)",
                    onSelectionChanged: { option in
                        container.playWheelDetent()
                        if draftRounds.indices.contains(request.roundIndex) {
                            draftRounds[request.roundIndex].workSeconds = option.intValue
                        }
                    },
                    onDone: {
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            activeWheel = nil
                        }
                    }
                )

            case .rest:
                let options = TimerRuleOptions.restSeconds.map { sec in
                    WheelOption(id: "pr_\(sec)", label: TimeFormat.mmss(sec), intValue: sec)
                }
                let current = closestOption(value: draftRounds[request.roundIndex].restSeconds, in: TimerRuleOptions.restSeconds)
                DecoupledWheelSheet(
                    title: L10n.selectRestTitle,
                    options: options,
                    selectedId: "pr_\(current)",
                    onSelectionChanged: { option in
                        container.playWheelDetent()
                        if draftRounds.indices.contains(request.roundIndex) {
                            draftRounds[request.roundIndex].restSeconds = option.intValue
                        }
                    },
                    onDone: {
                        container.haptics.selectionTick()
                        withAnimation(RingTokens.Motion.sheetSpring) {
                            activeWheel = nil
                        }
                    }
                )
            }
        }
    }

    private func dotColor(for index: Int, isLast: Bool, round: RoundConfig) -> Color {
        if index == 0 { return RingTokens.Colors.workAccent }
        if isLast { return RingTokens.Colors.readyDot }
        return Color(hex: round.dotHex)
    }

    private func closestOption(value: Int, in options: [Int]) -> Int {
        options.min(by: { abs($0 - value) < abs($1 - value) }) ?? value
    }
}

// MARK: - Drag-to-Reorder Delegate
private struct RoundReorderDropDelegate: DropDelegate {
    let targetRound: RoundConfig
    @Binding var rounds: [RoundConfig]
    @Binding var draggingRoundId: UUID?
    let onMoved: () -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingId = draggingRoundId,
              draggingId != targetRound.id,
              let fromIndex = rounds.firstIndex(where: { $0.id == draggingId }),
              let toIndex = rounds.firstIndex(where: { $0.id == targetRound.id }) else {
            return
        }
        withAnimation(RingTokens.Motion.appleCrispSpring) {
            rounds.move(fromOffsets: IndexSet(integer: fromIndex), toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex)
        }
        onMoved()
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingRoundId = nil
        return true
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }
}
