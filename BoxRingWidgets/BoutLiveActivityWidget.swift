import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct BoxRingWidgetBundle: WidgetBundle {
    var body: some Widget {
        BoutLiveActivityWidget()
    }
}

struct BoutLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BoutActivityAttributes.self) { context in
            LockScreenBoutView(context: context)
                .activityBackgroundTint(Color(red: 0.925, green: 0.933, blue: 0.949).opacity(0.92))
                .activitySystemActionForegroundColor(Color(red: 0.098, green: 0.110, blue: 0.122))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(phaseColor(for: context.state.phase))
                                .frame(width: 8, height: 8)
                            Text(phaseLabel(for: context.state))
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(0.6)
                                .foregroundStyle(.secondary)
                        }
                        Text(context.state.formattedRoundBadge)
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .monospacedDigit()
                    }
                    .padding(.leading, 4)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        countdownText(for: context.state, fontSize: 30)
                            .foregroundStyle(.primary)
                        if context.state.isPaused {
                            Text("PAUSED")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(red: 0.851, green: 0.467, blue: 0.024))
                        }
                    }
                    .padding(.trailing, 4)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 10) {
                        Button(intent: PauseResumeBoutIntent()) {
                            Label(
                                context.state.isPaused ? "Resume" : "Pause",
                                systemImage: context.state.isPaused ? "play.fill" : "pause.fill"
                            )
                            .font(.system(size: 13, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(Color.white.opacity(0.16), in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button(intent: SkipPhaseBoutIntent()) {
                            Label("Skip", systemImage: "forward.end.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 36)
                                .background(Color.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(phaseColor(for: context.state.phase))
                        .frame(width: 7, height: 7)
                    Text(String(format: "R%02d", context.state.roundIndex + 1))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                }
            } compactTrailing: {
                countdownText(for: context.state, fontSize: 13)
                    .foregroundStyle(context.state.isPaused ? Color(red: 0.851, green: 0.467, blue: 0.024) : .primary)
                    .frame(minWidth: 44, alignment: .trailing)
            } minimal: {
                ZStack {
                    Circle()
                        .stroke(phaseColor(for: context.state.phase).opacity(0.35), lineWidth: 2)
                    Circle()
                        .fill(phaseColor(for: context.state.phase))
                        .frame(width: 7, height: 7)
                }
            }
        }
    }

    @ViewBuilder
    private func countdownText(for state: BoutActivityAttributes.ContentState, fontSize: CGFloat) -> some View {
        if state.isPaused || state.phase == .complete || state.phaseEndDate <= Date() {
            Text(state.formattedPausedTime)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .monospacedDigit()
        } else {
            Text(timerInterval: Date()...state.phaseEndDate, countsDown: true)
                .font(.system(size: fontSize, weight: .semibold, design: .monospaced))
                .monospacedDigit()
        }
    }

    private func phaseColor(for phase: BoutPhase) -> Color {
        switch phase {
        case .ready: return Color(red: 0.863, green: 0.227, blue: 0.125)
        case .prep: return Color(red: 0.345, green: 0.369, blue: 0.420)
        case .work: return Color(red: 0.059, green: 0.616, blue: 0.408)
        case .final: return Color(red: 0.851, green: 0.467, blue: 0.024)
        case .rest: return Color(red: 0.145, green: 0.388, blue: 0.922)
        case .complete: return Color(red: 0.059, green: 0.616, blue: 0.408)
        }
    }

    private func phaseLabel(for state: BoutActivityAttributes.ContentState) -> String {
        let base: String
        switch state.phase {
        case .ready: base = "READY"
        case .prep: base = "GET READY"
        case .work: base = "WORK"
        case .final: base = "FINAL \(state.finalWarningSeconds)S"
        case .rest: base = "REST"
        case .complete: base = "COMPLETE"
        }
        if !state.roundTag.isEmpty, state.phase != .rest, state.phase != .complete {
            return "\(base) · \(state.roundTag.uppercased())"
        }
        return base
    }
}

private struct LockScreenBoutView: View {
    let context: ActivityViewContext<BoutActivityAttributes>

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 8, height: 8)
                    Text(phaseTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(0.7)
                        .foregroundStyle(Color(red: 0.275, green: 0.275, blue: 0.294))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.white.opacity(0.82), in: Capsule())

                Spacer()

                if context.state.isPaused {
                    Text("PAUSED")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(red: 0.706, green: 0.325, blue: 0.035))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(red: 0.851, green: 0.467, blue: 0.024).opacity(0.14), in: Capsule())
                } else {
                    Text(context.state.formattedRoundBadge)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color(red: 0.098, green: 0.110, blue: 0.122))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.82), in: Capsule())
                }
            }

            HStack(alignment: .center) {
                Group {
                    if context.state.isPaused || context.state.phase == .complete || context.state.phaseEndDate <= Date() {
                        Text(context.state.formattedPausedTime)
                    } else {
                        Text(timerInterval: Date()...context.state.phaseEndDate, countsDown: true)
                    }
                }
                .font(.system(size: 44, weight: .semibold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(Color(red: 0.098, green: 0.110, blue: 0.122))

                Spacer()

                if context.state.phase.isTickablePhase {
                    HStack(spacing: 8) {
                        Button(intent: PauseResumeBoutIntent()) {
                            Image(systemName: context.state.isPaused ? "play.fill" : "pause.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 42)
                                .background(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.180, green: 0.188, blue: 0.216),
                                            Color(red: 0.094, green: 0.102, blue: 0.125)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)

                        Button(intent: SkipPhaseBoutIntent()) {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color(red: 0.098, green: 0.110, blue: 0.122))
                                .frame(width: 42, height: 42)
                                .background(Color.white.opacity(0.88), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var accentColor: Color {
        switch context.state.phase {
        case .ready: return Color(red: 0.863, green: 0.227, blue: 0.125)
        case .prep: return Color(red: 0.345, green: 0.369, blue: 0.420)
        case .work, .complete: return Color(red: 0.059, green: 0.616, blue: 0.408)
        case .final: return Color(red: 0.851, green: 0.467, blue: 0.024)
        case .rest: return Color(red: 0.145, green: 0.388, blue: 0.922)
        }
    }

    private var phaseTitle: String {
        let base: String
        switch context.state.phase {
        case .ready: base = "READY"
        case .prep: base = "GET READY"
        case .work: base = "WORK"
        case .final: base = "FINAL \(context.state.finalWarningSeconds)S"
        case .rest: base = "REST"
        case .complete: base = "COMPLETE"
        }
        if !context.state.roundTag.isEmpty, context.state.phase != .rest, context.state.phase != .complete {
            return "\(base) · \(context.state.roundTag.uppercased())"
        }
        return base
    }
}
