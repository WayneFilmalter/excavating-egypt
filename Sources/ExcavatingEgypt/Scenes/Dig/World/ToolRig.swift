import SceneKit
import GameCore

/// The tool the player digs with. It hovers over the cursor and plays a weighty motion for each strike.
///
/// Node chain: root (at the target, turned to face the camera) -> offset (drags and sweeps)
/// -> swing (at the digger's grip; rotating it about x lifts the tip) -> model.
final class ToolRig {
    let root = SCNNode()
    private let offset = SCNNode()
    private let swing = SCNNode()
    private var model: SCNNode?
    private(set) var toolID = ""
    private(set) var kind: DigToolKind = .hands
    private var models: [String: SCNNode] = [:]

    typealias K = ArtKit

    init() {
        root.name = "toolRig"
        root.addChildNode(offset)
        offset.addChildNode(swing)
    }

    /// Grip position relative to the tip, in rig space (+z toward the camera).
    private static func pivot(_ k: DigToolKind) -> SCNVector3 {
        switch k {
        case .swing: return SCNVector3(0.22, 0.75, 0.85)
        case .lever: return SCNVector3(0.2, 0.95, 0.55)
        case .scrape: return SCNVector3(0.1, 0.48, 0.55)
        case .brush: return SCNVector3(0.05, 0.5, 0.42)
        case .hands: return SCNVector3(0, 0.45, 0.55)
        case .scoop: return SCNVector3(0.15, 0.7, 0.7)
        }
    }

    private static func idleAngle(_ k: DigToolKind) -> CGFloat {
        switch k {
        case .swing: return 0.55
        case .lever: return 0.3
        case .scoop: return 0.45
        default: return 0.35
        }
    }

    func setTool(_ id: String) {
        guard id != toolID else { return }
        toolID = id
        kind = DigToolKind.of(id)
        model?.removeFromParentNode()
        let m = models[id] ?? Self.build(id, kind: kind)
        models[id] = m
        swing.addChildNode(m)
        model = m
        let p = Self.pivot(kind)
        swing.position = p
        swing.removeAllActions()
        offset.removeAllActions()
        offset.position = SCNVector3(0, 0.14, 0)
        swing.eulerAngles = SCNVector3(Self.idleAngle(kind), 0, 0)
        // Pop in.
        m.scale = SCNVector3(0.2, 0.2, 0.2)
        m.runAction(.scale(to: 1, duration: 0.12))
    }

    /// Glide to a new target position and face the camera.
    func follow(_ p: SCNVector3, yaw: CGFloat, instant: Bool = false) {
        let target = SCNVector3(p.x, p.y, p.z)
        root.eulerAngles.y = yaw + 0.4
        if !instant, root.position.x == target.x, root.position.y == target.y, root.position.z == target.z { return }
        root.removeAction(forKey: "follow")
        if instant {
            root.position = target
        } else {
            let a = SCNAction.move(to: target, duration: 0.09)
            a.timingMode = .easeOut
            root.runAction(a, forKey: "follow")
        }
    }

    // MARK: Strikes

    private func rot(_ a: CGFloat, _ d: Double, _ t: SCNActionTimingMode = .linear) -> SCNAction {
        let r = SCNAction.rotateTo(x: a, y: 0, z: 0, duration: d, usesShortestUnitArc: false)
        r.timingMode = t
        return r
    }
    private func move(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ d: Double, _ t: SCNActionTimingMode = .linear) -> SCNAction {
        let m = SCNAction.move(to: SCNVector3(x, y, z), duration: d)
        m.timingMode = t
        return m
    }

