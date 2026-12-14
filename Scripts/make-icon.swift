// Draws the Excavating Egypt app icon with CoreGraphics at every macOS icon size.
//
// Usage: swift Scripts/make-icon.swift <output.iconset>
// Then:  iconutil -c icns <output.iconset> -o AppIcon.icns
//
// The design is drawn on a 1024 x 1024 canvas (macOS rounded-square grid: 824 pt body,
// 100 pt margin) and scaled. Small sizes drop fine detail and thicken outlines so the mark
// still reads at 16 and 32 px.

import AppKit
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: Palette (matches UI/Shared/Theme.swift)

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

let ink = rgb(0x2B1D0E)
let lapis = rgb(0x1F4E8C)
let lapisDeep = rgb(0x163A6B)
let turquoise = rgb(0x2AA7A0)
let gold = rgb(0xD9A441)
let goldLight = rgb(0xF4C95D)
let goldShade = rgb(0xB9802C)
let sunCore = rgb(0xFFD866)
let sand = rgb(0xE8D3A2)
let sandDeep = rgb(0xD9AE62)
let papyrus = rgb(0xF3E6C4)
let steel = rgb(0xC6D3E0)
let steelLight = rgb(0xF2F6FA)
let steelShade = rgb(0x8EA1B5)
let wood = rgb(0x9A5428)
let woodLight = rgb(0xC97A3E)
let brass = rgb(0xE0B04A)

// MARK: Drawing

struct Detail {
    let px: Int
    var rays: Bool { px >= 64 }
    var courses: Bool { px >= 128 }
    var trowel: Bool { px >= 32 }
    var highlights: Bool { px >= 64 }
    /// Outline width in 1024-canvas units: thicker when small so lines survive downsampling.
    var line: CGFloat {
        switch px {
        case ..<24: return 40
        case ..<48: return 30
        case ..<128: return 22
        default: return 16
        }
    }
}

