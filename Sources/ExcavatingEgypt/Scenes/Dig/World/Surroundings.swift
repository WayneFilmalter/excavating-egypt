import SceneKit
import GameCore

/// Everything around the trench: ground, sky, the one shadow-casting sun, terrain dressing, the tent and the spoil heap.
final class Surroundings {
    static let tentCategory = 1 << 3

    let root = SCNNode()
    let tent: SCNNode
    let spoil: SCNNode
    let sun = SCNNode()
    private let layout: DigLayout
    private let terrain: Terrain
    private var spoilScale: CGFloat = -1

    typealias K = ArtKit

    struct Look {
        let skyTop: UInt32, horizon: UInt32, ground: Material, groundTint: UInt32?
        let sunColor: UInt32, ambient: UInt32, fog: CGFloat
    }

    static func look(_ t: Terrain) -> Look {
        switch t {
        case .seabed:
            return Look(skyTop: 0x0B3A4F, horizon: 0x2B8C8C, ground: .silt, groundTint: 0x7FB8B0, sunColor: 0xBFEFEA, ambient: 0x3F6F75, fog: 0.6)
        case .delta, .riverbank:
            return Look(skyTop: 0x4F95D6, horizon: 0xDCEBEE, ground: .silt, groundTint: nil, sunColor: 0xFFF1DA, ambient: 0x6F6A62, fog: 1)
        case .harbour:
            return Look(skyTop: 0x4A8FD8, horizon: 0xE2EEF2, ground: .packedSand, groundTint: nil, sunColor: 0xFFF1DA, ambient: 0x6F6A64, fog: 1)
        case .village, .rubbishMound:
            return Look(skyTop: 0x5A9BDB, horizon: 0xF3E2C0, ground: .packedSand, groundTint: nil, sunColor: 0xFFEBCB, ambient: 0x726656, fog: 1)
        default:
            return Look(skyTop: 0x4F93DA, horizon: 0xF6DFB0, ground: .looseSand, groundTint: nil, sunColor: 0xFFEACB, ambient: 0x746652, fog: 1)
        }
    }

    init(site: SiteSpec, layout: DigLayout, recipeTop: Material, scene: SCNScene) {
        self.layout = layout
        self.terrain = site.terrain
        let look = Self.look(site.terrain)

        scene.background.contents = DigTextures.sky(top: look.skyTop, horizon: look.horizon)
        scene.fogColor = ArtKit.color(look.horizon)
        scene.fogStartDistance = 22 * look.fog
        scene.fogEndDistance = 70 * look.fog
        scene.fogDensityExponent = 1

        // Lights: one warm sun with shadows, one soft ambient fill.
        let sunLight = SCNLight()
        sunLight.type = .directional
        sunLight.color = ArtKit.color(look.sunColor)
        sunLight.intensity = 1000
        sunLight.castsShadow = true
        sunLight.shadowMapSize = CGSize(width: 4096, height: 4096)
        sunLight.shadowSampleCount = 4
        sunLight.shadowRadius = 2
        sunLight.shadowColor = NSColor(white: 0, alpha: 0.45)
        sunLight.shadowMode = .forward
        sunLight.automaticallyAdjustsShadowProjection = false
        // The shadow volume must cover all the ground in view: anything outside it renders unlit.
        sunLight.orthographicScale = 70
        sunLight.zNear = 1
        sunLight.zFar = 220
        sunLight.shadowBias = 2
        sun.light = sunLight
        sun.position = SCNVector3(-42, 78, 54)
        sun.look(at: SCNVector3(2, 0, -1))
        root.addChildNode(sun)

        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light!.type = .ambient
        amb.light!.color = ArtKit.color(look.ambient)
        root.addChildNode(amb)

        tent = Self.makeTent()
        spoil = SCNNode()

        let r = layout.radius
        tent.position = SCNVector3(layout.halfW + 3.4, layout.groundY, -layout.halfH * 0.35)
        tent.eulerAngles.y = -.pi / 2 + 0.25
        root.addChildNode(tent)

        let heapGeo = K.sphere(1, seg: 12)
        heapGeo.firstMaterial = DigMaterials.top(recipeTop == .silt ? .silt : .packedSand, hint: 0)
        spoil.geometry = heapGeo
        spoil.position = SCNVector3(-(layout.halfW + 2.8), layout.groundY, layout.halfH * 0.25)
        spoil.scale = SCNVector3(0.01, 0.01, 0.01)
        root.addChildNode(spoil)

        buildGround(look)
        let dressing = SCNNode()
        buildDressing(site, into: dressing, r: r)
        let flat = dressing.flattenedClone()
        flat.castsShadow = false
        root.addChildNode(flat)

        if site.terrain == .seabed { addCaustics() }
    }

