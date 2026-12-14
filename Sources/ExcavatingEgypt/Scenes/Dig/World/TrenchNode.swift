import SceneKit
import GameCore

/// The trench: one chunky slab per cell for the top layer (it shows damage), one merged mesh for every
/// layer beneath (cheap to draw), static colliders for the debris, the pit floor and the buried artifacts.
final class TrenchNode {
    let root = SCNNode()
    let layout: DigLayout

    private struct CellSnap: Equatable {
        var count = -1
        var materials: [Material] = []
        var damage = 0
        var hint = 0
    }

    private var snaps: [CellSnap]
    private var holders: [SCNNode] = []
    private var colliders: [SCNNode?]
    private let strata = SCNNode()
    private var artifactNodes: [Int: SCNNode] = [:]
    private var artifactWear: [Int: Int] = [:]
    private var liftRings: [Int: SCNNode] = [:]
    /// Artifacts currently being animated by a lift; sync leaves them alone.
    var heldArtifacts: Set<Int> = []

    private static var slabGeometry: [String: SCNGeometry] = [:]
    private static var crackGeometry: [Int: SCNGeometry] = [:]
    private static var colliderShapes: [Int: SCNPhysicsShape] = [:]

    init(grid: DigGrid) {
        layout = DigLayout(grid: grid)
        snaps = Array(repeating: CellSnap(), count: grid.cells.count)
        colliders = Array(repeating: nil, count: grid.cells.count)
        root.name = "trench"

        // Pit floor.
        let floorBox = SCNBox(width: CGFloat(layout.width) + 0.02, height: 0.6, length: CGFloat(layout.height) + 0.02, chamferRadius: 0)
        floorBox.firstMaterial = DigMaterials.floor
        let floor = SCNNode(geometry: floorBox)
        floor.position = SCNVector3(0, -0.3, 0)
        floor.physicsBody = Self.staticBody(SCNPhysicsShape(geometry: floorBox, options: nil), friction: 0.9)
        root.addChildNode(floor)

        strata.castsShadow = true
        root.addChildNode(strata)
        for y in 0..<layout.height {
            for x in 0..<layout.width {
                let h = SCNNode()
                let c = layout.center(x, y)
                h.position = SCNVector3(c.x, 0, c.z)
                root.addChildNode(h)
                holders.append(h)
            }
        }
    }

    static func staticBody(_ shape: SCNPhysicsShape, friction: CGFloat = 0.8) -> SCNPhysicsBody {
        let b = SCNPhysicsBody(type: .static, shape: shape)
        b.friction = friction
        b.restitution = 0.1
        b.rollingFriction = 0.2
        return b
    }

    // MARK: Queries

    func surfaceY(_ x: Int, _ y: Int, in grid: DigGrid) -> CGFloat {
        guard grid.inBounds(x, y) else { return layout.groundY }
        return layout.surfaceY(layers: grid.cell(x, y).layers.count)
    }

    func slabNode(_ x: Int, _ y: Int) -> SCNNode? {
        let i = y * layout.width + x
        guard holders.indices.contains(i) else { return nil }
        return holders[i].childNode(withName: "slab", recursively: false)
    }

    func artifactNode(_ i: Int) -> SCNNode? { artifactNodes[i] }

    /// Removes the artifact node from the trench so a lift animation can own it.
    func detachArtifact(_ i: Int) -> SCNNode? {
        heldArtifacts.insert(i)
        liftRings[i]?.removeFromParentNode()
        liftRings[i] = nil
        return artifactNodes[i]
    }

    /// Drop our handle on an artifact node (it was lifted or is being rebuilt) so the next sync recreates it if needed.
    func forgetArtifact(_ i: Int) {
        heldArtifacts.remove(i)
        if let n = artifactNodes[i], n.parent === root { n.removeFromParentNode() }
        artifactNodes[i] = nil
        artifactWear[i] = nil
    }

    // MARK: Sync

    /// What changed since the last sync, so the director can add effects for strikes it did not make.
    struct Changes {
        var damaged: [(x: Int, y: Int, material: Material)] = []
        var grew: [(x: Int, y: Int)] = []
        var any = false
    }

