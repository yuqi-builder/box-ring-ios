import AVFoundation
import Foundation

/// Low-latency preloaded PCM audio engine with independent alert gain and lossless WAV assets.
@MainActor
public final class AcousticEngine {
    public enum CueKey: String, CaseIterable {
        case bell
        case buzzer
        case clapper
        case tick
    }

    private let audioEngine = AVAudioEngine()
    private let sessionManager: AudioSessionManager
    private var buffers: [CueKey: AVAudioPCMBuffer] = [:]
    private var playerPools: [CueKey: [AVAudioPlayerNode]] = [:]
    private var poolCursor: [CueKey: Int] = [:]
    private var scheduledStrikeTasks: [UUID: Task<Void, Never>] = [:]
    private var isEngineConfigured = false

    public init(sessionManager: AudioSessionManager = AudioSessionManager()) {
        self.sessionManager = sessionManager
        self.sessionManager.onSessionRecovered = { [weak self] in
            self?.restartEngineIfNeeded()
        }
        preloadAssets()
    }

    public func configureSession(settings: AppSettings) {
        sessionManager.configureBaseline(silentBypass: settings.silentBypass)
    }

    // MARK: - High-Level Combat Sports Cues
    public func playRoundStart(settings: AppSettings) {
        let key = cueKey(for: settings.soundStyle)
        let clipDuration: TimeInterval = (key == .bell) ? 1.25 : 0.85
        playSequence(
            key: key,
            offsets: [0.0],
            clipDuration: clipDuration,
            volume: Float(settings.alertVolume),
            smartDucking: settings.smartDucking,
            silentBypass: settings.silentBypass
        )
    }

    public func playRoundEndRest(settings: AppSettings) {
        let key = cueKey(for: settings.soundStyle)
        playSequence(
            key: key,
            offsets: [0.0, 0.24],
            clipDuration: 1.45,
            volume: Float(settings.alertVolume),
            smartDucking: settings.smartDucking,
            silentBypass: settings.silentBypass
        )
    }

    public func playBoutComplete(settings: AppSettings) {
        let key = cueKey(for: settings.soundStyle)
        playSequence(
            key: key,
            offsets: [0.0, 0.24, 0.48],
            clipDuration: 1.70,
            volume: Float(settings.alertVolume),
            smartDucking: settings.smartDucking,
            silentBypass: settings.silentBypass
        )
    }

    /// Fixed 3-strike dry wood clapper for Final 10s / 30s warning.
    public func playFinalWarningClapper(settings: AppSettings) {
        playSequence(
            key: .clapper,
            offsets: [0.0, 0.13, 0.26],
            clipDuration: 0.70,
            volume: Float(settings.alertVolume),
            smartDucking: settings.smartDucking,
            silentBypass: settings.silentBypass
        )
    }

    /// Preview alert from Settings drawer (runs full Smart Ducking + chosen style + independent volume).
    public func playPreview(settings: AppSettings) {
        playRoundStart(settings: settings)
    }

    /// Crisp transient tick for wheel detents, 3-2-1 prep/rest ticks, and hold-charge ticks (no music ducking).
    public func playTick(settings: AppSettings, intensity: Float = 0.65) {
        sessionManager.ensurePlaybackActiveForTick(silentBypass: settings.silentBypass)
        ensureEngineRunning()
        let gain = max(0.05, min(1.0, Float(settings.alertVolume) * intensity))
        triggerBuffer(key: .tick, volume: gain)
    }

    public func stopPendingSequencesAndUnduck(settings: AppSettings) {
        for task in scheduledStrikeTasks.values {
            task.cancel()
        }
        scheduledStrikeTasks.removeAll()
        sessionManager.releaseDuckingImmediately(silentBypass: settings.silentBypass)
    }

    // MARK: - Private Setup & Playback
    private func cueKey(for style: SoundStyle) -> CueKey {
        switch style {
        case .bell: return .bell
        case .buzzer: return .buzzer
        case .clapper: return .clapper
        }
    }

    private func preloadAssets() {
        let poolSize = 3
        for key in CueKey.allCases {
            guard let url = locateWavURL(named: key.rawValue) else { continue }
            do {
                let file = try AVAudioFile(forReading: url)
                let frameCount = AVAudioFrameCount(file.length)
                guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frameCount) else {
                    continue
                }
                try file.read(into: buffer)
                buffers[key] = buffer

                var nodes: [AVAudioPlayerNode] = []
                for _ in 0..<poolSize {
                    let node = AVAudioPlayerNode()
                    audioEngine.attach(node)
                    audioEngine.connect(node, to: audioEngine.mainMixerNode, format: buffer.format)
                    nodes.append(node)
                }
                playerPools[key] = nodes
                poolCursor[key] = 0
            } catch {
                // Skip individual asset if unreadable
            }
        }
        audioEngine.prepare()
        isEngineConfigured = true
    }

    private func locateWavURL(named name: String) -> URL? {
        if let direct = Bundle.main.url(forResource: name, withExtension: "wav") {
            return direct
        }
        return Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Audio")
    }

    private func ensureEngineRunning() {
        guard isEngineConfigured else { return }
        if !audioEngine.isRunning {
            do {
                try audioEngine.start()
            } catch {
                // Non-fatal in headless simulator
            }
        }
    }

    private func restartEngineIfNeeded() {
        guard isEngineConfigured else { return }
        if !audioEngine.isRunning {
            try? audioEngine.start()
        }
    }

    private func playSequence(
        key: CueKey,
        offsets: [TimeInterval],
        clipDuration: TimeInterval,
        volume: Float,
        smartDucking: Bool,
        silentBypass: Bool
    ) {
        sessionManager.beginAlertWindow(
            clipDuration: clipDuration,
            smartDucking: smartDucking,
            silentBypass: silentBypass
        )
        ensureEngineRunning()

        for offset in offsets {
            if offset <= 0.001 {
                triggerBuffer(key: key, volume: volume)
            } else {
                let taskID = UUID()
                let task = Task { @MainActor [weak self] in
                    defer { self?.scheduledStrikeTasks.removeValue(forKey: taskID) }
                    try? await Task.sleep(nanoseconds: UInt64(offset * 1_000_000_000))
                    guard !Task.isCancelled else { return }
                    self?.ensureEngineRunning()
                    self?.triggerBuffer(key: key, volume: volume)
                }
                scheduledStrikeTasks[taskID] = task
            }
        }
    }

    private func triggerBuffer(key: CueKey, volume: Float) {
        guard let buffer = buffers[key],
              let pool = playerPools[key],
              !pool.isEmpty else {
            return
        }

        let idx = poolCursor[key] ?? 0
        let node = pool[idx % pool.count]
        poolCursor[key] = (idx + 1) % pool.count

        node.stop()
        node.volume = max(0.0, min(1.0, volume))
        node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if audioEngine.isRunning {
            node.play()
        }
    }
}
