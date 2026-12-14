import SceneKit
import AppKit
import GameCore

/// Palette and helpers handed to every shape builder. Models are built "standing", facing +z,
/// in loose units; `ArtifactModelFactory` fits them into the unit box afterwards.
struct ArtPalette {
    let main: NSColor
    let accent: NSColor
    let shinyMain: Bool
    let shinyAccent: Bool

    init(mainHex: UInt32, accentHex: UInt32) {
        main = ArtKit.color(mainHex)
        accent = ArtKit.color(accentHex)
        shinyMain = ArtKit.isGoldish(main)
        shinyAccent = ArtKit.isGoldish(accent)
    }

    var mMain: SCNMaterial { ArtKit.mat(main, shiny: shinyMain) }
    var mAccent: SCNMaterial { ArtKit.mat(accent, shiny: shinyAccent) }
    var mMainLight: SCNMaterial { ArtKit.mat(ArtKit.shade(main, 0.22), shiny: shinyMain) }
    var mMainDark: SCNMaterial { ArtKit.mat(ArtKit.shade(main, -0.25), shiny: shinyMain) }
    /// Incised lines: a deep shadow of the main colour.
    var mIncise: SCNMaterial { ArtKit.mat(ArtKit.shade(main, -0.55)) }
    var mInk: SCNMaterial { ArtKit.mat(ArtKit.color(0x1E1610)) }
    var mRed: SCNMaterial { ArtKit.mat(ArtKit.color(0xB5452C)) }
    var mLapis: SCNMaterial { ArtKit.mat(ArtKit.color(0x1F4E8C), shiny: true) }
    var mTurq: SCNMaterial { ArtKit.mat(ArtKit.color(0x2AA7A0), shiny: true) }
    var mGold: SCNMaterial { ArtKit.mat(ArtKit.color(0xE0B040), shiny: true) }
    var mWhite: SCNMaterial { ArtKit.mat(ArtKit.color(0xF2EAD8)) }
    var mSkin: SCNMaterial { ArtKit.mat(ArtKit.color(0xB9784A)) }
    var mEye: SCNMaterial { ArtKit.mat(ArtKit.color(0x15100C)) }
    /// Accent if it differs enough from main, otherwise a darker main.
    var mDetail: SCNMaterial {
        abs(ArtKit.luminance(main) - ArtKit.luminance(accent)) > 0.08 ? mAccent : mMainDark
    }
}

enum ArtifactShapeBuilder {
    typealias K = ArtKit

    static func build(_ shape: ArtifactShape, _ p: ArtPalette, seed: UInt64) -> SCNNode {
        let n = SCNNode()
        switch shape {
        case .stele: stele(n, p, seed)
        case .statue: statue(n, p)
        case .seatedStatue: scribe(n, p)
        case .pairStatue: pair(n, p)
        case .groupStatue: triad(n, p)
        case .bust: bust(n, p)
        case .colossalHead: colossalHead(n, p)
        case .mask: mask(n, p)
        case .palette: palette(n, p)
        case .papyrus: papyrus(n, p, seed)
        case .ostracon: ostracon(n, p, seed)
        case .tablet: tablet(n, p, seed)
        case .jewellery: jewellery(n, p)
        case .pectoral: pectoral(n, p)
        case .coffin: coffin(n, p, seed)
        case .boat: boat(n, p)
        case .portraitPanel: portrait(n, p)
        case .reliefSlab: reliefSlab(n, p)
        case .vessel: vessel(n, p)
        case .statuette: statuette(n, p)
        case .block: block(n, p, seed)
        }
        return n
    }

    // MARK: - Writing helpers

    /// Rows of little glyph marks inside a rectangle on a front face at depth `z`.
    static func glyphRows(_ n: SCNNode, _ m: SCNMaterial, x0: CGFloat, x1: CGFloat, y0: CGFloat, y1: CGFloat,
                          z: CGFloat, rows: Int, seed: UInt64, rule: Bool = true) {
        var r = K.Rand(seed)
        let rowH = (y1 - y0) / CGFloat(rows)
        for i in 0..<rows {
            let yTop = y1 - CGFloat(i) * rowH
            if rule { K.add(K.box(x1 - x0, rowH * 0.06, 0.008), m, to: n, at: K.v((x0 + x1) / 2, yTop - rowH * 0.03, z)) }
            var x = x0 + rowH * 0.1
            while x < x1 - rowH * 0.3 {
                let w = rowH * r.range(0.18, 0.5), h = rowH * r.range(0.3, 0.6)
                if x + w > x1 { break }
                K.add(K.box(w, h, 0.008), m, to: n, at: K.v(x + w / 2, yTop - rowH * 0.5, z))
                x += w + rowH * r.range(0.08, 0.22)
            }
        }
    }

    // MARK: - Flat things

