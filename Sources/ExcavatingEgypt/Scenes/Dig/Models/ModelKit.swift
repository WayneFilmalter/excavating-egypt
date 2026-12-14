import SceneKit
import AppKit

/// Small helpers for building low-poly cartoon models out of SceneKit primitives.
/// Materials are cached by colour so every model shares them.
enum ArtKit {

    // MARK: Colour

    static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    static func rgba(_ c: NSColor) -> (CGFloat, CGFloat, CGFloat, CGFloat) {
        let s = c.usingColorSpace(.sRGB) ?? c
        return (s.redComponent, s.greenComponent, s.blueComponent, s.alphaComponent)
    }

    /// Positive `f` lightens toward white, negative darkens toward black.
    static func shade(_ c: NSColor, _ f: CGFloat) -> NSColor {
        let (r, g, b, a) = rgba(c)
        if f >= 0 {
            return NSColor(srgbRed: r + (1 - r) * f, green: g + (1 - g) * f, blue: b + (1 - b) * f, alpha: a)
        }
        let k = 1 + f
        return NSColor(srgbRed: r * k, green: g * k, blue: b * k, alpha: a)
    }

    static func mix(_ a: NSColor, _ b: NSColor, _ t: CGFloat) -> NSColor {
        let (r1, g1, b1, a1) = rgba(a), (r2, g2, b2, a2) = rgba(b)
        return NSColor(srgbRed: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: a1 + (a2 - a1) * t)
    }

    static func luminance(_ c: NSColor) -> CGFloat {
        let (r, g, b, _) = rgba(c)
        return 0.299 * r + 0.587 * g + 0.114 * b
    }

    /// Gold-ish: warm, saturated yellow.
    static func isGoldish(_ c: NSColor) -> Bool {
        let (r, g, b, _) = rgba(c)
        return r > 0.6 && g > 0.42 && b < 0.45 && r - b > 0.35
    }

    // MARK: Materials

    private static var cache: [String: SCNMaterial] = [:]

    static func mat(_ c: NSColor, shiny: Bool = false, unlit: Bool = false) -> SCNMaterial {
        let (r, g, b, a) = rgba(c)
        let key = String(format: "%.3f-%.3f-%.3f-%.2f-%d%d", r, g, b, a, shiny ? 1 : 0, unlit ? 1 : 0)
        if let m = cache[key] { return m }
        let m = SCNMaterial()
        m.diffuse.contents = c
        if unlit {
            m.lightingModel = .constant
        } else if shiny {
            m.lightingModel = .blinn
            m.specular.contents = NSColor(white: 1, alpha: 1)
            m.shininess = 0.45
        } else {
            m.lightingModel = .lambert
        }
        if a < 1 { m.transparency = a; m.blendMode = .alpha; m.writesToDepthBuffer = false }
        m.locksAmbientWithDiffuse = true
        cache[key] = m
        return m
    }

    // MARK: Primitives

    @discardableResult
    static func add(_ g: SCNGeometry, _ m: SCNMaterial, to parent: SCNNode,
                    at p: SCNVector3 = SCNVector3Zero, euler: SCNVector3 = SCNVector3Zero,
                    scale: SCNVector3 = SCNVector3(1, 1, 1)) -> SCNNode {
        g.firstMaterial = m
        let n = SCNNode(geometry: g)
        n.position = p
        n.eulerAngles = euler
        n.scale = scale
        parent.addChildNode(n)
        return n
    }

    static func box(_ w: CGFloat, _ h: CGFloat, _ l: CGFloat, chamfer: CGFloat = 0) -> SCNBox {
        let b = SCNBox(width: w, height: h, length: l, chamferRadius: min(chamfer, min(w, h, l) / 2))
        b.chamferSegmentCount = 1
        return b
    }

    static func cyl(_ r: CGFloat, _ h: CGFloat, seg: Int = 10) -> SCNCylinder {
        let c = SCNCylinder(radius: r, height: h)
        c.radialSegmentCount = seg
        return c
    }

    static func cone(_ top: CGFloat, _ bottom: CGFloat, _ h: CGFloat, seg: Int = 10) -> SCNCone {
        let c = SCNCone(topRadius: top, bottomRadius: bottom, height: h)
        c.radialSegmentCount = seg
        return c
    }

    static func sphere(_ r: CGFloat, seg: Int = 10) -> SCNSphere {
        let s = SCNSphere(radius: r)
        s.segmentCount = seg
        return s
    }

    static func capsule(_ r: CGFloat, _ h: CGFloat) -> SCNCapsule {
        let c = SCNCapsule(capRadius: r, height: max(h, 2 * r))
        c.radialSegmentCount = 10
        c.heightSegmentCount = 1
        c.capSegmentCount = 4
        return c
    }

    static func torus(_ ring: CGFloat, _ pipe: CGFloat, seg: Int = 18) -> SCNTorus {
        let t = SCNTorus(ringRadius: ring, pipeRadius: pipe)
        t.ringSegmentCount = seg
        t.pipeSegmentCount = 6
        return t
    }

    /// Extrudes a 2D outline (x right, y up) along z, centred on z = 0.
    static func extrude(_ path: NSBezierPath, depth: CGFloat, chamfer: CGFloat = 0) -> SCNShape {
        path.flatness = 0.02
        let s = SCNShape(path: path, extrusionDepth: depth)
        if chamfer > 0 {
            s.chamferRadius = chamfer
            s.chamferMode = .front
        }
        return s
    }

