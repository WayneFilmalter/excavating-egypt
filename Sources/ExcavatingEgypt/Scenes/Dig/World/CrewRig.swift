import SceneKit
import GameCore

/// Little cartoon workmen who hack at the cell the crew is working.
final class CrewRig {
    static let maxVisible = 6
    let root = SCNNode()
    private var men: [(body: SCNNode, arm: SCNNode)] = []
    private var target: (x: Int, y: Int)?
    private var animating = false

    typealias K = ArtKit

    /// Same rule the simulation uses: the highest-standing cell that is not the last layer above a find.
    static func crewTarget(_ grid: DigGrid) -> (x: Int, y: Int)? {
        var best: (x: Int, y: Int)?
        var bestDepth = 0
        for y in 0..<grid.height { for x in 0..<grid.width {
            let c = grid.cell(x, y)
            if c.isCleared { continue }
            if c.artifactIndex != nil, c.layers.count <= 1 { continue }
            if c.layers.count > bestDepth { bestDepth = c.layers.count; best = (x, y) }
        } }
        return best
    }

    private static func workman(_ i: Int) -> (SCNNode, SCNNode) {
        let body = SCNNode()
        let robes: [UInt32] = [0xF2EAD8, 0x6C8EBF, 0xC9B48E, 0x8FA36A, 0xE8D3A2, 0x9C6E5A]
        let robe = DigMaterials.flat(robes[i % robes.count])
        let skin = DigMaterials.flat([0x8A5A3A, 0x7A4E30, 0x9A6844][i % 3])
        let white = DigMaterials.flat(0xF6F1E6)
        K.add(K.cone(0.1, 0.2, 0.5, seg: 8), robe, to: body, at: K.v(0, 0.25, 0))
        K.add(K.sphere(0.1, seg: 8), skin, to: body, at: K.v(0, 0.6, 0.01))
        K.add(K.cyl(0.105, 0.07, seg: 8), white, to: body, at: K.v(0, 0.67, 0))
        K.add(K.sphere(0.07, seg: 6), white, to: body, at: K.v(0, 0.7, 0), scale: K.v(1, 0.6, 1))
        K.add(K.sphere(0.015, seg: 4), DigMaterials.flat(0x1A120C), to: body, at: K.v(-0.035, 0.61, 0.09))
        K.add(K.sphere(0.015, seg: 4), DigMaterials.flat(0x1A120C), to: body, at: K.v(0.035, 0.61, 0.09))
        // Arms and a turiya on a shoulder pivot.
        let arm = SCNNode()
        arm.position = K.v(0, 0.45, 0.02)
        ArtKit.bar(from: K.v(-0.1, 0, 0), to: K.v(-0.05, -0.05, 0.22), radius: 0.035, robe, in: arm)
        ArtKit.bar(from: K.v(0.1, 0, 0), to: K.v(0.05, -0.05, 0.22), radius: 0.035, robe, in: arm)
        ArtKit.bar(from: K.v(0, -0.04, 0.12), to: K.v(0, -0.06, 0.62), radius: 0.018, DigMaterials.flat(0x9A6A3C), in: arm)
        ArtKit.add(ArtKit.box(0.16, 0.02, 0.14), DigMaterials.flat(0x6F747A), to: arm, at: K.v(0, -0.12, 0.62), euler: K.v(-0.4, 0, 0))
        body.addChildNode(arm)
        let flat = body.childNodes.filter { $0 !== arm }
        let merged = SCNNode()
        for c in flat { c.removeFromParentNode(); merged.addChildNode(c) }
        let flatBody = merged.flattenedClone()
        body.addChildNode(flatBody)
        body.enumerateHierarchy { n, _ in n.castsShadow = true }
        return (body, arm)
    }

    /// Show `count` men (capped) working at the crew's current cell.
    func update(count: Int, grid: DigGrid, layout: DigLayout, awake: Bool) {
        let want = min(Self.maxVisible, max(0, count))
        while men.count < want {
            let (b, a) = Self.workman(men.count)
            root.addChildNode(b)
            men.append((b, a))
        }
        while men.count > want {
            men.removeLast().body.removeFromParentNode()
        }
        guard want > 0 else { target = nil; return }
        let t = Self.crewTarget(grid)
        let moved = t?.x != target?.x || t?.y != target?.y
        target = t
        if moved { placeMen(grid: grid, layout: layout) }
        setAnimating(awake && t != nil)
    }

