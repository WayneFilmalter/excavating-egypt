import SceneKit
import AppKit
import simd
import GameCore

/// Builds the static parts of the museum: grounds, floor, walls, columns, plinths, lights,
/// the gift shop, the watchman and the study cabinet. All of it is flattened.
enum MuseumHallBuilder {
    private typealias K = DioramaKit

    static let sandstone: UInt32 = 0xE2C893
    static let sandstoneDark: UInt32 = 0xB8925A
    static let lapis: UInt32 = 0x1F4E8C
    static let gold: UInt32 = 0xD9A441
    static let turquoise: UInt32 = 0x2AA7A0
    static let wood: UInt32 = 0x7A4E2A
    static let woodDark: UInt32 = 0x4F3219

    // MARK: Grounds

    /// Desert ground, forecourt paving and a couple of palms. Built once.
    static func grounds() -> SCNNode {
        let root = SCNNode()
        let ground = SCNBox(width: 140, height: 0.2, length: 140, chamferRadius: 0)
        root.addChildNode(K.node(ground, K.material(0xD9B77E), 0, -0.12, 0))
        // Forecourt in front of the door.
        K.box(root, w: 6.5, h: 0.04, l: 7, hex: 0xEEDCB4, y: -0.02, z: 7.5)
        K.box(root, w: 2.2, h: 0.05, l: 7, hex: 0xCFB27C, y: -0.02, z: 7.5)
        // Palms either side.
        for (x, z) in [(-5.2, 7.0), (5.6, 9.5), (-7.5, 11.0), (9.0, 6.0)] as [(CGFloat, CGFloat)] {
            root.addChildNode(palm(x: x, z: z))
        }
        // Some dunes on the horizon.
        for (x, z, r) in [(-30, -30, 9), (25, -35, 12), (-40, 10, 10), (38, 5, 9), (0, -48, 14)] as [(CGFloat, CGFloat, CGFloat)] {
            let s = SCNSphere(radius: r)
            s.segmentCount = 10
            let n = K.node(s, K.material(0xE3C185), x, -r * 0.7, z)
            n.scale = SCNVector3(1.6, 1, 1)
            root.addChildNode(n)
        }
        return K.flattened(root, name: "grounds")
    }

    static func palm(x: CGFloat, z: CGFloat) -> SCNNode {
        let p = SCNNode()
        for i in 0..<5 {
            let seg = K.cylinder(p, r: 0.16 - CGFloat(i) * 0.015, h: 0.75, hex: i % 2 == 0 ? 0x8C6239 : 0x7A5330, segments: 6, y: CGFloat(i) * 0.72)
            seg.eulerAngles.z = 0.04
        }
        for i in 0..<7 {
            let a = CGFloat(i) / 7 * .pi * 2
            let leaf = SCNBox(width: 1.6, height: 0.04, length: 0.42, chamferRadius: 0.02)
            let n = K.node(leaf, K.material(i % 2 == 0 ? 0x3F8F4F : 0x4FA35A), 0, 3.65, 0)
            n.pivot = SCNMatrix4MakeTranslation(-0.8, 0, 0)
            n.eulerAngles = SCNVector3(0, a, -0.45)
            p.addChildNode(n)
        }
        p.position = SCNVector3(x, 0, z)
        return p
    }

    // MARK: Building

    static func floor(_ layout: MuseumLayout) -> SCNNode {
        let root = SCNNode()
        let tile = SCNBox(width: CGFloat(MuseumLayout.baySize), height: 0.1, length: CGFloat(MuseumLayout.baySize), chamferRadius: 0)
        tile.materials = [floorMaterial]
        for b in layout.bays {
            let c = layout.bayCenter(b)
            root.addChildNode(K.node(tile, nil, CGFloat(c.x), -0.05, CGFloat(c.y)))
            // A lapis inlay rug in the centre of each bay.
            K.box(root, w: 2.4, h: 0.012, l: 2.4, hex: 0x2E5D8C, x: CGFloat(c.x), y: 0, z: CGFloat(c.y))
            K.box(root, w: 2.0, h: 0.016, l: 2.0, hex: 0xD9A441, x: CGFloat(c.x), y: 0, z: CGFloat(c.y))
            K.box(root, w: 1.8, h: 0.02, l: 1.8, hex: 0x2E5D8C, x: CGFloat(c.x), y: 0, z: CGFloat(c.y))
        }
        return K.flattened(root, name: "floor")
    }

