import SceneKit
import GameCore

/// Builds the cartoon 3D model for an artifact from its shape and colours. Used by the dig, the tent and the museum.
///
/// Models are made from SceneKit primitives and extruded outlines (see Scenes/Dig/Models/), so there are no
/// asset files. Everything is driven by `ArtifactSpec.shape/colorHex/accentHex` and the find's id/name.
enum ArtifactModelFactory {

    /// A model that fits inside a 1 x 1 x 1 box, standing on y = 0 and centred on x/z, facing +z.
    /// `lyingFlat` lays it on its back as found in the ground. `condition` (0.25...1) adds visible wear.
    static func node(for spec: ArtifactSpec, condition: Double = 1, lyingFlat: Bool = false) -> SCNNode {
        // Built once per (artifact, wear level, pose); callers get a cheap clone sharing geometry.
        let key = "\(spec.id)|\(spec.shape.rawValue)|\(spec.colorHex)|\(spec.accentHex)|\(ArtifactWear.bucket(condition))|\(lyingFlat)"
        if let cached = cache[key] { return cached.clone() }
        let made = build(spec, condition: condition, lyingFlat: lyingFlat)
        cache[key] = made
        return made.clone()
    }

    private static var cache: [String: SCNNode] = [:]
    private static var extents: [String: (min: SCNVector3, max: SCNVector3)] = [:]

    /// Measured size of the model returned by `node(for:)`, in that node's own space.
    static func extent(for spec: ArtifactSpec, lyingFlat: Bool) -> (min: SCNVector3, max: SCNVector3) {
        if extents["\(spec.id)|\(lyingFlat)"] == nil { _ = node(for: spec, lyingFlat: lyingFlat) }
        return extents["\(spec.id)|\(lyingFlat)"] ?? (SCNVector3(-0.5, 0, -0.5), SCNVector3(0.5, 1, 0.5))
    }
    private static var findCache: [String: SCNNode] = [:]

    private static func build(_ spec: ArtifactSpec, condition: Double, lyingFlat: Bool) -> SCNNode {
        let seed = ArtKit.hash(spec.id)
        let palette = ArtPalette(mainHex: spec.colorHex, accentHex: spec.accentHex)
        let content = ArtifactShapeBuilder.build(spec.shape, palette, seed: seed)
        ArtifactWear.apply(to: content, condition: condition, base: palette.main, seed: seed)
        // Measure and fit the primitives first: a freshly flattened geometry reports an empty bounding box.

        var rotation: SCNVector4?
        if lyingFlat {
            switch spec.shape {
            case .boat, .block:
                rotation = nil                                     // rests as it stands
            case .vessel, .statuette:
                rotation = SCNVector4(0, 0, 1, CGFloat.pi / 2)     // on its side
            default:
                rotation = SCNVector4(1, 0, 0, -CGFloat.pi / 2)    // on its back, face up
            }
        }
        let fittedTree = ArtKit.fitted(content, fit: 1, rotation: rotation)
        extents["\(spec.id)|\(lyingFlat)"] = ArtKit.bounds(of: fittedTree, in: fittedTree)
        let root = fittedTree.flattenedClone()
        root.name = "artifact:\(spec.id)"
        return root
    }

    /// A small find (sherd, bead, scarab...), fitting inside a 0.3 box, resting on y = 0.
    static func minorFindNode(for spec: MinorFindSpec) -> SCNNode {
        let key = "\(spec.id)|\(spec.name)|\(spec.colorHex)"
        if let cached = findCache[key] { return cached.clone() }
        let content = MinorFindBuilder.build(spec)
        let root = ArtKit.fitted(content, fit: 0.3).flattenedClone()
        root.name = "find:\(spec.id)"
        findCache[key] = root
        return root.clone()
    }
}

/// Visible damage: darkened, dirtier surfaces, pale chips knocked off corners and dark cracks.
enum ArtifactWear {
    private static var wornCache: [String: SCNMaterial] = [:]