    @discardableResult
    func sync(grid: DigGrid, hintRadius: Int, hintWindow: Int, liftable: Set<Int>) -> Changes {
        var ch = Changes()
        guard grid.width == layout.width, grid.height == layout.height else { return ch }
        var strataDirty = false
        for y in 0..<layout.height {
            for x in 0..<layout.width {
                let i = y * layout.width + x
                let cell = grid.cells[i]
                var s = CellSnap()
                s.count = cell.layers.count
                s.materials = cell.layers.map(\.material)
                if let top = cell.top {
                    let frac = top.maxHP > 0 ? top.hp / top.maxHP : 1
                    s.damage = Int(((1 - frac) * 10).rounded(.down))
                }
                s.hint = grid.hintLevel(x, y, radius: hintRadius, depthWindow: hintWindow)
                let old = snaps[i]
                if s == old { continue }
                ch.any = true
                if old.count >= 0 {
                    if s.count == old.count, s.damage > old.damage, let m = cell.top?.material { ch.damaged.append((x, y, m)) }
                    if s.count > old.count { ch.grew.append((x, y)) }
                }
                if s.count != old.count || s.materials != old.materials { strataDirty = true; rebuildCollider(i, layers: s.count) }
                rebuildSlab(i, cell: cell, snap: s, materialChanged: s.count != old.count || s.materials.first != old.materials.first || s.hint != old.hint)
                snaps[i] = s
            }
        }
        if strataDirty { rebuildStrata(grid) }
        syncArtifacts(grid, liftable: liftable)
        return ch
    }

    private func rebuildCollider(_ i: Int, layers: Int) {
        colliders[i]?.removeFromParentNode()
        colliders[i] = nil
        guard layers > 0 else { return }
        let h = layout.surfaceY(layers: layers)
        let shape: SCNPhysicsShape
        if let s = Self.colliderShapes[layers] { shape = s } else {
            shape = SCNPhysicsShape(geometry: SCNBox(width: 1, height: h, length: 1, chamferRadius: 0), options: nil)
            Self.colliderShapes[layers] = shape
        }
        let n = SCNNode()
        n.position = SCNVector3(0, h / 2, 0)
        n.physicsBody = Self.staticBody(shape)
        holders[i].addChildNode(n)
        colliders[i] = n
    }

    private static func slab(_ m: Material, hint: Int) -> SCNGeometry {
        let key = "\(m.rawValue)-\(hint)"
        if let g = slabGeometry[key] { return g }
        let feel = MaterialFeel.of(m)
        let w: CGFloat = m == .block ? 0.98 : 0.95
        let b = SCNBox(width: w, height: DigLayout.layerHeight, length: w, chamferRadius: feel.chamfer)
        b.chamferSegmentCount = m.isLoose ? 3 : 1
        let side = DigMaterials.side(m), top = DigMaterials.top(m, hint: hint)
        b.materials = [side, side, side, side, top, side]
        slabGeometry[key] = b
        return b
    }

    private static func crack(_ stage: Int) -> SCNGeometry {
        if let g = crackGeometry[stage] { return g }
        let p = SCNPlane(width: 0.9, height: 0.9)
        p.firstMaterial = DigMaterials.crack(stage)
        crackGeometry[stage] = p
        return p
    }

    private func rebuildSlab(_ i: Int, cell: DigCell, snap s: CellSnap, materialChanged: Bool) {
        let holder = holders[i]
        guard let top = cell.top else {
            holder.childNode(withName: "slabHolder", recursively: false)?.removeFromParentNode()
            return
        }
        let T = DigLayout.layerHeight
        var sh = holder.childNode(withName: "slabHolder", recursively: false)
        if sh == nil {
            let n = SCNNode(); n.name = "slabHolder"; holder.addChildNode(n); sh = n
        }
        guard let slabHolder = sh else { return }
        slabHolder.position = SCNVector3(0, CGFloat(s.count - 1) * T, 0)
        var slab = slabHolder.childNode(withName: "slab", recursively: false)
        if slab == nil || materialChanged {
            slab?.removeFromParentNode()
            let n = SCNNode(geometry: Self.slab(top.material, hint: s.hint))
            n.name = "slab"
            slabHolder.addChildNode(n)
            slab = n
        }
        guard let slabNode = slab else { return }
        let frac = CGFloat(max(0, min(1, top.maxHP > 0 ? top.hp / top.maxHP : 1)))
        let sy = 0.55 + 0.45 * frac
        let sxz = top.material.isLoose ? 0.86 + 0.14 * frac : 0.93 + 0.07 * frac
        slabNode.scale = SCNVector3(sxz, sy, sxz)
        slabNode.position = SCNVector3(0, T * sy / 2, 0)

        slabNode.childNode(withName: "crack", recursively: false)?.removeFromParentNode()
        let stage = top.material.isLoose ? 0 : (frac < 0.4 ? 2 : (frac < 0.75 ? 1 : 0))
        if stage > 0 {
            let c = SCNNode(geometry: Self.crack(stage))
            c.name = "crack"
            c.eulerAngles = SCNVector3(-CGFloat.pi / 2, CGFloat(i % 4) * .pi / 2, 0)
            c.position = SCNVector3(0, T / 2 + 0.004, 0)
            c.castsShadow = false
            slabNode.addChildNode(c)
        }
    }