    static let floorMaterial: SCNMaterial = {
        let img = K.image(width: 256, height: 256) { ctx, size in
            let tiles = 4
            let t = size.width / CGFloat(tiles)
            for i in 0..<tiles { for j in 0..<tiles {
                let shade: CGFloat = (i + j) % 2 == 0 ? 0.0 : 0.05
                ctx.setFillColor(CGColor(srgbRed: 0.93 - shade, green: 0.86 - shade, blue: 0.72 - shade, alpha: 1))
                ctx.fill(CGRect(x: CGFloat(i) * t, y: CGFloat(j) * t, width: t, height: t))
            } }
            ctx.setStrokeColor(CGColor(srgbRed: 0.72, green: 0.6, blue: 0.43, alpha: 1))
            ctx.setLineWidth(3)
            for i in 0...tiles {
                ctx.move(to: CGPoint(x: CGFloat(i) * t, y: 0)); ctx.addLine(to: CGPoint(x: CGFloat(i) * t, y: size.height))
                ctx.move(to: CGPoint(x: 0, y: CGFloat(i) * t)); ctx.addLine(to: CGPoint(x: size.width, y: CGFloat(i) * t))
            }
            ctx.strokePath()
        }
        let m = SCNMaterial()
        m.diffuse.contents = img
        m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(2, 2, 1)
        m.lightingModel = .lambert
        return m
    }()

    /// One flattened node per wall direction so walls facing the camera can fade out.
    static func walls(_ layout: MuseumLayout) -> [MuseumLayout.Facing: SCNNode] {
        var groups: [MuseumLayout.Facing: SCNNode] = [:]
        for f in MuseumLayout.Facing.allCases { groups[f] = SCNNode() }
        let h = CGFloat(MuseumLayout.wallHeight)
        let t: CGFloat = 0.3
        for w in layout.walls {
            guard let g = groups[w.facing] else { continue }
            let mid = (w.a + w.b) / 2
            let len = CGFloat(simd_length(w.b - w.a)) + t
            let horizontal = abs(w.b.x - w.a.x) > abs(w.b.y - w.a.y)
            func slab(_ height: CGFloat, _ y: CGFloat, _ hex: UInt32, _ thick: CGFloat) {
                let n = K.box(g, w: horizontal ? len : thick, h: height, l: horizontal ? thick : len, hex: hex,
                              x: CGFloat(mid.x), y: y, z: CGFloat(mid.y))
                _ = n
            }
            slab(h, 0, sandstone, t)
            slab(0.55, 0, sandstoneDark, t + 0.04)          // dado
            slab(0.22, h - 0.5, lapis, t + 0.04)            // frieze
            slab(0.07, h - 0.28, gold, t + 0.05)
            slab(0.12, h, 0xF0DDB0, t + 0.12)               // cornice
        }
        // Door pylons, lintel and sign belong to the front group.
        if let front = groups[.front] {
            let z = CGFloat(layout.frontZ)
            let dh = CGFloat(MuseumLayout.doorHalfWidth)
            for s: CGFloat in [-1, 1] {
                K.box(front, w: 0.6, h: h + 0.7, l: 0.6, hex: 0xEAD3A0, x: s * (dh + 0.3), y: 0, z: z)
                K.box(front, w: 0.66, h: 0.12, l: 0.66, hex: gold, x: s * (dh + 0.3), y: h + 0.7, z: z)
            }
            K.box(front, w: dh * 2 + 1.4, h: 0.6, l: 0.5, hex: 0xEAD3A0, y: h + 0.1, z: z)
            // Winged sun disc on the lintel.
            K.box(front, w: 1.6, h: 0.12, l: 0.08, hex: lapis, y: h + 0.4, z: z + 0.27)
            let disc = SCNCylinder(radius: 0.17, height: 0.06)
            disc.radialSegmentCount = 14
            let dn = K.node(disc, K.material(0xD9534F, emission: 0.2), 0, h + 0.46, z + 0.31)
            dn.eulerAngles.x = .pi / 2
            front.addChildNode(dn)
            let sign = K.textPlane("MUSEUM", height: 0.42, color: K.color(0xF3E6C4), background: K.color(0x1F4E8C), fontSize: 44)
            sign.position = SCNVector3(0, h + 1.2, z + 0.26)
            front.addChildNode(sign)
        }
        var out: [MuseumLayout.Facing: SCNNode] = [:]
        for (f, g) in groups { out[f] = K.flattened(g, name: "walls") }
        return out
    }

