import SceneKit
import AppKit
import simd
import GameCore

/// How a site looks on the map.
enum MapPinState: Equatable {
    case current        // where the expedition is camped
    case completed      // headline find recovered
    case unlocked       // permit held
    case next           // the next permit on offer
    case locked         // further on: a faint "?"

    var title: String {
        switch self {
        case .current: return "You are here"
        case .completed: return "Completed"
        case .unlocked: return "Permit held"
        case .next: return "Next permit"
        case .locked: return "Locked"
        }
    }
    var hex: UInt32 {
        switch self {
        case .current: return 0xD9A441
        case .completed: return 0x3F8F4F
        case .unlocked: return 0x2AA7A0
        case .next: return 0xB5452C
        case .locked: return 0x8C8478
        }
    }

    @MainActor static func all(for game: Game) -> [MapPinState] {
        let firstLocked = Content.sites.first { !game.isUnlocked($0.id) }?.index
        return Content.sites.map { s in
            if s.id == game.state.currentSiteID { return .current }
            if game.isCompleted(s.id) { return .completed }
            if game.isUnlocked(s.id) { return .unlocked }
            if s.index == firstLocked { return .next }
            return .locked
        }
    }
}

enum MapPins {
    private typealias K = DioramaKit

    /// Board positions for every site, nudged apart so pins never sit on top of each other.
    /// Returns (pin position, true position) per site in campaign order.
    static func layout() -> [(pin: SIMD2<Float>, truePos: SIMD2<Float>)] {
        let sites = Content.sites
        let truePos = sites.map { MapGeo.project(lat: $0.latitude, lon: $0.longitude) }
        var p = truePos
        // Identical points: start them on a small golden-angle spiral so they can separate.
        for i in 0..<p.count {
            let dupes = (0..<i).filter { simd_distance(truePos[$0], truePos[i]) < 0.001 }.count
            if dupes > 0 {
                let a = Float(dupes) * 2.39996
                let r = 0.12 * sqrt(Float(dupes))
                p[i] += SIMD2(cos(a), sin(a)) * r
            }
        }
        let minDist: Float = 0.17
        for _ in 0..<80 {
            var moved = false
            for i in 0..<p.count {
                for j in (i + 1)..<max(i + 1, p.count) {
                    let d = p[j] - p[i]
                    let l = simd_length(d)
                    if l < minDist {
                        let n = l > 0.0001 ? d / l : SIMD2<Float>(cos(Float(j)), sin(Float(j)))
                        let push = (minDist - l) / 2
                        p[i] -= n * push
                        p[j] += n * push
                        moved = true
                    }
                }
            }
            // A gentle pull back towards the true spot keeps fans tight.
            for i in 0..<p.count { p[i] += (truePos[i] - p[i]) * 0.02 }
            if !moved { break }
        }
        let hw = MapGeo.boardHalfWidth - 0.1, hd = MapGeo.boardHalfDepth - 0.1
        for i in 0..<p.count {
            p[i].x = max(-hw, min(hw, p[i].x)); p[i].y = max(-hd, min(hd, p[i].y))
        }
        return (0..<p.count).map { (p[$0], truePos[$0]) }
    }

    /// Ground height under a board position.
    static func ground(_ p: SIMD2<Float>) -> Float {
        let lon = Double(p.x / MapGeo.xScale) + MapGeo.lonCenter
        let lat = MapGeo.latCenter - Double(p.y)
        return MapTerrain.height(lon: lon, lat: lat)
    }

    private static let poleGeo: SCNGeometry = {
        let g = SCNCylinder(radius: 0.009, height: 0.34)
        g.radialSegmentCount = 5
        g.materials = [K.material(0x4F3219)]
        return g
    }()

    private static let hitGeo: SCNGeometry = {
        let g = SCNCylinder(radius: 0.085, height: 0.42)
        g.radialSegmentCount = 6
        g.materials = [K.invisible]
        return g
    }()