    /// The pit's buried columns as one mesh, one element per material, hidden faces skipped.
    private func rebuildStrata(_ grid: DigGrid) {
        struct Bucket { var idx: [Int32] = [] }
        var verts: [SCNVector3] = [], norms: [SCNVector3] = [], uvs: [CGPoint] = []
        var buckets: [String: Bucket] = [:]
        var mats: [String: SCNMaterial] = [:]
        let T = DigLayout.layerHeight
        let W = layout.width, H = layout.height

        func quad(_ key: String, _ mat: SCNMaterial, _ a: SCNVector3, _ b: SCNVector3, _ c: SCNVector3, _ d: SCNVector3, _ n: SCNVector3) {
            let base = Int32(verts.count)
            verts += [a, b, c, d]
            norms += [n, n, n, n]
            uvs += [CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 1), CGPoint(x: 1, y: 0), CGPoint(x: 0, y: 0)]
            buckets[key, default: Bucket()].idx += [base, base + 1, base + 2, base, base + 2, base + 3]
            mats[key] = mat
        }
        func count(_ x: Int, _ y: Int) -> Int { grid.inBounds(x, y) ? grid.cell(x, y).layers.count : Int.max }

        for y in 0..<H {
            for x in 0..<W {
                let cell = grid.cell(x, y)
                let n = cell.layers.count
                guard n >= 2 else { continue }
                let c = layout.center(x, y)
                let x0 = c.x - 0.5, x1 = c.x + 0.5, z0 = c.z - 0.5, z1 = c.z + 0.5
                for li in 1..<n {
                    let k = n - 1 - li
                    let m = cell.layers[li].material
                    let y0 = CGFloat(k) * T, y1 = CGFloat(k + 1) * T
                    let sideKey = "s-\(m.rawValue)", side = DigMaterials.side(m)
                    if count(x + 1, y) <= k {
                        quad(sideKey, side, SCNVector3(x1, y0, z1), SCNVector3(x1, y0, z0), SCNVector3(x1, y1, z0), SCNVector3(x1, y1, z1), SCNVector3(1, 0, 0))
                    }
                    if count(x - 1, y) <= k {
                        quad(sideKey, side, SCNVector3(x0, y0, z0), SCNVector3(x0, y0, z1), SCNVector3(x0, y1, z1), SCNVector3(x0, y1, z0), SCNVector3(-1, 0, 0))
                    }
                    if count(x, y + 1) <= k {
                        quad(sideKey, side, SCNVector3(x0, y0, z1), SCNVector3(x1, y0, z1), SCNVector3(x1, y1, z1), SCNVector3(x0, y1, z1), SCNVector3(0, 0, 1))
                    }
                    if count(x, y - 1) <= k {
                        quad(sideKey, side, SCNVector3(x1, y0, z0), SCNVector3(x0, y0, z0), SCNVector3(x0, y1, z0), SCNVector3(x1, y1, z0), SCNVector3(0, 0, -1))
                    }
                    if li == 1 {
                        quad("t-\(m.rawValue)", DigMaterials.top(m, hint: 0),
                             SCNVector3(x0, y1, z1), SCNVector3(x1, y1, z1), SCNVector3(x1, y1, z0), SCNVector3(x0, y1, z0), SCNVector3(0, 1, 0))
                    }
                }
            }
        }
        guard !verts.isEmpty else { strata.geometry = nil; return }
        let keys = buckets.keys.sorted()
        let elements = keys.map { SCNGeometryElement(indices: buckets[$0]!.idx, primitiveType: .triangles) }
        let g = SCNGeometry(sources: [SCNGeometrySource(vertices: verts), SCNGeometrySource(normals: norms),
                                      SCNGeometrySource(textureCoordinates: uvs)], elements: elements)
        g.materials = keys.map { mats[$0]! }
        strata.geometry = g
    }

    // MARK: Artifacts

    private func syncArtifacts(_ grid: DigGrid, liftable: Set<Int>) {
        for (i, a) in grid.artifacts.enumerated() {
            if heldArtifacts.contains(i) { continue }
            if a.lifted {
                artifactNodes[i]?.removeFromParentNode(); artifactNodes[i] = nil
                liftRings[i]?.removeFromParentNode(); liftRings[i] = nil
                continue
            }
            guard let spec = Content.artifact(a.specID) else { continue }
            let wear = ArtifactWear.bucket(a.condition)
            if artifactNodes[i] == nil || artifactWear[i] != wear {
                artifactNodes[i]?.removeFromParentNode()
                let n = placedArtifact(spec, a)
                root.addChildNode(n)
                artifactNodes[i] = n
                artifactWear[i] = wear
            }
            if liftable.contains(i) {
                if liftRings[i] == nil {
                    let ring = liftRing(a)
                    root.addChildNode(ring)
                    liftRings[i] = ring
                }
            } else {
                liftRings[i]?.removeFromParentNode(); liftRings[i] = nil
            }
        }
    }

    func footprintCenter(_ a: BuriedArtifact) -> SCNVector3 {
        let c0 = layout.center(a.x, a.y), c1 = layout.center(a.x + a.w - 1, a.y + a.h - 1)
        return SCNVector3((c0.x + c1.x) / 2, 0, (c0.z + c1.z) / 2)
    }

    private func placedArtifact(_ spec: ArtifactSpec, _ a: BuriedArtifact) -> SCNNode {
        let model = ArtifactModelFactory.node(for: spec, condition: a.condition, lyingFlat: true)
        let (mn, mx) = ArtifactModelFactory.extent(for: spec, lyingFlat: true)
        let ex = max(mx.x - mn.x, 0.01), ey = max(mx.y - mn.y, 0.01), ez = max(mx.z - mn.z, 0.01)
        let long = CGFloat(max(a.w, a.h)) * 0.86, short = CGFloat(min(a.w, a.h)) * 0.86
        let s = min(long / max(ex, ez), short / min(ex, ez))
        let sy = min(s, 0.34 / ey)
        let holder = SCNNode()
        holder.name = "artifactHolder"
        // Model's long axis lies along z when ez >= ex; turn it to match the footprint.
        let modelLongZ = ez >= ex
        let footprintLongZ = a.h >= a.w
        if modelLongZ != footprintLongZ { model.eulerAngles.y = .pi / 2 }
        model.scale = SCNVector3(s, sy, s)
        holder.addChildNode(model)
        let p = footprintCenter(a)
        // Sink it so only the top sits proud of the pit floor.
        let top: CGFloat = 0.17
        holder.position = SCNVector3(p.x, top - ey * sy, p.z)
        holder.enumerateHierarchy { n, _ in n.castsShadow = true }
        return holder
    }

    private func liftRing(_ a: BuriedArtifact) -> SCNNode {
        let p = footprintCenter(a)
        let ring = SCNNode()
        let w = CGFloat(a.w) - 0.08, l = CGFloat(a.h) - 0.08
        let m = DigMaterials.flat(0xFFD45A, unlit: true)
        for (dx, dz, bw, bl) in [(0, l / 2, w, 0.06), (0, -l / 2, w, 0.06), (w / 2, 0, 0.06, l), (-w / 2, 0, 0.06, l)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let b = SCNBox(width: bw, height: 0.04, length: bl, chamferRadius: 0.01)
            b.firstMaterial = m
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(dx, 0, dz)
            n.castsShadow = false
            ring.addChildNode(n)
        }
        ring.position = SCNVector3(p.x, 0.04, p.z)
        let up = SCNAction.moveBy(x: 0, y: 0.08, z: 0, duration: 0.6)
        up.timingMode = .easeInEaseOut
        ring.runAction(.repeatForever(.sequence([up, up.reversed()])))
        return ring
    }

    /// Quick squash on the struck slab.
    func pulse(_ x: Int, _ y: Int, strength: CGFloat) {
        let i = y * layout.width + x
        guard holders.indices.contains(i), let sh = holders[i].childNode(withName: "slabHolder", recursively: false) else { return }
        sh.removeAction(forKey: "pulse")
        sh.scale = SCNVector3(1, 1, 1)
        let k = 1 - 0.18 * strength
        let down = SCNAction.customAction(duration: 0.05) { n, t in
            let f = 1 - (1 - k) * (t / 0.05); n.scale = SCNVector3(1 + (1 - f) * 0.4, f, 1 + (1 - f) * 0.4)
        }
        let back = SCNAction.customAction(duration: 0.12) { n, t in
            let f = k + (1 - k) * (t / 0.12); n.scale = SCNVector3(1 + (1 - f) * 0.4, f, 1 + (1 - f) * 0.4)
        }
        sh.runAction(.sequence([down, back]), forKey: "pulse")
    }
}
