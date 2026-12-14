import Foundation

/// Every tuning number in the game lives here.
///
/// Shape of the curve: each site is `valueGrowth` times richer and `hardnessGrowth` times
/// tougher than the last. Tool levels give +12% power for +15% cost, so keeping pace with
/// hardness costs about as much as a site earns. Tuned with a pacing simulation: the first
/// sites take a few minutes each, the last ones around twenty minutes of active digging. Nothing is ever a one-hit win.
public enum Balance {
    public static let valueGrowth = 1.8
    public static let hardnessGrowth = 1.6
    public static let maxDepth = 6
    public static let minCondition = 0.25
    public static let minorFindChance = 0.18

    public static func valueScale(siteIndex i: Int) -> Double { pow(valueGrowth, Double(i)) }
    public static func hardness(siteIndex i: Int) -> Double { pow(hardnessGrowth, Double(i)) }

    public static func gridSide(siteIndex i: Int) -> Int { min(10, 5 + (i + 3) / 4) }
    public static func baseDepth(siteIndex i: Int) -> Int { min(5, 2 + (i + 2) / 5) }

    public static func baseHP(_ m: Material) -> Double {
        switch m {
        case .looseSand: return 3
        case .packedSand: return 6
        case .silt: return 7
        case .gravel: return 10
        case .mudbrick: return 16
        case .rubble: return 24
        case .crust: return 34
        case .block: return 60
        }
    }

    public static func cashFactor(_ m: Material) -> Double {
        switch m {
        case .looseSand: return 1.0
        case .packedSand: return 1.3
        case .silt: return 1.4
        case .gravel: return 1.6
        case .mudbrick: return 2.0
        case .rubble: return 2.5
        case .crust: return 3.0
        case .block: return 4.5
        }
    }

    // MARK: Sites

    public static func unlockCost(siteIndex i: Int) -> Double {
        i <= 0 ? 0 : (180 * pow(valueGrowth, Double(i))).rounded()
    }
    public static func knowledgeRequired(siteIndex i: Int) -> Int { max(0, 5 * i - 2) }

    // MARK: Artifacts

    public static func sizeFactor(_ s: ArtifactSize) -> Double {
        switch s { case .small: return 1.0; case .medium: return 1.4; case .large: return 1.8; case .huge: return 2.5 }
    }
    /// Scholarly value of a pristine, unprocessed artifact.
    public static func baseValue(of spec: ArtifactSpec) -> Double {
        let i = Content.site(spec.siteID)?.index ?? 0
        return (spec.isHeadline ? 150 : 60) * valueScale(siteIndex: i) * sizeFactor(spec.size)
    }
    /// Value bonus at perfect quality for each workbench action.
    public static func workBonus(_ a: WorkbenchAction) -> Double {
        switch a { case .clean: return 0.3; case .restore: return 0.4; case .decipher: return 0.8; case .catalogue: return 0.4 }
    }
    /// One-off grant paid on finishing a workbench action, as a share of base value at perfect quality.
    public static func workGrant(_ a: WorkbenchAction) -> Double {
        switch a { case .clean: return 0.12; case .restore: return 0.15; case .decipher: return 0.35; case .catalogue: return 0.15 }
    }
    public static let recoveryFeeShare = 0.25
    public static func minorFindValue(_ f: MinorFindSpec, siteIndex i: Int) -> Double {
        f.valueFactor * valueScale(siteIndex: i)
    }

    // MARK: Museum

    /// Ticket income per second per unit of exhibit value, before upgrades.
    public static let museumRate = 0.0003
    public static let baseMuseumSlots = 4
    public static let slotsPerGallery = 4
    public static let baseOfflineHours = 2.0
    public static let offlineEfficiency = 0.5

    // MARK: Knowledge rewards

    public static let knowledgePerGlyph = 1
    public static let knowledgePerCatalogueAnswer = 1
    public static let knowledgePerQuizAnswer = 2
    public static let knowledgePerDecipher = 4

    // MARK: Tools