    static func polygon(_ pts: [CGPoint]) -> NSBezierPath {
        let p = NSBezierPath()
        guard let f = pts.first else { return p }
        p.move(to: f)
        for q in pts.dropFirst() { p.line(to: q) }
        p.close()
        return p
    }

    /// A thin bar between two points (used for incised lines, ropes, legs).
    @discardableResult
    static func bar(from a: SCNVector3, to b: SCNVector3, radius: CGFloat, _ m: SCNMaterial, in parent: SCNNode, square: Bool = false) -> SCNNode {
        let d = SCNVector3(b.x - a.x, b.y - a.y, b.z - a.z)
        let len = sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
        let g: SCNGeometry = square ? box(radius * 2, len, radius * 2) : cyl(radius, len, seg: 6)
        g.firstMaterial = m
        let n = SCNNode(geometry: g)
        n.position = SCNVector3((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2)
        alignY(n, along: d)
        parent.addChildNode(n)
        return n
    }

    /// Rotates `n` so its local +y axis points along `d` (in its parent's space).
    static func alignY(_ n: SCNNode, along d: SCNVector3) {
        let l = sqrt(d.x * d.x + d.y * d.y + d.z * d.z)
        guard l > 1e-6 else { return }
        let dx = d.x / l, dy = d.y / l, dz = d.z / l
        let ax = dz, az = -dx
        let al = sqrt(ax * ax + az * az)
        if al < 1e-6 {
            n.rotation = dy > 0 ? SCNVector4(1, 0, 0, 0) : SCNVector4(1, 0, 0, CGFloat.pi)
        } else {
            n.rotation = SCNVector4(ax / al, 0, az / al, acos(max(-1, min(1, dy))))
        }
    }

    // MARK: Bounds and fitting

    static func bounds(of node: SCNNode, in ref: SCNNode) -> (min: SCNVector3, max: SCNVector3) {
        var mn = SCNVector3(CGFloat.greatestFiniteMagnitude, .greatestFiniteMagnitude, .greatestFiniteMagnitude)
        var mx = SCNVector3(-CGFloat.greatestFiniteMagnitude, -.greatestFiniteMagnitude, -.greatestFiniteMagnitude)
        node.enumerateHierarchy { n, _ in
            guard let g = n.geometry else { return }
            let (a, b) = g.boundingBox
            // Chain the local transforms by hand: SCNNode.convertPosition gives degenerate results for
            // nodes that are not yet in a rendered scene.
            var m = SCNMatrix4Identity
            var cur: SCNNode? = n
            while let c = cur, c !== ref {
                m = SCNMatrix4Mult(m, c.transform)
                cur = c.parent
            }
            for i in 0..<8 {
                let c = SCNVector3(i & 1 == 0 ? a.x : b.x, i & 2 == 0 ? a.y : b.y, i & 4 == 0 ? a.z : b.z)
                let p = SCNVector3(c.x * m.m11 + c.y * m.m21 + c.z * m.m31 + m.m41,
                                   c.x * m.m12 + c.y * m.m22 + c.z * m.m32 + m.m42,
                                   c.x * m.m13 + c.y * m.m23 + c.z * m.m33 + m.m43)
                mn = SCNVector3(min(mn.x, p.x), min(mn.y, p.y), min(mn.z, p.z))
                mx = SCNVector3(max(mx.x, p.x), max(mx.y, p.y), max(mx.z, p.z))
            }
        }
        if mn.x > mx.x { return (SCNVector3Zero, SCNVector3(1, 1, 1)) }
        return (mn, mx)
    }

    /// Wraps `content` so it fits in a `fit`-sized cube, centred on x/z and standing on y = 0.
    /// `rotation` is applied to the content first.
    static func fitted(_ content: SCNNode, fit: CGFloat, rotation: SCNVector4? = nil) -> SCNNode {
        let root = SCNNode()
        let pivot = SCNNode()
        root.addChildNode(pivot)
        pivot.addChildNode(content)
        if let r = rotation { content.rotation = r }
        let (mn, mx) = bounds(of: content, in: pivot)
        let size = max(mx.x - mn.x, mx.y - mn.y, mx.z - mn.z, 0.0001)
        let s = fit / size
        pivot.scale = SCNVector3(s, s, s)
        pivot.position = SCNVector3(-(mn.x + mx.x) / 2 * s, -mn.y * s, -(mn.z + mx.z) / 2 * s)
        return root
    }

    // MARK: Determinism

    struct Rand {
        var state: UInt64
        init(_ seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func unit() -> CGFloat { CGFloat(Double(next() >> 11) / Double(1 << 53)) }
        mutating func range(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * unit() }
    }

    static func v(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNVector3 { SCNVector3(x, y, z) }
    static func add(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 { SCNVector3(a.x + b.x, a.y + b.y, a.z + b.z) }
    static func sub(_ a: SCNVector3, _ b: SCNVector3) -> SCNVector3 { SCNVector3(a.x - b.x, a.y - b.y, a.z - b.z) }
    static func scale(_ a: SCNVector3, _ s: CGFloat) -> SCNVector3 { SCNVector3(a.x * s, a.y * s, a.z * s) }
    static func len(_ a: SCNVector3) -> CGFloat { sqrt(a.x * a.x + a.y * a.y + a.z * a.z) }

    static func hash(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in s.utf8 { h ^= UInt64(b); h = h &* 0x100000001b3 }
        return h
    }
}