    static func bucket(_ condition: Double) -> Int {
        condition >= 0.92 ? 0 : condition >= 0.75 ? 1 : condition >= 0.5 ? 2 : 3
    }

    static func apply(to root: SCNNode, condition: Double, base: NSColor, seed: UInt64) {
        let b = bucket(condition)
        guard b > 0 else { return }
        var r = ArtKit.Rand(seed &+ 77)
        let dirt = ArtKit.color(0x5E4C38)

        // Collect solid parts big enough to chip.
        var solids: [SCNNode] = []
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            if g is SCNBox || g is SCNShape {
                let (a, c) = g.boundingBox
                if (c.x - a.x) * (c.y - a.y) > 0.004 { solids.append(n) }
            }
        }

        // Darken every material.
        root.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            let copy = g.copy() as! SCNGeometry
            copy.materials = g.materials.map { worn($0, bucket: b, dirt: dirt) }
            n.geometry = copy
        }

        let chipMat = ArtKit.mat(ArtKit.mix(ArtKit.shade(base, 0.35), ArtKit.color(0xD8CCB4), 0.4))
        let crackMat = ArtKit.mat(ArtKit.color(0x1B140E))
        guard !solids.isEmpty else { return }

        // Chips at corners.
        for _ in 0..<(b * 3) {
            let n = solids[Int(r.unit() * CGFloat(solids.count)) % solids.count]
            let (a, c) = n.geometry!.boundingBox
            let size = min(c.x - a.x, c.y - a.y, max(c.z - a.z, 0.02)) * r.range(0.18, 0.32)
            let corner = SCNVector3(r.unit() < 0.5 ? a.x : c.x, r.range(a.y, c.y), r.unit() < 0.7 ? c.z : a.z)
            ArtKit.add(ArtKit.box(size, size, size), chipMat, to: n, at: corner,
                       euler: SCNVector3(r.range(0, 1.5), r.range(0, 1.5), r.range(0, 1.5)))
        }

        // Cracks across the broadest front face.
        if b >= 2, let big = solids.max(by: { area($0) < area($1) }) {
            let (a, c) = big.geometry!.boundingBox
            let w = c.x - a.x, h = c.y - a.y
            let thick = min(w, h) * 0.018
            for _ in 0..<(b - 1) {
                var p = SCNVector3(r.range(a.x + w * 0.1, c.x - w * 0.1), c.y - h * r.range(0.05, 0.3), c.z + 0.002)
                for _ in 0..<4 {
                    let q = SCNVector3(max(a.x, min(c.x, p.x + w * r.range(-0.18, 0.18))), max(a.y, p.y - h * r.range(0.08, 0.2)), p.z)
                    ArtKit.bar(from: p, to: q, radius: thick, crackMat, in: big, square: true)
                    p = q
                }
            }
        }
    }

    private static func area(_ n: SCNNode) -> CGFloat {
        guard let g = n.geometry else { return 0 }
        let (a, c) = g.boundingBox
        return (c.x - a.x) * (c.y - a.y)
    }

    private static func worn(_ m: SCNMaterial, bucket b: Int, dirt: NSColor) -> SCNMaterial {
        guard let c = m.diffuse.contents as? NSColor else { return m }
        let (r, g, bl, a) = ArtKit.rgba(c)
        let key = String(format: "%.3f-%.3f-%.3f-%.2f-%d-%d", r, g, bl, a, b, m.lightingModel == .blinn ? 1 : 0)
        if let w = wornCache[key] { return w }
        let w = m.copy() as! SCNMaterial
        w.diffuse.contents = ArtKit.mix(c, dirt, 0.13 * CGFloat(b))
        if m.lightingModel == .blinn { w.shininess = max(0.1, m.shininess - 0.1 * CGFloat(b)) }
        wornCache[key] = w
        return w
    }
}
