import SwiftUI
import GameCore

/// Draws a recognisable 2D picture of an artifact from its shape and colours.
/// Used by the clean and restore puzzles (rendered once to an image, then reused).
enum TentArtifactPainter {
    /// Logical size of the picture. The puzzles work in these units.
    static let size = CGSize(width: 360, height: 440)

    static func draw(_ spec: ArtifactSpec, in ctx: GraphicsContext, rect: CGRect) {
        let pen = Pen(r: rect, base: spec.colorHex, accent: spec.accentHex, text: inscriptionText(spec))
        switch spec.shape {
        case .stele: pen.stele(ctx)
        case .reliefSlab: pen.relief(ctx)
        case .block: pen.block(ctx)
        case .statue: pen.figure(ctx, in: pen.sub(0.1, 0.02, 0.8, 0.96), variant: 0, withBase: true)
        case .statuette: pen.figure(ctx, in: pen.sub(0.2, 0.12, 0.6, 0.84), variant: 0, withBase: true)
        case .seatedStatue: pen.seated(ctx)
        case .pairStatue: pen.pair(ctx, count: 2)
        case .groupStatue: pen.pair(ctx, count: 3)
        case .bust: pen.bust(ctx)
        case .colossalHead: pen.head(ctx, collar: false)
        case .mask: pen.head(ctx, collar: true)
        case .palette: pen.palette(ctx)
        case .papyrus: pen.papyrus(ctx)
        case .ostracon: pen.ostracon(ctx)
        case .tablet: pen.tablet(ctx)
        case .jewellery: pen.jewellery(ctx)
        case .pectoral: pen.pectoral(ctx)
        case .coffin: pen.coffin(ctx)
        case .boat: pen.boat(ctx)
        case .portraitPanel: pen.portrait(ctx)
        case .vessel: pen.vessel(ctx)
        }
    }

    static func inscriptionText(_ spec: ArtifactSpec) -> String {
        if let ins = spec.inscription, !ins.signs.isEmpty { return ins.signs.map(\.char).joined() }
        // ankh, djed pillar, wedjat eye, was sceptre: common decorative signs.
        return "\u{132F9}\u{132BD}\u{13080}\u{130F9}"
    }
}

/// Renders the painted picture once per artifact and keeps it.
@MainActor
enum TentArtifactImageCache {
    private static var cache: [String: CGImage] = [:]

    static func image(for spec: ArtifactSpec) -> CGImage? {
        if let c = cache[spec.id] { return c }
        let s = TentArtifactPainter.size
        let view = Canvas { ctx, size in
            TentArtifactPainter.draw(spec, in: ctx, rect: CGRect(origin: .zero, size: size))
        }
        .frame(width: s.width, height: s.height)
        let r = ImageRenderer(content: view)
        r.scale = 2
        guard let img = r.cgImage else { return nil }
        if cache.count > 24 { cache.removeAll() }
        cache[spec.id] = img
        return img
    }

    /// Alpha of the picture sampled on a cols x rows grid (row 0 at the top), 0...1.
    nonisolated static func alphaGrid(_ image: CGImage, cols: Int, rows: Int) -> [Float] {
        var data = [UInt8](repeating: 0, count: cols * rows * 4)
        let ok: Bool = data.withUnsafeMutableBytes { buf in
            guard let c = CGContext(data: buf.baseAddress, width: cols, height: rows, bitsPerComponent: 8,
                                    bytesPerRow: cols * 4, space: CGColorSpaceCreateDeviceRGB(),
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .medium
            c.draw(image, in: CGRect(x: 0, y: 0, width: cols, height: rows))
            return true
        }
        guard ok else { return [Float](repeating: 1, count: cols * rows) }
        // CGContext memory starts at the top row.
        var out = [Float](repeating: 0, count: cols * rows)
        for i in 0..<(cols * rows) { out[i] = Float(data[i * 4 + 3]) / 255 }
        return out
    }
}

// MARK: - Drawing helpers

private func shade(_ hex: UInt32, _ f: Double) -> Color {
    func c(_ v: UInt32) -> Double { min(1, Double(v & 0xFF) / 255 * f) }
    return Color(.sRGB, red: c(hex >> 16), green: c(hex >> 8), blue: c(hex), opacity: 1)
}

private struct Pen {
    let r: CGRect
    let base: UInt32
    let accent: UInt32
    let text: String