    public static let toolPowerPerLevel = 1.12
    public static let toolCostPerLevel = 1.15
    public static func toolPower(_ spec: ToolSpec, level: Int, material: Material) -> Double {
        (spec.power[material] ?? 0) * pow(toolPowerPerLevel, Double(level))
    }
    public static func toolUpgradeCost(_ spec: ToolSpec, level: Int) -> Double {
        (max(spec.baseCost, 10) * 2.0 * pow(toolCostPerLevel, Double(level))).rounded()
    }
    /// Full repair costs a third of the tool's current worth.
    public static func repairCost(_ spec: ToolSpec, level: Int, missingFraction: Double) -> Double {
        let worth = spec.baseCost * pow(1.08, Double(level))
        return (worth * 0.33 * missingFraction).rounded(.up)
    }
    /// Condition lost per hit when striking the last layer above (or the surface of) an artifact.
    public static func artifactDamagePerHit(fineness: Double) -> Double {
        max(0, 0.65 - fineness) * 0.09
    }

    // MARK: Upgrades

    public static func upgradeCost(_ spec: UpgradeSpec, level: Int) -> Double {
        (spec.baseCost * pow(spec.costGrowth, Double(level))).rounded()
    }
}

// MARK: - Tools

public struct ToolSpec: Identifiable, Sendable {
    public let id: String
    public let name: String
    /// How real excavators use it. One factual sentence.
    public let blurb: String
    public let tier: Int
    public let baseCost: Double
    /// Hits before it needs repair. 0 means it never wears out.
    public let maxDurability: Double
    /// 0 = brutal, 1 = perfectly gentle. Below 0.65 it harms artifacts it strikes.
    public let fineness: Double
    public let power: [Material: Double]
    /// Appears in the tent shop from this site onward.
    public let unlockSiteIndex: Int
}

public enum Tools {
    public static let handsID = "hands"

    public static let all: [ToolSpec] = [
        ToolSpec(id: "hands", name: "Bare Hands", blurb: "Slow, but your fingers feel an object before any tool would strike it.",
                 tier: 0, baseCost: 0, maxDurability: 0, fineness: 0.75,
                 power: [.looseSand: 1.0, .packedSand: 0.5, .silt: 0.6, .gravel: 0.25, .mudbrick: 0.06, .rubble: 0.05, .crust: 0.04, .block: 0.02],
                 unlockSiteIndex: 0),
        ToolSpec(id: "brush", name: "Soft Brush", blurb: "Used to sweep loose soil from a surface that is already exposed, never to dig.",
                 tier: 1, baseCost: 15, maxDurability: 160, fineness: 1.0,
                 power: [.looseSand: 1.8, .packedSand: 0.5, .silt: 0.7, .gravel: 0.1],
                 unlockSiteIndex: 0),
        ToolSpec(id: "trowel", name: "Pointing Trowel", blurb: "The archaeologist's main hand tool: its edge scrapes soil away a few millimetres at a time.",
                 tier: 2, baseCost: 60, maxDurability: 240, fineness: 0.8,
                 power: [.looseSand: 2.2, .packedSand: 2, .silt: 2, .gravel: 1.4, .mudbrick: 0.8, .rubble: 0.2, .crust: 0.15],
                 unlockSiteIndex: 0),
        ToolSpec(id: "scoop", name: "Hand Shovel and Bucket", blurb: "Loosened spoil is scooped into buckets and carried off so the trench stays clean.",
                 tier: 3, baseCost: 350, maxDurability: 320, fineness: 0.5,
                 power: [.looseSand: 5, .packedSand: 3.5, .silt: 4, .gravel: 2.5, .mudbrick: 1.2, .rubble: 0.5, .crust: 0.3],
                 unlockSiteIndex: 1),
        ToolSpec(id: "handpick", name: "Hand Pick", blurb: "A small pick breaks up compacted deposits that a trowel cannot bite into.",
                 tier: 4, baseCost: 1_500, maxDurability: 360, fineness: 0.35,
                 power: [.looseSand: 4, .packedSand: 9, .silt: 5, .gravel: 10, .mudbrick: 9, .rubble: 5, .crust: 3, .block: 0.3],
                 unlockSiteIndex: 3),
        ToolSpec(id: "finekit", name: "Conservator's Kit", blurb: "Wooden picks, scalpels and fine brushes for freeing fragile objects without marking them.",
                 tier: 5, baseCost: 2_500, maxDurability: 220, fineness: 1.0,
                 power: [.looseSand: 5, .packedSand: 6, .silt: 6, .gravel: 5, .mudbrick: 5, .rubble: 4, .crust: 4, .block: 0.5],
                 unlockSiteIndex: 4),
        ToolSpec(id: "turiya", name: "Turiya", blurb: "The broad-bladed Egyptian hoe that excavation workmen use to pull loose fill into baskets.",
                 tier: 6, baseCost: 9_000, maxDurability: 460, fineness: 0.2,
                 power: [.looseSand: 30, .packedSand: 24, .silt: 26, .gravel: 16, .mudbrick: 10, .rubble: 4, .crust: 2],
                 unlockSiteIndex: 6),
        ToolSpec(id: "crowbar", name: "Crowbar and Rollers", blurb: "Heavy blocks are levered up and eased onto wooden rollers rather than broken.",
                 tier: 7, baseCost: 20_000, maxDurability: 600, fineness: 0.45,
                 power: [.block: 300, .rubble: 120, .crust: 60, .mudbrick: 30],
                 unlockSiteIndex: 7),
        ToolSpec(id: "pickaxe", name: "Pickaxe", blurb: "For heavy overburden and rubble well clear of anything delicate.",
                 tier: 8, baseCost: 60_000, maxDurability: 520, fineness: 0.05,
                 power: [.looseSand: 55, .packedSand: 110, .silt: 55, .gravel: 150, .mudbrick: 160, .rubble: 150, .crust: 130, .block: 25],
                 unlockSiteIndex: 9),
        ToolSpec(id: "dredge", name: "Water Dredge", blurb: "A suction hose that lifts silt and sand gently off buried remains; standard on waterlogged and underwater sites.",
                 tier: 9, baseCost: 600_000, maxDurability: 700, fineness: 0.7,
                 power: [.looseSand: 900, .silt: 1_000, .gravel: 450, .packedSand: 300],
                 unlockSiteIndex: 13),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    public static func spec(_ id: String) -> ToolSpec? { byID[id] }
}

// MARK: - Upgrades

public enum UpgradeCategory: String, Codable, CaseIterable, Sendable { case field, tent, museum }

public struct UpgradeSpec: Identifiable, Sendable {
    public let id: String
    public let name: String
    /// Factual flavour.
    public let blurb: String
    /// Plain statement of the game effect per level.
    public let effect: String
    public let category: UpgradeCategory
    public let baseCost: Double
    public let costGrowth: Double
    public let maxLevel: Int
    public let unlockSiteIndex: Int
}

public enum Upgrades {
    public static let baskets = "baskets", sieve = "sieve", shoring = "shoring", crew = "crew"
    public static let survey = "survey", whetstone = "whetstone", pump = "pump", railway = "railway"
    public static let magnifier = "magnifier", library = "library"
    public static let lighting = "lighting", guides = "guides", gallery = "gallery"
    public static let giftShop = "giftshop", watchman = "watchman"