    static func columns(_ layout: MuseumLayout) -> SCNNode {
        let root = SCNNode()
        let template = SCNNode()
        K.cylinder(template, r: 0.42, h: 0.16, hex: 0xCDB27E, segments: 10)
        K.cylinder(template, r: 0.3, h: 2.5, hex: 0xEAD7A8, segments: 10, y: 0.16)
        K.cylinder(template, r: 0.31, h: 0.08, hex: lapis, segments: 10, y: 2.1)
        K.cylinder(template, r: 0.31, h: 0.05, hex: gold, segments: 10, y: 2.2)
        K.cone(template, bottom: 0.3, top: 0.5, h: 0.45, hex: turquoise, segments: 10, y: 2.66)
        K.box(template, w: 0.85, h: 0.14, l: 0.85, hex: 0xEAD7A8, y: 3.1)
        for c in layout.columns {
            let n = template.clone()
            n.position = SCNVector3(CGFloat(c.x), 0, CGFloat(c.y))
            root.addChildNode(n)
        }
        return K.flattened(root, name: "columns")
    }

    /// All plinths in one draw-call-friendly node. Named so clicks on them can find their slot.
    static func plinths(_ layout: MuseumLayout) -> SCNNode {
        let root = SCNNode()
        let template = SCNNode()
        K.box(template, w: 0.95, h: 0.12, l: 0.95, hex: 0x8A7356)
        K.box(template, w: 0.72, h: 0.85, l: 0.72, hex: 0xF1E6CF, y: 0.12)
        K.box(template, w: 0.86, h: 0.08, l: 0.86, hex: 0xCDBB98, y: 0.97)
        K.box(template, w: 0.3, h: 0.1, l: 0.02, hex: gold, y: 0.55, z: 0.37)
        for s in layout.slots {
            let n = template.clone()
            n.position = SCNVector3(CGFloat(s.x), 0, CGFloat(s.y))
            root.addChildNode(n)
        }
        return K.flattened(root, name: "plinths")
    }

    // MARK: Lights over exhibits

    /// Track beams across each bay plus a lamp, a light shaft and a floor pool for every occupied slot.
    /// `warmth` 0...1 grows with the lighting upgrade.
    static func spotlights(_ layout: MuseumLayout, occupied: [Int], warmth: Float) -> SCNNode {
        let root = SCNNode()
        let beamY = CGFloat(MuseumLayout.wallHeight) - 0.05
        for b in layout.bays {
            let c = layout.bayCenter(b)
            for dz: Float in [-2, 2] {
                K.box(root, w: CGFloat(MuseumLayout.baySize), h: 0.12, l: 0.12, hex: 0x3A2A1A, x: CGFloat(c.x), y: beamY, z: CGFloat(c.y + dz))
            }
        }
        let t = CGFloat(warmth)
        let light = K.rgb(0.82 + 0.18 * t, 0.86 - 0.04 * t, 0.95 - 0.45 * t)
        let shaftMat = SCNMaterial()
        shaftMat.lightingModel = .constant
        // Additive and deliberately dim, so the beam tints what is behind it instead of hiding it.
        let dim = 0.07 + 0.05 * t
        shaftMat.diffuse.contents = K.rgb((0.82 + 0.18 * t) * dim, (0.86 - 0.04 * t) * dim, (0.95 - 0.45 * t) * dim)
        shaftMat.transparency = 1
        shaftMat.blendMode = .add
        shaftMat.writesToDepthBuffer = false
        shaftMat.isDoubleSided = false
        let shaft = SCNCone(topRadius: 0.1, bottomRadius: 0.75, height: CGFloat(MuseumLayout.wallHeight) - 1.35)
        shaft.radialSegmentCount = 14
        shaft.firstMaterial = shaftMat

        let poolMat = SCNMaterial()
        poolMat.lightingModel = .constant
        poolMat.diffuse.contents = K.glowImage
        poolMat.multiply.contents = light
        poolMat.blendMode = .add
        poolMat.transparency = 0.35 + 0.4 * t
        poolMat.writesToDepthBuffer = false
        let pool = SCNPlane(width: 2.6, height: 2.6)
        pool.firstMaterial = poolMat

        let lampMat = K.material(0x2B1D0E)
        let bulbMat = SCNMaterial()
        bulbMat.lightingModel = .constant
        bulbMat.diffuse.contents = light
        for i in occupied where layout.slots.indices.contains(i) {
            let s = layout.slots[i]
            let x = CGFloat(s.x), z = CGFloat(s.y)
            let lamp = SCNCone(topRadius: 0.06, bottomRadius: 0.14, height: 0.22)
            lamp.radialSegmentCount = 8
            root.addChildNode(K.node(lamp, lampMat, x, beamY - 0.12, z))
            let bulb = SCNCylinder(radius: 0.12, height: 0.01)
            bulb.radialSegmentCount = 8
            root.addChildNode(K.node(bulb, bulbMat, x, beamY - 0.235, z))
            let sh = SCNNode(geometry: shaft)
            sh.position = SCNVector3(x, CGFloat(MuseumLayout.plinthTop) + 0.2 + shaft.height / 2, z)
            sh.renderingOrder = 10
            root.addChildNode(sh)
            let p = SCNNode(geometry: pool)
            p.eulerAngles.x = -.pi / 2
            p.position = SCNVector3(x, 0.03, z)
            p.renderingOrder = 5
            root.addChildNode(p)
        }
        return root
    }

