import Foundation

/// Builds the buried ground for a site trench. Deterministic for (site, trench).
public enum SiteGenerator {

    static func recipe(for terrain: Terrain) -> [Material] {
        switch terrain {
        case .desertSand:   return [.looseSand, .looseSand, .packedSand, .gravel, .crust, .gravel]
        case .village:      return [.looseSand, .packedSand, .mudbrick, .packedSand, .mudbrick, .gravel]
        case .necropolis:   return [.looseSand, .packedSand, .gravel, .rubble, .crust, .rubble]
        case .cliffTomb:    return [.looseSand, .rubble, .packedSand, .rubble, .crust, .rubble]
        case .temple:       return [.looseSand, .packedSand, .rubble, .mudbrick, .rubble, .crust]
        case .delta:        return [.silt, .silt, .packedSand, .mudbrick, .silt, .gravel]
        case .riverbank:    return [.silt, .looseSand, .packedSand, .gravel, .mudbrick, .silt]
        case .rubbishMound: return [.looseSand, .packedSand, .looseSand, .packedSand, .gravel, .packedSand]
        case .seabed:       return [.silt, .silt, .gravel, .silt, .crust, .silt]
        case .harbour:      return [.silt, .looseSand, .gravel, .rubble, .silt, .crust]
        }
    }

    /// Hard materials are held back until the player can reasonably own a tool for them.
    static func soften(_ m: Material, siteIndex i: Int) -> Material {
        switch m {
        case .gravel:   return i >= 1 ? m : .packedSand
        case .mudbrick: return i >= 2 ? m : .packedSand
        case .rubble:   return i >= 4 ? m : .gravel
        case .crust:    return i >= 4 ? m : .packedSand
        case .block:    return i >= 8 ? m : (i >= 4 ? .rubble : .packedSand)
        default:        return m
        }
    }

    public static func makeGrid(site: SiteSpec, trench: Int) -> DigGrid {
        let i = site.index
        var rng = SeededRNG(seed: stableHash(site.id) &+ UInt64(trench) &* 7919)
        let side = Balance.gridSide(siteIndex: i)
        var grid = DigGrid(width: side, height: side)
        let baseDepth = Balance.baseDepth(siteIndex: i)
        let rec = recipe(for: site.terrain)

        // Depth map: gentle dune noise, deeper in the middle for shafts.
        var depth = [Int](repeating: baseDepth, count: side * side)
        for y in 0..<side {
            for x in 0..<side {
                var d = baseDepth + (rng.unit() < 0.3 ? 1 : 0) - (rng.unit() < 0.2 ? 1 : 0)
                if site.hazard == .rockCutShaft {
                    let c = Double(side - 1) / 2
                    let r = max(abs(Double(x) - c), abs(Double(y) - c))
                    d += r < Double(side) / 4 ? 2 : (r > Double(side) / 2.5 ? -1 : 0)
                }
                depth[y * side + x] = min(max(d, 1), Balance.maxDepth)
            }
        }

        // Place artifacts (trench 0 has the headline and any extras; later trenches are small finds only).
        if trench == 0 {
            var specs = Content.artifacts(atSite: site.id)
            specs.sort { $0.isHeadline && !$1.isHeadline }
            for spec in specs {
                var (w, h) = spec.size.footprint
                if rng.unit() < 0.5 { swap(&w, &h) }
                w = min(w, side - 2); h = min(h, side - 2)
                func clashes(_ x: Int, _ y: Int, gap: Int) -> Bool {
                    grid.artifacts.contains { a in
                        !(x + w + gap <= a.x || a.x + a.w + gap <= x || y + h + gap <= a.y || a.y + a.h + gap <= y)
                    }
                }
                var placed = false
                // Prefer the interior with a clear cell between finds.
                for _ in 0..<80 where !placed {
                    let x = 1 + Int(rng.unit() * Double(side - 1 - w))
                    let y = 1 + Int(rng.unit() * Double(side - 1 - h))
                    if !clashes(x, y, gap: 1) {
                        grid.artifacts.append(BuriedArtifact(specID: spec.id, x: x, y: y, w: w, h: h)); placed = true
                    }
                }
                // Small trenches: take any free spot, edges included.
                for gap in [1, 0] where !placed {
                    for y in 0...(side - h) where !placed {
                        for x in 0...(side - w) where !placed && !clashes(x, y, gap: gap) {
                            grid.artifacts.append(BuriedArtifact(specID: spec.id, x: x, y: y, w: w, h: h)); placed = true
                        }
                    }
                }
            }
        }

        // An artifact lies flat: its whole footprint shares the deepest depth among its cells.
        for (ai, a) in grid.artifacts.enumerated() {
            var d = 1
            for cy in a.y..<(a.y + a.h) { for cx in a.x..<(a.x + a.w) { d = max(d, depth[cy * side + cx]) } }
            d = max(d, min(baseDepth + 1, Balance.maxDepth))
            for cy in a.y..<(a.y + a.h) { for cx in a.x..<(a.x + a.w) {
                depth[cy * side + cx] = d
                grid.cells[cy * side + cx].artifactIndex = ai
            } }
        }

        let hardness = Balance.hardness(siteIndex: i)
        let finds = Content.minorFinds
        let totalWeight = finds.reduce(0) { $0 + $1.weight }

        for y in 0..<side {
            for x in 0..<side {
                let idx = y * side + x
                let d = depth[idx]
                var layers: [Layer] = []
                for k in 0..<d {
                    // Recipe runs top to bottom so the hard stuff sits deep, with a little variety.
                    var m = rec[min(k, rec.count - 1)]
                    if rng.unit() < 0.12 { m = rec[Int(rng.unit() * Double(rec.count))] }
                    if k == 0, m != .silt { m = rec[0] }
                    m = soften(m, siteIndex: i)
                    let hp = Balance.baseHP(m) * hardness * (1 + 0.15 * Double(k))
                    layers.append(Layer(material: m, hp: hp))
                }

                // Hazards reshape the column.
                func add(_ m: Material, atTop: Bool) {
                    guard layers.count < Balance.maxDepth + 1 else { return }
                    let mm = soften(m, siteIndex: i)
                    let k = atTop ? 0 : layers.count
                    let l = Layer(material: mm, hp: Balance.baseHP(mm) * hardness * (1 + 0.15 * Double(k)))
                    if atTop { layers.insert(l, at: 0) } else { layers.append(l) }
                }
                switch site.hazard {
                case .collapsedMudbrick: if rng.unit() < 0.30 { add(.mudbrick, atTop: true) }
                case .rubbleFill:        if rng.unit() < 0.45 { add(.rubble, atTop: false) }
                case .fallenBlocks:      if rng.unit() < 0.16 { add(.block, atTop: true) }
                case .saltCrust:         if rng.unit() < 0.35 { add(.crust, atTop: true) }
                case .sealedDoorway:     if y == side / 2, x > 0, x < side - 1 { add(.block, atTop: true) }
                case .sandSlump:         if rng.unit() < 0.5 { add(.looseSand, atTop: true) }
                default: break
                }

                grid.cells[idx].layers = layers
                grid.cells[idx].originalDepth = layers.count

                if grid.cells[idx].artifactIndex == nil, !finds.isEmpty, rng.unit() < Balance.minorFindChance {
                    var roll = rng.unit() * totalWeight
                    for f in finds {
                        roll -= f.weight
                        if roll <= 0 { grid.cells[idx].minorFindID = f.id; break }
                    }
                }
            }
        }
        return grid
    }
}
