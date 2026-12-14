import Foundation
import simd

/// Floor plan of the museum hall: square bays of four plinths that are added as galleries are bought.
/// Bay 0 holds the front door and sits at the origin; the building grows sideways first, then backwards.
/// World axes: x to the right, z towards the viewer (the front door faces +z), y up.
struct MuseumLayout: Equatable {
    struct Bay: Equatable { let col: Int; let row: Int }
    enum Facing: Int, CaseIterable { case front, back, east, west }
    struct Wall: Equatable {
        let a: SIMD2<Float>
        let b: SIMD2<Float>
        let facing: Facing
    }

    static let baySize: Float = 8
    static let wallHeight: Float = 3.2
    static let doorHalfWidth: Float = 1.15
    static let plinthTop: Float = 1.05
    static let plinthRadius: Float = 0.55
    static let columnRadius: Float = 0.42

    let bays: [Bay]
    let slots: [SIMD2<Float>]
    let walls: [Wall]
    let columns: [SIMD2<Float>]
    let minX: Float, maxX: Float, minZ: Float, maxZ: Float

    var frontZ: Float { Self.baySize / 2 }
    var doorX: Float { 0 }
    var center: SIMD2<Float> { SIMD2((minX + maxX) / 2, (minZ + maxZ) / 2) }
    var span: Float { max(maxX - minX, maxZ - minZ) }

    /// Where the study cabinet stands (against the west wall of the westernmost front bay).
    var cabinetSpot: SIMD2<Float> {
        let westCol = bays.filter { $0.row == 0 }.map(\.col).min() ?? 0
        return SIMD2(Float(westCol) * Self.baySize - Self.baySize / 2 + 0.45, 0)
    }

    func bayCenter(_ b: Bay) -> SIMD2<Float> { SIMD2(Float(b.col) * Self.baySize, -Float(b.row) * Self.baySize) }

    init(plinths: Int) {
        let nBays = max(1, Int(ceil(Double(max(plinths, 1)) / 4)))
        let rowWidth = nBays <= 9 ? 3 : 5
        let colOrder = [0, 1, -1, 2, -2].prefix(rowWidth)
        var bays: [Bay] = []
        var row = 0
        while bays.count < nBays {
            for c in colOrder where bays.count < nBays { bays.append(Bay(col: c, row: row)) }
            row += 1
        }
        self.bays = bays
        let s = Self.baySize
        let half = s / 2
        let has = Set(bays.map { "\($0.col),\($0.row)" })
        func exists(_ c: Int, _ r: Int) -> Bool { has.contains("\(c),\(r)") }

        var slots: [SIMD2<Float>] = []
        var walls: [Wall] = []
        var columns: [SIMD2<Float>] = []
        var minX = Float.greatestFiniteMagnitude, maxX = -Float.greatestFiniteMagnitude
        var minZ = Float.greatestFiniteMagnitude, maxZ = -Float.greatestFiniteMagnitude
        for b in bays {
            let c = SIMD2<Float>(Float(b.col) * s, -Float(b.row) * s)
            // Front pair first so the first exhibits greet you at the door.
            slots += [c + SIMD2(-2, 2), c + SIMD2(2, 2), c + SIMD2(-2, -2), c + SIMD2(2, -2)]
            minX = min(minX, c.x - half); maxX = max(maxX, c.x + half)
            minZ = min(minZ, c.y - half); maxZ = max(maxZ, c.y + half)

            if !exists(b.col, b.row - 1) {
                let z = c.y + half
                if b.col == 0 && b.row == 0 {
                    walls.append(Wall(a: SIMD2(c.x - half, z), b: SIMD2(-Self.doorHalfWidth, z), facing: .front))
                    walls.append(Wall(a: SIMD2(Self.doorHalfWidth, z), b: SIMD2(c.x + half, z), facing: .front))
                } else {
                    walls.append(Wall(a: SIMD2(c.x - half, z), b: SIMD2(c.x + half, z), facing: .front))
                }
            }
            if !exists(b.col, b.row + 1) {
                walls.append(Wall(a: SIMD2(c.x - half, c.y - half), b: SIMD2(c.x + half, c.y - half), facing: .back))
            }
            if !exists(b.col + 1, b.row) {
                walls.append(Wall(a: SIMD2(c.x + half, c.y - half), b: SIMD2(c.x + half, c.y + half), facing: .east))
            } else {
                // Colonnade between this bay and its eastern neighbour.
                columns += [SIMD2(c.x + half, c.y - 2), SIMD2(c.x + half, c.y + 2)]
            }
            if !exists(b.col - 1, b.row) {
                walls.append(Wall(a: SIMD2(c.x - half, c.y - half), b: SIMD2(c.x - half, c.y + half), facing: .west))
            }
            if exists(b.col, b.row + 1) {
                columns += [SIMD2(c.x - 2, c.y - half), SIMD2(c.x + 2, c.y - half)]
            }
        }
        // Trim to the plinth count actually owned (the last bay may be part-built if balance changes).
        self.slots = Array(slots.prefix(max(plinths, 0)))
        self.walls = walls
        self.columns = columns
        self.minX = minX; self.maxX = maxX; self.minZ = minZ; self.maxZ = maxZ
    }

    /// True if the point lies inside one of the bays.
    func isInside(_ p: SIMD2<Float>) -> Bool {
        let half = Self.baySize / 2
        for b in bays {
            let c = bayCenter(b)
            if abs(p.x - c.x) <= half && abs(p.y - c.y) <= half { return true }
        }
        return false
    }
}
