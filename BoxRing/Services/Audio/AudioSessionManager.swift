import AVFoundation
import Foundation

/// Manages `AVAudioSession` with strict Smart Ducking guarantees:
/// - Never holds `.duckOthers` during idle or normal countdowns (`.mixWithOthers` only).
/// - Activates `.duckOthers` strictly for the duration of an alert clip sequence.
/// - Re-arms its monotonic release deadline when overlapping alerts fire.
/// - Unconditionally releases `.duckOthers` + `.notifyOthersOnDeactivation` so Spotify / Apple Music always restore 100% volume.
@MainActor
public final class AudioSessionManager {
    private let session = AVAudioSession.sharedInstance()
    private var isDuckingActive: Bool = false
    private var duckReleaseDeadline: TimeInterval = 0
    private var releaseTask: Task<Void, Never>?
    private var lastSilentBypass: Bool = true
    nonisolated(unsafe) private var interruptionObserver: NSObjectProtocol?
    nonisolated(unsafe) private var routeChangeObserver: NSObjectProtocol?

    public var onSessionRecovered: (() -> Void)?

    public init() {
        registerNotifications()
    }

    deinit {
        if let interruptionObserver {
            NotificationCenter.default.removeObserver(interruptionObserver)
        }
        if let routeChangeObserver {
            NotificationCenter.default.removeObserver(routeChangeObserver)
        }
    }

    /// Configures the baseline non-ducking session category so background music plays undisturbed at 100% volume.
    public func configureBaseline(silentBypass: Bool) {
        lastSilentBypass = silentBypass
        guard !isDuckingActive else { return }
        let category: AVAudioSession.Category = silentBypass ? .playback : .ambient
        do {
            try session.setCategory(category, mode: .default, options: [.mixWithOthers])
        } catch {
            // Non-fatal in simulator or restricted audio states
        }
    }

    /// Activates audio session for an alert clip; applies `.duckOthers` only when `smartDucking == true`
    /// and schedules mandatory unduck after `clipDuration`.
    public func beginAlertWindow(
        clipDuration: TimeInterval,
        smartDucking: Bool,
        silentBypass: Bool
    ) {
        lastSilentBypass = silentBypass
        let category: AVAudioSession.Category = silentBypass ? .playback : .ambient

        guard smartDucking else {
            // Ensure no stale ducking flag remains active
            if isDuckingActive {
                releaseDuckingImmediately(silentBypass: silentBypass)
            } else {
                do {
                    try session.setCategory(category, mode: .default, options: [.mixWithOthers])
                    try session.setActive(true)
                } catch {}
            }
            return
        }

        let now = ProcessInfo.processInfo.systemUptime
        let targetDeadline = now + max(0.15, clipDuration)
        duckReleaseDeadline = max(duckReleaseDeadline, targetDeadline)

        if !isDuckingActive {
            do {
                try session.setCategory(category, mode: .default, options: [.mixWithOthers, .duckOthers])
                try session.setActive(true)
                isDuckingActive = true
            } catch {
                isDuckingActive = false
            }
        }

        scheduleDuckRelease()
    }

    /// Ensures session is active for subtle UI/countdown ticks without ducking background music.
    public func ensurePlaybackActiveForTick(silentBypass: Bool) {
        lastSilentBypass = silentBypass
        guard !isDuckingActive else { return }
        let category: AVAudioSession.Category = silentBypass ? .playback : .ambient
        do {
            try session.setCategory(category, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {}
    }

    /// Forces immediate unducking and notifies other audio apps to restore full volume.
    public func releaseDuckingImmediately(silentBypass: Bool? = nil) {
        releaseTask?.cancel()
        releaseTask = nil
        isDuckingActive = false
        duckReleaseDeadline = 0

        let bypass = silentBypass ?? lastSilentBypass
        let category: AVAudioSession.Category = bypass ? .playback : .ambient
        do {
            try session.setCategory(category, mode: .default, options: [.mixWithOthers])
            try session.setActive(false, options: .notifyOthersOnDeactivation)
        } catch {}
    }

    // MARK: - Private
    private func scheduleDuckRelease() {
        releaseTask?.cancel()
        releaseTask = Task { @MainActor [weak self] in
            while let self {
                let remaining = self.duckReleaseDeadline - ProcessInfo.processInfo.systemUptime
                if remaining <= 0.005 {
                    self.releaseDuckingImmediately()
                    return
                }
                let nanos = UInt64(remaining * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanos)
                if Task.isCancelled { return }
            }
        }
    }

    private func registerNotifications() {
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            guard let userInfo = notification.userInfo,
                  let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
                return
            }
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch type {
                case .began:
                    self.releaseTask?.cancel()
                    self.isDuckingActive = false
                case .ended:
                    self.configureBaseline(silentBypass: self.lastSilentBypass)
                    self.onSessionRecovered?()
                @unknown default:
                    break
                }
            }
        }

        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onSessionRecovered?()
            }
        }
    }
}
