import SwiftUI
import SceneKit
import GameCore

/// Small turntable view of an artifact. Spins briefly when shown; drag or use the right stick to turn it.
struct TentArtifactViewer: NSViewRepresentable {
    let spec: ArtifactSpec
    let condition: Double
    /// Changes when a different find is shown.
    let key: UUID

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> TentOrbitView {
        let v = TentOrbitView(frame: .zero)
        v.scene = context.coordinator.scene
        v.pointOfView = context.coordinator.camera
        v.backgroundColor = NSColor(srgbRed: 0.2, green: 0.14, blue: 0.09, alpha: 1)
        v.antialiasingMode = .multisampling4X
        v.rendersContinuously = false
        v.isPlaying = false
        v.allowsCameraControl = false
        let c = context.coordinator
        v.onDrag = { [weak c] dx, dy in c?.orbit(dx: dx * 0.012, dy: dy * 0.008) }
        c.view = v
        c.load(spec, condition: condition, key: key)
        c.startPolling()
        return v
    }

    func updateNSView(_ v: TentOrbitView, context: Context) {
        if context.coordinator.key != key {
            context.coordinator.load(spec, condition: condition, key: key)
        }
    }

    static func dismantleNSView(_ v: TentOrbitView, coordinator: Coordinator) {
        coordinator.stopPolling()
    }

    final class Coordinator {
        let scene = SCNScene()
        let camera = SCNNode()
        private let turntable = SCNNode()
        private let tilt = SCNNode()
        weak var view: SCNView?
        var key: UUID?
        private var yaw: CGFloat = 0.5
        private var pitch: CGFloat = 0
        private var spinLeft: Double = 0
        private var timer: Timer?

        init() {
            let root = scene.rootNode
            camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 38
            camera.position = SCNVector3(0, 0.62, 2.0)
            camera.look(at: SCNVector3(0, 0.45, 0))
            root.addChildNode(camera)

            let plinth = SCNNode(geometry: SCNCylinder(radius: 0.62, height: 0.06))
            let pm = SCNMaterial()
            pm.diffuse.contents = NSColor(srgbRed: 0.45, green: 0.3, blue: 0.18, alpha: 1)
            plinth.geometry?.materials = [pm]
            plinth.position = SCNVector3(0, -0.03, 0)
            turntable.addChildNode(plinth)

            tilt.position = SCNVector3(0, 0.45, 0)
            turntable.addChildNode(tilt)
            root.addChildNode(turntable)

            let key = SCNNode()
            key.light = SCNLight()
            key.light?.type = .directional
            key.light?.intensity = 900
            key.light?.color = NSColor(srgbRed: 1, green: 0.88, blue: 0.7, alpha: 1)
            key.eulerAngles = SCNVector3(-0.7, 0.6, 0)
            root.addChildNode(key)
            let fill = SCNNode()
            fill.light = SCNLight()
            fill.light?.type = .directional
            fill.light?.intensity = 300
            fill.light?.color = NSColor(srgbRed: 0.6, green: 0.7, blue: 0.9, alpha: 1)
            fill.eulerAngles = SCNVector3(-0.2, -2.2, 0)
            root.addChildNode(fill)
            let amb = SCNNode()
            amb.light = SCNLight()
            amb.light?.type = .ambient
            amb.light?.intensity = 350
            root.addChildNode(amb)
        }

        func load(_ spec: ArtifactSpec, condition: Double, key: UUID) {
            self.key = key
            tilt.childNodes.forEach { $0.removeFromParentNode() }
            let model = ArtifactModelFactory.node(for: spec, condition: condition)
            model.position = SCNVector3(0, -0.45, 0)
            tilt.addChildNode(model)
            yaw = 0.5
            pitch = 0
            spinLeft = 6
            apply()
        }

        func orbit(dx: CGFloat, dy: CGFloat) {
            spinLeft = 0
            yaw += dx
            pitch = min(0.7, max(-0.5, pitch + dy))
            apply()
        }

        private func apply() {
            turntable.eulerAngles = SCNVector3(0, yaw, 0)
            tilt.eulerAngles = SCNVector3(pitch, 0, 0)
        }

        /// Right stick turns the model. Cheap check while the view is on screen; no redraw unless something moves.
        func startPolling() {
            stopPolling()
            let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.poll() }
            RunLoop.main.add(t, forMode: .common)
            timer = t
        }

        func stopPolling() {
            timer?.invalidate()
            timer = nil
        }

        private func poll() {
            let dt: CGFloat = 1.0 / 30
            let s = InputRouter.shared.rightStick
            var moved = false
            if abs(s.x) > 0.15 || abs(s.y) > 0.15 {
                spinLeft = 0
                yaw += CGFloat(s.x) * 2.4 * dt
                pitch = min(0.7, max(-0.5, pitch - CGFloat(s.y) * 1.4 * dt))
                moved = true
            } else if spinLeft > 0 {
                spinLeft -= Double(dt)
                // Ease out as the spin ends.
                yaw += 0.7 * dt * CGFloat(min(1, spinLeft / 1.5))
                moved = true
            }
            if moved { apply() }
        }
    }
}

/// SCNView that reports mouse drags for orbiting.
final class TentOrbitView: SCNView {
    var onDrag: ((CGFloat, CGFloat) -> Void)?
    override func mouseDown(with event: NSEvent) {}
    override func mouseDragged(with event: NSEvent) { onDrag?(event.deltaX, event.deltaY) }
}
