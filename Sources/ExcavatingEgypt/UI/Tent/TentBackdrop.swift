import SwiftUI
import SceneKit

/// Lamp-lit tent interior behind the tent UI. A hanging lantern, hanging tools and a stack of
/// crates are physics bodies; they swing and wobble when the tab changes, then the scene pauses.
struct TentBackdrop: NSViewRepresentable {
    var nudge: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> SCNView {
        let v = SCNView(frame: .zero)
        v.scene = context.coordinator.scene
        v.pointOfView = context.coordinator.camera
        v.backgroundColor = NSColor(red: 0.08, green: 0.06, blue: 0.04, alpha: 1)
        v.antialiasingMode = .multisampling2X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = false
        v.allowsCameraControl = false
        context.coordinator.view = v
        context.coordinator.lastNudge = nudge
        // Let everything settle once, gently.
        context.coordinator.kick(strength: 0.35)
        return v
    }

    func updateNSView(_ v: SCNView, context: Context) {
        if context.coordinator.lastNudge != nudge {
            context.coordinator.lastNudge = nudge
            context.coordinator.kick(strength: 1)
        }
    }

    static func dismantleNSView(_ v: SCNView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator {
        let scene = SCNScene()
        let camera = SCNNode()
        weak var view: SCNView?
        var lastNudge = 0
        private var swingers: [SCNNode] = []
        private var crates: [SCNNode] = []
        private var lanternLight: SCNNode?
        private var stopToken = 0

        init() { build() }

        /// Push the props, run physics for a few seconds, then pause the scene again.
        func kick(strength: CGFloat) {
            guard let v = view else { return }
            scene.isPaused = false
            v.isPlaying = true
            for n in swingers {
                let dir: CGFloat = Bool.random() ? 1 : -1
                n.physicsBody?.applyForce(SCNVector3(dir * strength * CGFloat.random(in: 0.6...1.2), 0,
                                                     strength * CGFloat.random(in: -0.6...0.6)), asImpulse: true)
            }
            for c in crates {
                c.physicsBody?.applyTorque(SCNVector4(0, 0, 1, strength * CGFloat.random(in: -0.35...0.35)), asImpulse: true)
                c.physicsBody?.applyForce(SCNVector3(0, strength * 0.6, 0), asImpulse: true)
            }
            stopToken += 1
            let token = stopToken
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
                guard let self, self.stopToken == token else { return }
                self.stop()
            }
        }

        func stop() {
            stopToken += 1
            view?.isPlaying = false
            scene.isPaused = true
        }

        private func mat(_ hex: UInt32, rough: CGFloat = 0.9, emission: NSColor? = nil) -> SCNMaterial {
            let m = SCNMaterial()
            m.diffuse.contents = NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                         blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            m.lightingModel = .lambert
            if let e = emission { m.emission.contents = e }
            return m
        }

        private func build() {
            let root = scene.rootNode
            scene.physicsWorld.gravity = SCNVector3(0, -9.8, 0)
            scene.physicsWorld.speed = 1

            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 58
            camera.camera?.zFar = 60
            camera.position = SCNVector3(0, 2.0, 6.2)
            camera.look(at: SCNVector3(0, 1.9, -2))
            root.addChildNode(camera)

            // Floor: wooden boards over sand.
            let floor = SCNNode(geometry: SCNBox(width: 16, height: 0.2, length: 12, chamferRadius: 0))
            floor.geometry?.materials = [mat(0x6B4A2B)]
            floor.position = SCNVector3(0, -0.1, 0)
            floor.physicsBody = .static()
            root.addChildNode(floor)
            for i in 0..<8 {
                let seam = SCNNode(geometry: SCNBox(width: 16, height: 0.01, length: 0.03, chamferRadius: 0))
                seam.geometry?.materials = [mat(0x4A3320)]
                seam.position = SCNVector3(0, 0.005, -4 + CGFloat(i) * 1.1)
                root.addChildNode(seam)
            }

            // Canvas walls and sloping roof.
            let canvas = mat(0xC9A46A)
            canvas.isDoubleSided = true
            let back = SCNNode(geometry: SCNPlane(width: 16, height: 6))
            back.geometry?.materials = [canvas]
            back.position = SCNVector3(0, 3, -4.5)
            root.addChildNode(back)
            for side in [-1.0, 1.0] as [CGFloat] {
                let wall = SCNNode(geometry: SCNPlane(width: 12, height: 7))
                wall.geometry?.materials = [canvas]
                wall.position = SCNVector3(side * 6.2, 3, 0)
                wall.eulerAngles = SCNVector3(0, -side * .pi / 2, side * 0.25)
                root.addChildNode(wall)
                let roof = SCNNode(geometry: SCNPlane(width: 7.5, height: 12))
                roof.geometry?.materials = [mat(0xB8925A)]
                roof.geometry?.firstMaterial?.isDoubleSided = true
                roof.position = SCNVector3(side * 3.1, 5.9, 0)
                roof.eulerAngles = SCNVector3(-.pi / 2, 0, -side * 0.42)
                root.addChildNode(roof)
            }
            // Canvas seams on the back wall.
            for x in stride(from: -6.0, through: 6.0, by: 2.0) {
                let s = SCNNode(geometry: SCNBox(width: 0.04, height: 6, length: 0.01, chamferRadius: 0))
                s.geometry?.materials = [mat(0xA88654)]
                s.position = SCNVector3(CGFloat(x), 3, -4.48)
                root.addChildNode(s)
            }

            // Tent pole and ridge.
            let wood = mat(0x5A3A1E)
            let pole = SCNNode(geometry: SCNCylinder(radius: 0.08, height: 7.4))
            pole.geometry?.materials = [wood]
            pole.position = SCNVector3(0, 3.7, -4.2)
            root.addChildNode(pole)
            let ridge = SCNNode(geometry: SCNCylinder(radius: 0.06, height: 12))
            ridge.geometry?.materials = [wood]
            ridge.position = SCNVector3(0, 7.2, 0)
            ridge.eulerAngles = SCNVector3(CGFloat.pi / 2, 0, 0)
            root.addChildNode(ridge)
            let rail = SCNNode(geometry: SCNCylinder(radius: 0.04, height: 3.2))
            rail.geometry?.materials = [wood]
            rail.position = SCNVector3(4.1, 3.9, -3.2)
            rail.eulerAngles = SCNVector3(0, 0, CGFloat.pi / 2)
            root.addChildNode(rail)

            // Desk across the back.
            let desk = SCNNode(geometry: SCNBox(width: 5, height: 0.12, length: 1.4, chamferRadius: 0.03))
            desk.geometry?.materials = [mat(0x7A5230)]
            desk.position = SCNVector3(0, 1.1, -3.4)
            desk.physicsBody = .static()
            root.addChildNode(desk)
            for (x, z) in [(-2.3, -2.8), (2.3, -2.8), (-2.3, -4.0), (2.3, -4.0)] {
                let leg = SCNNode(geometry: SCNBox(width: 0.1, height: 1.1, length: 0.1, chamferRadius: 0))
                leg.geometry?.materials = [wood]
                leg.position = SCNVector3(CGFloat(x), 0.55, CGFloat(z))
                root.addChildNode(leg)
            }
            // A few things on the desk: a pot of brushes, a ledger, a jar.
            let ledger = SCNNode(geometry: SCNBox(width: 0.7, height: 0.08, length: 0.5, chamferRadius: 0.01))
            ledger.geometry?.materials = [mat(0x7D2E22)]
            ledger.position = SCNVector3(-1.4, 1.2, -3.2)
            ledger.eulerAngles.y = 0.2
            root.addChildNode(ledger)
            let jar = SCNNode(geometry: SCNCylinder(radius: 0.18, height: 0.45))
            jar.geometry?.materials = [mat(0xB0703C)]
            jar.position = SCNVector3(1.5, 1.39, -3.5)
            root.addChildNode(jar)
            let pot = SCNNode(geometry: SCNCylinder(radius: 0.1, height: 0.25))
            pot.geometry?.materials = [mat(0x3D5A6B)]
            pot.position = SCNVector3(0.9, 1.29, -3.0)
            root.addChildNode(pot)

            // Crates stacked on the left, free to wobble.
            let crateMat = mat(0x9A6B3A)
            let crateSpots: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(-4.4, 0.45, -2.6, 0.9), (-3.4, 0.4, -2.9, 0.8), (-4.1, 1.33, -2.7, 0.85)]
            for (x, y, z, s) in crateSpots {
                let c = SCNNode(geometry: SCNBox(width: s, height: s, length: s, chamferRadius: 0.02))
                c.geometry?.materials = [crateMat]
                c.position = SCNVector3(x, y, z)
                c.eulerAngles.y = CGFloat.random(in: -0.25...0.25)
                let slat = SCNNode(geometry: SCNBox(width: s * 1.01, height: s * 0.12, length: s * 1.01, chamferRadius: 0))
                slat.geometry?.materials = [mat(0x6E4A26)]
                c.addChildNode(slat)
                let body = SCNPhysicsBody.dynamic()
                body.mass = 2
                body.friction = 0.9
                body.restitution = 0.05
                body.damping = 0.4
                body.angularDamping = 0.6
                c.physicsBody = body
                root.addChildNode(c)
                crates.append(c)
            }

            // Hanging lantern: warm light that swings with it.
            let lantern = SCNNode()
            let cage = SCNNode(geometry: SCNCylinder(radius: 0.16, height: 0.36))
            cage.geometry?.materials = [mat(0xFFC46B, emission: NSColor(srgbRed: 1, green: 0.72, blue: 0.3, alpha: 1))]
            lantern.addChildNode(cage)
            let cap = SCNNode(geometry: SCNCone(topRadius: 0.03, bottomRadius: 0.2, height: 0.14))
            cap.geometry?.materials = [mat(0x2E2A26)]
            cap.position = SCNVector3(0, 0.25, 0)
            lantern.addChildNode(cap)
            let rope = SCNNode(geometry: SCNCylinder(radius: 0.012, height: 1.4))
            rope.geometry?.materials = [mat(0x3A2A18)]
            rope.position = SCNVector3(0, 1.0, 0)
            lantern.addChildNode(rope)
            let light = SCNNode()
            light.light = SCNLight()
            light.light?.type = .omni
            light.light?.color = NSColor(srgbRed: 1, green: 0.74, blue: 0.42, alpha: 1)
            light.light?.intensity = 1300
            light.light?.attenuationStartDistance = 1
            light.light?.attenuationEndDistance = 14
            lantern.addChildNode(light)
            lanternLight = light
            lantern.position = SCNVector3(-1.6, 4.4, -1.6)
            addSwinger(lantern, anchorY: 1.7, mass: 0.6)

            // Tools hanging from the rail on the right: a trowel, a hand pick, a brush.
            let toolDefs: [(CGFloat, SCNGeometry, UInt32)] = [
                (3.0, SCNBox(width: 0.08, height: 0.7, length: 0.04, chamferRadius: 0.01), 0x8C8C8C),
                (3.9, SCNBox(width: 0.5, height: 0.08, length: 0.08, chamferRadius: 0.01), 0x6E6E6E),
                (4.8, SCNCylinder(radius: 0.07, height: 0.55), 0xD9A441),
            ]
            for (x, g, c) in toolDefs {
                let tool = SCNNode()
                let handle = SCNNode(geometry: SCNCylinder(radius: 0.03, height: 0.6))
                handle.geometry?.materials = [mat(0x7A5230)]
                handle.position = SCNVector3(0, 0.1, 0)
                tool.addChildNode(handle)
                let head = SCNNode(geometry: g)
                head.geometry?.materials = [mat(c)]
                head.position = SCNVector3(0, -0.35, 0)
                tool.addChildNode(head)
                let hook = SCNNode(geometry: SCNCylinder(radius: 0.01, height: 0.3))
                hook.geometry?.materials = [mat(0x3A2A18)]
                hook.position = SCNVector3(0, 0.55, 0)
                tool.addChildNode(hook)
                tool.position = SCNVector3(x, 3.2, -3.2)
                addSwinger(tool, anchorY: 0.7, mass: 0.4)
            }

            // Soft fill so the canvas never goes black, and a cool glow from the tent door.
            let ambient = SCNNode()
            ambient.light = SCNLight()
            ambient.light?.type = .ambient
            ambient.light?.color = NSColor(srgbRed: 0.42, green: 0.32, blue: 0.24, alpha: 1)
            ambient.light?.intensity = 380
            root.addChildNode(ambient)
            let door = SCNNode()
            door.light = SCNLight()
            door.light?.type = .directional
            door.light?.color = NSColor(srgbRed: 0.55, green: 0.62, blue: 0.8, alpha: 1)
            door.light?.intensity = 220
            door.eulerAngles = SCNVector3(-0.5, 0.4, 0)
            root.addChildNode(door)

            scene.isPaused = true
        }

        /// A body hung from a fixed point `anchorY` above its centre.
        private func addSwinger(_ node: SCNNode, anchorY: CGFloat, mass: CGFloat) {
            scene.rootNode.addChildNode(node)
            let shape = SCNPhysicsShape(geometry: SCNBox(width: 0.3, height: 0.5, length: 0.3, chamferRadius: 0), options: nil)
            let body = SCNPhysicsBody(type: .dynamic, shape: shape)
            body.mass = mass
            body.damping = 0.25
            body.angularDamping = 0.5
            body.collisionBitMask = 0
            node.physicsBody = body
            let joint = SCNPhysicsBallSocketJoint(body: body, anchor: SCNVector3(0, anchorY, 0))
            scene.physicsWorld.addBehavior(joint)
            swingers.append(node)
        }
    }
}
