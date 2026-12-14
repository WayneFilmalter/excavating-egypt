import SceneKit
import AppKit
import GameCore

/// Tiny models for everyday small finds, picked by keywords in the find's id and name.
enum MinorFindBuilder {
    typealias K = ArtKit

    enum Kind: CaseIterable {
        case sherd, bead, scarab, shabti, blade, amulet, ankh, coin, ring, lamp, arrow, seeds, pin, figurine, whorl, fragment, lump
    }

    static func kind(for spec: MinorFindSpec) -> Kind {
        let s = (spec.id + " " + spec.name).lowercased()
        func has(_ words: String...) -> Bool { words.contains { s.contains($0) } }
        if has("scarab", "beetle") { return .scarab }
        if has("shabti", "ushabti", "shawabti") { return .shabti }
        if has("ankh") { return .ankh }
        if has("amulet", "wedjat", "udjat", "eye of", "djed", "charm") { return .amulet }
        if has("bead", "necklace") { return .bead }
        if has("coin", "token") { return .coin }
        if has("ring", "seal", "signet") { return .ring }
        if has("lamp") { return .lamp }
        if has("arrow", "spear", "point") { return .arrow }
        if has("blade", "flint", "knife", "sickle", "chert") { return .blade }
        if has("seed", "grain", "bread", "date", "pit", "stone fruit") { return .seeds }
        if has("whorl", "spindle", "weight") { return .whorl }
        if has("needle", "pin", "kohl", "stick", "awl", "nail") { return .pin }
        if has("figurine", "figure", "doll", "statuette") { return .figurine }
        if has("papyrus", "linen", "textile", "fragment") { return .fragment }
        if has("sherd", "shard", "pot", "jar", "ostrac", "pottery", "vessel", "bowl") { return .sherd }
        return .lump
    }

