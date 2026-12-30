import Foundation

public struct TrainingPreset: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var dotHex: String
    public var rounds: Int
    public var isInfinite: Bool
    public var workSeconds: Int
    public var restSeconds: Int
    public var customPlan: [RoundConfig]?

    public init(
        id: String,
        name: String,
        dotHex: String,
        rounds: Int,
        isInfinite: Bool = false,
        workSeconds: Int,
        restSeconds: Int,
        customPlan: [RoundConfig]? = nil
    ) {
        self.id = id
        self.name = name
        self.dotHex = dotHex
        self.rounds = max(1, rounds)
        self.isInfinite = isInfinite
        self.workSeconds = max(1, workSeconds)
        self.restSeconds = max(0, restSeconds)
        self.customPlan = customPlan
    }

    public static let heavyBagID = "heavy_bag"

    /// Exact 5 built-in presets locked in `docs/tokens/design-tokens.json`.
    public static let builtInPresets: [TrainingPreset] = [
        TrainingPreset(
            id: "heavy_bag",
            name: "Heavy Bag",
            dotHex: "#DC3A20",
            rounds: 6,
            workSeconds: 180,
            restSeconds: 60,
            customPlan: [
                RoundConfig(workSeconds: 120, restSeconds: 45, tag: "Warmup", dotHex: "#0F9D68"),
                RoundConfig(workSeconds: 180, restSeconds: 60, tag: "Jab Only", dotHex: "#C7C6CB"),
                RoundConfig(workSeconds: 180, restSeconds: 60, tag: "Heavy Bag", dotHex: "#C7C6CB"),
                RoundConfig(workSeconds: 180, restSeconds: 60, tag: "Defense", dotHex: "#C7C6CB"),
                RoundConfig(workSeconds: 180, restSeconds: 60, tag: "Counter", dotHex: "#C7C6CB"),
                RoundConfig(workSeconds: 210, restSeconds: 0, tag: "Burnout", dotHex: "#DC3A20")
            ]
        ),
        TrainingPreset(
            id: "sparring",
            name: "Sparring",
            dotHex: "#0F9D68",
            rounds: 8,
            workSeconds: 180,
            restSeconds: 60,
            customPlan: nil
        ),
        TrainingPreset(
            id: "shadowbox",
            name: "Shadowbox",
            dotHex: "#2563EB",
            rounds: 4,
            workSeconds: 120,
            restSeconds: 45,
            customPlan: nil
        ),
        TrainingPreset(
            id: "muay_thai",
            name: "Muay Thai",
            dotHex: "#D97706",
            rounds: 5,
            workSeconds: 180,
            restSeconds: 120,
            customPlan: nil
        ),
        TrainingPreset(
            id: "pro_boxing",
            name: "Pro Boxing",
            dotHex: "#181A20",
            rounds: 12,
            workSeconds: 180,
            restSeconds: 60,
            customPlan: nil
        )
    ]
}
