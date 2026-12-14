import Foundation

public enum Material: String, Codable, CaseIterable, Sendable {
    case looseSand, packedSand, silt, gravel, mudbrick, rubble, crust, block

    public var displayName: String {
        switch self {
        case .looseSand: return "Loose sand"
        case .packedSand: return "Packed sand"
        case .silt: return "Nile silt"
        case .gravel: return "Gravel"
        case .mudbrick: return "Mudbrick"
        case .rubble: return "Limestone rubble"
        case .crust: return "Hard crust"
        case .block: return "Stone block"
        }
    }

    /// Loose materials flow; used by the slump rule and by the scene for physics feel.
    public var isLoose: Bool { self == .looseSand || self == .silt }
}

public struct Layer: Codable, Sendable, Equatable {
    public var material: Material
    public var hp: Double
    public var maxHP: Double
    public init(material: Material, hp: Double) { self.material = material; self.hp = hp; self.maxHP = hp }
}

public struct DigCell: Codable, Sendable, Equatable {
    /// Index 0 is the top (surface) layer. Layers are removed as they are cleared.
    public var layers: [Layer] = []
    /// Index into `DigGrid.artifacts` of the artifact lying under this cell, if any.
    public var artifactIndex: Int?
    /// A small find waiting at the bottom of this cell.
    public var minorFindID: String?
    /// Layers this cell started with (for drawing depth).
    public var originalDepth: Int = 0

    public var isCleared: Bool { layers.isEmpty }
    public var top: Layer? { layers.first }
}

public struct BuriedArtifact: Codable, Sendable, Equatable {
    public var specID: String
    public var x: Int
    public var y: Int
    public var w: Int
    public var h: Int
    /// 1.0 = pristine. Never drops below `Balance.minCondition`.
    public var condition: Double = 1.0
    public var lifted: Bool = false

    public func contains(_ cx: Int, _ cy: Int) -> Bool {
        cx >= x && cx < x + w && cy >= y && cy < y + h
    }
}

public struct DigGrid: Codable, Sendable, Equatable {
    public var width: Int
    public var height: Int
    public var cells: [DigCell]
    public var artifacts: [BuriedArtifact]

    public init(width: Int, height: Int) {
        self.width = width; self.height = height
        self.cells = Array(repeating: DigCell(), count: width * height)
        self.artifacts = []
    }

    public func inBounds(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < width && y < height }
    public func index(_ x: Int, _ y: Int) -> Int { y * width + x }
    public func cell(_ x: Int, _ y: Int) -> DigCell { cells[index(x, y)] }
    /// Remaining layers above the bottom of the cell.
    public func depthRemaining(_ x: Int, _ y: Int) -> Int { cells[index(x, y)].layers.count }

    public func neighbours(_ x: Int, _ y: Int) -> [(x: Int, y: Int)] {
        [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)].filter { inBounds($0.0, $0.1) }.map { (x: $0.0, y: $0.1) }
    }

    /// True when every cell above the artifact is cleared.
    public func isExposed(artifact i: Int) -> Bool {
        let a = artifacts[i]
        for cy in a.y..<(a.y + a.h) { for cx in a.x..<(a.x + a.w) where !cell(cx, cy).isCleared { return false } }
        return true
    }

    /// Fraction 0...1 of the artifact's cells that are cleared.
    public func exposure(artifact i: Int) -> Double {
        let a = artifacts[i]
        var cleared = 0
        for cy in a.y..<(a.y + a.h) { for cx in a.x..<(a.x + a.w) where cell(cx, cy).isCleared { cleared += 1 } }
        return Double(cleared) / Double(a.w * a.h)
    }

    /// Chebyshev distance from a cell to the nearest unlifted artifact footprint, or nil if none remain.
    public func distanceToArtifact(_ x: Int, _ y: Int) -> Int? {
        var best: Int?
        for a in artifacts where !a.lifted {
            let dx = max(a.x - x, 0, x - (a.x + a.w - 1))
            let dy = max(a.y - y, 0, y - (a.y + a.h - 1))
            let d = max(dx, dy)
            if best == nil || d < best! { best = d }
        }
        return best
    }

    /// Soil-colour hint for a cell: 0 = nothing, 1 = disturbed soil (something within reach), 2 = directly above a find.
    /// Hints only show once the digger is close: within `depthWindow` layers of the bottom.
    /// `radius` grows with the survey upgrade.
    public func hintLevel(_ x: Int, _ y: Int, radius: Int = 1, depthWindow: Int = 2) -> Int {
        let c = cell(x, y)
        guard !c.isCleared, c.layers.count <= depthWindow, let d = distanceToArtifact(x, y) else { return 0 }
        if d == 0 { return 2 }
        return d <= radius ? 1 : 0
    }

    public var clearedCellCount: Int { cells.reduce(0) { $0 + ($1.isCleared ? 1 : 0) } }
    public var allArtifactsLifted: Bool { artifacts.allSatisfy(\.lifted) }
    public var isFullyCleared: Bool { cells.allSatisfy(\.isCleared) }
    public var progress: Double { cells.isEmpty ? 1 : Double(clearedCellCount) / Double(cells.count) }
}

/// Small deterministic RNG so a site/trench always generates the same ground.
public struct SeededRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64
    public init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    public mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

public func stableHash(_ s: String) -> UInt64 {
    var h: UInt64 = 0xcbf29ce484222325
    for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
    return h
}
