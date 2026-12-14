import SceneKit
import GameCore

/// Maps the dig grid into world space. One cell is one unit; layers are stacked up from the pit floor at y = 0.
struct DigLayout {
    static let layerHeight: CGFloat = 0.3

    let width: Int
    let height: Int
    /// Height of the ground around the trench (top of the deepest original column).
    let groundY: CGFloat

    init(grid: DigGrid) {
        width = max(1, grid.width)
        height = max(1, grid.height)
        let deepest = grid.cells.map(\.originalDepth).max() ?? 1
        groundY = CGFloat(max(deepest, 1)) * DigLayout.layerHeight
    }

    var halfW: CGFloat { CGFloat(width) / 2 }
    var halfH: CGFloat { CGFloat(height) / 2 }
    var radius: CGFloat { max(halfW, halfH) }

    func center(_ x: Int, _ y: Int) -> (x: CGFloat, z: CGFloat) {
        (CGFloat(x) - CGFloat(width - 1) / 2, CGFloat(y) - CGFloat(height - 1) / 2)
    }

    func surfaceY(layers: Int) -> CGFloat { CGFloat(layers) * DigLayout.layerHeight }

    func top(_ x: Int, _ y: Int, layers: Int) -> SCNVector3 {
        let c = center(x, y)
        return SCNVector3(c.x, surfaceY(layers: layers), c.z)
    }

    /// Cell containing world point (x, z), or nil outside the trench.
    func cell(atX wx: CGFloat, z wz: CGFloat) -> (x: Int, y: Int)? {
        let fx = wx + CGFloat(width) / 2, fz = wz + CGFloat(height) / 2
        guard fx >= 0, fz >= 0 else { return nil }
        let x = Int(fx), y = Int(fz)
        guard x < width, y < height else { return nil }
        return (x, y)
    }
}

/// Feel of each material: colours, chunk shapes and physics.
struct MaterialFeel {
    let color: UInt32
    let chamfer: CGFloat
    /// Debris chunk is a sphere (true) or box.
    let round: Bool
    let chunkSize: CGFloat
    let mass: CGFloat
    let friction: CGFloat
    let restitution: CGFloat
    let damping: CGFloat
    /// Strike launch speed multiplier.
    let scatter: CGFloat
    let dusty: Bool
    let hard: Bool

    static func of(_ m: Material) -> MaterialFeel {
        switch m {
        case .looseSand:  return MaterialFeel(color: 0xEBD39A, chamfer: 0.1, round: true, chunkSize: 0.09, mass: 0.2, friction: 1.0, restitution: 0.0, damping: 0.6, scatter: 0.7, dusty: true, hard: false)
        case .packedSand: return MaterialFeel(color: 0xD2AE6E, chamfer: 0.06, round: false, chunkSize: 0.1, mass: 0.35, friction: 0.9, restitution: 0.05, damping: 0.4, scatter: 0.9, dusty: true, hard: false)
        case .silt:       return MaterialFeel(color: 0x6E5438, chamfer: 0.08, round: true, chunkSize: 0.1, mass: 0.35, friction: 1.0, restitution: 0.0, damping: 0.6, scatter: 0.6, dusty: false, hard: false)
        case .gravel:     return MaterialFeel(color: 0xA8977C, chamfer: 0.05, round: true, chunkSize: 0.06, mass: 0.25, friction: 0.5, restitution: 0.35, damping: 0.1, scatter: 1.3, dusty: true, hard: false)
        case .mudbrick:   return MaterialFeel(color: 0x8E5D3D, chamfer: 0.02, round: false, chunkSize: 0.13, mass: 0.6, friction: 0.8, restitution: 0.1, damping: 0.2, scatter: 1.0, dusty: true, hard: true)
        case .rubble:     return MaterialFeel(color: 0xDCD2BC, chamfer: 0.04, round: false, chunkSize: 0.14, mass: 0.8, friction: 0.7, restitution: 0.18, damping: 0.15, scatter: 1.1, dusty: true, hard: true)
        case .crust:      return MaterialFeel(color: 0xCDBB95, chamfer: 0.01, round: false, chunkSize: 0.12, mass: 0.5, friction: 0.7, restitution: 0.12, damping: 0.2, scatter: 1.0, dusty: true, hard: true)
        case .block:      return MaterialFeel(color: 0xC8B28A, chamfer: 0.03, round: false, chunkSize: 0.18, mass: 2.5, friction: 0.8, restitution: 0.06, damping: 0.1, scatter: 0.8, dusty: true, hard: true)
        }
    }
}

enum DigToolKind {
    case hands, brush, scrape, scoop, swing, lever

    static func of(_ toolID: String) -> DigToolKind {
        switch toolID {
        case "hands": return .hands
        case "brush": return .brush
        case "trowel", "finekit": return .scrape
        case "scoop": return .scoop
        case "crowbar": return .lever
        case "handpick", "pickaxe", "turiya": return .swing
        default: return .scrape
        }
    }

    /// Seconds between strikes while held (5 to 7 per second).
    var interval: Double {
        switch self {
        case .hands, .brush: return 1.0 / 7
        case .scrape, .scoop: return 1.0 / 6
        case .swing, .lever: return 1.0 / 5
        }
    }
    /// Time from starting the motion to the tool landing.
    var impactDelay: Double {
        switch self {
        case .hands: return 0.07
        case .brush: return 0.05
        case .scrape: return 0.07
        case .scoop: return 0.08
        case .swing: return 0.13
        case .lever: return 0.1
        }
    }
    var heavy: Bool { self == .swing || self == .lever }
}
