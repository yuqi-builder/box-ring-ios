import SwiftUI

public struct ShockwaveEvent: Equatable, Sendable {
    public let id: UUID
    public let phase: BoutPhase

    public init(id: UUID = UUID(), phase: BoutPhase) {
        self.id = id
        self.phase = phase
    }
}

/// Expanding acoustic glass refraction ring synchronized to bell / clapper strikes (720ms).
public struct ShockwaveOverlay: View {
    let event: ShockwaveEvent?

    @State private var activeWaveID: UUID?
    @State private var isExpanded: Bool = false

    public init(event: ShockwaveEvent?) {
        self.event = event
    }

    public var body: some View {
        ZStack {
            if let event, activeWaveID == event.id {
                Circle()
                    .strokeBorder(
                        event.phase.accentColor.opacity(isExpanded ? 0.0 : 0.85),
                        lineWidth: isExpanded ? 0.5 : 3.0
                    )
                    .frame(width: 210, height: 210)
                    .scaleEffect(isExpanded ? 1.95 : 0.45)
                    .allowsHitTesting(false)
            }
        }
        .onChange(of: event?.id) { _, newID in
            guard let newID else { return }
            activeWaveID = newID
            isExpanded = false
            withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: RingTokens.Motion.shockwaveDuration)) {
                isExpanded = true
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(RingTokens.Motion.shockwaveDuration * 1_000_000_000))
                if activeWaveID == newID {
                    activeWaveID = nil
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// Subtle 1.018 elastic recoil pulse on the Hero Timer Card synchronized to acoustic strikes (380ms).
public struct CardRecoilModifier: ViewModifier {
    let event: ShockwaveEvent?
    @State private var isRecoiling: Bool = false

    public func body(content: Content) -> some View {
        content
            .scaleEffect(isRecoiling ? RingTokens.Motion.cardRecoilPeakScale : 1.0)
            .onChange(of: event?.id) { _, newID in
                guard newID != nil else { return }
                withAnimation(.easeOut(duration: 0.11)) {
                    isRecoiling = true
                }
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 110_000_000)
                    withAnimation(RingTokens.Motion.cardRecoilSpring) {
                        isRecoiling = false
                    }
                }
            }
    }
}

public extension View {
    func acousticCardRecoil(event: ShockwaveEvent?) -> some View {
        modifier(CardRecoilModifier(event: event))
    }
}