func roundedSquare(_ r: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func polygon(_ pts: [CGPoint]) -> CGPath {
    let p = CGMutablePath()
    p.addLines(between: pts)
    p.closeSubpath()
    return p
}

func fillStroke(_ ctx: CGContext, _ path: CGPath, fill: CGColor, line: CGFloat, stroke: CGColor = ink) {
    ctx.addPath(path); ctx.setFillColor(fill); ctx.fillPath()
    ctx.addPath(path); ctx.setStrokeColor(stroke); ctx.setLineWidth(line); ctx.setLineJoin(.round); ctx.strokePath()
}

func drawIcon(_ ctx: CGContext, px: Int) {
    let d = Detail(px: px)
    let s = CGFloat(px) / 1024
    // Top-left origin, 1024 canvas.
    ctx.translateBy(x: 0, y: CGFloat(px))
    ctx.scaleBy(x: s, y: -s)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Small sizes use more of the canvas, as Apple's small icons do.
    let body: CGRect = px <= 32 ? CGRect(x: 40, y: 40, width: 944, height: 944) : CGRect(x: 100, y: 100, width: 824, height: 824)
    let radius = body.width * 0.225
    let shape = roundedSquare(body, radius: radius)

    // Drop shadow under the tile.
    if px >= 64 {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: rgb(0x000000, 0.35))
        ctx.addPath(shape); ctx.setFillColor(lapis); ctx.fillPath()
        ctx.restoreGState()
    }

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()

    // Map the 824 design box onto the body rect.
    ctx.saveGState()
    let k = body.width / 824
    ctx.translateBy(x: body.minX, y: body.minY)
    ctx.scaleBy(x: k, y: k)
    ctx.translateBy(x: -100, y: -100)

    // Sky: lapis at the top through turquoise to a warm horizon.
    let sky = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                         colors: [lapisDeep, lapis, turquoise, rgb(0xF6D58A)] as CFArray,
                         locations: [0, 0.3, 0.62, 0.9])!
    ctx.drawLinearGradient(sky, start: CGPoint(x: 512, y: 60), end: CGPoint(x: 512, y: 700), options: [.drawsAfterEndLocation])

    // Sun with rays.
    let sunC = CGPoint(x: 680, y: 345)
    if d.rays {
        // Soft rays: wedges used as a clip, filled with a gradient that fades out.
        ctx.saveGState()
        let n = 18
        for i in 0..<n {
            let a0 = CGFloat(i) / CGFloat(n) * .pi * 2
            let a1 = a0 + .pi / CGFloat(n) * 0.75
            let r: CGFloat = 640
            ctx.move(to: sunC)
            ctx.addLine(to: CGPoint(x: sunC.x + cos(a0) * r, y: sunC.y + sin(a0) * r))
            ctx.addLine(to: CGPoint(x: sunC.x + cos(a1) * r, y: sunC.y + sin(a1) * r))
            ctx.closePath()
        }
        ctx.clip()
        let rayFade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                 colors: [rgb(0xFFF0B8, 0.55), rgb(0xFFE7A0, 0.18), rgb(0xFFE7A0, 0)] as CFArray,
                                 locations: [0, 0.5, 1])!
        ctx.drawRadialGradient(rayFade, startCenter: sunC, startRadius: 100, endCenter: sunC, endRadius: 560, options: [])
        ctx.restoreGState()
    }
    let sunR: CGFloat = px <= 32 ? 150 : 130
    ctx.saveGState()
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [rgb(0xFFF2B8, 0.9), rgb(0xFFE08A, 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: sunC, startRadius: sunR * 0.8, endCenter: sunC, endRadius: sunR * 1.9, options: [])
    ctx.restoreGState()
    let sun = CGPath(ellipseIn: CGRect(x: sunC.x - sunR, y: sunC.y - sunR, width: sunR * 2, height: sunR * 2), transform: nil)
    fillStroke(ctx, sun, fill: sunCore, line: d.line * 0.8, stroke: rgb(0xE59A2F))

    // Far dune behind the pyramid.
    let farDune = CGMutablePath()
    farDune.move(to: CGPoint(x: 60, y: 690))
    farDune.addCurve(to: CGPoint(x: 560, y: 680), control1: CGPoint(x: 220, y: 640), control2: CGPoint(x: 400, y: 720))
    farDune.addCurve(to: CGPoint(x: 980, y: 640), control1: CGPoint(x: 720, y: 640), control2: CGPoint(x: 860, y: 620))
    farDune.addLine(to: CGPoint(x: 980, y: 1000))
    farDune.addLine(to: CGPoint(x: 60, y: 1000))
    farDune.closeSubpath()
    fillStroke(ctx, farDune, fill: sandDeep, line: d.line * 0.8)

    // The pyramid: lit left face, shaded right face, chunky outline.
    let apex = CGPoint(x: 420, y: 250)
    let baseL = CGPoint(x: 118, y: 745)
    let baseR = CGPoint(x: 760, y: 745)
    let ridgeFoot = CGPoint(x: 505, y: 745)
    let lit = polygon([apex, baseL, ridgeFoot])
    let shade = polygon([apex, ridgeFoot, baseR])
    ctx.addPath(lit); ctx.setFillColor(goldLight); ctx.fillPath()
    ctx.addPath(shade); ctx.setFillColor(goldShade); ctx.fillPath()
    if d.courses {
        // Stone courses.
        ctx.saveGState()
        ctx.addPath(polygon([apex, baseL, baseR])); ctx.clip()
        ctx.setLineWidth(7)
        ctx.setLineCap(.round)
        for i in 1..<6 {
            let t = CGFloat(i) / 6
            let y = apex.y + (baseL.y - apex.y) * t
            let xl = apex.x + (baseL.x - apex.x) * t
            let xm = apex.x + (ridgeFoot.x - apex.x) * t
            let xr = apex.x + (baseR.x - apex.x) * t
            ctx.setStrokeColor(rgb(0xC98F33, 0.55))
            ctx.move(to: CGPoint(x: xl, y: y)); ctx.addLine(to: CGPoint(x: xm, y: y)); ctx.strokePath()
            ctx.setStrokeColor(rgb(0x8E5E1E, 0.5))
            ctx.move(to: CGPoint(x: xm, y: y)); ctx.addLine(to: CGPoint(x: xr, y: y)); ctx.strokePath()
        }
        ctx.restoreGState()
    }
    // Gilded capstone.
    let capT: CGFloat = 0.16
    let cap = polygon([apex,
                       CGPoint(x: apex.x + (baseL.x - apex.x) * capT, y: apex.y + (baseL.y - apex.y) * capT),
                       CGPoint(x: apex.x + (baseR.x - apex.x) * capT, y: apex.y + (baseR.y - apex.y) * capT)])
    ctx.addPath(cap); ctx.setFillColor(rgb(0xFFF0B0)); ctx.fillPath()
    // Ridge line and outline.
    ctx.setStrokeColor(ink); ctx.setLineWidth(d.line * 0.7); ctx.setLineCap(.round)
    ctx.move(to: apex); ctx.addLine(to: ridgeFoot); ctx.strokePath()
    ctx.addPath(polygon([apex, baseL, baseR])); ctx.setLineWidth(d.line); ctx.setLineJoin(.round); ctx.strokePath()

    // Trowel, tip buried in the near dune, handle up to the right.
    if d.trowel { drawTrowel(ctx, d) }

    // Near dune across the bottom.
    let nearDune = CGMutablePath()
    nearDune.move(to: CGPoint(x: 60, y: 805))
    nearDune.addCurve(to: CGPoint(x: 540, y: 830), control1: CGPoint(x: 220, y: 750), control2: CGPoint(x: 400, y: 800))
    nearDune.addCurve(to: CGPoint(x: 980, y: 780), control1: CGPoint(x: 700, y: 865), control2: CGPoint(x: 860, y: 760))
    nearDune.addLine(to: CGPoint(x: 980, y: 1000))
    nearDune.addLine(to: CGPoint(x: 60, y: 1000))
    nearDune.closeSubpath()
    fillStroke(ctx, nearDune, fill: sand, line: d.line)
    if d.highlights {
        ctx.setStrokeColor(rgb(0xFFF6DC, 0.8)); ctx.setLineWidth(10); ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 150, y: 845))
        ctx.addCurve(to: CGPoint(x: 330, y: 835), control1: CGPoint(x: 210, y: 815), control2: CGPoint(x: 280, y: 820))
        ctx.strokePath()
    }

    ctx.restoreGState()   // design transform

    // Inner rim so the tile edge reads on dark and light Docks.
    ctx.addPath(shape)
    ctx.setStrokeColor(rgb(0x000000, 0.25))
    ctx.setLineWidth(px <= 32 ? 28 : 10)
    ctx.strokePath()
    ctx.restoreGState()   // clip
}