    // MARK: Ground

    private func buildGround(_ look: Look) {
        let E: CGFloat = 70
        let W = CGFloat(layout.width), H = CGFloat(layout.height)
        let G = layout.groundY
        let depth = G + 1
        let groundImg = DigTextures.material(look.ground, side: false)
        let wallImg = DigTextures.material(look.ground == .looseSand ? .packedSand : look.ground, side: true)
        let layers = max(1, (G / DigLayout.layerHeight).rounded())

        func material(_ img: CGImage?, sx: CGFloat, sy: CGFloat, tint: UInt32?) -> SCNMaterial {
            let m = SCNMaterial()
            m.diffuse.contents = img
            m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
            m.diffuse.mipFilter = .linear
            m.diffuse.contentsTransform = SCNMatrix4MakeScale(sx, sy, 1)
            m.lightingModel = .lambert
            if let t = tint { m.multiply.contents = ArtKit.color(t) }
            return m
        }

        let pieces: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0, -(H / 2 + E / 2), W + 2 * E, E),     // far
            (0, H / 2 + E / 2, W + 2 * E, E),        // near
            (-(W / 2 + E / 2), 0, E, H),             // left
            (W / 2 + E / 2, 0, E, H),                // right
        ]
        for (cx, cz, w, l) in pieces {
            let box = SCNBox(width: w, height: depth, length: l, chamferRadius: 0)
            let top = material(groundImg, sx: w / 1.6, sy: l / 1.6, tint: look.groundTint)
            let wx = material(wallImg, sx: w, sy: layers, tint: look.groundTint)
            let wz = material(wallImg, sx: l, sy: layers, tint: look.groundTint)
            box.materials = [wx, wz, wx, wz, top, wx]
            let n = SCNNode(geometry: box)
            n.position = SCNVector3(cx, G - depth / 2, cz)
            n.physicsBody = TrenchNode.staticBody(SCNPhysicsShape(geometry: box, options: nil))
            root.addChildNode(n)
        }
    }

    // MARK: Spoil heap

    func setSpoil(layersCleared: Int, animated: Bool) {
        let f = min(1, 0.12 + sqrt(Double(layersCleared)) * 0.055)
        let s = CGFloat(f) * 2.4
        guard abs(s - spoilScale) > 0.01 else { return }
        spoilScale = s
        let target = SCNVector3(s, s * 0.42, s * 0.85)
        if animated {
            spoil.runAction(.customAction(duration: 0.4) { [start = spoil.scale] n, t in
                let k = t / 0.4
                n.scale = SCNVector3(start.x + (target.x - start.x) * k, start.y + (target.y - start.y) * k, start.z + (target.z - start.z) * k)
            })
        } else {
            spoil.scale = target
        }
    }

    var spoilTop: SCNVector3 {
        SCNVector3(spoil.position.x, spoil.position.y + spoil.scale.y * 0.9, spoil.position.z)
    }

    // MARK: Tent

    static func makeTent() -> SCNNode {
        let tent = SCNNode()
        tent.name = "tent"
        let canvas = DigMaterials.textured("canvas", DigTextures.canvas())
        let wood = DigMaterials.flat(0x7A5230)
        let tri = K.polygon([CGPoint(x: -1.3, y: 0), CGPoint(x: 1.3, y: 0), CGPoint(x: 0, y: 1.7)])
        K.add(K.extrude(tri, depth: 2.4, chamfer: 0.05), canvas, to: tent, euler: K.v(0, 0, 0))
        let door = K.polygon([CGPoint(x: -0.45, y: 0), CGPoint(x: 0.45, y: 0), CGPoint(x: 0, y: 1.1)])
        K.add(K.extrude(door, depth: 0.02), DigMaterials.flat(0x3A2A1C), to: tent, at: K.v(0, 0.0, 1.21))
        let flap = K.polygon([CGPoint(x: 0, y: 0), CGPoint(x: 0.55, y: 0), CGPoint(x: 0, y: 1.1)])
        K.add(K.extrude(flap, depth: 0.03), canvas, to: tent, at: K.v(0.05, 0, 1.25), euler: K.v(0, -0.5, 0))
        K.add(K.cyl(0.04, 2.1, seg: 6), wood, to: tent, at: K.v(0, 1.0, 1.25))
        K.add(K.cyl(0.04, 2.1, seg: 6), wood, to: tent, at: K.v(0, 1.0, -1.25))
        K.add(K.cyl(0.03, 2.6, seg: 6), wood, to: tent, at: K.v(0, 1.72, 0), euler: K.v(.pi / 2, 0, 0))
        // Pennant.
        K.add(K.cyl(0.02, 0.7, seg: 5), wood, to: tent, at: K.v(0, 2.3, 1.25))
        let flag = K.polygon([CGPoint(x: 0, y: 0), CGPoint(x: 0.5, y: 0.12), CGPoint(x: 0, y: 0.25)])
        K.add(K.extrude(flag, depth: 0.02), DigMaterials.flat(0x1F4E8C), to: tent, at: K.v(0.02, 2.4, 1.25))
        // Guy ropes and pegs.
        let rope = DigMaterials.flat(0xCDBB95)
        for (a, b) in [(K.v(-1.2, 0.2, 1.1), K.v(-2.0, 0, 1.8)), (K.v(1.2, 0.2, 1.1), K.v(2.0, 0, 1.8)),
                       (K.v(-1.2, 0.2, -1.1), K.v(-2.0, 0, -1.8)), (K.v(1.2, 0.2, -1.1), K.v(2.0, 0, -1.8))] {
            ArtKit.bar(from: a, to: b, radius: 0.015, rope, in: tent)
        }
        // Crates and a table outside.
        let crate = DigMaterials.flat(0xA47A48)
        K.add(K.box(0.6, 0.45, 0.5, chamfer: 0.03), crate, to: tent, at: K.v(1.0, 0.225, 1.8))
        K.add(K.box(0.45, 0.35, 0.4, chamfer: 0.03), crate, to: tent, at: K.v(1.05, 0.62, 1.8), euler: K.v(0, 0.4, 0))
        K.add(K.box(0.9, 0.05, 0.6), wood, to: tent, at: K.v(-1.2, 0.7, 1.9))
        for (x, z) in [(-1.55, 1.7), (-0.85, 1.7), (-1.55, 2.1), (-0.85, 2.1)] as [(CGFloat, CGFloat)] {
            K.add(K.cyl(0.03, 0.7, seg: 5), wood, to: tent, at: K.v(x, 0.35, z))
        }
        K.add(K.cyl(0.12, 0.2, seg: 8), DigMaterials.flat(0x2AA7A0), to: tent, at: K.v(-1.3, 0.82, 1.9))
        K.add(K.box(0.3, 0.02, 0.22), DigMaterials.flat(0xF3E6C4), to: tent, at: K.v(-1.0, 0.74, 1.9), euler: K.v(0, 0.3, 0))
        tent.enumerateHierarchy { n, _ in n.categoryBitMask = tentCategory | 1 }
        return tent
    }

    // MARK: Terrain dressing

    private func buildDressing(_ site: SiteSpec, into n: SCNNode, r: CGFloat) {
        var rng = ArtKit.Rand(ArtKit.hash(site.id))
        let G = layout.groundY
        let sand = DigMaterials.top(.looseSand, hint: 0)
        let stone = DigMaterials.flat(0xD8C49A)
        let rock = DigMaterials.flat(0xC0925E)
        let brick = DigMaterials.textured("brick-repeat", DigTextures.brick(), repeat: 2)
        let green = DigMaterials.flat(0x5E8F3A)
        let trunkMat = DigMaterials.flat(0x8A6440)
        let water = ArtKit.mat(ArtKit.color(0x3C86B0, alpha: 0.92), shiny: true)

        func ring(_ minR: CGFloat, _ maxR: CGFloat, avoidTent: Bool = true) -> (CGFloat, CGFloat) {
            for _ in 0..<20 {
                let a = rng.range(0, 2 * .pi), d = rng.range(minR, maxR)
                let x = cos(a) * d, z = sin(a) * d
                if avoidTent, x > layout.halfW + 1, x < layout.halfW + 6, abs(z + layout.halfH * 0.35) < 3.5 { continue }
                if x < -(layout.halfW + 1), x > -(layout.halfW + 5.5), abs(z - layout.halfH * 0.25) < 3 { continue }
                return (x, z)
            }
            return (0, -maxR)
        }
        func dune(_ x: CGFloat, _ z: CGFloat, _ s: CGFloat) {
            K.add(K.sphere(1, seg: 9), sand, to: n, at: K.v(x, G - s * 0.05, z), euler: K.v(0, rng.range(0, 3), 0), scale: K.v(s, s * 0.22, s * 0.6))
        }
        func pyramid(_ x: CGFloat, _ z: CGFloat, _ s: CGFloat) {
            let p = SCNPyramid(width: s, height: s * 0.64, length: s)
            K.add(p, stone, to: n, at: K.v(x, G, z), euler: K.v(0, rng.range(0, 1.5), 0))
        }
        func wall(_ x: CGFloat, _ z: CGFloat, _ len: CGFloat, _ rot: CGFloat) {
            let h = rng.range(0.6, 1.6)
            K.add(K.box(len, h, 0.5), brick, to: n, at: K.v(x, G + h / 2, z), euler: K.v(0, rot, 0))
            K.add(K.box(len * 0.4, h * 0.5, 0.5), brick, to: n, at: K.v(x + cos(rot) * len * 0.3, G + h + h * 0.2, z - sin(rot) * len * 0.3), euler: K.v(0, rot, 0))
        }
        func column(_ x: CGFloat, _ z: CGFloat, _ h: CGFloat) {
            K.add(K.cyl(0.42, h, seg: 10), stone, to: n, at: K.v(x, G + h / 2, z))
            K.add(K.cone(0.7, 0.42, 0.6, seg: 10), stone, to: n, at: K.v(x, G + h + 0.3, z))
            K.add(K.box(1.3, 0.25, 1.3), stone, to: n, at: K.v(x, G + h + 0.72, z))
            for i in 0..<3 { K.add(K.cyl(0.44, 0.06, seg: 10), DigMaterials.flat(0xB39B70), to: n, at: K.v(x, G + 0.6 + CGFloat(i) * 0.9, z)) }
        }
        func palm(_ x: CGFloat, _ z: CGFloat, _ h: CGFloat) {
            let lean = rng.range(-0.15, 0.15)
            for i in 0..<4 {
                let y = G + CGFloat(i) * h / 4 + h / 8
                K.add(K.cone(0.11, 0.15, h / 4 + 0.05, seg: 6), trunkMat, to: n, at: K.v(x + lean * CGFloat(i), y, z))
            }
            let top = K.v(x + lean * 4, G + h, z)
            for k in 0..<7 {
                let a = CGFloat(k) / 7 * 2 * .pi
                K.add(K.box(0.28, 0.03, 1.5), green, to: n, at: K.add(top, K.v(cos(a) * 0.6, -0.2, sin(a) * 0.6)),
                      euler: K.v(0.45, -a + .pi / 2, 0))
            }
            K.add(K.sphere(0.2, seg: 6), DigMaterials.flat(0x7A4A20), to: n, at: top)
        }
        func rockPile(_ x: CGFloat, _ z: CGFloat, _ s: CGFloat, _ m: SCNMaterial) {
            for _ in 0..<3 {
                let w = s * rng.range(0.6, 1.2), h = s * rng.range(0.8, 2.2)
                K.add(K.box(w, h, s * rng.range(0.6, 1.2), chamfer: 0.08), m, to: n,
                      at: K.v(x + rng.range(-s, s), G + h / 2 - 0.1, z + rng.range(-s, s)), euler: K.v(rng.range(-0.2, 0.2), rng.range(0, 3), rng.range(-0.2, 0.2)))
            }
        }
        func waterSide() {
            K.add(K.box(80, 0.1, 22), water, to: n, at: K.v(0, G - 0.3, -(r + 18)))
        }

        switch site.terrain {
        case .desertSand:
            for _ in 0..<12 { let p = ring(r + 4, 24); dune(p.0, p.1, rng.range(3, 7)) }
            pyramid(-14, -26, 12)
        case .necropolis:
            for _ in 0..<6 { let p = ring(r + 4, 22); dune(p.0, p.1, rng.range(3, 6)) }
            for _ in 0..<5 {
                let p = ring(r + 4, 16)
                let w = rng.range(2, 3.5)
                K.add(K.box(w, 1.2, w * 0.6, chamfer: 0.05), stone, to: n, at: K.v(p.0, G + 0.6, p.1), euler: K.v(0, rng.range(0, 3), 0))
            }
            pyramid(10, -28, 14)
            pyramid(-12, -32, 9)
        case .cliffTomb:
            for i in 0..<9 {
                let x = -20 + CGFloat(i) * 5 + rng.range(-1, 1)
                let h = rng.range(6, 11)
                K.add(K.box(rng.range(5, 7), h, rng.range(3, 5), chamfer: 0.3), rock, to: n, at: K.v(x, G + h / 2, -(r + 6) - rng.range(0, 3)), euler: K.v(0, rng.range(-0.3, 0.3), 0))
            }
            for i in 0..<3 {
                K.add(K.box(0.9, 1.4, 0.2), DigMaterials.flat(0x2A1C12), to: n, at: K.v(-6 + CGFloat(i) * 6, G + 0.7, -(r + 3.9)))
            }
            for _ in 0..<5 { let p = ring(r + 3, 14); rockPile(p.0, p.1, rng.range(0.4, 0.8), rock) }
        case .temple:
            for i in 0..<6 { column(-8 + CGFloat(i) * 3.2, -(r + 4), rng.range(4, 5.5)) }
            for i in 0..<3 { column(-(r + 4), -3 + CGFloat(i) * 3.2, rng.range(2, 4.5)) }
            K.add(K.box(10, 7, 2.5), stone, to: n, at: K.v(6, G + 3.5, -(r + 12)), euler: K.v(0, 0.05, 0))
            K.add(K.box(10, 7, 2.5), stone, to: n, at: K.v(-6, G + 3.5, -(r + 12)), euler: K.v(0, -0.05, 0))
            for _ in 0..<3 { let p = ring(r + 2, 9); K.add(K.cyl(0.42, 0.8, seg: 10), stone, to: n, at: K.v(p.0, G + 0.42, p.1), euler: K.v(.pi / 2, rng.range(0, 3), 0)) }
        case .village:
            for _ in 0..<10 { let p = ring(r + 2.5, 15); wall(p.0, p.1, rng.range(2, 5), rng.range(0, 3)) }
            for _ in 0..<3 { let p = ring(r + 6, 18); palm(p.0, p.1, rng.range(4, 6)) }
        case .delta, .riverbank:
            waterSide()
            for _ in 0..<9 { let p = ring(r + 3, 16); palm(p.0, p.1, rng.range(4, 6.5)) }
            for _ in 0..<6 {
                let p = ring(r + 4, 20)
                K.add(K.box(rng.range(3, 6), 0.12, rng.range(3, 6)), DigMaterials.flat(0x7DA845), to: n, at: K.v(p.0, G + 0.03, p.1), euler: K.v(0, rng.range(0, 3), 0))
            }
            if site.terrain == .riverbank {
                for _ in 0..<4 { let p = ring(r + 3, 12); rockPile(p.0, p.1, rng.range(0.5, 0.9), DigMaterials.flat(0x8E5A4A)) }
            }
        case .rubbishMound:
            for _ in 0..<6 {
                let p = ring(r + 4, 18)
                K.add(K.sphere(1, seg: 9), DigMaterials.top(.packedSand, hint: 0), to: n, at: K.v(p.0, G - 0.4, p.1), scale: K.v(rng.range(3, 5), rng.range(1.2, 2.4), rng.range(3, 5)))
            }
            for _ in 0..<40 {
                let p = ring(r + 1.5, 10)
                K.add(K.box(0.25, 0.04, 0.18), DigMaterials.flat(0xB5651D), to: n, at: K.v(p.0, G + 0.02, p.1), euler: K.v(0, rng.range(0, 3), 0))
            }
            for _ in 0..<3 { let p = ring(r + 8, 18); palm(p.0, p.1, rng.range(4, 6)) }
        case .seabed:
            let weed = DigMaterials.flat(0x3E8A5A)
            for _ in 0..<26 {
                let p = ring(r + 1.5, 14)
                let h = rng.range(0.8, 2.2)
                K.add(K.cone(0.0, 0.12, h, seg: 5), weed, to: n, at: K.v(p.0, G + h / 2, p.1), euler: K.v(rng.range(-0.2, 0.2), 0, rng.range(-0.2, 0.2)))
            }
            for _ in 0..<6 { let p = ring(r + 3, 15); rockPile(p.0, p.1, rng.range(0.5, 1), DigMaterials.flat(0x6E8C88)) }
            for _ in 0..<4 {
                let p = ring(r + 2, 10)
                let jar = SCNNode()
                K.add(K.sphere(0.4, seg: 8), DigMaterials.flat(0xA0623A), to: jar, scale: K.v(1, 1.5, 1))
                K.add(K.cyl(0.12, 0.5, seg: 8), DigMaterials.flat(0xA0623A), to: jar, at: K.v(0, 0.75, 0))
                jar.position = K.v(p.0, G + 0.2, p.1)
                jar.eulerAngles = K.v(.pi / 2 - 0.2, rng.range(0, 3), 0)
                n.addChildNode(jar)
            }
            K.add(K.box(4, 2, 2), DigMaterials.flat(0x8FA6A0), to: n, at: K.v(-(r + 6), G + 0.6, -(r + 3)), euler: K.v(0.2, 0.4, 0.1))
        case .harbour:
            waterSide()
            for i in 0..<14 {
                K.add(K.box(2.4, 1.0, 1.8, chamfer: 0.06), stone, to: n, at: K.v(-17 + CGFloat(i) * 2.5, G - 0.1, -(r + 6.5)), euler: K.v(0, rng.range(-0.04, 0.04), 0))
            }
            for i in 0..<5 { K.add(K.cyl(0.25, 0.7, seg: 8), stone, to: n, at: K.v(-12 + CGFloat(i) * 6, G + 0.75, -(r + 6.2))) }
            let hull = K.polygon([CGPoint(x: -3, y: 0.6), CGPoint(x: -2.2, y: -0.4), CGPoint(x: 2.2, y: -0.4), CGPoint(x: 3.2, y: 0.8)])
            K.add(K.extrude(hull, depth: 1.6, chamfer: 0.1), DigMaterials.flat(0x7A5230), to: n, at: K.v(4, G - 0.2, -(r + 10)))
            K.add(K.cyl(0.08, 4, seg: 6), DigMaterials.flat(0x5A3A20), to: n, at: K.v(4, G + 2, -(r + 10)))
            for _ in 0..<3 { let p = ring(r + 4, 14); palm(p.0, p.1, rng.range(4, 6)) }
        }
    }

    // MARK: Underwater light

    private func addCaustics() {
        let spot = SCNNode()
        let l = SCNLight()
        l.type = .spot
        l.spotOuterAngle = 75
        l.spotInnerAngle = 40
        l.intensity = 700
        l.color = ArtKit.color(0x9FF5EA)
        l.castsShadow = false
        l.gobo?.contents = DigTextures.caustics()
        l.gobo?.wrapS = .repeat
        l.gobo?.wrapT = .repeat
        spot.light = l
        spot.position = SCNVector3(0, layout.groundY + 12, 0)
        spot.eulerAngles = SCNVector3(-CGFloat.pi / 2, 0, 0)
        root.addChildNode(spot)
        spot.runAction(.repeatForever(.rotateBy(x: 0, y: 0, z: 2 * .pi, duration: 40)))
        let drift = SCNAction.customAction(duration: 6) { _, t in
            let s = 1 + 0.15 * sin(t / 6 * 2 * .pi)
            l.gobo?.contentsTransform = SCNMatrix4MakeScale(s * 2, s * 2, 1)
        }
        spot.runAction(.repeatForever(drift))
    }
}