    static func build(_ spec: MinorFindSpec) -> SCNNode {
        let n = SCNNode()
        let c = K.color(spec.colorHex)
        let shiny = K.isGoldish(c) || spec.name.lowercased().contains("faience")
        let m = K.mat(c, shiny: shiny)
        let dark = K.mat(K.shade(c, -0.4))
        let light = K.mat(K.shade(c, 0.3), shiny: shiny)
        var r = K.Rand(K.hash(spec.id))
        switch kind(for: spec) {
        case .sherd:
            var pts: [CGPoint] = []
            for i in 0..<6 {
                let a = CGFloat(i) / 6 * 2 * .pi
                pts.append(CGPoint(x: cos(a) * r.range(0.6, 1.0), y: sin(a) * r.range(0.5, 0.9)))
            }
            K.add(K.extrude(K.polygon(pts), depth: 0.18, chamfer: 0.04), m, to: n, euler: K.v(-.pi / 2, 0, 0))
            K.add(K.box(1.2, 0.02, 0.12), dark, to: n, at: K.v(0, 0.1, 0.1))
        case .bead:
            for i in 0..<3 {
                K.add(K.torus(0.22, 0.12, seg: 10), i == 1 ? light : m, to: n, at: K.v(CGFloat(i - 1) * 0.5, 0.12, 0), euler: K.v(0, 0, .pi / 2))
            }
            K.add(K.cyl(0.03, 1.6, seg: 5), dark, to: n, at: K.v(0, 0.12, 0), euler: K.v(0, 0, .pi / 2))
        case .scarab:
            K.add(K.sphere(0.5, seg: 10), m, to: n, at: K.v(0, 0.2, 0), scale: K.v(0.75, 0.45, 1))
            K.add(K.sphere(0.22, seg: 8), m, to: n, at: K.v(0, 0.16, 0.5), scale: K.v(1, 0.6, 0.7))
            K.add(K.box(0.02, 0.06, 0.7), dark, to: n, at: K.v(0, 0.42, -0.08))
            K.add(K.box(0.7, 0.06, 0.02), dark, to: n, at: K.v(0, 0.38, 0.22))
            K.add(K.box(0.75, 0.1, 1.0, chamfer: 0.05), dark, to: n, at: K.v(0, 0.04, 0))
        case .shabti, .figurine:
            K.add(K.capsule(0.2, 1.0), m, to: n, at: K.v(0, 0.5, 0), scale: K.v(1, 1, 0.7))
            K.add(K.sphere(0.17, seg: 8), m, to: n, at: K.v(0, 1.05, 0.02))
            K.add(K.box(0.36, 0.3, 0.22, chamfer: 0.05), dark, to: n, at: K.v(0, 1.0, -0.05))
            for i in 0..<3 { K.add(K.box(0.3, 0.03, 0.02), dark, to: n, at: K.v(0, 0.55 - CGFloat(i) * 0.12, 0.13)) }
        case .blade:
            let leaf = K.polygon([CGPoint(x: -0.9, y: 0), CGPoint(x: -0.3, y: 0.25), CGPoint(x: 0.5, y: 0.22),
                                  CGPoint(x: 1.0, y: 0), CGPoint(x: 0.5, y: -0.18), CGPoint(x: -0.3, y: -0.2)])
            K.add(K.extrude(leaf, depth: 0.08, chamfer: 0.02), m, to: n, euler: K.v(-.pi / 2, 0, 0))
            K.add(K.box(0.9, 0.03, 0.04), light, to: n, at: K.v(0, 0.045, 0))
        case .amulet:
            K.add(K.sphere(0.45, seg: 10), m, to: n, at: K.v(0, 0.12, 0), scale: K.v(1.2, 0.3, 0.8))
            K.add(K.sphere(0.14, seg: 8), dark, to: n, at: K.v(0, 0.24, 0), scale: K.v(1.4, 0.4, 1))
            K.add(K.box(0.08, 0.06, 0.45), dark, to: n, at: K.v(0.1, 0.22, -0.32), euler: K.v(0, 0.4, 0))
            K.add(K.torus(0.1, 0.04, seg: 8), m, to: n, at: K.v(-0.55, 0.12, 0), euler: K.v(0, 0, .pi / 2))
        case .ankh:
            K.add(K.torus(0.25, 0.08, seg: 12), m, to: n, at: K.v(0, 0.08, -0.45), scale: K.v(0.8, 1, 1.1))
            K.add(K.box(0.9, 0.16, 0.16), m, to: n, at: K.v(0, 0.08, -0.1))
            K.add(K.box(0.18, 0.16, 0.8), m, to: n, at: K.v(0, 0.08, 0.35))
        case .coin:
            K.add(K.cyl(0.5, 0.08, seg: 16), m, to: n, at: K.v(0, 0.04, 0))
            K.add(K.torus(0.46, 0.03, seg: 16), light, to: n, at: K.v(0, 0.08, 0))
            K.add(K.sphere(0.18, seg: 8), light, to: n, at: K.v(0, 0.08, 0), scale: K.v(1, 0.25, 1.2))
        case .ring:
            K.add(K.torus(0.4, 0.08, seg: 16), m, to: n, at: K.v(0, 0.08, 0))
            K.add(K.box(0.3, 0.14, 0.42, chamfer: 0.05), light, to: n, at: K.v(0, 0.12, 0.42))
        case .lamp:
            K.add(K.sphere(0.45, seg: 10), m, to: n, at: K.v(0, 0.18, 0), scale: K.v(1, 0.4, 1))
            K.add(K.cyl(0.12, 0.45, seg: 8), m, to: n, at: K.v(0, 0.16, 0.5), euler: K.v(.pi / 2, 0, 0))
            K.add(K.cyl(0.14, 0.04, seg: 10), dark, to: n, at: K.v(0, 0.36, 0))
        case .arrow:
            let head = K.polygon([CGPoint(x: 0, y: 1), CGPoint(x: 0.3, y: 0.1), CGPoint(x: 0.08, y: 0.2),
                                  CGPoint(x: 0.08, y: -0.3), CGPoint(x: -0.08, y: -0.3), CGPoint(x: -0.08, y: 0.2), CGPoint(x: -0.3, y: 0.1)])
            K.add(K.extrude(head, depth: 0.08, chamfer: 0.02), m, to: n, euler: K.v(-.pi / 2, 0, 0))
        case .seeds:
            for _ in 0..<7 {
                K.add(K.sphere(0.16, seg: 6), r.unit() < 0.5 ? m : light, to: n,
                      at: K.v(r.range(-0.4, 0.4), 0.1, r.range(-0.4, 0.4)), scale: K.v(1, 0.6, 1.6))
            }
        case .pin:
            K.add(K.cyl(0.05, 1.4, seg: 6), m, to: n, at: K.v(0, 0.05, 0), euler: K.v(.pi / 2, 0, 0))
            K.add(K.sphere(0.12, seg: 8), light, to: n, at: K.v(0, 0.08, -0.7))
        case .whorl:
            K.add(K.cyl(0.45, 0.16, seg: 14), m, to: n, at: K.v(0, 0.08, 0))
            K.add(K.cyl(0.08, 0.18, seg: 8), dark, to: n, at: K.v(0, 0.09, 0))
            K.add(K.torus(0.32, 0.025, seg: 14), dark, to: n, at: K.v(0, 0.165, 0))
        case .fragment:
            K.add(K.box(1.0, 0.04, 0.7), m, to: n, at: K.v(0, 0.02, 0), euler: K.v(0, 0.2, 0))
            for i in 0..<4 { K.add(K.box(0.6, 0.01, 0.04), dark, to: n, at: K.v(0, 0.045, -0.24 + CGFloat(i) * 0.15), euler: K.v(0, 0.2, 0)) }
        case .lump:
            K.add(K.sphere(0.5, seg: 8), m, to: n, at: K.v(0, 0.25, 0), scale: K.v(1, 0.6, 0.8))
            K.add(K.sphere(0.2, seg: 6), light, to: n, at: K.v(0.2, 0.45, 0.1))
        }
        return n
    }
}