    // MARK: Upgrade props

    /// Gift shop stall on the forecourt, right of the door. Bigger with more levels.
    static func giftShop(level: Int, layout: MuseumLayout) -> SCNNode {
        let root = SCNNode()
        let stall = SCNNode()
        K.box(stall, w: 1.8, h: 0.9, l: 0.7, hex: wood, chamfer: 0.03)
        K.box(stall, w: 1.9, h: 0.06, l: 0.8, hex: 0xE8C98F, y: 0.9)
        for s: CGFloat in [-1, 1] {
            K.cylinder(stall, r: 0.04, h: 2.0, hex: woodDark, segments: 6, x: 0.85 * s, y: 0, z: -0.3)
            K.cylinder(stall, r: 0.04, h: 1.9, hex: woodDark, segments: 6, x: 0.85 * s, y: 0, z: 0.3)
        }
        for i in 0..<6 {
            let n = K.box(stall, w: 0.33, h: 0.04, l: 1.0, hex: i % 2 == 0 ? 0xB5452C : 0xF3E6C4,
                          x: -0.82 + CGFloat(i) * 0.33, y: 1.98, z: 0.05)
            n.eulerAngles.x = 0.22
        }
        // Souvenirs: tiny pyramids, a gold mask, books.
        K.pyramid(stall, base: 0.18, h: 0.16, hex: gold, x: -0.6, y: 0.96)
        K.pyramid(stall, base: 0.12, h: 0.11, hex: gold, x: -0.38, y: 0.96, z: 0.1)
        K.box(stall, w: 0.16, h: 0.2, l: 0.05, hex: lapis, x: -0.05, y: 0.96)
        K.box(stall, w: 0.16, h: 0.2, l: 0.05, hex: 0xB5452C, x: 0.14, y: 0.96)
        K.cylinder(stall, r: 0.08, h: 0.2, hex: turquoise, segments: 8, x: 0.45, y: 0.96)
        K.sphere(stall, r: 0.07, hex: gold, segments: 8, x: 0.68, y: 1.02, emission: 0.2)
        let sign = K.textPlane("GIFTS", height: 0.24, color: K.color(0x2B1D0E), background: K.color(0xF3E6C4), fontSize: 40)
        sign.position = SCNVector3(0, 2.35, 0.45)
        stall.addChildNode(sign)
        let flat = K.flattened(stall)
        root.addChildNode(flat)
        if level >= 4 {
            let rack = SCNNode()
            K.box(rack, w: 0.7, h: 1.4, l: 0.35, hex: woodDark)
            for r in 0..<3 {
                for c in 0..<3 {
                    K.box(rack, w: 0.12, h: 0.16, l: 0.1, hex: [0xD9534F, 0x2AA7A0, 0xD9A441][(r + c) % 3],
                          x: -0.22 + CGFloat(c) * 0.22, y: 0.3 + CGFloat(r) * 0.4, z: 0.15)
                }
            }
            let rf = K.flattened(rack)
            rf.position = SCNVector3(1.4, 0, -0.2)
            root.addChildNode(rf)
        }
        let keeper = MuseumPeople.shopkeeper()
        keeper.position = SCNVector3(0, 0, -0.7)
        root.addChildNode(keeper)
        root.position = SCNVector3(3.3, 0, CGFloat(layout.frontZ) + 2.6)
        root.eulerAngles.y = -.pi / 2
        return root
    }

    static var shopFront: SIMD2<Float> { SIMD2(2.2, MuseumLayout.baySize / 2 + 2.6) }

    // MARK: Study cabinet

