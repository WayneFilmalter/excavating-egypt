import SceneKit
import AppKit
import GameCore

/// Procedural textures drawn with Core Graphics (no asset files). Each is made once and cached.
enum DigTextures {
    private static var cache: [String: CGImage] = [:]

    static func image(_ key: String, size: Int = 128, _ draw: (CGContext, CGFloat) -> Void) -> CGImage? {
        if let c = cache[key] { return c }
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        draw(ctx, CGFloat(size))
        let img = ctx.makeImage()
        cache[key] = img
        return img
    }

    static func cg(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor { ArtKit.color(hex, alpha: a).cgColor }
    static func cg(_ c: NSColor) -> CGColor { c.cgColor }

    /// Surface texture for a material. `side` adds a darker seam at the top and bottom edge (layer bands).
    static func material(_ m: Material, side: Bool) -> CGImage? {
        image("mat-\(m.rawValue)-\(side)") { ctx, s in
            let base = ArtKit.color(MaterialFeel.of(m).color)
            var r = ArtKit.Rand(ArtKit.hash(m.rawValue))
            ctx.setFillColor(cg(base))
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            func speckle(_ n: Int, _ rad: ClosedRange<CGFloat>, _ shade: ClosedRange<CGFloat>) {
                for _ in 0..<n {
                    let c = ArtKit.shade(base, r.range(shade.lowerBound, shade.upperBound))
                    ctx.setFillColor(cg(c))
                    let rr = r.range(rad.lowerBound, rad.upperBound)
                    ctx.fillEllipse(in: CGRect(x: r.range(0, s), y: r.range(0, s), width: rr, height: rr * r.range(0.6, 1)))
                }
            }
            switch m {
            case .looseSand:
                speckle(260, 1...2.5, -0.12...0.12)
                ctx.setStrokeColor(cg(ArtKit.shade(base, 0.15)))
                ctx.setLineWidth(2)
                for i in 0..<5 {
                    let y = CGFloat(i) * s / 5 + 8
                    ctx.move(to: CGPoint(x: 0, y: y))
                    ctx.addCurve(to: CGPoint(x: s, y: y + 4), control1: CGPoint(x: s * 0.3, y: y + 9), control2: CGPoint(x: s * 0.7, y: y - 6))
                }
                ctx.strokePath()
            case .packedSand:
                speckle(200, 1...2, -0.15...0.1)
                for _ in 0..<14 {
                    ctx.setFillColor(cg(ArtKit.shade(base, r.range(-0.12, 0.08))))
                    ctx.fill(CGRect(x: r.range(-20, s), y: r.range(0, s), width: r.range(20, 60), height: 2))
                }
            case .silt:
                speckle(120, 1...3, -0.15...0.15)
                ctx.setStrokeColor(cg(ArtKit.shade(base, -0.2)))
                ctx.setLineWidth(1.5)
                for i in 0..<6 {
                    let y = CGFloat(i) * s / 6 + 5
                    ctx.move(to: CGPoint(x: 0, y: y))
                    ctx.addCurve(to: CGPoint(x: s, y: y), control1: CGPoint(x: s * 0.35, y: y + 6), control2: CGPoint(x: s * 0.65, y: y - 6))
                }
                ctx.strokePath()
            case .gravel:
                speckle(80, 1...2, -0.1...0.1)
                for _ in 0..<70 {
                    let c = ArtKit.mix(base, ArtKit.color([0x7D7468, 0xBFAF94, 0x8C6E50, 0xE2D6BE][Int(r.unit() * 4) % 4]), 0.7)
                    let rr = r.range(5, 13)
                    let rect = CGRect(x: r.range(-4, s), y: r.range(-4, s), width: rr, height: rr * r.range(0.6, 0.9))
                    ctx.setFillColor(cg(ArtKit.shade(c, -0.3)))
                    ctx.fillEllipse(in: rect.offsetBy(dx: 1, dy: -1.5))
                    ctx.setFillColor(cg(c))
                    ctx.fillEllipse(in: rect)
                }
            case .mudbrick:
                speckle(120, 1...2, -0.12...0.08)
                let mortar = cg(ArtKit.shade(base, -0.38))
                ctx.setFillColor(mortar)
                let rows = 4
                for row in 0..<rows {
                    let y = CGFloat(row) * s / CGFloat(rows)
                    ctx.fill(CGRect(x: 0, y: y, width: s, height: 3))
                    let off: CGFloat = row % 2 == 0 ? 0 : s / 4
                    for k in 0..<3 { ctx.fill(CGRect(x: off + CGFloat(k) * s / 2, y: y, width: 3, height: s / CGFloat(rows))) }
                }
            case .rubble:
                for _ in 0..<26 {
                    let c = ArtKit.shade(base, r.range(-0.1, 0.12))
                    let cx = r.range(0, s), cy = r.range(0, s), rr = r.range(8, 20)
                    let path = CGMutablePath()
                    for k in 0..<6 {
                        let a = CGFloat(k) / 6 * 2 * .pi
                        let p = CGPoint(x: cx + cos(a) * rr * r.range(0.6, 1), y: cy + sin(a) * rr * r.range(0.6, 1))
                        if k == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    path.closeSubpath()
                    ctx.addPath(path)
                    ctx.setFillColor(cg(c))
                    ctx.setStrokeColor(cg(ArtKit.shade(base, -0.35)))
                    ctx.setLineWidth(1.5)
                    ctx.drawPath(using: .fillStroke)
                }
            case .crust:
                speckle(160, 1...2, -0.08...0.12)
                ctx.setStrokeColor(cg(ArtKit.shade(base, -0.3)))
                ctx.setLineWidth(1.2)
                for _ in 0..<9 {
                    var p = CGPoint(x: r.range(0, s), y: r.range(0, s))
                    ctx.move(to: p)
                    for _ in 0..<5 {
                        p = CGPoint(x: p.x + r.range(-18, 18), y: p.y + r.range(-18, 18))
                        ctx.addLine(to: p)
                    }
                }
                ctx.strokePath()
            case .block:
                speckle(150, 1...2, -0.08...0.08)
                ctx.setStrokeColor(cg(ArtKit.shade(base, -0.18)))
                ctx.setLineWidth(1)
                for _ in 0..<30 {
                    let x = r.range(0, s), y = r.range(0, s)
                    ctx.move(to: CGPoint(x: x, y: y))
                    ctx.addLine(to: CGPoint(x: x + 6, y: y + 3))
                }
                ctx.strokePath()
                ctx.setStrokeColor(cg(ArtKit.shade(base, -0.3)))
                ctx.setLineWidth(3)
                ctx.stroke(CGRect(x: 3, y: 3, width: s - 6, height: s - 6))
            }
            if side {
                ctx.setFillColor(cg(ArtKit.shade(base, -0.3)))
                ctx.fill(CGRect(x: 0, y: 0, width: s, height: 4))
                ctx.setFillColor(cg(ArtKit.shade(base, 0.12)))
                ctx.fill(CGRect(x: 0, y: s - 3, width: s, height: 3))
            }
        }
    }

    static func floor() -> CGImage? {
        image("floor") { ctx, s in
            let base = ArtKit.color(0x7A5C3E)
            ctx.setFillColor(cg(base))
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            var r = ArtKit.Rand(99)
            for _ in 0..<220 {
                ctx.setFillColor(cg(ArtKit.shade(base, r.range(-0.15, 0.12))))
                let rr = r.range(1, 3)
                ctx.fillEllipse(in: CGRect(x: r.range(0, s), y: r.range(0, s), width: rr, height: rr))
            }
            ctx.setStrokeColor(cg(ArtKit.shade(base, -0.2)))
            ctx.setLineWidth(1)
            for _ in 0..<12 {
                let x = r.range(0, s), y = r.range(0, s)
                ctx.move(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x + r.range(10, 30), y: y + r.range(-4, 4)))
            }
            ctx.strokePath()
        }
    }

    /// Transparent crack decal for damaged slabs. `stage` 1 or 2.
    static func cracks(_ stage: Int) -> CGImage? {
        image("cracks-\(stage)") { ctx, s in
            ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
            var r = ArtKit.Rand(UInt64(stage) * 31)
            ctx.setStrokeColor(cg(0x2A1C10, 0.85))
            ctx.setLineCap(.round)
            let n = stage == 1 ? 3 : 7
            for i in 0..<n {
                var p = CGPoint(x: s / 2 + r.range(-10, 10), y: s / 2 + r.range(-10, 10))
                let a0 = CGFloat(i) / CGFloat(n) * 2 * .pi
                ctx.setLineWidth(stage == 1 ? 2 : 3)
                ctx.move(to: p)
                for k in 0..<5 {
                    let a = a0 + r.range(-0.5, 0.5)
                    let len = r.range(6, 14) * (stage == 1 ? 1 : 1.3)
                    p = CGPoint(x: p.x + cos(a) * len, y: p.y + sin(a) * len)
                    ctx.addLine(to: p)
                    if k == 2 { ctx.setLineWidth(1.5) }
                }
                ctx.strokePath()
            }
        }
    }

    /// Soft round dot for particles.
    static func puff() -> CGImage? {
        image("puff", size: 32) { ctx, s in
            ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let g = CGGradient(colorsSpace: cs, colors: [cg(0xFFFFFF, 1), cg(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(g, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0,
                                   endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s / 2, options: [])
        }
    }

    /// Four-pointed sparkle for reveals.
    static func sparkle() -> CGImage? {
        image("sparkle", size: 32) { ctx, s in
            ctx.clear(CGRect(x: 0, y: 0, width: s, height: s))
            ctx.setFillColor(cg(0xFFFFFF))
            let c = s / 2
            let path = CGMutablePath()
            path.move(to: CGPoint(x: c, y: 0)); path.addLine(to: CGPoint(x: c + 3, y: c - 3))
            path.addLine(to: CGPoint(x: s, y: c)); path.addLine(to: CGPoint(x: c + 3, y: c + 3))
            path.addLine(to: CGPoint(x: c, y: s)); path.addLine(to: CGPoint(x: c - 3, y: c + 3))
            path.addLine(to: CGPoint(x: 0, y: c)); path.addLine(to: CGPoint(x: c - 3, y: c - 3))
            path.closeSubpath()
            ctx.addPath(path); ctx.fillPath()
        }
    }

    /// Vertical sky gradient (top colour to horizon colour).
    static func sky(top: UInt32, horizon: UInt32) -> CGImage? {
        image("sky-\(top)-\(horizon)", size: 64) { ctx, s in
            let cs = CGColorSpace(name: CGColorSpace.sRGB)!
            let g = CGGradient(colorsSpace: cs, colors: [cg(horizon), cg(top)] as CFArray, locations: [0.35, 1])!
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
    }

    /// Wavy light pattern projected by the underwater "sun".
    static func caustics() -> CGImage? {
        image("caustics", size: 128) { ctx, s in
            ctx.setFillColor(cg(0x707070))
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            var r = ArtKit.Rand(5)
            ctx.setStrokeColor(cg(0xFFFFFF, 0.9))
            for _ in 0..<26 {
                ctx.setLineWidth(r.range(2, 4))
                let c = CGPoint(x: r.range(0, s), y: r.range(0, s))
                let rr = r.range(8, 22)
                ctx.strokeEllipse(in: CGRect(x: c.x - rr, y: c.y - rr * 0.8, width: rr * 2, height: rr * 1.6))
            }
        }
    }

    static func canvas() -> CGImage? {
        image("canvas", size: 64) { ctx, s in
            ctx.setFillColor(cg(0xEDE3CC))
            ctx.fill(CGRect(x: 0, y: 0, width: s, height: s))
            ctx.setFillColor(cg(0xD9CBAA))
            for i in stride(from: 0, to: Int(s), by: 4) { ctx.fill(CGRect(x: 0, y: CGFloat(i), width: s, height: 1)) }
            ctx.setFillColor(cg(0xB5452C))
            ctx.fill(CGRect(x: 0, y: s * 0.12, width: s, height: s * 0.08))
        }
    }

    static func brick() -> CGImage? { material(.mudbrick, side: false) }
}

/// Shared SceneKit materials for the trench. Built once per material and hint level.
enum DigMaterials {
    private static var topCache: [String: SCNMaterial] = [:]
    private static var sideCache: [Material: SCNMaterial] = [:]

    private static func make(_ img: CGImage?, tint: NSColor?) -> SCNMaterial {
        let m = SCNMaterial()
        m.diffuse.contents = img
        m.diffuse.mipFilter = .linear
        m.diffuse.wrapS = .repeat
        m.diffuse.wrapT = .repeat
        m.lightingModel = .lambert
        if let t = tint { m.multiply.contents = t }
        return m
    }

    /// Top face. `hint` 1 or 2 darkens it like disturbed soil; `glow` lightens the cursor cell.
    static func top(_ m: Material, hint: Int) -> SCNMaterial {
        let key = "\(m.rawValue)-\(hint)"
        if let c = topCache[key] { return c }
        let tint: NSColor? = hint == 0 ? nil : (hint == 1 ? NSColor(srgbRed: 0.8, green: 0.7, blue: 0.62, alpha: 1)
                                                          : NSColor(srgbRed: 0.62, green: 0.5, blue: 0.42, alpha: 1))
        let mat = make(DigTextures.material(m, side: false), tint: tint)
        topCache[key] = mat
        return mat
    }

    static func side(_ m: Material) -> SCNMaterial {
        if let c = sideCache[m] { return c }
        let mat = make(DigTextures.material(m, side: true), tint: nil)
        sideCache[m] = mat
        return mat
    }

    static let floor: SCNMaterial = {
        let m = make(DigTextures.floor(), tint: nil)
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(4, 4, 1)
        return m
    }()

    static func crack(_ stage: Int) -> SCNMaterial {
        let key = "crack-\(stage)"
        if let c = topCache[key] { return c }
        let m = SCNMaterial()
        m.diffuse.contents = DigTextures.cracks(stage)
        m.lightingModel = .lambert
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        m.isDoubleSided = false
        topCache[key] = m
        return m
    }

    static func flat(_ hex: UInt32, unlit: Bool = false, alpha: CGFloat = 1) -> SCNMaterial {
        ArtKit.mat(ArtKit.color(hex, alpha: alpha), unlit: unlit)
    }

    static func textured(_ key: String, _ img: CGImage?, repeat r: CGFloat = 1) -> SCNMaterial {
        if let c = topCache[key] { return c }
        let m = make(img, tint: nil)
        if r != 1 { m.diffuse.contentsTransform = SCNMatrix4MakeScale(r, r, 1) }
        topCache[key] = m
        return m
    }
}
