import SceneKit
import AppKit

/// Cute low-poly figures: visitors, the guide, the watchman and the shopkeeper.
/// Each variant is built once, flattened, and cloned (clones share geometry).
enum MuseumPeople {
    private static let shirts: [UInt32] = [0xD9534F, 0x2AA7A0, 0x1F4E8C, 0xE0A030, 0x7B5EA7, 0x3F8F4F, 0xF08A5D, 0x4F86C6, 0xC94C7C, 0x8E9AAF]
    private static let skins: [UInt32] = [0xF1C27D, 0xE0AC69, 0xC68642, 0x8D5524, 0xFFDBAC, 0xA0673C]
    private static let hairs: [UInt32] = [0x2B1D0E, 0x5C3A1E, 0x1A1A1A, 0xB5803A, 0x7A4A2A, 0xD9C27A]
    private static let pants: [UInt32] = [0x3B3B4F, 0x5C4630, 0x2E4A62, 0x6B6B6B]

    private static var templates: [SCNNode] = []

    /// A random visitor (adult or child). The node's origin is at the feet; it faces +z.
    static func visitor(seed: Int) -> SCNNode {
        if templates.isEmpty {
            for i in 0..<18 { templates.append(makeVisitor(i)) }
        }
        return templates[abs(seed) % templates.count].clone()
    }

    private static func makeVisitor(_ i: Int) -> SCNNode {
        var rng = DioramaRandom(UInt64(i * 7919 + 17))
        let shirt = shirts[Int(rng.next() % UInt64(shirts.count))]
        let skin = skins[Int(rng.next() % UInt64(skins.count))]
        let hair = hairs[Int(rng.next() % UInt64(hairs.count))]
        let leg = pants[Int(rng.next() % UInt64(pants.count))]
        let hat = rng.next() % 3 == 0
        let backpack = rng.next() % 4 == 0
        return figure(shirt: shirt, skin: skin, hair: hair, legs: leg, sunHat: hat, backpack: backpack)
    }

    static func figure(shirt: UInt32, skin: UInt32, hair: UInt32, legs: UInt32,
                       sunHat: Bool = false, backpack: Bool = false, cap: UInt32? = nil) -> SCNNode {
        let root = SCNNode()
        let K = DioramaKit.self
        // Legs.
        K.cylinder(root, r: 0.07, h: 0.34, hex: legs, segments: 6, x: -0.08, y: 0)
        K.cylinder(root, r: 0.07, h: 0.34, hex: legs, segments: 6, x: 0.08, y: 0)
        // Body: a soft capsule.
        let body = SCNCapsule(capRadius: 0.19, height: 0.62)
        body.radialSegmentCount = 10; body.capSegmentCount = 4; body.heightSegmentCount = 1
        root.addChildNode(K.node(body, K.material(shirt), 0, 0.58, 0))
        // Arms.
        let armG = SCNCapsule(capRadius: 0.055, height: 0.38)
        armG.radialSegmentCount = 6; armG.capSegmentCount = 2
        for s: CGFloat in [-1, 1] {
            let a = K.node(armG, K.material(shirt), 0.22 * s, 0.6, 0)
            a.eulerAngles.z = 0.18 * s
            root.addChildNode(a)
        }
        // Head with hair and eyes.
        K.sphere(root, r: 0.17, hex: skin, segments: 10, y: 1.05)
        let hairNode = K.sphere(root, r: 0.175, hex: hair, segments: 10, y: 1.09, z: -0.035)
        hairNode.scale = SCNVector3(1, 0.85, 0.95)
        K.sphere(root, r: 0.025, hex: 0x1A1209, segments: 6, x: -0.06, y: 1.07, z: 0.155)
        K.sphere(root, r: 0.025, hex: 0x1A1209, segments: 6, x: 0.06, y: 1.07, z: 0.155)
        if sunHat {
            K.cylinder(root, r: 0.29, h: 0.02, hex: 0xE8D08A, segments: 12, y: 1.17)
            K.cylinder(root, r: 0.15, h: 0.1, hex: 0xE8D08A, segments: 10, y: 1.18)
        }
        if let cap {
            K.cylinder(root, r: 0.18, h: 0.08, hex: cap, segments: 10, y: 1.17)
            K.box(root, w: 0.2, h: 0.02, l: 0.14, hex: cap, y: 1.17, z: 0.16)
        }
        if backpack {
            K.box(root, w: 0.26, h: 0.3, l: 0.13, hex: 0x8C5A2B, y: 0.48, z: -0.2, chamfer: 0.04)
        }
        return DioramaKit.flattened(root)
    }

    /// The museum guide, carrying a little flag on a stick.
    static func guide() -> SCNNode {
        let root = SCNNode()
        let body = figure(shirt: 0x1F4E8C, skin: 0xC68642, hair: 0x1A1A1A, legs: 0xE8D3A2, cap: 0xD9A441)
        root.addChildNode(body)
        let flag = SCNNode()
        DioramaKit.cylinder(flag, r: 0.015, h: 1.0, hex: 0x5C4630, segments: 5, y: 0.45)
        DioramaKit.box(flag, w: 0.3, h: 0.2, l: 0.02, hex: 0xD9A441, x: 0.15, y: 1.22)
        DioramaKit.sphere(flag, r: 0.035, hex: 0xB5452C, segments: 6, y: 1.47)
        flag.position = SCNVector3(0.3, 0, 0.05)
        root.addChildNode(DioramaKit.flattened(flag))
        return root
    }

    /// Night watchman with a lantern.
    static func watchman() -> SCNNode {
        let root = SCNNode()
        root.addChildNode(figure(shirt: 0x2E4A62, skin: 0x8D5524, hair: 0x1A1A1A, legs: 0x2B1D0E, cap: 0x2B1D0E))
        let lantern = SCNNode()
        DioramaKit.cylinder(lantern, r: 0.06, h: 0.13, hex: 0xFFD27A, segments: 6, y: 0.3, emission: 1)
        DioramaKit.cylinder(lantern, r: 0.07, h: 0.03, hex: 0x2B1D0E, segments: 6, y: 0.43)
        lantern.position = SCNVector3(0.3, 0, 0.1)
        root.addChildNode(DioramaKit.flattened(lantern))
        return root
    }

    static func shopkeeper() -> SCNNode {
        figure(shirt: 0xF3E6C4, skin: 0xE0AC69, hair: 0x2B1D0E, legs: 0x5C4630, cap: 0xB5452C)
    }
}

/// Tiny deterministic random generator so variants look the same every launch.
struct DioramaRandom {
    private var s: UInt64
    init(_ seed: UInt64) { s = seed }
    mutating func next() -> UInt64 {
        s &+= 0x9E3779B97F4A7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Float { Float(next() % 10_000) / 10_000 }
}