    /// Glass-fronted cabinet against a wall showing one of each kind of small find collected.
    static func studyCabinet(found: [MinorFindSpec], layout: MuseumLayout) -> SCNNode {
        let perShelf = 8
        let shelves = max(3, Int(ceil(Double(found.count) / Double(perShelf))))
        let width: CGFloat = 3.0
        let shelfGap: CGFloat = 0.42
        let height = 0.35 + CGFloat(shelves) * shelfGap + 0.1
        let depth: CGFloat = 0.55
        let frame = SCNNode()
        K.box(frame, w: width, h: 0.3, l: depth, hex: woodDark)                       // base
        K.box(frame, w: width, h: height, l: 0.06, hex: wood, z: -depth / 2 + 0.03)    // back
        K.box(frame, w: 0.08, h: height, l: depth, hex: woodDark, x: -width / 2)
        K.box(frame, w: 0.08, h: height, l: depth, hex: woodDark, x: width / 2)
        K.box(frame, w: width + 0.12, h: 0.1, l: depth + 0.06, hex: woodDark, y: height)
        for i in 0..<shelves {
            K.box(frame, w: width - 0.1, h: 0.03, l: depth - 0.08, hex: 0xEADBC0, y: 0.3 + CGFloat(i) * shelfGap)
        }
        let sign = K.textPlane("Study Collection", height: 0.22, color: K.color(0xF3E6C4), background: K.color(0x1F4E8C), fontSize: 36)
        sign.position = SCNVector3(0, height + 0.3, 0)
        frame.addChildNode(sign)
        let root = SCNNode()
        root.addChildNode(K.flattened(frame))

        for (i, f) in found.enumerated() {
            let shelf = i / perShelf
            let col = i % perShelf
            let n = ArtifactModelFactory.minorFindNode(for: f)
            n.scale = SCNVector3(0.9, 0.9, 0.9)
            n.position = SCNVector3(-width / 2 + 0.25 + CGFloat(col) * 0.36, 0.315 + CGFloat(shelf) * shelfGap, 0.02)
            root.addChildNode(n)
        }
        // Glass front.
        let glass = SCNBox(width: width, height: height - 0.3, length: 0.02, chamferRadius: 0)
        let gm = SCNMaterial()
        gm.diffuse.contents = K.rgb(0.75, 0.9, 1.0)
        gm.transparency = 0.16
        gm.lightingModel = .phong
        gm.specular.contents = NSColor.white
        gm.writesToDepthBuffer = false
        glass.firstMaterial = gm
        let gn = SCNNode(geometry: glass)
        gn.position = SCNVector3(0, 0.3 + (height - 0.3) / 2, depth / 2)
        gn.renderingOrder = 20
        root.addChildNode(gn)

        let spot = layout.cabinetSpot
        root.position = SCNVector3(CGFloat(spot.x) + depth / 2 - 0.2, 0, CGFloat(spot.y))
        root.eulerAngles.y = .pi / 2   // face +x, into the room
        root.name = "cabinet"
        return root
    }

    // MARK: Empty hall

    /// Easel with a hand-written notice, shown while nothing is on display.
    static func emptyNotice() -> SCNNode {
        let root = SCNNode()
        for s: CGFloat in [-1, 1] {
            let leg = K.cylinder(root, r: 0.03, h: 1.7, hex: woodDark, segments: 5, x: 0.45 * s, y: 0)
            leg.eulerAngles.z = 0.12 * s
        }
        K.box(root, w: 1.3, h: 0.9, l: 0.05, hex: 0xF3E6C4, y: 0.75, z: 0.06)
        let a = K.textPlane("EXHIBITS WANTED", height: 0.2, color: K.color(0xB5452C), fontSize: 40)
        a.position = SCNVector3(0, 1.4, 0.1)
        root.addChildNode(a)
        let b = K.textPlane("Lift finds at the dig,", height: 0.13, color: K.color(0x2B1D0E), fontSize: 30, weight: .semibold)
        b.position = SCNVector3(0, 1.17, 0.1)
        root.addChildNode(b)
        let c = K.textPlane("then put them on display.", height: 0.13, color: K.color(0x2B1D0E), fontSize: 30, weight: .semibold)
        c.position = SCNVector3(0, 1.0, 0.1)
        root.addChildNode(c)
        // A lonely broom and a cobweb-grey dust pile.
        let broom = K.cylinder(root, r: 0.02, h: 1.3, hex: 0x8C6239, segments: 5, x: 1.0, y: 0)
        broom.eulerAngles.z = -0.3
        K.box(root, w: 0.25, h: 0.12, l: 0.08, hex: 0xC9A96A, x: 0.98, y: 0)
        K.sphere(root, r: 0.18, hex: 0xA89C8A, segments: 6, x: -1.0, y: 0.0)
        root.position = SCNVector3(0, 0, 0.3)
        return K.flattened(root, name: "notice")
    }
}