    /// Plays one strike. The tool lands after `kind.impactDelay`.
    func strike(ineffectiveHint: Bool) {
        swing.removeAllActions()
        offset.removeAllActions()
        let idle = Self.idleAngle(kind)
        let hover: CGFloat = 0.14
        switch kind {
        case .swing:
            swing.runAction(.sequence([rot(2.1, 0.08, .easeOut), rot(-0.04, 0.05, .easeIn), .wait(duration: 0.02), rot(idle, 0.08, .easeOut)]))
            offset.runAction(.sequence([move(0, 0.05, 0.05, 0.08), move(0, 0, 0, 0.05), .wait(duration: 0.02), move(0, hover, 0, 0.08)]))
        case .lever:
            swing.runAction(.sequence([rot(0.45, 0.04), rot(0.0, 0.06, .easeIn), rot(-0.45, 0.07, .easeOut), rot(idle, 0.06)]))
            offset.runAction(.sequence([move(0, 0.05, 0, 0.04), move(0, -0.06, 0, 0.06, .easeIn), move(0, 0.02, 0, 0.07), move(0, hover, 0, 0.06)]))
        case .scrape:
            swing.runAction(.sequence([rot(0.5, 0.03), rot(0.0, 0.04, .easeIn), .wait(duration: 0.06), rot(idle, 0.04)]))
            offset.runAction(.sequence([move(0, 0.02, -0.2, 0.03), move(0, 0, -0.2, 0.04), move(0, 0, 0.18, 0.06, .easeOut), move(0, hover, 0, 0.04)]))
        case .brush:
            swing.runAction(.sequence([rot(0.05, 0.05), .wait(duration: 0.07), rot(idle, 0.02)]))
            offset.runAction(.sequence([move(-0.22, 0.01, 0, 0.05), move(0.22, 0.0, 0.03, 0.04), move(-0.1, 0.02, 0, 0.03), move(0, hover, 0, 0.02)]))
        case .hands:
            swing.runAction(.sequence([rot(0.05, 0.07, .easeIn), rot(0.7, 0.05, .easeOut), rot(idle, 0.02)]))
            offset.runAction(.sequence([move(0, 0, -0.12, 0.07, .easeIn), move(0, 0.1, 0.2, 0.05), move(0, hover, 0, 0.02)]))
        case .scoop:
            swing.runAction(.sequence([rot(0.75, 0.03), rot(-0.05, 0.05, .easeIn), rot(0.9, 0.06, .easeOut), rot(idle, 0.03)]))
            offset.runAction(.sequence([move(0, 0.05, 0.1, 0.03), move(0, -0.03, -0.12, 0.05, .easeIn), move(0, 0.2, 0.1, 0.06), move(0, hover, 0, 0.03)]))
        }
        if ineffectiveHint {
            // A dull clunk: a little recoil after landing.
            root.runAction(.sequence([.wait(duration: kind.impactDelay), .moveBy(x: 0, y: 0.05, z: 0, duration: 0.04), .moveBy(x: 0, y: -0.05, z: 0, duration: 0.06)]))
        }
    }