    static func stele(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        let path = NSBezierPath()
        path.move(to: CGPoint(x: -0.3, y: 0))
        path.line(to: CGPoint(x: 0.3, y: 0))
        path.line(to: CGPoint(x: 0.3, y: 0.7))
        path.appendArc(withCenter: CGPoint(x: 0, y: 0.7), radius: 0.3, startAngle: 0, endAngle: 180)
        path.close()
        K.add(K.extrude(path, depth: 0.14, chamfer: 0.015), p.mMain, to: n)
        let z: CGFloat = 0.072
        // Winged sun disc in the lunette.
        K.add(K.cyl(0.05, 0.01), p.mDetail, to: n, at: K.v(0, 0.83, z), euler: K.v(.pi / 2, 0, 0))
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.2, 0.035, 0.01), p.mDetail, to: n, at: K.v(s * 0.13, 0.82, z), euler: K.v(0, 0, s * 0.18))
        }
        // An offering scene: two little figures facing a table.
        K.add(K.box(0.04, 0.16, 0.01), p.mIncise, to: n, at: K.v(-0.16, 0.6, z))
        K.add(K.sphere(0.025, seg: 6), p.mIncise, to: n, at: K.v(-0.16, 0.7, z), scale: K.v(1, 1, 0.3))
        K.add(K.box(0.04, 0.16, 0.01), p.mIncise, to: n, at: K.v(0.16, 0.6, z))
        K.add(K.sphere(0.025, seg: 6), p.mIncise, to: n, at: K.v(0.16, 0.7, z), scale: K.v(1, 1, 0.3))
        K.add(K.box(0.12, 0.02, 0.01), p.mIncise, to: n, at: K.v(0, 0.6, z))
        K.add(K.box(0.02, 0.08, 0.01), p.mIncise, to: n, at: K.v(0, 0.55, z))
        glyphRows(n, p.mIncise, x0: -0.24, x1: 0.24, y0: 0.06, y1: 0.48, z: z, rows: 5, seed: seed)
    }

    static func palette(_ n: SCNNode, _ p: ArtPalette) {
        let half: [CGPoint] = [CGPoint(x: 0, y: 0), CGPoint(x: 0.12, y: 0.04), CGPoint(x: 0.23, y: 0.2),
                               CGPoint(x: 0.29, y: 0.42), CGPoint(x: 0.3, y: 0.66), CGPoint(x: 0.27, y: 0.84),
                               CGPoint(x: 0.18, y: 0.96), CGPoint(x: 0.06, y: 1.0)]
        let pts = half + half.reversed().map { CGPoint(x: -$0.x, y: $0.y) }.filter { $0.x != 0 }
        K.add(K.extrude(K.polygon(pts), depth: 0.06, chamfer: 0.012), p.mMain, to: n)
        let z: CGFloat = 0.032
        // Two cow heads at the top corners.
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.05, seg: 8), p.mMainLight, to: n, at: K.v(s * 0.19, 0.88, z), scale: K.v(1, 1.1, 0.4))
            K.add(K.torus(0.035, 0.008, seg: 10), p.mMainLight, to: n, at: K.v(s * 0.19, 0.94, z), euler: K.v(.pi / 2, 0, 0), scale: K.v(1, 0.6, 1))
        }
        // The round cosmetic well, ringed by two long necks.
        K.add(K.torus(0.085, 0.016), p.mMainLight, to: n, at: K.v(0, 0.56, z), euler: K.v(.pi / 2, 0, 0))
        K.add(K.cyl(0.07, 0.01), p.mMainDark, to: n, at: K.v(0, 0.56, z - 0.004), euler: K.v(.pi / 2, 0, 0))
        for s: CGFloat in [-1, 1] {
            K.add(K.torus(0.14, 0.018, seg: 14), p.mMainLight, to: n, at: K.v(s * 0.02, 0.56, z), euler: K.v(.pi / 2, 0, 0), scale: K.v(0.85, 1, 1.25))
        }
        // A procession in a register below.
        K.add(K.box(0.4, 0.012, 0.01), p.mIncise, to: n, at: K.v(0, 0.33, z))
        for i in 0..<4 {
            let x = -0.15 + CGFloat(i) * 0.1
            K.add(K.box(0.035, 0.1, 0.01), p.mMainLight, to: n, at: K.v(x, 0.26, z))
            K.add(K.sphere(0.02, seg: 6), p.mMainLight, to: n, at: K.v(x, 0.33 - 0.0, z), scale: K.v(1, 1, 0.4))
        }
        K.add(K.box(0.2, 0.05, 0.01), p.mIncise, to: n, at: K.v(0, 0.12, z))
    }

    static func papyrus(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        let sheet = p.mMain
        K.add(K.box(0.8, 0.55, 0.01), sheet, to: n, at: K.v(0, 0.275, 0))
        // Curled-up edge on the right and a tighter roll on the left.
        K.add(K.cyl(0.045, 0.55, seg: 8), p.mMainDark, to: n, at: K.v(0.42, 0.275, 0.03))
        K.add(K.cyl(0.03, 0.55, seg: 8), p.mMainDark, to: n, at: K.v(-0.41, 0.275, 0.02))
        // Two columns of ink with a red heading.
        let z: CGFloat = 0.008
        K.add(K.box(0.3, 0.03, 0.004), p.mRed, to: n, at: K.v(-0.17, 0.48, z))
        K.add(K.box(0.3, 0.03, 0.004), p.mRed, to: n, at: K.v(0.17, 0.48, z))
        var r = K.Rand(seed)
        for col in 0..<2 {
            let cx: CGFloat = col == 0 ? -0.17 : 0.17
            for i in 0..<9 {
                let y = 0.42 - CGFloat(i) * 0.042
                let w = r.range(0.18, 0.3)
                K.add(K.box(w, 0.012, 0.004), p.mInk, to: n, at: K.v(cx - (0.3 - w) / 2, y, z))
            }
        }
        // A small vignette at the bottom left.
        K.add(K.box(0.03, 0.08, 0.004), p.mInk, to: n, at: K.v(-0.3, 0.06, z))
        K.add(K.sphere(0.018, seg: 6), p.mInk, to: n, at: K.v(-0.3, 0.115, z), scale: K.v(1, 1, 0.2))
    }

    static func ostracon(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        var r = K.Rand(seed)
        var pts: [CGPoint] = []
        let count = 9
        for i in 0..<count {
            let a = CGFloat(i) / CGFloat(count) * 2 * .pi
            let rad = r.range(0.75, 1.05)
            pts.append(CGPoint(x: cos(a) * 0.4 * rad, y: 0.36 + sin(a) * 0.34 * rad))
        }
        K.add(K.extrude(K.polygon(pts), depth: 0.05, chamfer: 0.01), p.mMain, to: n)
        let z: CGFloat = 0.027
        for row in 0..<3 {
            var x: CGFloat = -0.22
            let y = 0.5 - CGFloat(row) * 0.1
            while x < 0.2 {
                let w = r.range(0.03, 0.07)
                K.add(K.box(w, 0.016, 0.004), p.mInk, to: n, at: K.v(x + w / 2, y + r.range(-0.01, 0.01), z),
                      euler: K.v(0, 0, r.range(-0.4, 0.4)))
                x += w + r.range(0.02, 0.04)
            }
        }
        // A quick sketch in red.
        K.add(K.torus(0.06, 0.007, seg: 10), p.mRed, to: n, at: K.v(0.1, 0.18, z), euler: K.v(.pi / 2, 0, 0), scale: K.v(1.3, 1, 0.7))
    }

    static func tablet(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        K.add(K.box(0.55, 0.75, 0.12, chamfer: 0.04), p.mMain, to: n, at: K.v(0, 0.375, 0))
        var r = K.Rand(seed)
        let z: CGFloat = 0.062
        for row in 0..<11 {
            let y = 0.68 - CGFloat(row) * 0.058
            K.add(K.box(0.46, 0.006, 0.004), p.mIncise, to: n, at: K.v(0, y - 0.026, z))
            var x: CGFloat = -0.21
            while x < 0.2 {
                let w = r.range(0.015, 0.035)
                K.add(K.box(w, 0.03, 0.006), p.mIncise, to: n, at: K.v(x, y, z), euler: K.v(0, 0, r.range(-0.6, 0.6)))
                x += w + r.range(0.012, 0.03)
            }
        }
    }

    static func block(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        K.add(K.box(1.0, 0.62, 0.6, chamfer: 0.025), p.mMain, to: n, at: K.v(0, 0.31, 0))
        let z: CGFloat = 0.302
        // Cartouche: a rounded frame with a tie at the bottom.
        let outer = NSBezierPath(roundedRect: NSRect(x: -0.1, y: -0.2, width: 0.2, height: 0.4), xRadius: 0.1, yRadius: 0.1)
        K.add(K.extrude(outer, depth: 0.01), p.mDetail, to: n, at: K.v(0.22, 0.32, z))
        let inner = NSBezierPath(roundedRect: NSRect(x: -0.08, y: -0.18, width: 0.16, height: 0.36), xRadius: 0.08, yRadius: 0.08)
        K.add(K.extrude(inner, depth: 0.012), p.mMainLight, to: n, at: K.v(0.22, 0.32, z + 0.002))
        K.add(K.box(0.14, 0.02, 0.012), p.mDetail, to: n, at: K.v(0.22, 0.1, z))
        var r = K.Rand(seed)
        for i in 0..<4 {
            K.add(K.box(r.range(0.05, 0.1), 0.05, 0.01), p.mIncise, to: n, at: K.v(0.22, 0.43 - CGFloat(i) * 0.075, z + 0.006))
        }
        // A striding figure in raised relief.
        K.add(K.box(0.06, 0.2, 0.02), p.mMainLight, to: n, at: K.v(-0.22, 0.34, z))
        K.add(K.sphere(0.035, seg: 6), p.mMainLight, to: n, at: K.v(-0.22, 0.48, z), scale: K.v(1, 1, 0.5))
        K.add(K.box(0.025, 0.14, 0.02), p.mMainLight, to: n, at: K.v(-0.25, 0.17, z), euler: K.v(0, 0, 0.18))
        K.add(K.box(0.025, 0.14, 0.02), p.mMainLight, to: n, at: K.v(-0.19, 0.17, z), euler: K.v(0, 0, -0.18))
        K.add(K.box(0.012, 0.3, 0.01), p.mIncise, to: n, at: K.v(-0.36, 0.3, z), euler: K.v(0, 0, 0.0))
        K.add(K.box(0.9, 0.012, 0.01), p.mIncise, to: n, at: K.v(0, 0.56, z))
    }

    static func reliefSlab(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.9, 0.9, 0.12, chamfer: 0.012), p.mMain, to: n, at: K.v(0, 0.45, 0))
        let z: CGFloat = 0.06
        let c = K.v(0, 0.45, z)
        K.add(K.cyl(0.33, 0.03, seg: 20), p.mMainLight, to: n, at: K.add(c, K.v(0, 0, 0.012)), euler: K.v(.pi / 2, 0, 0))
        for (rr, pipe) in [(0.32, 0.01), (0.22, 0.008), (0.1, 0.008)] as [(CGFloat, CGFloat)] {
            K.add(K.torus(rr, pipe, seg: 22), p.mDetail, to: n, at: K.add(c, K.v(0, 0, 0.03)), euler: K.v(.pi / 2, 0, 0))
        }
        // Twelve little signs round the band.
        for i in 0..<12 {
            let a = CGFloat(i) / 12 * 2 * .pi
            K.add(K.box(0.04, 0.06, 0.02), p.mDetail, to: n,
                  at: K.add(c, K.v(cos(a) * 0.27, sin(a) * 0.27, 0.035)), euler: K.v(0, 0, a))
        }
        for i in 0..<6 {
            let a = CGFloat(i) / 6 * 2 * .pi + 0.3
            K.add(K.sphere(0.022, seg: 6), p.mDetail, to: n, at: K.add(c, K.v(cos(a) * 0.16, sin(a) * 0.16, 0.035)))
        }
        // Figures at the corners holding up the sky.
        for (sx, sy) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] as [(CGFloat, CGFloat)] {
            let fx = sx * 0.38, fy = 0.45 + sy * 0.34
            K.add(K.box(0.04, 0.12, 0.02), p.mMainLight, to: n, at: K.v(fx, fy, z + 0.01))
            K.add(K.sphere(0.025, seg: 6), p.mMainLight, to: n, at: K.v(fx, fy + 0.08, z + 0.01), scale: K.v(1, 1, 0.5))
        }
    }

    static func portrait(_ n: SCNNode, _ p: ArtPalette) {
        // Wooden board with a painted face.
        let w: CGFloat = 0.5, h: CGFloat = 0.72
        K.add(K.box(w, h, 0.03, chamfer: 0.006), p.mMain, to: n, at: K.v(0, h / 2, 0))
        let z: CGFloat = 0.016
        K.add(K.box(w * 0.9, h * 0.92, 0.004), p.mDetail, to: n, at: K.v(0, h / 2, z))
        let flat = K.v(1, 1, 0.12)
        K.add(K.sphere(0.15, seg: 12), p.mEye, to: n, at: K.v(0, 0.5, z + 0.004), scale: K.v(1.05, 0.85, 0.12))
        K.add(K.sphere(0.12, seg: 12), p.mSkin, to: n, at: K.v(0, 0.42, z + 0.008), scale: K.v(0.82, 1.05, 0.12))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.028, seg: 8), p.mWhite, to: n, at: K.v(s * 0.045, 0.45, z + 0.022), scale: K.v(1.3, 0.8, 0.12))
            K.add(K.sphere(0.016, seg: 6), p.mEye, to: n, at: K.v(s * 0.045, 0.45, z + 0.026), scale: flat)
            K.add(K.box(0.06, 0.01, 0.004), p.mEye, to: n, at: K.v(s * 0.045, 0.49, z + 0.024), euler: K.v(0, 0, -s * 0.15))
        }
        K.add(K.box(0.012, 0.06, 0.004), ArtKit.mat(ArtKit.color(0x8A5634)), to: n, at: K.v(0, 0.4, z + 0.026))
        K.add(K.box(0.05, 0.012, 0.004), p.mRed, to: n, at: K.v(0, 0.35, z + 0.026))
        // Tunic and a gold necklace.
        let tunic = K.polygon([CGPoint(x: -0.21, y: 0.04), CGPoint(x: 0.21, y: 0.04), CGPoint(x: 0.16, y: 0.25), CGPoint(x: -0.16, y: 0.25)])
        K.add(K.extrude(tunic, depth: 0.006), p.mWhite, to: n, at: K.v(0, 0, z + 0.004))
        K.add(K.box(0.04, 0.21, 0.004), p.mRed, to: n, at: K.v(-0.08, 0.145, z + 0.008))
        K.add(K.torus(0.07, 0.008, seg: 12), p.mGold, to: n, at: K.v(0, 0.25, z + 0.01), euler: K.v(.pi / 2, 0, 0), scale: K.v(1, 1, 0.5))
    }

    // MARK: - Figures

    /// A simple standing person; returns nothing, adds to `n`. `wig` colours the headdress.
    static func standingFigure(_ n: SCNNode, _ p: ArtPalette, x: CGFloat, scale s: CGFloat, wig: SCNMaterial, body: SCNMaterial, crown: Bool = false) {
        K.add(K.box(0.08 * s, 0.34 * s, 0.1 * s), body, to: n, at: K.v(x - 0.05 * s, 0.17 * s + 0.06, 0.05 * s))
        K.add(K.box(0.08 * s, 0.34 * s, 0.1 * s), body, to: n, at: K.v(x + 0.05 * s, 0.17 * s + 0.06, -0.03 * s))
        K.add(K.cone(0.1 * s, 0.14 * s, 0.16 * s), p.mWhite, to: n, at: K.v(x, 0.42 * s + 0.06, 0))
        K.add(K.box(0.25 * s, 0.25 * s, 0.13 * s, chamfer: 0.04 * s), body, to: n, at: K.v(x, 0.62 * s + 0.06, 0))
        for side: CGFloat in [-1, 1] {
            K.add(K.capsule(0.035 * s, 0.32 * s), body, to: n, at: K.v(x + side * 0.155 * s, 0.6 * s + 0.06, 0.01 * s))
        }
        K.add(K.cyl(0.04 * s, 0.06 * s), body, to: n, at: K.v(x, 0.77 * s + 0.06, 0))
        K.add(K.sphere(0.08 * s, seg: 10), body, to: n, at: K.v(x, 0.85 * s + 0.06, 0.005))
        K.add(K.sphere(0.086 * s, seg: 10), wig, to: n, at: K.v(x, 0.875 * s + 0.06, -0.022 * s), scale: K.v(1.05, 1, 1))
        for side: CGFloat in [-1, 1] {
            K.add(K.sphere(0.012 * s, seg: 6), p.mEye, to: n, at: K.v(x + side * 0.03 * s, 0.86 * s + 0.06, 0.076 * s))
        }
        if crown {
            K.add(K.cone(0.03 * s, 0.07 * s, 0.18 * s), p.mWhite, to: n, at: K.v(x, 1.0 * s + 0.06, -0.01))
            K.add(K.sphere(0.035 * s, seg: 6), p.mWhite, to: n, at: K.v(x, 1.09 * s + 0.06, -0.01))
        }
    }

    static func statue(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.42, 0.06, 0.5, chamfer: 0.01), p.mMainDark, to: n, at: K.v(0, 0.03, 0))
        K.add(K.box(0.16, 0.8, 0.08), p.mMain, to: n, at: K.v(0, 0.46, -0.11))
        standingFigure(n, p, x: 0, scale: 1, wig: p.mDetail, body: p.mMain, crown: false)
        // Nemes lappets for a royal look.
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.05, 0.13, 0.04), p.mDetail, to: n, at: K.v(s * 0.085, 0.84, 0.03))
        }
        K.add(K.cyl(0.022, 0.08), p.mDetail, to: n, at: K.v(0, 0.81, 0.07))
    }

    static func scribe(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.5, 0.06, 0.46, chamfer: 0.012), p.mMainDark, to: n, at: K.v(0, 0.03, 0))
        // Crossed legs.
        K.add(K.cyl(0.21, 0.1, seg: 14), p.mWhite, to: n, at: K.v(0, 0.11, 0.02), scale: K.v(1, 1, 0.72))
        K.add(K.capsule(0.05, 0.36), p.mSkin, to: n, at: K.v(0, 0.12, 0.13), euler: K.v(0, 0, .pi / 2))
        // Body.
        K.add(K.box(0.27, 0.3, 0.16, chamfer: 0.06), p.mMain, to: n, at: K.v(0, 0.32, -0.02))
        K.add(K.sphere(0.07, seg: 8), p.mMain, to: n, at: K.v(0, 0.24, 0.05), scale: K.v(1.4, 0.8, 0.9))
        // Papyrus on the lap and the arms reaching for it.
        K.add(K.box(0.24, 0.015, 0.11), p.mWhite, to: n, at: K.v(0, 0.17, 0.12))
        K.add(K.cyl(0.02, 0.11, seg: 6), p.mWhite, to: n, at: K.v(-0.12, 0.18, 0.12), euler: K.v(.pi / 2, 0, 0))
        for s: CGFloat in [-1, 1] {
            ArtKit.bar(from: K.v(s * 0.15, 0.42, -0.02), to: K.v(s * 0.13, 0.25, 0.06), radius: 0.035, p.mMain, in: n)
            ArtKit.bar(from: K.v(s * 0.13, 0.25, 0.06), to: K.v(s * 0.05, 0.19, 0.13), radius: 0.03, p.mMain, in: n)
        }
        // Head with a close wig and inlaid eyes.
        K.add(K.cyl(0.045, 0.06), p.mMain, to: n, at: K.v(0, 0.49, -0.02))
        K.add(K.sphere(0.09, seg: 12), p.mMain, to: n, at: K.v(0, 0.58, -0.01))
        K.add(K.sphere(0.095, seg: 12), p.mDetail, to: n, at: K.v(0, 0.61, -0.035), scale: K.v(1.05, 0.95, 1))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.022, seg: 8), p.mWhite, to: n, at: K.v(s * 0.035, 0.585, 0.07), scale: K.v(1.2, 0.8, 0.5))
            K.add(K.sphere(0.012, seg: 6), p.mEye, to: n, at: K.v(s * 0.035, 0.585, 0.08))
        }
    }

    static func seatedFigure(_ n: SCNNode, _ p: ArtPalette, x: CGFloat, s: CGFloat, wig: SCNMaterial, body: SCNMaterial) {
        // Shins and feet in front of the bench.
        for side: CGFloat in [-1, 1] {
            K.add(K.box(0.07 * s, 0.26 * s, 0.08 * s), body, to: n, at: K.v(x + side * 0.045 * s, 0.13 * s + 0.05, 0.12))
        }
        K.add(K.box(0.2 * s, 0.07 * s, 0.24 * s), p.mWhite, to: n, at: K.v(x, 0.3 * s + 0.05, 0.04))
        K.add(K.box(0.22 * s, 0.26 * s, 0.13 * s, chamfer: 0.04 * s), body, to: n, at: K.v(x, 0.48 * s + 0.05, -0.04))
        for side: CGFloat in [-1, 1] {
            K.add(K.capsule(0.032 * s, 0.24 * s), body, to: n, at: K.v(x + side * 0.13 * s, 0.42 * s + 0.05, 0), euler: K.v(0.5, 0, 0))
        }
        K.add(K.sphere(0.075 * s, seg: 10), body, to: n, at: K.v(x, 0.7 * s + 0.05, -0.03))
        K.add(K.box(0.18 * s, 0.2 * s, 0.13 * s, chamfer: 0.05 * s), wig, to: n, at: K.v(x, 0.68 * s + 0.05, -0.06))
        for side: CGFloat in [-1, 1] {
            K.add(K.sphere(0.012 * s, seg: 6), p.mEye, to: n, at: K.v(x + side * 0.028 * s, 0.71 * s + 0.05, 0.04))
        }
    }

    static func pair(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.74, 0.05, 0.42, chamfer: 0.01), p.mMainDark, to: n, at: K.v(0, 0.025, 0))
        K.add(K.box(0.72, 0.3, 0.26), p.mMain, to: n, at: K.v(0, 0.2, -0.06))
        K.add(K.box(0.74, 0.86, 0.06), p.mMain, to: n, at: K.v(0, 0.43, -0.2))
        seatedFigure(n, p, x: -0.17, s: 1.0, wig: p.mInk, body: p.mMain)
        seatedFigure(n, p, x: 0.17, s: 0.94, wig: p.mDetail, body: p.mMainLight)
        // His arm round her shoulders.
        ArtKit.bar(from: K.v(-0.06, 0.5, -0.03), to: K.v(0.1, 0.52, -0.05), radius: 0.025, p.mMain, in: n)
    }

    static func triad(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.8, 0.06, 0.4, chamfer: 0.01), p.mMainDark, to: n, at: K.v(0, 0.03, 0))
        K.add(K.box(0.8, 1.0, 0.07), p.mMain, to: n, at: K.v(0, 0.5, -0.17))
        standingFigure(n, p, x: -0.24, scale: 0.85, wig: p.mDetail, body: p.mMain)
        standingFigure(n, p, x: 0, scale: 1.0, wig: p.mDetail, body: p.mMain, crown: true)
        standingFigure(n, p, x: 0.24, scale: 0.85, wig: p.mInk, body: p.mMainLight)
    }

    static func bust(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.box(0.5, 0.18, 0.26, chamfer: 0.08), p.mSkinOr(p), to: n, at: K.v(0, 0.09, 0))
        // Broad collar in bands.
        for (i, m) in [p.mAccent, p.mGold, p.mTurq].enumerated() {
            K.add(K.cyl(0.2 - CGFloat(i) * 0.035, 0.02, seg: 16), m, to: n, at: K.v(0, 0.185 + CGFloat(i) * 0.012, 0.02), scale: K.v(1, 1, 0.6))
        }
        K.add(K.cyl(0.055, 0.2), p.mSkinOr(p), to: n, at: K.v(0, 0.3, 0.0), euler: K.v(0.12, 0, 0))
        K.add(K.sphere(0.12, seg: 14), p.mSkinOr(p), to: n, at: K.v(0, 0.47, 0.03), scale: K.v(0.82, 1.0, 0.95))
        // Tall flat-topped crown, tilted back, with a band.
        K.add(K.cone(0.15, 0.1, 0.3, seg: 14), p.mAccent, to: n, at: K.v(0, 0.66, -0.06), euler: K.v(-0.38, 0, 0))
        K.add(K.cyl(0.108, 0.03, seg: 14), p.mGold, to: n, at: K.v(0, 0.55, -0.02), euler: K.v(-0.38, 0, 0))
        K.add(K.cyl(0.018, 0.05, seg: 6), p.mGold, to: n, at: K.v(0, 0.56, 0.08), euler: K.v(-0.38, 0, 0))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.02, seg: 6), p.mWhite, to: n, at: K.v(s * 0.04, 0.48, 0.13), scale: K.v(1.3, 0.7, 0.5))
            K.add(K.sphere(0.01, seg: 6), p.mEye, to: n, at: K.v(s * 0.04, 0.48, 0.14))
            K.add(K.box(0.05, 0.008, 0.01), p.mEye, to: n, at: K.v(s * 0.04, 0.505, 0.135), euler: K.v(0, 0, -s * 0.1))
        }
        K.add(K.box(0.05, 0.014, 0.01), p.mRed, to: n, at: K.v(0, 0.41, 0.135))
    }

    static func colossalHead(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.cyl(0.2, 0.16, seg: 10), p.mMain, to: n, at: K.v(0, 0.08, 0))
        // Nemes headcloth fanning out behind and lappets in front of the shoulders.
        let nemes = K.polygon([CGPoint(x: -0.42, y: 0.1), CGPoint(x: 0.42, y: 0.1), CGPoint(x: 0.3, y: 0.6),
                               CGPoint(x: 0.2, y: 0.8), CGPoint(x: -0.2, y: 0.8), CGPoint(x: -0.3, y: 0.6)])
        K.add(K.extrude(nemes, depth: 0.3, chamfer: 0.03), p.mMain, to: n, at: K.v(0, 0.08, -0.12))
        for i in 0..<5 {
            let y = 0.28 + CGFloat(i) * 0.1
            K.add(K.box(0.66 - CGFloat(i) * 0.05, 0.03, 0.01), p.mDetail, to: n, at: K.v(0, y, 0.035))
        }
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.12, 0.34, 0.08), p.mMain, to: n, at: K.v(s * 0.27, 0.3, 0.1))
            for i in 0..<4 {
                K.add(K.box(0.125, 0.022, 0.085), p.mDetail, to: n, at: K.v(s * 0.27, 0.18 + CGFloat(i) * 0.075, 0.1))
            }
        }
        K.add(K.sphere(0.25, seg: 14), p.mMain, to: n, at: K.v(0, 0.52, 0.08), scale: K.v(0.85, 1.05, 0.85))
        K.add(K.cyl(0.04, 0.16, seg: 8), p.mMainDark, to: n, at: K.v(0, 0.22, 0.2), euler: K.v(0.25, 0, 0))
        K.add(K.cyl(0.025, 0.08, seg: 6), p.mDetail, to: n, at: K.v(0, 0.78, 0.25), euler: K.v(0.3, 0, 0))
        K.add(K.box(0.4, 0.04, 0.05), p.mDetail, to: n, at: K.v(0, 0.7, 0.2))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.04, seg: 8), p.mMainLight, to: n, at: K.v(s * 0.09, 0.57, 0.28), scale: K.v(1.5, 0.7, 0.5))
            K.add(K.sphere(0.018, seg: 6), p.mIncise, to: n, at: K.v(s * 0.09, 0.57, 0.3))
        }
        K.add(K.box(0.06, 0.1, 0.06), p.mMain, to: n, at: K.v(0, 0.5, 0.3))
        K.add(K.box(0.12, 0.02, 0.02), p.mIncise, to: n, at: K.v(0, 0.4, 0.29))
    }

    static func mask(_ n: SCNNode, _ p: ArtPalette) {
        let gold = p.mMain
        let stripe = p.mDetail
        // Nemes behind the face.
        let back = K.polygon([CGPoint(x: -0.44, y: 0.0), CGPoint(x: 0.44, y: 0.0), CGPoint(x: 0.4, y: 0.55),
                              CGPoint(x: 0.3, y: 0.86), CGPoint(x: 0.12, y: 0.98), CGPoint(x: -0.12, y: 0.98),
                              CGPoint(x: -0.3, y: 0.86), CGPoint(x: -0.4, y: 0.55)])
        K.add(K.extrude(back, depth: 0.16, chamfer: 0.03), gold, to: n, at: K.v(0, 0, -0.1))
        for i in 0..<7 {
            let y = 0.62 + CGFloat(i) * 0.05
            let w = 0.74 - CGFloat(i) * 0.07
            K.add(K.box(w, 0.022, 0.01), stripe, to: n, at: K.v(0, y, -0.015))
        }
        // Lappets with stripes.
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.14, 0.42, 0.06), gold, to: n, at: K.v(s * 0.29, 0.3, 0.04))
            for i in 0..<6 {
                K.add(K.box(0.145, 0.024, 0.065), stripe, to: n, at: K.v(s * 0.29, 0.12 + CGFloat(i) * 0.065, 0.04))
            }
        }
        // Broad collar.
        for (i, m) in [p.mLapis, gold, p.mTurq, gold, p.mRed].enumerated() {
            K.add(K.cyl(0.34 - CGFloat(i) * 0.04, 0.03, seg: 18), m, to: n, at: K.v(0, 0.06 + CGFloat(i) * 0.004, 0.06 + CGFloat(i) * 0.006), scale: K.v(1, 1, 0.45))
        }
        // Face.
        K.add(K.sphere(0.21, seg: 14), gold, to: n, at: K.v(0, 0.5, 0.08), scale: K.v(0.85, 1.05, 0.6))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.035, seg: 8), p.mWhite, to: n, at: K.v(s * 0.07, 0.55, 0.2), scale: K.v(1.4, 0.7, 0.4))
            K.add(K.sphere(0.018, seg: 6), p.mEye, to: n, at: K.v(s * 0.07, 0.55, 0.214))
            K.add(K.box(0.1, 0.014, 0.012), p.mLapis, to: n, at: K.v(s * 0.075, 0.6, 0.2), euler: K.v(0, 0, -s * 0.12))
        }
        K.add(K.box(0.04, 0.08, 0.04), gold, to: n, at: K.v(0, 0.48, 0.2))
        K.add(K.box(0.07, 0.016, 0.01), ArtKit.mat(ArtKit.shade(p.main, -0.3), shiny: true), to: n, at: K.v(0, 0.41, 0.2))
        // Beard, vulture and cobra on the brow.
        K.add(K.cyl(0.03, 0.16, seg: 8), stripe, to: n, at: K.v(0, 0.24, 0.17), euler: K.v(0.35, 0, 0))
        K.add(K.sphere(0.026, seg: 6), gold, to: n, at: K.v(-0.02, 0.7, 0.18))
        K.add(K.cyl(0.014, 0.07, seg: 6), p.mLapis, to: n, at: K.v(0.022, 0.71, 0.18))
    }

    static func coffin(_ n: SCNNode, _ p: ArtPalette, _ seed: UInt64) {
        let half: [CGPoint] = [CGPoint(x: 0.0, y: 0.0), CGPoint(x: 0.11, y: 0.0), CGPoint(x: 0.14, y: 0.12),
                               CGPoint(x: 0.16, y: 0.42), CGPoint(x: 0.2, y: 0.68), CGPoint(x: 0.22, y: 0.76),
                               CGPoint(x: 0.2, y: 0.84), CGPoint(x: 0.17, y: 0.92), CGPoint(x: 0.11, y: 0.985),
                               CGPoint(x: 0.04, y: 1.0)]
        let pts = half.filter { $0.x != 0 } + half.reversed().filter { $0.x != 0 }.map { CGPoint(x: -$0.x, y: $0.y) }
        K.add(K.extrude(K.polygon(pts), depth: 0.26, chamfer: 0.05), p.mMain, to: n)
        let z: CGFloat = 0.132
        // Wig lappets and the face.
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.07, 0.2, 0.02), p.mLapis, to: n, at: K.v(s * 0.12, 0.78, z))
            for i in 0..<4 { K.add(K.box(0.072, 0.012, 0.022), p.mGold, to: n, at: K.v(s * 0.12, 0.71 + CGFloat(i) * 0.045, z)) }
        }
        K.add(K.box(0.24, 0.06, 0.02), p.mLapis, to: n, at: K.v(0, 0.95, z - 0.02))
        K.add(K.sphere(0.085, seg: 12), p.mDetail, to: n, at: K.v(0, 0.86, z + 0.01), scale: K.v(0.8, 1, 0.4))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.014, seg: 6), p.mEye, to: n, at: K.v(s * 0.028, 0.875, z + 0.042))
        }
        // Collar bands.
        for (i, m) in [p.mRed, p.mGold, p.mTurq, p.mGold].enumerated() {
            K.add(K.box(0.34 - CGFloat(i) * 0.02, 0.022, 0.016), m, to: n, at: K.v(0, 0.73 - CGFloat(i) * 0.024, z))
        }
        // Crossed arms.
        K.add(K.capsule(0.025, 0.26), p.mDetail, to: n, at: K.v(0, 0.58, z + 0.012), euler: K.v(0, 0, 1.05))
        K.add(K.capsule(0.025, 0.26), p.mDetail, to: n, at: K.v(0, 0.58, z + 0.016), euler: K.v(0, 0, -1.05))
        // Wings and a column of text down the legs.
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.12, 0.05, 0.012), p.mDetail, to: n, at: K.v(s * 0.08, 0.46, z - 0.006), euler: K.v(0, 0, s * 0.18))
        }
        K.add(K.box(0.07, 0.36, 0.01), p.mWhite, to: n, at: K.v(0, 0.22, z - 0.004))
        var r = K.Rand(seed)
        for i in 0..<8 {
            K.add(K.box(r.range(0.02, 0.05), 0.025, 0.006), p.mInk, to: n, at: K.v(0, 0.38 - CGFloat(i) * 0.042, z + 0.002))
        }
        K.add(K.box(0.18, 0.07, 0.04), p.mMain, to: n, at: K.v(0, 0.035, z - 0.02))
    }

    static func jewellery(_ n: SCNNode, _ p: ArtPalette) {
        let colours = [p.mMain, p.mAccent, p.mTurq, p.mRed, p.mLapis]
        for row in 0..<4 {
            let rad = 0.22 + CGFloat(row) * 0.07
            let count = 11 + row * 3
            let bead = K.sphere(0.024 + CGFloat(row) * 0.002, seg: 6)
            for i in 0..<count {
                let a = .pi * (1.1 + 0.8 * CGFloat(i) / CGFloat(count - 1))
                let m = colours[(i + row) % colours.count]
                let g = bead.copy() as! SCNGeometry
                K.add(g, m, to: n, at: K.v(cos(a) * rad, 0.55 + sin(a) * rad, 0), scale: K.v(1, row == 3 ? 1.6 : 1, 0.8))
            }
        }
        // Falcon-head terminals.
        for s: CGFloat in [-1, 1] {
            let a = CGFloat.pi * (s < 0 ? 1.08 : 1.92)
            K.add(K.box(0.07, 0.25, 0.03), p.mGold, to: n, at: K.v(cos(a) * 0.32, 0.55 + sin(a) * 0.32 + 0.04, 0), euler: K.v(0, 0, s * 0.1))
            K.add(K.sphere(0.045, seg: 8), p.mGold, to: n, at: K.v(cos(a) * 0.32, 0.55 + sin(a) * 0.32 + 0.19, 0))
        }
        K.add(K.torus(0.2, 0.012, seg: 18), p.mGold, to: n, at: K.v(0, 0.55, 0), euler: K.v(.pi / 2, 0, 0), scale: K.v(1, 1, 1))
    }

    static func pectoral(_ n: SCNNode, _ p: ArtPalette) {
        let frame = p.mMain
        // Shrine-shaped frame: floor, posts and a cornice.
        K.add(K.box(0.8, 0.06, 0.06), frame, to: n, at: K.v(0, 0.03, 0))
        for s: CGFloat in [-1, 1] {
            K.add(K.box(0.06, 0.62, 0.06), frame, to: n, at: K.v(s * 0.36, 0.34, 0), euler: K.v(0, 0, s * 0.06))
        }
        K.add(K.box(0.86, 0.08, 0.08), frame, to: n, at: K.v(0, 0.66, 0.0))
        K.add(K.box(0.8, 0.03, 0.07), p.mLapis, to: n, at: K.v(0, 0.71, 0.0))
        // Cloisonne inlay behind.
        let inlay = [p.mLapis, p.mTurq, p.mRed, p.mAccent]
        for row in 0..<5 {
            for col in 0..<6 {
                K.add(K.box(0.1, 0.1, 0.02), inlay[(row + col) % inlay.count], to: n,
                      at: K.v(-0.27 + CGFloat(col) * 0.108, 0.1 + CGFloat(row) * 0.108, -0.02))
            }
        }
        for i in 0..<7 { K.add(K.box(0.008, 0.55, 0.026), frame, to: n, at: K.v(-0.324 + CGFloat(i) * 0.108, 0.34, -0.015)) }
        // Central scarab with spread wings and a sun disc.
        K.add(K.sphere(0.11, seg: 10), p.mLapis, to: n, at: K.v(0, 0.33, 0.04), scale: K.v(0.8, 1, 0.5))
        K.add(K.box(0.004, 0.18, 0.03), frame, to: n, at: K.v(0, 0.31, 0.09))
        K.add(K.sphere(0.06, seg: 8), p.mRed, to: n, at: K.v(0, 0.5, 0.03), scale: K.v(1, 1, 0.4))
        for s: CGFloat in [-1, 1] {
            for f in 0..<3 {
                K.add(K.box(0.22 - CGFloat(f) * 0.04, 0.03, 0.02), f % 2 == 0 ? frame : p.mTurq, to: n,
                      at: K.v(s * (0.16 + CGFloat(f) * 0.01), 0.36 - CGFloat(f) * 0.04, 0.03), euler: K.v(0, 0, s * 0.35))
            }
        }
        K.add(K.torus(0.05, 0.012, seg: 10), frame, to: n, at: K.v(-0.25, 0.75, 0), euler: K.v(.pi / 2, 0, 0))
        K.add(K.torus(0.05, 0.012, seg: 10), frame, to: n, at: K.v(0.25, 0.75, 0), euler: K.v(.pi / 2, 0, 0))
    }

    // MARK: - Objects

    static func boat(_ n: SCNNode, _ p: ArtPalette) {
        // Side profile along x, extruded across the beam.
        var bottom: [CGPoint] = []
        for i in 0...10 {
            let x = -0.44 + CGFloat(i) * 0.088
            bottom.append(CGPoint(x: x, y: 0.12 * pow(x / 0.44, 2)))
        }
        let prow = [CGPoint(x: 0.5, y: 0.2), CGPoint(x: 0.55, y: 0.33), CGPoint(x: 0.5, y: 0.31), CGPoint(x: 0.42, y: 0.16)]
        var deck: [CGPoint] = []
        for i in 0...8 {
            let x = 0.38 - CGFloat(i) * 0.095
            deck.append(CGPoint(x: x, y: 0.12 + 0.05 * pow(x / 0.4, 2)))
        }
        let stern = [CGPoint(x: -0.42, y: 0.17), CGPoint(x: -0.5, y: 0.3), CGPoint(x: -0.53, y: 0.27), CGPoint(x: -0.49, y: 0.17)]
        let hull = K.polygon(bottom + prow + deck + stern)
        K.add(K.extrude(hull, depth: 0.16, chamfer: 0.02), p.mMain, to: n)
        K.add(K.box(0.78, 0.015, 0.15), p.mMainLight, to: n, at: K.v(0, 0.125, 0))
        // Cabin and a front canopy.
        K.add(K.box(0.22, 0.1, 0.11), p.mDetail, to: n, at: K.v(0.02, 0.18, 0))
        K.add(K.box(0.26, 0.015, 0.13), p.mMainDark, to: n, at: K.v(0.02, 0.24, 0))
        for (x, z) in [(0.2, 0.05), (0.2, -0.05), (0.3, 0.05), (0.3, -0.05)] as [(CGFloat, CGFloat)] {
            K.add(K.cyl(0.006, 0.1, seg: 5), p.mMainDark, to: n, at: K.v(x, 0.18, z))
        }
        K.add(K.box(0.13, 0.012, 0.12), p.mMainDark, to: n, at: K.v(0.25, 0.235, 0))
        // Oars.
        for i in 0..<5 {
            let x = -0.25 + CGFloat(i) * 0.12
            for s: CGFloat in [-1, 1] {
                ArtKit.bar(from: K.v(x, 0.14, s * 0.07), to: K.v(x - 0.06, -0.02, s * 0.3), radius: 0.008, p.mMainDark, in: n)
                K.add(K.box(0.02, 0.006, 0.06), p.mMainDark, to: n, at: K.v(x - 0.06, -0.02, s * 0.3))
            }
        }
        for s: CGFloat in [-1, 1] {
            ArtKit.bar(from: K.v(-0.36, 0.24, s * 0.05), to: K.v(-0.55, -0.02, s * 0.12), radius: 0.01, p.mMainDark, in: n)
        }
    }

    static func vessel(_ n: SCNNode, _ p: ArtPalette) {
        K.add(K.cone(0.09, 0.11, 0.05), p.mMainDark, to: n, at: K.v(0, 0.025, 0))
        K.add(K.sphere(0.22, seg: 14), p.mMain, to: n, at: K.v(0, 0.3, 0), scale: K.v(1, 1.15, 1))
        K.add(K.cone(0.08, 0.17, 0.12, seg: 12), p.mMain, to: n, at: K.v(0, 0.52, 0))
        K.add(K.cyl(0.075, 0.12, seg: 12), p.mMain, to: n, at: K.v(0, 0.62, 0))
        K.add(K.torus(0.085, 0.02, seg: 14), p.mMainLight, to: n, at: K.v(0, 0.68, 0))
        K.add(K.cyl(0.224, 0.04, seg: 14), p.mDetail, to: n, at: K.v(0, 0.36, 0))
        K.add(K.cyl(0.2, 0.02, seg: 14), p.mDetail, to: n, at: K.v(0, 0.22, 0))
        for i in 0..<8 {
            let a = CGFloat(i) / 8 * 2 * .pi
            K.add(K.sphere(0.018, seg: 6), p.mDetail, to: n, at: K.v(cos(a) * 0.205, 0.29, sin(a) * 0.205))
        }
        for s: CGFloat in [-1, 1] {
            K.add(K.torus(0.07, 0.016, seg: 10), p.mMain, to: n, at: K.v(s * 0.19, 0.5, 0), euler: K.v(.pi / 2, 0, 0))
        }
    }

    static func statuette(_ n: SCNNode, _ p: ArtPalette) {
        // A mummiform figure, like a shabti.
        K.add(K.box(0.18, 0.05, 0.14), p.mMain, to: n, at: K.v(0, 0.025, 0.01))
        K.add(K.capsule(0.11, 0.66), p.mMain, to: n, at: K.v(0, 0.36, 0), scale: K.v(1, 1, 0.72))
        K.add(K.sphere(0.09, seg: 10), p.mMain, to: n, at: K.v(0, 0.66, 0.02))
        let wig = K.polygon([CGPoint(x: -0.12, y: 0.0), CGPoint(x: 0.12, y: 0.0), CGPoint(x: 0.1, y: 0.2), CGPoint(x: -0.1, y: 0.2)])
        K.add(K.extrude(wig, depth: 0.12, chamfer: 0.02), p.mDetail, to: n, at: K.v(0, 0.53, -0.03))
        for s: CGFloat in [-1, 1] {
            K.add(K.sphere(0.012, seg: 6), p.mEye, to: n, at: K.v(s * 0.03, 0.67, 0.1))
            K.add(K.sphere(0.03, seg: 6), p.mMainLight, to: n, at: K.v(s * 0.04, 0.47, 0.08))
            K.add(K.box(0.012, 0.1, 0.01), p.mDetail, to: n, at: K.v(s * 0.05, 0.43, 0.085), euler: K.v(0, 0, s * 0.2))
        }
        for i in 0..<5 {
            K.add(K.box(0.16, 0.012, 0.01), p.mDetail, to: n, at: K.v(0, 0.35 - CGFloat(i) * 0.055, 0.075))
        }
    }
}

extension ArtPalette {
    /// Busts are usually painted: use a warm skin tone if the main colour is stone-pale.
    func mSkinOr(_ p: ArtPalette) -> SCNMaterial {
        ArtKit.luminance(main) > 0.75 ? mSkin : mMain
    }
}