func drawTrowel(_ ctx: CGContext, _ d: Detail) {
    ctx.saveGState()
    // Local frame: x runs from the blade tip (0) to the end of the handle; y across.
    ctx.translateBy(x: 486, y: 905)
    ctx.rotate(by: -0.80)
    let w = d.line

    // Blade: archaeologist's pointing trowel.
    let blade = polygon([CGPoint(x: 0, y: 0), CGPoint(x: 290, y: -118), CGPoint(x: 312, y: -88),
                         CGPoint(x: 312, y: 88), CGPoint(x: 290, y: 118)])
    fillStroke(ctx, blade, fill: steel, line: w)
    if d.highlights {
        ctx.saveGState()
        ctx.addPath(blade); ctx.clip()
        ctx.addPath(polygon([CGPoint(x: 0, y: 0), CGPoint(x: 300, y: -130), CGPoint(x: 330, y: -130), CGPoint(x: 330, y: -4)]))
        ctx.setFillColor(steelLight); ctx.fillPath()
        ctx.addPath(polygon([CGPoint(x: 0, y: 0), CGPoint(x: 330, y: 4), CGPoint(x: 330, y: 130), CGPoint(x: 300, y: 130)]))
        ctx.setFillColor(steelShade); ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(blade); ctx.setStrokeColor(ink); ctx.setLineWidth(w); ctx.setLineJoin(.round); ctx.strokePath()
    }

    // Tang.
    let tang = CGPath(roundedRect: CGRect(x: 306, y: -15, width: 62, height: 30), cornerWidth: 10, cornerHeight: 10, transform: nil)
    fillStroke(ctx, tang, fill: steelShade, line: w * 0.8)
    // Brass ferrule.
    let ferrule = CGPath(roundedRect: CGRect(x: 360, y: -36, width: 42, height: 72), cornerWidth: 12, cornerHeight: 12, transform: nil)
    fillStroke(ctx, ferrule, fill: brass, line: w * 0.8)
    // Wooden handle.
    let handle = CGPath(roundedRect: CGRect(x: 396, y: -42, width: 160, height: 84), cornerWidth: 42, cornerHeight: 42, transform: nil)
    fillStroke(ctx, handle, fill: wood, line: w)
    if d.highlights {
        let hl = CGPath(roundedRect: CGRect(x: 418, y: -28, width: 110, height: 18), cornerWidth: 9, cornerHeight: 9, transform: nil)
        ctx.addPath(hl); ctx.setFillColor(woodLight); ctx.fillPath()
    }
    ctx.restoreGState()
}

// MARK: Output

func render(px: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.clear(CGRect(x: 0, y: 0, width: px, height: px))
    drawIcon(ctx, px: px)
    return ctx.makeImage()!
}

func writePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        throw NSError(domain: "make-icon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cannot write \(url.path)"])
    }
    CGImageDestinationAddImage(dest, image, nil)
    if !CGImageDestinationFinalize(dest) {
        throw NSError(domain: "make-icon", code: 2, userInfo: [NSLocalizedDescriptionKey: "Cannot finalise \(url.path)"])
    }
}

let args = CommandLine.arguments
guard args.count >= 2 else {
    FileHandle.standardError.write("usage: swift make-icon.swift <output.iconset>\n".data(using: .utf8)!)
    exit(64)
}
let outDir = URL(fileURLWithPath: args[1], isDirectory: true)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let sizes = [16, 32, 128, 256, 512]
for base in sizes {
    for scale in [1, 2] {
        let px = base * scale
        let name = scale == 1 ? "icon_\(base)x\(base).png" : "icon_\(base)x\(base)@2x.png"
        try writePNG(render(px: px), to: outDir.appendingPathComponent(name))
    }
}
print("Wrote \(sizes.count * 2) images to \(outDir.path)")