    /// Freeze the swing for a beat on a heavy hit.
    func hitPause(_ seconds: Double) {
        offset.isPaused = true
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in self?.offset.isPaused = false }
    }

    func setVisible(_ v: Bool) {
        root.isHidden = !v
    }

    // MARK: Models (built in swing space: grip at origin, tip at -pivot)

    private static func plate(from a: SCNVector3, to b: SCNVector3, width: CGFloat, thick: CGFloat, _ m: SCNMaterial, in parent: SCNNode) {
        let len = ArtKit.len(ArtKit.sub(b, a))
        let g = SCNBox(width: width, height: len, length: thick, chamferRadius: thick * 0.4)
        g.firstMaterial = m
        let n = SCNNode(geometry: g)
        n.position = ArtKit.scale(ArtKit.add(a, b), 0.5)
        ArtKit.alignY(n, along: ArtKit.sub(b, a))
        parent.addChildNode(n)
    }

    static func build(_ id: String, kind: DigToolKind) -> SCNNode {
        let n = SCNNode()
        let p = pivot(kind)
        let tip = SCNVector3(-p.x, -p.y, -p.z)
        let wood = DigMaterials.flat(0x9A6A3C)
        let darkWood = DigMaterials.flat(0x6E4626)
        let iron = ArtKit.mat(ArtKit.color(0x6F747A), shiny: true)
        let steel = ArtKit.mat(ArtKit.color(0xB8C0C8), shiny: true)
        let skin = DigMaterials.flat(0xC68A5C)
        let sleeve = DigMaterials.flat(0xF0E8D8)
        func at(_ dx: CGFloat, _ dy: CGFloat, _ dz: CGFloat) -> SCNVector3 { SCNVector3(tip.x + dx, tip.y + dy, tip.z + dz) }
        let grip = SCNVector3(0.0, 0.08, 0.05)

        switch id {
        case "handpick", "pickaxe":
            let big = id == "pickaxe"
            let j = at(0, big ? 0.18 : 0.13, big ? 0.06 : 0.04)
            ArtKit.bar(from: grip, to: j, radius: big ? 0.032 : 0.025, wood, in: n)
            ArtKit.bar(from: tip, to: j, radius: big ? 0.03 : 0.022, iron, in: n, square: true)
            ArtKit.bar(from: j, to: ArtKit.add(j, SCNVector3(0, big ? 0.12 : 0.06, big ? -0.3 : -0.18)), radius: big ? 0.03 : 0.022, iron, in: n, square: true)
            ArtKit.add(ArtKit.box(0.07, 0.07, 0.07), iron, to: n, at: j)
        case "turiya":
            let j = at(0, 0.06, 0.3)
            ArtKit.bar(from: grip, to: j, radius: 0.03, wood, in: n)
            plate(from: j, to: tip, width: 0.3, thick: 0.025, iron, in: n)
            ArtKit.add(ArtKit.box(0.08, 0.08, 0.08), darkWood, to: n, at: j)
        case "crowbar":
            let bend = at(0, 0.1, 0.06)
            ArtKit.bar(from: SCNVector3(0, 0.25, 0.15), to: bend, radius: 0.025, iron, in: n)
            ArtKit.bar(from: bend, to: tip, radius: 0.022, iron, in: n)
            // A roller log beside it.
            ArtKit.add(ArtKit.cyl(0.06, 0.5, seg: 8), darkWood, to: n, at: at(0.35, 0.06, 0.1), euler: SCNVector3(0, 0, CGFloat.pi / 2))
        case "trowel":
            let j = at(0, 0.17, 0.15)
            ArtKit.bar(from: grip, to: ArtKit.add(j, SCNVector3(0, 0.08, 0.04)), radius: 0.03, wood, in: n)
            ArtKit.bar(from: ArtKit.add(j, SCNVector3(0, 0.08, 0.04)), to: j, radius: 0.01, steel, in: n)
            let blade = NSBezierPath()
            blade.move(to: CGPoint(x: 0, y: 0)); blade.line(to: CGPoint(x: 0.08, y: 0.07))
            blade.line(to: CGPoint(x: 0, y: 0.24)); blade.line(to: CGPoint(x: -0.08, y: 0.07)); blade.close()
            let shape = ArtKit.extrude(blade, depth: 0.012)
            shape.firstMaterial = steel
            let b = SCNNode(geometry: shape)
            b.position = j
            ArtKit.alignY(b, along: ArtKit.sub(tip, j))
            n.addChildNode(b)
        case "finekit":
            ArtKit.bar(from: grip, to: at(0, 0.06, 0.05), radius: 0.016, DigMaterials.flat(0xD8B98A), in: n)
            ArtKit.bar(from: at(0, 0.06, 0.05), to: tip, radius: 0.008, steel, in: n)
            ArtKit.add(ArtKit.cyl(0.03, 0.12, seg: 6), DigMaterials.flat(0x2AA7A0), to: n, at: SCNVector3(0, 0.1, 0.06))
        case "brush":
            let j = at(0, 0.12, 0.08)
            ArtKit.bar(from: grip, to: j, radius: 0.022, DigMaterials.flat(0xB5452C), in: n)
            plate(from: j, to: at(0, 0.02, 0.01), width: 0.2, thick: 0.07, DigMaterials.flat(0x6A4E32), in: n)
            plate(from: at(0, 0.05, 0.035), to: tip, width: 0.19, thick: 0.06, DigMaterials.flat(0xE0C27A), in: n)
        case "scoop":
            let j = at(0, 0.22, 0.12)
            ArtKit.bar(from: grip, to: j, radius: 0.028, wood, in: n)
            ArtKit.add(ArtKit.box(0.16, 0.04, 0.04), wood, to: n, at: SCNVector3(0, 0.1, 0.06))
            plate(from: j, to: tip, width: 0.22, thick: 0.02, iron, in: n)
            // The bucket waits beside the cut.
            let bucket = ArtKit.cone(0.16, 0.12, 0.22, seg: 10)
            ArtKit.add(bucket, DigMaterials.flat(0x5C4A3A), to: n, at: at(-0.45, 0.11, 0.1))
        default: // hands
            for s: CGFloat in [-1, 1] {
                let hand = at(s * 0.11, 0.06, 0.06)
                ArtKit.bar(from: SCNVector3(s * 0.2, 0.05, 0.05), to: hand, radius: 0.045, sleeve, in: n)
                ArtKit.add(ArtKit.sphere(0.07, seg: 8), skin, to: n, at: hand, scale: SCNVector3(1, 0.6, 1.3))
                ArtKit.add(ArtKit.capsule(0.022, 0.08), skin, to: n, at: ArtKit.add(hand, SCNVector3(-s * 0.06, 0.02, 0.0)), euler: SCNVector3(0, 0, s * 1.1))
            }
        }
        n.enumerateHierarchy { c, _ in c.castsShadow = true }
        return n
    }
}