    public static let all: [UpgradeSpec] = [
        // Field
        UpgradeSpec(id: baskets, name: "Spoil Baskets", blurb: "Egyptian digs moved spoil in woven baskets carried by a line of basket carriers.",
                    effect: "+10% cash for every layer cleared", category: .field, baseCost: 30, costGrowth: 1.45, maxLevel: 60, unlockSiteIndex: 0),
        UpgradeSpec(id: sieve, name: "Sieve", blurb: "Sieving spoil catches beads, seeds and tiny sherds that the eye misses in the trench.",
                    effect: "+15% value from small finds", category: .field, baseCost: 80, costGrowth: 1.5, maxLevel: 50, unlockSiteIndex: 0),
        UpgradeSpec(id: whetstone, name: "Tool Care", blurb: "Edges are kept sharp and handles wedged tight so tools last the season.",
                    effect: "+20% tool durability", category: .field, baseCost: 150, costGrowth: 1.7, maxLevel: 15, unlockSiteIndex: 1),
        UpgradeSpec(id: shoring, name: "Shoring Boards", blurb: "Timber shoring holds back loose trench sides so they cannot run in.",
                    effect: "Loose sand no longer slumps into deep cuts", category: .field, baseCost: 900, costGrowth: 1, maxLevel: 1, unlockSiteIndex: 2),
        UpgradeSpec(id: crew, name: "Qufti Crew", blurb: "Skilled excavators from the town of Quft, first trained by Flinders Petrie in the 1890s, still lead digs across Egypt.",
                    effect: "+1 workman digging on his own; the crew stops short of anything fragile", category: .field, baseCost: 2_000, costGrowth: 1.55, maxLevel: 30, unlockSiteIndex: 3),
        UpgradeSpec(id: railway, name: "Decauville Railway", blurb: "Tip-carts on light portable rail carried spoil away from the big digs at Karnak and Giza far faster than baskets.",
                    effect: "+25% cash for every layer cleared", category: .field, baseCost: 50_000, costGrowth: 2.2, maxLevel: 20, unlockSiteIndex: 8),
        UpgradeSpec(id: survey, name: "Magnetometer Survey", blurb: "Magnetic survey maps buried walls and pits before a spade goes in the ground.",
                    effect: "Disturbed-soil hints show from further away and from higher up", category: .field, baseCost: 12_000, costGrowth: 14, maxLevel: 2, unlockSiteIndex: 5),
        UpgradeSpec(id: pump, name: "Water Pump", blurb: "Near the Nile the water table is high, and deep trenches must be pumped dry.",
                    effect: "Removes the waterlogged-ground penalty", category: .field, baseCost: 40_000, costGrowth: 1, maxLevel: 1, unlockSiteIndex: 8),
        // Tent
        UpgradeSpec(id: magnifier, name: "Magnifier and Lamp", blurb: "Raking light across a surface makes faint carved signs stand out.",
                    effect: "+4% quality on every workbench task", category: .tent, baseCost: 200, costGrowth: 2.6, maxLevel: 5, unlockSiteIndex: 1),
        UpgradeSpec(id: library, name: "Reference Library", blurb: "Sign lists and grammars such as Gardiner's are kept within reach of the workbench.",
                    effect: "+1 Knowledge from each new decipherment", category: .tent, baseCost: 1_200, costGrowth: 6, maxLevel: 3, unlockSiteIndex: 2),
        // Museum
        UpgradeSpec(id: gallery, name: "New Gallery", blurb: "More floor space means more of the collection can be on show.",
                    effect: "+4 exhibit plinths", category: .museum, baseCost: 500, costGrowth: 2.9, maxLevel: 8, unlockSiteIndex: 0),
        UpgradeSpec(id: lighting, name: "Display Lighting", blurb: "Low, cool lighting shows objects well without fading pigments.",
                    effect: "+15% ticket income", category: .museum, baseCost: 120, costGrowth: 1.6, maxLevel: 40, unlockSiteIndex: 0),
        UpgradeSpec(id: guides, name: "Museum Guides", blurb: "A good guide turns a row of objects into a story visitors remember.",
                    effect: "+25% ticket income", category: .museum, baseCost: 1_000, costGrowth: 2.0, maxLevel: 25, unlockSiteIndex: 2),
        UpgradeSpec(id: giftShop, name: "Gift Shop", blurb: "Replicas and books fund the next season of work.",
                    effect: "+40% ticket income", category: .museum, baseCost: 15_000, costGrowth: 3.2, maxLevel: 12, unlockSiteIndex: 5),
        UpgradeSpec(id: watchman, name: "Night Watchman", blurb: "The museum stays open and safe while you are away in the field.",
                    effect: "+1 hour of income collected while the game is closed", category: .museum, baseCost: 800, costGrowth: 3.0, maxLevel: 6, unlockSiteIndex: 1),
    ]

    private static let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    public static func spec(_ id: String) -> UpgradeSpec? { byID[id] }
}

// MARK: - Number formatting

public enum Format {
    private static let suffixes = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]

    /// 1234 -> "1.23K"; small numbers keep up to one decimal.
    public static func number(_ v: Double) -> String {
        guard v.isFinite else { return "∞" }
        let a = abs(v)
        if a < 1000 {
            if a >= 100 || a == a.rounded() { return String(format: "%.0f", v) }
            return String(format: a < 10 ? "%.2f" : "%.1f", v)
        }
        var tier = 0
        var x = a
        while x >= 1000 && tier < suffixes.count - 1 { x /= 1000; tier += 1 }
        let s = x >= 100 ? String(format: "%.0f", x) : (x >= 10 ? String(format: "%.1f", x) : String(format: "%.2f", x))
        return (v < 0 ? "-" : "") + s + suffixes[tier]
    }

    /// Egyptian pounds, the currency of the dig.
    public static func cash(_ v: Double) -> String { "E£" + number(v) }
}