    private func placeMen(grid: DigGrid, layout: DigLayout) {
        for (i, m) in men.enumerated() {
            let pos: SCNVector3
            var face: SCNVector3
            if let t = target {
                let c = layout.center(t.x, t.y)
                let a = CGFloat(i) / CGFloat(max(1, men.count)) * 2 * .pi + 0.6
                let r: CGFloat = 0.78
                let px = c.x + cos(a) * r, pz = c.z + sin(a) * r
                let y: CGFloat
                if let cell = layout.cell(atX: px, z: pz) {
                    y = max(layout.surfaceY(layers: grid.cell(cell.x, cell.y).layers.count), 0)
                } else {
                    y = layout.groundY
                }
                pos = SCNVector3(px, y, pz)
                face = SCNVector3(c.x, y, c.z)
            } else {
                pos = SCNVector3(layout.halfW + 1.2 + CGFloat(i) * 0.5, layout.groundY, layout.halfH * 0.6)
                face = SCNVector3(0, layout.groundY, 0)
            }
            let move = SCNAction.move(to: pos, duration: 0.45)
            move.timingMode = .easeInEaseOut
            m.body.runAction(move, forKey: "walk")
            let dx = face.x - pos.x, dz = face.z - pos.z
            m.body.eulerAngles.y = atan2(dx, dz)
        }
    }

    private func setAnimating(_ on: Bool) {
        guard on != animating else { return }
        animating = on
        for (i, m) in men.enumerated() {
            m.arm.removeAllActions()
            if on {
                let up = SCNAction.rotateTo(x: -1.5, y: 0, z: 0, duration: 0.32, usesShortestUnitArc: false)
                up.timingMode = .easeOut
                let down = SCNAction.rotateTo(x: 0.45, y: 0, z: 0, duration: 0.12, usesShortestUnitArc: false)
                down.timingMode = .easeIn
                let rest = SCNAction.wait(duration: 0.3 + Double(i % 3) * 0.07)
                m.arm.runAction(.sequence([.wait(duration: Double(i) * 0.13), .repeatForever(.sequence([up, down, rest]))]))
            } else {
                m.arm.runAction(.rotateTo(x: 0.2, y: 0, z: 0, duration: 0.2, usesShortestUnitArc: false))
            }
        }
    }

    var crewCell: (x: Int, y: Int)? { men.isEmpty ? nil : target }
    var isAnimating: Bool { animating }
}

/// Orbit camera with limits, zoom and a shake layer.
final class CameraRig {
    let root = SCNNode()
    private let shakeNode = SCNNode()
    let camera = SCNNode()

    var yaw: CGFloat = 0.35
    var pitch: CGFloat = 0.82
    var distance: CGFloat = 12
    var minDistance: CGFloat = 5
    var maxDistance: CGFloat = 22
    var focus = SCNVector3(0, 0, 0)

    init() {
        let cam = SCNCamera()
        cam.fieldOfView = 45
        cam.zNear = 0.1
        cam.zFar = 220
        cam.wantsHDR = false
        camera.camera = cam
        root.addChildNode(shakeNode)
        shakeNode.addChildNode(camera)
    }

    func configure(for layout: DigLayout) {
        focus = SCNVector3(0, layout.groundY * 0.4, 0)
        minDistance = max(4.5, layout.radius * 0.9)
        maxDistance = layout.radius * 3.6 + 6
        distance = layout.radius * 2.3 + 3
        yaw = 0.35
        pitch = 0.66
        apply()
    }

    func orbit(dYaw: CGFloat, dPitch: CGFloat) {
        yaw += dYaw
        pitch = min(1.35, max(0.32, pitch + dPitch))
        apply()
    }

    func zoom(by factor: CGFloat) {
        distance = min(maxDistance, max(minDistance, distance * factor))
        apply()
    }

    func apply() {
        let cp = cos(pitch), sp = sin(pitch)
        camera.position = SCNVector3(focus.x + sin(yaw) * cp * distance, focus.y + sp * distance, focus.z + cos(yaw) * cp * distance)
        camera.look(at: focus)
    }

    func shake(_ amount: CGFloat) {
        shakeNode.removeAction(forKey: "shake")
        var steps: [SCNAction] = []
        var a = amount
        for _ in 0..<5 {
            steps.append(.move(to: SCNVector3(.random(in: -a...a), .random(in: -a...a), .random(in: -a...a)), duration: 0.03))
            a *= 0.6
        }
        steps.append(.move(to: SCNVector3Zero, duration: 0.04))
        shakeNode.runAction(.sequence(steps), forKey: "shake")
    }

    /// Unit vector pointing away from the camera across the ground.
    var forwardXZ: (x: CGFloat, z: CGFloat) { (-sin(yaw), -cos(yaw)) }
    var rightXZ: (x: CGFloat, z: CGFloat) { (cos(yaw), -sin(yaw)) }
}
