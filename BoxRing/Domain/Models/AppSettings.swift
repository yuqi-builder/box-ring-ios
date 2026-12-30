import Foundation

public enum SoundStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case bell
    case buzzer
    case clapper

    public var id: String { rawValue }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var prepSeconds: Int
    public var alertVolume: Double
    public var soundStyle: SoundStyle
    public var smartDucking: Bool
    public var silentBypass: Bool
    public var finalWarningSeconds: Int
    public var gloveMode: Bool

    public init(
        prepSeconds: Int = 5,
        alertVolume: Double = 0.85,
        soundStyle: SoundStyle = .bell,
        smartDucking: Bool = true,
        silentBypass: Bool = true,
        finalWarningSeconds: Int = 10,
        gloveMode: Bool = true
    ) {
        self.prepSeconds = prepSeconds
        self.alertVolume = min(1.0, max(0.1, alertVolume))
        self.soundStyle = soundStyle
        self.smartDucking = smartDucking
        self.silentBypass = silentBypass
        self.finalWarningSeconds = finalWarningSeconds
        self.gloveMode = gloveMode
    }

    public static let prepOptions: [Int] = [0, 3, 5, 10, 15]
    public static let finalWarningOptions: [Int] = [10, 30, 0]
    public static let alertVolumeRange: ClosedRange<Double> = 0.1...1.0

    public mutating func cycleFinalWarning() {
        guard let idx = Self.finalWarningOptions.firstIndex(of: finalWarningSeconds) else {
            finalWarningSeconds = 10
            return
        }
        finalWarningSeconds = Self.finalWarningOptions[(idx + 1) % Self.finalWarningOptions.count]
    }
}

public enum TimerRuleOptions {
    public static let finiteRounds: [Int] = Array(1...20)
    public static let workSeconds: [Int] = [
        30, 45, 60, 75, 90, 105, 120, 135, 150, 165, 180, 195, 210, 225, 240, 270, 300, 360
    ]
    public static let restSeconds: [Int] = [
        0, 15, 30, 45, 60, 75, 90, 105, 120, 150, 180
    ]
    public static let maxCustomRounds: Int = 20
}

public struct PersistedAppState: Codable, Equatable, Sendable {
    public var selectedPresetId: String
    public var isInfinite: Bool
    public var uniformRounds: Int
    public var uniformWorkSeconds: Int
    public var uniformRestSeconds: Int
    public var useCustomPlan: Bool
    public var customPlan: [RoundConfig]
    public var userPresets: [TrainingPreset]
    public var settings: AppSettings

    public init(
        selectedPresetId: String,
        isInfinite: Bool,
        uniformRounds: Int,
        uniformWorkSeconds: Int,
        uniformRestSeconds: Int,
        useCustomPlan: Bool,
        customPlan: [RoundConfig],
        userPresets: [TrainingPreset] = [],
        settings: AppSettings = AppSettings()
    ) {
        self.selectedPresetId = selectedPresetId
        self.isInfinite = isInfinite
        self.uniformRounds = max(1, uniformRounds)
        self.uniformWorkSeconds = max(1, uniformWorkSeconds)
        self.uniformRestSeconds = max(0, uniformRestSeconds)
        self.useCustomPlan = useCustomPlan
        self.customPlan = customPlan
        self.userPresets = userPresets
        self.settings = settings
    }

    public static var `default`: PersistedAppState {
        let heavyBag = TrainingPreset.builtInPresets[0]
        return PersistedAppState(
            selectedPresetId: heavyBag.id,
            isInfinite: heavyBag.isInfinite,
            uniformRounds: heavyBag.rounds,
            uniformWorkSeconds: heavyBag.workSeconds,
            uniformRestSeconds: heavyBag.restSeconds,
            useCustomPlan: heavyBag.customPlan != nil,
            customPlan: heavyBag.customPlan ?? [],
            userPresets: [],
            settings: AppSettings()
        )
    }
}
