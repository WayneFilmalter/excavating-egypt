import SceneKit
import AppKit
import simd

/// Small SceneKit toolbox shared by the museum hall and the map board.
/// Everything is generated in code; materials and geometries are cached so scenes share them.
enum DioramaKit {

    // MARK: Colours and materials

    static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: r, green: g, blue: b, alpha: a)
    }

    private static var materialCache: [String: SCNMaterial] = [:]

    /// A shared, flat-looking (Lambert) material. Do not mutate the result.
    static func material(_ hex: UInt32, emission: CGFloat = 0, alpha: CGFloat = 1, constant: Bool = false) -> SCNMaterial {
        let key = "\(hex)-\(emission)-\(alpha)-\(constant)"
        if let m = materialCache[key] { return m }
        let m = SCNMaterial()
        let c = color(hex)
        m.diffuse.contents = c
        m.lightingModel = constant ? .constant : .lambert
        if emission > 0 { m.emission.contents = c.withAlphaComponent(1).blended(withFraction: 1 - emission, of: .black) }
        if alpha < 1 {
            m.transparency = alpha
            m.blendMode = .alpha
            m.writesToDepthBuffer = false
        }
        m.locksAmbientWithDiffuse = true
        materialCache[key] = m
        return m
    }

    /// Material that draws nothing but still takes clicks (for generous hit areas).
    static let invisible: SCNMaterial = {
        let m = SCNMaterial()
        m.colorBufferWriteMask = []
        m.writesToDepthBuffer = false
        return m
    }()

    // MARK: Nodes

    static func v(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> SCNVector3 { SCNVector3(x, y, z) }

    static func node(_ g: SCNGeometry, _ m: SCNMaterial? = nil, _ x: CGFloat = 0, _ y: CGFloat = 0, _ z: CGFloat = 0) -> SCNNode {
        if let m { g.materials = [m] }
        let n = SCNNode(geometry: g)
        n.position = SCNVector3(x, y, z)
        return n
    }

    /// Box whose bottom sits at `y`.
    @discardableResult
    static func box(_ parent: SCNNode, w: CGFloat, h: CGFloat, l: CGFloat, hex: UInt32,
                    x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, chamfer: CGFloat = 0) -> SCNNode {
        let n = node(SCNBox(width: w, height: h, length: l, chamferRadius: chamfer), material(hex), x, y + h / 2, z)
        parent.addChildNode(n)
        return n
    }

    /// Cylinder whose bottom sits at `y`.
    @discardableResult
    static func cylinder(_ parent: SCNNode, r: CGFloat, h: CGFloat, hex: UInt32, segments: Int = 10,
                         x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, emission: CGFloat = 0) -> SCNNode {
        let g = SCNCylinder(radius: r, height: h)
        g.radialSegmentCount = segments
        let n = node(g, material(hex, emission: emission), x, y + h / 2, z)
        parent.addChildNode(n)
        return n
    }

    /// Cone whose bottom sits at `y`.
    @discardableResult
    static func cone(_ parent: SCNNode, bottom: CGFloat, top: CGFloat, h: CGFloat, hex: UInt32, segments: Int = 10,
                     x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0) -> SCNNode {
        let g = SCNCone(topRadius: top, bottomRadius: bottom, height: h)
        g.radialSegmentCount = segments
        let n = node(g, material(hex), x, y + h / 2, z)
        parent.addChildNode(n)
        return n
    }

    @discardableResult
    static func sphere(_ parent: SCNNode, r: CGFloat, hex: UInt32, segments: Int = 8,
                       x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0, emission: CGFloat = 0) -> SCNNode {
        let g = SCNSphere(radius: r)
        g.segmentCount = segments
        let n = node(g, material(hex, emission: emission), x, y, z)
        parent.addChildNode(n)
        return n
    }

    /// Square pyramid standing on `y`.
    @discardableResult
    static func pyramid(_ parent: SCNNode, base: CGFloat, h: CGFloat, hex: UInt32,
                        x: CGFloat = 0, y: CGFloat = 0, z: CGFloat = 0) -> SCNNode {
        let n = node(SCNPyramid(width: base, height: h, length: base), material(hex), x, y, z)
        parent.addChildNode(n)
        return n
    }

    /// Collapse a static subtree into as few draw calls as possible.
    static func flattened(_ n: SCNNode, name: String? = nil) -> SCNNode {
        let f = n.flattenedClone()
        f.name = name
        return f
    }

    // MARK: Images

    /// Draw into a bitmap synchronously (AppKit drawing is available inside `draw`).
    static func image(width: Int, height: Int, draw: (CGContext, CGSize) -> Void) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let ns = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ns
        draw(ctx, CGSize(width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

    /// Soft round glow, white in the middle, fading to clear.
    static let glowImage: CGImage? = image(width: 128, height: 128) { ctx, size in
        let colors = [CGColor(gray: 1, alpha: 1), CGColor(gray: 1, alpha: 0.45), CGColor(gray: 1, alpha: 0)] as CFArray
        guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceGray(), colors: colors, locations: [0, 0.45, 1]) else { return }
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        ctx.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width / 2, options: [])
    }

    /// Text on a transparent (or coloured) card. Returns the image and its aspect (w / h).
    static func textImage(_ text: String, size: CGFloat = 48, weight: NSFont.Weight = .heavy,
                          color: NSColor, background: NSColor? = nil, outline: NSColor? = nil,
                          padding: CGFloat = 12, corner: CGFloat = 14) -> (CGImage?, CGFloat) {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
        var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        if let outline { attrs[.strokeColor] = outline; attrs[.strokeWidth] = -3.0 }
        let str = NSAttributedString(string: text, attributes: attrs)
        let ts = str.size()
        let w = Int(ceil(ts.width + padding * 2)), h = Int(ceil(ts.height + padding * 2))
        let img = image(width: max(w, 4), height: max(h, 4)) { ctx, sz in
            if let background {
                let p = NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: sz.width - 2, height: sz.height - 2), xRadius: corner, yRadius: corner)
                background.setFill(); p.fill()
                NSColor(white: 0, alpha: 0.35).setStroke(); p.lineWidth = 2; p.stroke()
            }
            str.draw(at: NSPoint(x: padding, y: padding))
        }
        return (img, CGFloat(max(w, 4)) / CGFloat(max(h, 4)))
    }

    /// A flat plane showing text, `height` world units tall. Unlit so it always reads clearly.
    static func textPlane(_ text: String, height: CGFloat, color: NSColor, background: NSColor? = nil,
                          outline: NSColor? = nil, fontSize: CGFloat = 48, weight: NSFont.Weight = .heavy) -> SCNNode {
        let (img, aspect) = textImage(text, size: fontSize, weight: weight, color: color, background: background, outline: outline)
        let plane = SCNPlane(width: height * aspect, height: height)
        let m = SCNMaterial()
        m.diffuse.contents = img
        m.lightingModel = .constant
        m.isDoubleSided = true
        m.blendMode = .alpha
        m.writesToDepthBuffer = false
        plane.materials = [m]
        return SCNNode(geometry: plane)
    }

    // MARK: Custom meshes

    /// Non-indexed triangle mesh with flat (per-face) normals and optional per-vertex colours.
    /// `positions` holds 3 floats per vertex, 3 vertices per triangle.
    static func flatMesh(positions: [Float], colors: [Float]? = nil) -> SCNGeometry {
        let count = positions.count / 3
        var normals = [Float](repeating: 0, count: positions.count)
        var i = 0
        while i + 8 < positions.count {
            let a = SIMD3<Float>(positions[i], positions[i + 1], positions[i + 2])
            let b = SIMD3<Float>(positions[i + 3], positions[i + 4], positions[i + 5])
            let c = SIMD3<Float>(positions[i + 6], positions[i + 7], positions[i + 8])
            var n = simd_cross(b - a, c - a)
            let len = simd_length(n)
            n = len > 0 ? n / len : SIMD3<Float>(0, 1, 0)
            for k in 0..<3 {
                normals[i + k * 3] = n.x; normals[i + k * 3 + 1] = n.y; normals[i + k * 3 + 2] = n.z
            }
            i += 9
        }
        func source(_ data: [Float], _ semantic: SCNGeometrySource.Semantic) -> SCNGeometrySource {
            let d = data.withUnsafeBufferPointer { Data(buffer: $0) }
            return SCNGeometrySource(data: d, semantic: semantic, vectorCount: count, usesFloatComponents: true,
                                     componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        }
        var sources = [source(positions, .vertex), source(normals, .normal)]
        if let colors { sources.append(source(colors, .color)) }
        let indices = (0..<UInt32(count)).map { $0 }
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        return SCNGeometry(sources: sources, elements: [element])
    }

    /// Catmull-Rom smoothing of a 2D polyline.
    static func smooth(_ pts: [SIMD2<Float>], steps: Int = 4) -> [SIMD2<Float>] {
        guard pts.count > 2 else { return pts }
        var out: [SIMD2<Float>] = []
        for i in 0..<(pts.count - 1) {
            let p0 = pts[max(0, i - 1)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[min(pts.count - 1, i + 2)]
            for s in 0..<steps {
                let t = Float(s) / Float(steps)
                let t2 = t * t, t3 = t2 * t
                let a: SIMD2<Float> = p1 * 2
                let b: SIMD2<Float> = (p2 - p0) * t
                var c: SIMD2<Float> = p0 * 2
                c -= p1 * 5
                c += p2 * 4
                c -= p3
                c *= t2
                var d: SIMD2<Float> = p1 * 3
                d -= p0
                d -= p2 * 3
                d += p3
                d *= t3
                let sum: SIMD2<Float> = a + b + c + d
                out.append(sum * 0.5)
            }
        }
        out.append(pts[pts.count - 1])
        return out
    }

    /// Flat ribbon along an (x, z) polyline at height `y`. `widths` gives the full width at each point.
    static func ribbon(_ pts: [SIMD2<Float>], widths: [Float], y: Float) -> [Float] {
        guard pts.count >= 2 else { return [] }
        var left: [SIMD2<Float>] = [], right: [SIMD2<Float>] = []
        for i in 0..<pts.count {
            let a = pts[max(0, i - 1)], b = pts[min(pts.count - 1, i + 1)]
            var d = b - a
            let len = simd_length(d)
            d = len > 0 ? d / len : SIMD2<Float>(1, 0)
            let n = SIMD2<Float>(-d.y, d.x)
            let w = widths[min(i, widths.count - 1)] / 2
            left.append(pts[i] + n * w)
            right.append(pts[i] - n * w)
        }
        var out: [Float] = []
        func push(_ p: SIMD2<Float>) { out += [p.x, y, p.y] }
        for i in 0..<(pts.count - 1) {
            // Wind so the normal points up (+y).
            push(left[i]); push(right[i]); push(left[i + 1])
            push(left[i + 1]); push(right[i]); push(right[i + 1])
        }
        // Fix winding if it came out facing down.
        if out.count >= 9 {
            let a = SIMD3<Float>(out[0], out[1], out[2]), b = SIMD3<Float>(out[3], out[4], out[5]), c = SIMD3<Float>(out[6], out[7], out[8])
            if simd_cross(b - a, c - a).y < 0 {
                var j = 0
                while j + 8 < out.count {
                    for k in 0..<3 { out.swapAt(j + 3 + k, j + 6 + k) }
                    j += 9
                }
            }
        }
        return out
    }
}

/// SCNView that turns mouse gestures into simple callbacks and never steals the keyboard.
final class DioramaView: SCNView {
    var onClick: ((CGPoint) -> Void)?
    /// Orbit by a screen delta (points).
    var onOrbit: ((CGFloat, CGFloat) -> Void)?
    /// Pan by a screen delta (points).
    var onPan: ((CGFloat, CGFloat) -> Void)?
    /// Positive zooms in.
    var onZoom: ((CGFloat) -> Void)?
    /// Map style: plain left-drag pans. Museum style: option-drag orbits, plain drag does nothing.
    var leftDragPans = false

    private var downPoint: CGPoint = .zero
    private var dragged = false

    override var acceptsFirstResponder: Bool { false }

    private func local(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }

    override func mouseDown(with event: NSEvent) {
        downPoint = local(event)
        dragged = false
    }

    override func mouseDragged(with event: NSEvent) {
        let p = local(event)
        if hypot(p.x - downPoint.x, p.y - downPoint.y) > 4 { dragged = true }
        guard dragged else { return }
        if event.modifierFlags.contains(.option) {
            onOrbit?(event.deltaX, event.deltaY)
        } else if leftDragPans || event.modifierFlags.contains(.shift) {
            onPan?(event.deltaX, event.deltaY)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if !dragged { onClick?(local(event)) }
        dragged = false
    }

    override func rightMouseDown(with event: NSEvent) {}
    override func rightMouseDragged(with event: NSEvent) {
        if event.modifierFlags.contains(.shift) { onPan?(event.deltaX, event.deltaY) } else { onOrbit?(event.deltaX, event.deltaY) }
    }
    override func rightMouseUp(with event: NSEvent) {}

    override func otherMouseDragged(with event: NSEvent) { onPan?(event.deltaX, event.deltaY) }

    override func scrollWheel(with event: NSEvent) {
        let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.01 : event.scrollingDeltaY * 0.08
        if dy != 0 { onZoom?(dy) }
    }

    override func magnify(with event: NSEvent) { onZoom?(event.magnification * 2) }
}