    /// A flag pin for one site. Origin at the ground.
    static func pin(index: Int, state: MapPinState) -> SCNNode {
        let root = SCNNode()
        root.name = "pin:\(index)"
        let body = SCNNode()
        body.name = "pinBody"
        switch state {
        case .locked:
            K.cylinder(body, r: 0.05, h: 0.015, hex: 0x8C8478, segments: 10)
            let q = K.textPlane("?", height: 0.13, color: K.rgb(0.25, 0.22, 0.2, 0.55), fontSize: 44)
            q.position = SCNVector3(0, 0.1, 0)
            q.constraints = [SCNBillboardConstraint()]
            body.addChildNode(q)
            body.opacity = 0.75
        default:
            K.cylinder(body, r: 0.045, h: 0.018, hex: 0x2B1D0E, segments: 10)
            let pole = SCNNode(geometry: poleGeo)
            pole.position = SCNVector3(0, 0.17, 0)
            body.addChildNode(pole)
            let flag = K.box(body, w: 0.15, h: 0.095, l: 0.012, hex: state.hex, x: 0.075, y: 0.235)
            _ = flag
            K.sphere(body, r: 0.016, hex: 0xD9A441, segments: 6, y: 0.345, emission: 0.3)
            switch state {
            case .completed:
                // A gold star on the flag.
                let star = K.textPlane("★", height: 0.08, color: K.color(0xFFD86B), fontSize: 44)
                star.position = SCNVector3(0.075, 0.282, 0.008)
                body.addChildNode(star)
            case .current:
                // The expedition tent.
                K.pyramid(body, base: 0.11, h: 0.08, hex: 0xF3E6C4, x: -0.09, y: 0.0, z: 0.03)
                K.box(body, w: 0.03, h: 0.04, l: 0.005, hex: 0x5C4630, x: -0.09, y: 0.0, z: 0.087)
            case .next:
                K.cylinder(body, r: 0.075, h: 0.006, hex: 0xB5452C, segments: 16, y: 0.002)
            default: break
            }
        }
        root.addChildNode(K.flattenedIfStatic(body))
        let hit = SCNNode(geometry: hitGeo)
        hit.position = SCNVector3(0, 0.21, 0)
        root.addChildNode(hit)
        return root
    }

    /// Ring and floating name shown under/over the selected pin.
    static func selectionMarker(name: String) -> SCNNode {
        let root = SCNNode()
        let ring = SCNTorus(ringRadius: 0.12, pipeRadius: 0.012)
        ring.ringSegmentCount = 24
        ring.pipeSegmentCount = 6
        ring.materials = [K.material(0x2AA7A0, emission: 0.6)]
        root.addChildNode(K.node(ring, nil, 0, 0.02, 0))
        let label = K.textPlane(name, height: 0.13, color: K.color(0x2B1D0E), background: K.color(0xF3E6C4, alpha: 0.95), fontSize: 40)
        label.position = SCNVector3(0, 0.62, 0)
        label.constraints = [SCNBillboardConstraint()]
        label.renderingOrder = 100
        label.geometry?.firstMaterial?.readsFromDepthBuffer = false
        root.addChildNode(label)
        return root
    }

    /// Thin line from a fanned-out pin back to the site's true position.
    static func leader(from a: SIMD2<Float>, to b: SIMD2<Float>, y: Float) -> SCNNode {
        let pts = K.ribbon([a, b], widths: [0.012], y: y)
        let g = K.flatMesh(positions: pts)
        let m = SCNMaterial()
        m.diffuse.contents = K.rgb(0.17, 0.11, 0.05, 1)
        m.transparency = 0.5
        m.lightingModel = .constant
        m.isDoubleSided = true
        g.materials = [m]
        let n = SCNNode(geometry: g)
        let dot = K.sphere(n, r: 0.018, hex: 0x2B1D0E, segments: 6, x: CGFloat(b.x), y: CGFloat(y), z: CGFloat(b.y))
        _ = dot
        return n
    }
}

extension DioramaKit {
    /// Flatten unless the subtree uses constraints (billboards must stay separate nodes).
    static func flattenedIfStatic(_ n: SCNNode) -> SCNNode {
        var hasConstraints = false
        n.enumerateHierarchy { c, _ in if c.constraints?.isEmpty == false { hasConstraints = true } }
        if hasConstraints { return n }
        let f = n.flattenedClone()
        f.name = n.name
        f.opacity = n.opacity
        return f
    }
}