    var fill: Color { shade(base, 1) }
    var dark: Color { shade(base, 0.72) }
    var light: Color { shade(base, 1.18) }
    var acc: Color { shade(accent, 1) }
    var accDark: Color { shade(accent, 0.7) }
    let line = Theme.ink.opacity(0.6)

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: r.minX + x * r.width, y: r.minY + y * r.height, width: w * r.width, height: h * r.height)
    }
    func sub(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Pen {
        Pen(r: rect(x, y, w, h), base: base, accent: accent, text: text)
    }
    func poly(_ pts: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        guard let f = pts.first else { return path }
        path.move(to: p(f.0, f.1))
        for q in pts.dropFirst() { path.addLine(to: p(q.0, q.1)) }
        path.closeSubpath()
        return path
    }
    func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: rect(cx - rx, cy - ry, rx * 2, ry * 2))
    }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, corner: CGFloat = 0) -> Path {
        Path(roundedRect: rect(x, y, w, h), cornerRadius: corner * r.width)
    }
    func lineSeg(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat)) -> Path {
        var path = Path()
        path.move(to: p(a.0, a.1))
        path.addLine(to: p(b.0, b.1))
        return path
    }

    func solid(_ ctx: GraphicsContext, _ path: Path, _ color: Color, outline: Bool = true, width: CGFloat = 2.5) {
        ctx.fill(path, with: .color(color))
        if outline { ctx.stroke(path, with: .color(line), lineWidth: width) }
    }

    /// Hieroglyphs in a row centred on (x, y).
    func glyphRow(_ ctx: GraphicsContext, _ s: String, x: CGFloat, y: CGFloat, size: CGFloat, color: Color) {
        guard !s.isEmpty else { return }
        ctx.draw(Text(s).font(Theme.glyph(size)).foregroundStyle(color), at: p(x, y), anchor: .center)
    }
    /// Hieroglyphs in a column starting at the top.
    func glyphColumn(_ ctx: GraphicsContext, _ s: String, x: CGFloat, top: CGFloat, bottom: CGFloat, size: CGFloat, color: Color) {
        let chars = Array(s)
        guard !chars.isEmpty else { return }
        let step = size / r.height * 1.05
        var y = top + step / 2
        var i = 0
        while y < bottom {
            ctx.draw(Text(String(chars[i % chars.count])).font(Theme.glyph(size)).foregroundStyle(color), at: p(x, y), anchor: .center)
            y += step
            i += 1
        }
    }
    /// Text split into lines of `perLine` signs.
    func chunks(_ perLine: Int) -> [String] {
        let chars = Array(text)
        guard !chars.isEmpty else { return [] }
        var out: [String] = []
        var i = 0
        while i < chars.count { out.append(String(chars[i..<min(chars.count, i + perLine)])); i += perLine }
        return out
    }

    // MARK: Shapes

    func stele(_ ctx: GraphicsContext) {
        let body = UnevenRoundedRectangle(topLeadingRadius: r.width * 0.3, bottomLeadingRadius: 6,
                                          bottomTrailingRadius: 6, topTrailingRadius: r.width * 0.3)
            .path(in: rect(0.16, 0.05, 0.68, 0.9))
        solid(ctx, body, fill)
        let inner = UnevenRoundedRectangle(topLeadingRadius: r.width * 0.25, bottomLeadingRadius: 4,
                                           bottomTrailingRadius: 4, topTrailingRadius: r.width * 0.25)
            .path(in: rect(0.21, 0.09, 0.58, 0.82))
        ctx.stroke(inner, with: .color(accDark), lineWidth: 3)
        // Winged sun disc.
        ctx.fill(poly([(0.3, 0.17), (0.46, 0.15), (0.46, 0.2), (0.32, 0.21)]), with: .color(acc))
        ctx.fill(poly([(0.7, 0.17), (0.54, 0.15), (0.54, 0.2), (0.68, 0.21)]), with: .color(acc))
        solid(ctx, ellipse(0.5, 0.175, 0.045, 0.037), shade(accent, 1.25), width: 1.5)
        // Offering scene: a seated figure and an offering table.
        let fig = sub(0.24, 0.24, 0.28, 0.3)
        fig.solid(ctx, fig.ellipse(0.5, 0.2, 0.16, 0.13), acc, width: 1.5)
        fig.solid(ctx, fig.poly([(0.35, 0.33), (0.65, 0.33), (0.7, 0.65), (0.3, 0.65)]), acc, width: 1.5)
        fig.solid(ctx, fig.box(0.25, 0.65, 0.6, 0.12), accDark, width: 1.5)
        ctx.fill(box(0.56, 0.36, 0.14, 0.03), with: .color(accDark))
        ctx.fill(box(0.62, 0.39, 0.02, 0.12), with: .color(accDark))
        ctx.fill(ellipse(0.6, 0.33, 0.03, 0.025), with: .color(shade(accent, 1.2)))
        ctx.fill(ellipse(0.66, 0.32, 0.03, 0.03), with: .color(shade(accent, 1.2)))
        // Registers of text.
        for (i, y) in [0.58, 0.69, 0.8].enumerated() {
            ctx.stroke(lineSeg((0.22, CGFloat(y) - 0.055), (0.78, CGFloat(y) - 0.055)), with: .color(accDark.opacity(0.7)), lineWidth: 1.5)
            let rows = chunks(5)
            if !rows.isEmpty { glyphRow(ctx, rows[i % rows.count], x: 0.5, y: CGFloat(y), size: 30, color: Theme.ink.opacity(0.75)) }
        }
    }

    func relief(_ ctx: GraphicsContext) {
        let slab = poly([(0.06, 0.14), (0.9, 0.1), (0.95, 0.2), (0.93, 0.86), (0.8, 0.9), (0.08, 0.88), (0.04, 0.6)])
        solid(ctx, slab, fill)
        ctx.stroke(box(0.12, 0.18, 0.62, 0.64), with: .color(dark), lineWidth: 2)
        // A striding figure in raised relief, in profile.
        let fig = sub(0.18, 0.2, 0.45, 0.6)
        fig.solid(ctx, fig.ellipse(0.5, 0.1, 0.12, 0.08), acc, width: 1.5)
        fig.solid(ctx, fig.poly([(0.36, 0.19), (0.66, 0.19), (0.6, 0.5), (0.4, 0.5)]), acc, width: 1.5)
        fig.solid(ctx, fig.poly([(0.36, 0.5), (0.64, 0.5), (0.7, 0.66), (0.32, 0.66)]), light, width: 1.5)
        fig.solid(ctx, fig.poly([(0.4, 0.66), (0.48, 0.66), (0.4, 0.98), (0.32, 0.98)]), acc, width: 1.5)
        fig.solid(ctx, fig.poly([(0.54, 0.66), (0.62, 0.66), (0.74, 0.98), (0.66, 0.98)]), acc, width: 1.5)
        fig.solid(ctx, fig.poly([(0.64, 0.22), (0.92, 0.36), (0.9, 0.42), (0.62, 0.3)]), acc, width: 1.5)
        glyphColumn(ctx, text, x: 0.83, top: 0.16, bottom: 0.84, size: 30, color: Theme.ink.opacity(0.75))
    }

    func block(_ ctx: GraphicsContext) {
        let b = poly([(0.06, 0.16), (0.94, 0.14), (0.96, 0.84), (0.05, 0.86)])
        solid(ctx, b, fill)
        ctx.stroke(lineSeg((0.06, 0.5), (0.95, 0.49)), with: .color(dark.opacity(0.6)), lineWidth: 1.5)
        let cart = box(0.2, 0.26, 0.6, 0.18, corner: 0.09)
        ctx.fill(cart, with: .color(light))
        ctx.stroke(cart, with: .color(accDark), lineWidth: 4)
        let rows = chunks(6)
        if let first = rows.first { glyphRow(ctx, first, x: 0.5, y: 0.35, size: 36, color: Theme.ink.opacity(0.8)) }
        glyphRow(ctx, rows.count > 1 ? rows[1] : (rows.first ?? ""), x: 0.5, y: 0.66, size: 40, color: accDark)
    }

    /// A standing figure inside this pen's rect. variant 1 wears a long dress.
    func figure(_ ctx: GraphicsContext, in f: Pen, variant: Int, withBase: Bool) {
        if withBase { f.solid(ctx, f.box(0.22, 0.9, 0.56, 0.09), dark) }
        f.solid(ctx, f.box(0.4, 0.16, 0.2, 0.75), dark, width: 1.5)          // back pillar
        if variant == 1 {
            f.solid(ctx, f.poly([(0.36, 0.48), (0.64, 0.48), (0.6, 0.9), (0.4, 0.9)]), light)
        } else {
            f.solid(ctx, f.box(0.39, 0.6, 0.09, 0.3), fill)                  // legs, left forward
            f.solid(ctx, f.box(0.53, 0.62, 0.09, 0.28), fill)
            f.solid(ctx, f.poly([(0.36, 0.48), (0.64, 0.48), (0.67, 0.63), (0.33, 0.63)]), light)  // kilt
        }
        f.solid(ctx, f.poly([(0.3, 0.24), (0.7, 0.24), (0.62, 0.5), (0.38, 0.5)]), fill)     // torso
        f.solid(ctx, f.box(0.26, 0.25, 0.08, 0.27, corner: 0.03), fill)                     // arms
        f.solid(ctx, f.box(0.66, 0.25, 0.08, 0.27, corner: 0.03), fill)
        // Broad collar.
        ctx.stroke(f.lineSeg((0.36, 0.27), (0.64, 0.27)), with: .color(acc), lineWidth: 5)
        // Head with wig or headdress.
        f.solid(ctx, f.poly([(0.36, 0.06), (0.64, 0.06), (0.69, 0.25), (0.31, 0.25)]), acc)
        f.solid(ctx, f.ellipse(0.5, 0.15, 0.1, 0.085), fill)
        ctx.fill(f.ellipse(0.46, 0.14, 0.018, 0.012), with: .color(Theme.ink))
        ctx.fill(f.ellipse(0.54, 0.14, 0.018, 0.012), with: .color(Theme.ink))
        ctx.stroke(f.lineSeg((0.47, 0.19), (0.53, 0.19)), with: .color(Theme.ink.opacity(0.6)), lineWidth: 1.5)
    }

    func pair(_ ctx: GraphicsContext, count: Int) {
        solid(ctx, box(0.04, 0.88, 0.92, 0.09), dark)
        let w = 0.92 / CGFloat(count)
        for i in 0..<count {
            let h: CGFloat = i == count - 1 && count == 3 ? 0.6 : 0.85
            figure(ctx, in: sub(0.04 + w * CGFloat(i), 0.88 - h, w, h + 0.01), variant: i % 2, withBase: false)
        }
    }

    func seated(_ ctx: GraphicsContext) {
        solid(ctx, box(0.22, 0.88, 0.62, 0.09), dark)
        solid(ctx, box(0.26, 0.46, 0.38, 0.42), dark)                                       // throne
        ctx.stroke(box(0.3, 0.52, 0.3, 0.3), with: .color(acc.opacity(0.8)), lineWidth: 3)
        solid(ctx, poly([(0.32, 0.24), (0.62, 0.24), (0.6, 0.5), (0.36, 0.5)]), fill)       // torso
        solid(ctx, box(0.36, 0.46, 0.38, 0.09, corner: 0.02), light)                        // lap
        solid(ctx, box(0.64, 0.5, 0.09, 0.36), fill)                                        // shins
        solid(ctx, box(0.64, 0.84, 0.16, 0.04), fill)                                       // feet
        solid(ctx, box(0.52, 0.34, 0.2, 0.06, corner: 0.02), fill)                          // forearm on knee
        ctx.stroke(lineSeg((0.38, 0.27), (0.6, 0.27)), with: .color(acc), lineWidth: 5)
        solid(ctx, poly([(0.37, 0.05), (0.61, 0.05), (0.66, 0.25), (0.32, 0.25)]), acc)
        solid(ctx, ellipse(0.5, 0.14, 0.09, 0.08), fill)
        ctx.fill(ellipse(0.53, 0.13, 0.016, 0.011), with: .color(Theme.ink))
        glyphColumn(ctx, text, x: 0.3, top: 0.5, bottom: 0.86, size: 22, color: Theme.ink.opacity(0.6))
    }

    func bust(_ ctx: GraphicsContext) {
        var shoulders = Path()
        shoulders.move(to: p(0.12, 0.96))
        shoulders.addQuadCurve(to: p(0.5, 0.62), control: p(0.14, 0.64))
        shoulders.addQuadCurve(to: p(0.88, 0.96), control: p(0.86, 0.64))
        shoulders.closeSubpath()
        solid(ctx, shoulders, fill)
        for (i, y) in [0.72, 0.77, 0.82].enumerated() {
            var band = Path()
            band.move(to: p(0.22, CGFloat(y)))
            band.addQuadCurve(to: p(0.78, CGFloat(y)), control: p(0.5, CGFloat(y) + 0.1))
            ctx.stroke(band, with: .color(i == 1 ? acc : accDark), lineWidth: 7)
        }
        solid(ctx, box(0.42, 0.5, 0.16, 0.16), fill)                                      // neck
        solid(ctx, ellipse(0.5, 0.42, 0.15, 0.18), fill)                                    // face
        solid(ctx, poly([(0.33, 0.04), (0.69, 0.02), (0.68, 0.32), (0.34, 0.32)]), acc)     // tall flat crown
        ctx.stroke(lineSeg((0.34, 0.27), (0.68, 0.27)), with: .color(shade(accent, 1.4)), lineWidth: 4)
        ctx.fill(ellipse(0.45, 0.41, 0.025, 0.014), with: .color(Theme.ink))
        ctx.fill(ellipse(0.57, 0.41, 0.025, 0.014), with: .color(Theme.ink))
        ctx.stroke(lineSeg((0.51, 0.43), (0.52, 0.49)), with: .color(Theme.ink.opacity(0.4)), lineWidth: 1.5)
        ctx.fill(ellipse(0.51, 0.53, 0.04, 0.012), with: .color(shade(0xA0402A, 1)))
    }

    func head(_ ctx: GraphicsContext, collar: Bool) {
        if collar {
            for (i, rr) in [0.46, 0.4, 0.34].enumerated() {
                let c = ellipse(0.5, 0.86, CGFloat(rr), CGFloat(rr) * 0.45)
                solid(ctx, c, i % 2 == 0 ? acc : fill, width: 1.5)
            }
        }
        // Striped nemes headcloth.
        let nemes = poly([(0.2, 0.16), (0.8, 0.16), (0.9, 0.76), (0.66, 0.8), (0.34, 0.8), (0.1, 0.76)])
        solid(ctx, nemes, fill)
        var stripes = ctx
        stripes.clip(to: nemes)
        var y: CGFloat = 0.18
        while y < 0.82 {
            stripes.stroke(lineSeg((0.05, y), (0.95, y + 0.03)), with: .color(acc), lineWidth: 6)
            y += 0.06
        }
        var top = Path()
        top.move(to: p(0.22, 0.2))
        top.addQuadCurve(to: p(0.78, 0.2), control: p(0.5, -0.02))
        top.closeSubpath()
        solid(ctx, top, fill)
        // Face.
        solid(ctx, ellipse(0.5, 0.45, 0.2, 0.25), light)
        solid(ctx, box(0.45, 0.68, 0.1, 0.16, corner: 0.03), acc)                            // beard
        ctx.stroke(lineSeg((0.3, 0.26), (0.7, 0.26)), with: .color(acc), lineWidth: 5)       // brow band
        solid(ctx, ellipse(0.5, 0.2, 0.035, 0.05), acc, width: 1.5)                          // uraeus
        for x in [0.41, 0.59] as [CGFloat] {
            ctx.fill(ellipse(x, 0.41, 0.05, 0.02), with: .color(Color.white.opacity(0.9)))
            ctx.fill(ellipse(x, 0.41, 0.02, 0.018), with: .color(Theme.ink))
            ctx.stroke(lineSeg((x - 0.06, 0.41), (x + 0.07, 0.42)), with: .color(Theme.ink), lineWidth: 2)
        }
        ctx.stroke(lineSeg((0.5, 0.44), (0.49, 0.53)), with: .color(Theme.ink.opacity(0.45)), lineWidth: 2)
        ctx.stroke(lineSeg((0.44, 0.59), (0.56, 0.59)), with: .color(shade(0x8A3A2A, 1)), lineWidth: 3)
    }

    func palette(_ ctx: GraphicsContext) {
        var s = Path()
        s.move(to: p(0.5, 0.04))
        s.addQuadCurve(to: p(0.86, 0.34), control: p(0.86, 0.06))
        s.addQuadCurve(to: p(0.5, 0.96), control: p(0.9, 0.8))
        s.addQuadCurve(to: p(0.14, 0.34), control: p(0.1, 0.8))
        s.addQuadCurve(to: p(0.5, 0.04), control: p(0.14, 0.06))
        solid(ctx, s, fill)
        // Two long-necked beasts whose necks wrap the grinding circle.
        for flip in [false, true] {
            var neck = Path()
            let sx: CGFloat = flip ? 1 : 0
            func fx(_ x: CGFloat) -> CGFloat { flip ? 1 - x : x }
            neck.move(to: p(fx(0.24), 0.8))
            neck.addQuadCurve(to: p(fx(0.38), 0.24), control: p(fx(0.18 + sx * 0), 0.4))
            ctx.stroke(neck, with: .color(accDark), lineWidth: 12)
            solid(ctx, ellipse(fx(0.4), 0.22, 0.05, 0.035), accDark, width: 1.5)
        }
        solid(ctx, ellipse(0.5, 0.48, 0.1, 0.08), dark)
        ctx.stroke(ellipse(0.5, 0.48, 0.13, 0.105), with: .color(acc), lineWidth: 3)
        ctx.stroke(lineSeg((0.3, 0.76), (0.7, 0.76)), with: .color(dark), lineWidth: 2)
        glyphRow(ctx, String(text.prefix(3)), x: 0.5, y: 0.84, size: 26, color: Theme.ink.opacity(0.6))
    }

    func papyrus(_ ctx: GraphicsContext) {
        solid(ctx, box(0.1, 0.12, 0.8, 0.76), light)
        // Fibre texture.
        var y: CGFloat = 0.15
        while y < 0.87 { ctx.stroke(lineSeg((0.1, y), (0.9, y)), with: .color(dark.opacity(0.18)), lineWidth: 1); y += 0.025 }
        solid(ctx, box(0.04, 0.1, 0.08, 0.8, corner: 0.04), dark)
        solid(ctx, box(0.88, 0.1, 0.08, 0.8, corner: 0.04), dark)
        ctx.stroke(lineSeg((0.16, 0.18), (0.84, 0.18)), with: .color(shade(0xB5452C, 1)), lineWidth: 3)
        for (i, x) in [0.24, 0.4, 0.56, 0.72].enumerated() {
            glyphColumn(ctx, String(text.dropFirst(i)), x: CGFloat(x), top: 0.22, bottom: 0.84, size: 26,
                        color: i == 0 ? shade(0xB5452C, 1) : Theme.ink.opacity(0.85))
        }
    }

    func ostracon(_ ctx: GraphicsContext) {
        let flake = poly([(0.14, 0.18), (0.48, 0.08), (0.82, 0.16), (0.92, 0.46), (0.84, 0.82), (0.5, 0.92), (0.18, 0.84), (0.08, 0.52)])
        solid(ctx, flake, fill)
        // A quick sketch: a cat or a figure in red and black ink.
        let sketch = sub(0.25, 0.18, 0.5, 0.4)
        ctx.stroke(sketch.ellipse(0.5, 0.55, 0.32, 0.22), with: .color(shade(0xB5452C, 1)), lineWidth: 3)
        ctx.stroke(sketch.ellipse(0.78, 0.3, 0.14, 0.13), with: .color(Theme.ink.opacity(0.8)), lineWidth: 3)
        ctx.stroke(sketch.poly([(0.7, 0.2), (0.72, 0.06), (0.8, 0.18)]), with: .color(Theme.ink.opacity(0.8)), lineWidth: 2.5)
        ctx.stroke(sketch.lineSeg((0.2, 0.6), (0.02, 0.3)), with: .color(Theme.ink.opacity(0.8)), lineWidth: 3)
        let rows = chunks(4)
        for (i, row) in rows.prefix(2).enumerated() {
            glyphRow(ctx, row, x: 0.5, y: 0.66 + CGFloat(i) * 0.11, size: 26, color: acc)
        }
    }

    func tablet(_ ctx: GraphicsContext) {
        solid(ctx, box(0.12, 0.08, 0.76, 0.84, corner: 0.06), fill)
        ctx.stroke(box(0.16, 0.12, 0.68, 0.76, corner: 0.04), with: .color(dark), lineWidth: 2)
        let rows = chunks(5)
        for i in 0..<6 {
            let y = 0.2 + CGFloat(i) * 0.115
            ctx.stroke(lineSeg((0.18, y + 0.05), (0.82, y + 0.05)), with: .color(dark.opacity(0.5)), lineWidth: 1)
            if !rows.isEmpty { glyphRow(ctx, rows[i % rows.count], x: 0.5, y: y, size: 26, color: i == 0 ? accDark : Theme.ink.opacity(0.75)) }
        }
    }

    func jewellery(_ ctx: GraphicsContext) {
        var cord = Path()
        cord.move(to: p(0.16, 0.12))
        cord.addQuadCurve(to: p(0.84, 0.12), control: p(0.5, 1.05))
        ctx.stroke(cord, with: .color(dark), lineWidth: 3)
        let n = 17
        for i in 0..<n {
            let t = CGFloat(i) / CGFloat(n - 1)
            // Point on the quad curve.
            let x = (1 - t) * (1 - t) * 0.16 + 2 * (1 - t) * t * 0.5 + t * t * 0.84
            let y = (1 - t) * (1 - t) * 0.12 + 2 * (1 - t) * t * 1.05 + t * t * 0.12
            let big = i % 2 == 0
            solid(ctx, ellipse(x, y, big ? 0.045 : 0.03, big ? 0.038 : 0.026), big ? fill : acc, width: 1.5)
        }
        solid(ctx, poly([(0.38, 0.6), (0.62, 0.6), (0.56, 0.86), (0.44, 0.86)]), fill)
        solid(ctx, ellipse(0.5, 0.72, 0.07, 0.07), acc, width: 1.5)
        glyphRow(ctx, "\u{13080}", x: 0.5, y: 0.72, size: 26, color: Theme.ink.opacity(0.8))
    }

    func pectoral(_ ctx: GraphicsContext) {
        let frame = poly([(0.14, 0.82), (0.2, 0.2), (0.8, 0.2), (0.86, 0.82)])
        solid(ctx, frame, light)
        ctx.stroke(poly([(0.19, 0.78), (0.24, 0.25), (0.76, 0.25), (0.81, 0.78)]), with: .color(fill), lineWidth: 8)
        // Wings.
        for side in [-1.0, 1.0] as [CGFloat] {
            let w = poly([(0.5, 0.48), (0.5 + side * 0.3, 0.36), (0.5 + side * 0.32, 0.46), (0.5 + side * 0.06, 0.6)])
            solid(ctx, w, acc, width: 1.5)
            for k in 1...3 {
                let t = CGFloat(k) / 4
                ctx.stroke(lineSeg((0.5 + side * 0.05, 0.52), (0.5 + side * (0.1 + 0.2 * t), 0.4 + t * 0.06)),
                           with: .color(accDark), lineWidth: 1.5)
            }
        }
        solid(ctx, ellipse(0.5, 0.52, 0.08, 0.12), fill)                                    // scarab
        ctx.stroke(lineSeg((0.5, 0.44), (0.5, 0.64)), with: .color(dark), lineWidth: 2)
        solid(ctx, ellipse(0.5, 0.33, 0.06, 0.05), shade(0xC0392B, 1.1), width: 1.5)          // sun disc
        solid(ctx, box(0.3, 0.84, 0.4, 0.06, corner: 0.02), acc)
    }

    func coffin(_ ctx: GraphicsContext) {
        var s = Path()
        s.move(to: p(0.5, 0.02))
        s.addQuadCurve(to: p(0.78, 0.2), control: p(0.78, 0.02))
        s.addQuadCurve(to: p(0.66, 0.96), control: p(0.86, 0.6))
        s.addLine(to: p(0.34, 0.96))
        s.addQuadCurve(to: p(0.22, 0.2), control: p(0.14, 0.6))
        s.addQuadCurve(to: p(0.5, 0.02), control: p(0.22, 0.02))
        solid(ctx, s, fill)
        // Wig lappets.
        solid(ctx, poly([(0.26, 0.1), (0.36, 0.06), (0.36, 0.34), (0.24, 0.34)]), acc, width: 1.5)
        solid(ctx, poly([(0.74, 0.1), (0.64, 0.06), (0.64, 0.34), (0.76, 0.34)]), acc, width: 1.5)
        solid(ctx, ellipse(0.5, 0.17, 0.12, 0.12), light)
        ctx.fill(ellipse(0.46, 0.16, 0.022, 0.012), with: .color(Theme.ink))
        ctx.fill(ellipse(0.54, 0.16, 0.022, 0.012), with: .color(Theme.ink))
        // Broad collar.
        var c = ctx
        c.clip(to: s)
        for (i, rr) in [0.26, 0.22, 0.18].enumerated() {
            c.stroke(ellipse(0.5, 0.3, CGFloat(rr), CGFloat(rr) * 0.45), with: .color(i % 2 == 0 ? acc : accDark), lineWidth: 8)
        }
        // Central text column.
        ctx.fill(box(0.43, 0.46, 0.14, 0.46), with: .color(light))
        glyphColumn(ctx, text, x: 0.5, top: 0.47, bottom: 0.9, size: 22, color: Theme.ink.opacity(0.8))
    }

    func boat(_ ctx: GraphicsContext) {
        var hull = Path()
        hull.move(to: p(0.03, 0.46))
        hull.addQuadCurve(to: p(0.97, 0.46), control: p(0.5, 0.92))
        hull.addQuadCurve(to: p(0.03, 0.46), control: p(0.5, 0.72))
        solid(ctx, hull, fill)
        ctx.stroke(lineSeg((0.5, 0.62), (0.5, 0.16)), with: .color(dark), lineWidth: 5)    // mast
        solid(ctx, poly([(0.32, 0.2), (0.68, 0.2), (0.64, 0.48), (0.36, 0.48)]), light)       // sail
        solid(ctx, box(0.38, 0.5, 0.24, 0.12, corner: 0.01), acc)                            // cabin
        for i in 0..<5 {
            let x = 0.24 + CGFloat(i) * 0.13
            ctx.stroke(lineSeg((x, 0.64), (x - 0.06, 0.82)), with: .color(dark), lineWidth: 3)
        }
        solid(ctx, ellipse(0.05, 0.44, 0.03, 0.04), acc, width: 1.5)
        solid(ctx, ellipse(0.95, 0.44, 0.03, 0.04), acc, width: 1.5)
        // Water line.
        var w = Path()
        w.move(to: p(0.05, 0.86))
        for i in 1...8 { w.addQuadCurve(to: p(0.05 + 0.1125 * CGFloat(i), 0.86), control: p(0.05 + 0.1125 * (CGFloat(i) - 0.5), 0.83)) }
        ctx.stroke(w, with: .color(Theme.lapis.opacity(0.5)), lineWidth: 3)
    }

    func portrait(_ ctx: GraphicsContext) {
        let panel = UnevenRoundedRectangle(topLeadingRadius: r.width * 0.2, bottomLeadingRadius: 4,
                                           bottomTrailingRadius: 4, topTrailingRadius: r.width * 0.2)
            .path(in: rect(0.16, 0.04, 0.68, 0.92))
        solid(ctx, panel, fill)
        var inner = ctx
        inner.clip(to: panel)
        inner.fill(box(0.16, 0.04, 0.68, 0.92), with: .color(accDark.opacity(0.55)))
        // Tunic with a clavus stripe.
        var tunic = Path()
        tunic.move(to: p(0.16, 0.96))
        tunic.addQuadCurve(to: p(0.84, 0.96), control: p(0.5, 0.52))
        tunic.closeSubpath()
        inner.fill(tunic, with: .color(light))
        inner.stroke(lineSeg((0.36, 0.78), (0.34, 0.96)), with: .color(shade(0x8E2C3C, 1)), lineWidth: 8)
        inner.fill(box(0.43, 0.56, 0.14, 0.16), with: .color(shade(0xC08A5E, 1)))                 // neck
        inner.fill(ellipse(0.5, 0.4, 0.17, 0.22), with: .color(shade(0xB98055, 1)))              // hair
        inner.fill(ellipse(0.5, 0.46, 0.14, 0.18), with: .color(shade(0xC99268, 1)))              // face
        var hair = Path()
        hair.move(to: p(0.34, 0.4))
        hair.addQuadCurve(to: p(0.66, 0.4), control: p(0.5, 0.12))
        hair.addQuadCurve(to: p(0.34, 0.4), control: p(0.5, 0.3))
        inner.fill(hair, with: .color(shade(0x2B1D0E, 1)))
        for x in [0.44, 0.56] as [CGFloat] {
            inner.fill(ellipse(x, 0.44, 0.04, 0.022), with: .color(Color.white.opacity(0.9)))
            inner.fill(ellipse(x, 0.44, 0.02, 0.02), with: .color(Theme.ink))
        }
        inner.stroke(lineSeg((0.5, 0.47), (0.49, 0.54)), with: .color(Theme.ink.opacity(0.4)), lineWidth: 2)
        inner.fill(ellipse(0.5, 0.58, 0.035, 0.01), with: .color(shade(0x8A3A2A, 1)))
        ctx.stroke(panel, with: .color(line), lineWidth: 2.5)
    }

    func vessel(_ ctx: GraphicsContext) {
        var s = Path()
        s.move(to: p(0.36, 0.06))
        s.addLine(to: p(0.64, 0.06))
        s.addLine(to: p(0.6, 0.18))
        s.addQuadCurve(to: p(0.82, 0.48), control: p(0.86, 0.22))
        s.addQuadCurve(to: p(0.6, 0.94), control: p(0.8, 0.84))
        s.addLine(to: p(0.4, 0.94))
        s.addQuadCurve(to: p(0.18, 0.48), control: p(0.2, 0.84))
        s.addQuadCurve(to: p(0.4, 0.18), control: p(0.14, 0.22))
        s.closeSubpath()
        solid(ctx, ellipse(0.17, 0.32, 0.05, 0.07), dark)
        solid(ctx, ellipse(0.83, 0.32, 0.05, 0.07), dark)
        solid(ctx, s, fill)
        var bands = ctx
        bands.clip(to: s)
        for (i, y) in [0.3, 0.36, 0.7].enumerated() {
            bands.stroke(lineSeg((0.1, CGFloat(y)), (0.9, CGFloat(y))), with: .color(i == 2 ? accDark : acc), lineWidth: i == 2 ? 4 : 7)
        }
        // A frieze of lotus-like loops.
        for i in 0..<5 {
            let x = 0.3 + CGFloat(i) * 0.1
            bands.stroke(ellipse(x, 0.53, 0.035, 0.07), with: .color(accDark), lineWidth: 2.5)
        }
        ctx.fill(ellipse(0.5, 0.07, 0.14, 0.02), with: .color(dark))
    }
}
