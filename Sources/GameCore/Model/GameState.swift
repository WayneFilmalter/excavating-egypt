import Foundation

public struct OwnedTool: Codable, Sendable, Equatable {
    public var level: Int = 0
    /// Remaining hits. Ignored for tools that never wear out.
    public var durability: Double
    public init(level: Int = 0, durability: Double) { self.level = level; self.durability = durability }
}

public enum WorkbenchAction: String, Codable, CaseIterable, Sendable {
    case clean, restore, decipher, catalogue

    public var title: String {
        switch self {
        case .clean: return "Clean"
        case .restore: return "Restore"
        case .decipher: return "Decipher"
        case .catalogue: return "Catalogue"
        }
    }
}

/// An artifact you have lifted out of the ground.
public struct ArtifactInstance: Codable, Identifiable, Sendable, Equatable {
    public var id: UUID
    public var specID: String
    /// 0.25 ... 1.0, set by how carefully it was dug and lifted.
    public var condition: Double
    /// Quality 0...1 of each finished workbench action, keyed by `WorkbenchAction.rawValue`.
    public var work: [String: Double] = [:]
    public var inMuseum: Bool = false

    public init(id: UUID = UUID(), specID: String, condition: Double) {
        self.id = id; self.specID = specID; self.condition = condition
    }

    public func quality(_ a: WorkbenchAction) -> Double? { work[a.rawValue] }
    public var isFullyProcessed: Bool { WorkbenchAction.allCases.allSatisfy { work[$0.rawValue] != nil } }
}

public struct SiteProgress: Codable, Sendable, Equatable {
    /// 0 for the first trench (which holds the headline artifact), then 1, 2, ...
    public var trench: Int = 0
    public var grid: DigGrid
    public var headlineRecovered: Bool = false
    public var trenchesCompleted: Int = 0

    public init(grid: DigGrid) { self.grid = grid }
}

public struct Settings: Codable, Sendable, Equatable {
    public var musicVolume: Double = 0.5
    public var sfxVolume: Double = 0.8
    public var muted: Bool = false
    public var rumble: Bool = true
    public init() {}
}

public struct Stats: Codable, Sendable, Equatable {
    public var hits: Int = 0
    public var layersCleared: Int = 0
    public var artifactsLifted: Int = 0
    public var toolsBroken: Int = 0
    public var secondsPlayed: Double = 0
    public init() {}
}

public struct GameState: Codable, Sendable, Equatable {
    public static let currentVersion = 1

    public var saveVersion: Int = GameState.currentVersion
    public var cash: Double = 0
    public var lifetimeCash: Double = 0
    public var knowledge: Int = 0

    public var currentSiteID: String
    public var unlockedSiteIDs: Set<String>
    public var sites: [String: SiteProgress] = [:]

    /// Owned tools by `ToolSpec.id`. Bare hands are always present.
    public var tools: [String: OwnedTool] = [Tools.handsID: OwnedTool(durability: 0)]
    public var selectedToolID: String = Tools.handsID
    /// Upgrade levels by `UpgradeSpec.id`.
    public var upgrades: [String: Int] = [:]

    public var artifacts: [ArtifactInstance] = []
    /// How many of each small find have been collected.
    public var minorFindCounts: [String: Int] = [:]

    public var learnedGlyphIDs: Set<String> = []
    public var completedLessons: Set<Int> = []
    /// Questions answered correctly at least once.
    public var correctQuestionIDs: Set<String> = []
    /// Artifact spec ids whose inscription has been deciphered at least once.
    public var decipheredSpecIDs: Set<String> = []
    public var readJournalIDs: Set<String> = []
    /// Tutorial / story beats already shown.
    public var seenFlags: Set<String> = []

    public var settings = Settings()
    public var stats = Stats()
    public var lastSavedAt: Date = Date()
    /// Fractional crew hits carried between ticks.
    public var crewCarry: Double = 0

    public init(startingSiteID: String) {
        self.currentSiteID = startingSiteID
        self.unlockedSiteIDs = [startingSiteID]
    }

    public static func newGame() -> GameState {
        GameState(startingSiteID: Content.sites.first?.id ?? "")
    }

    public func upgradeLevel(_ id: String) -> Int { upgrades[id] ?? 0 }
}
