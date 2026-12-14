import SceneKit
import SwiftUI
import AppKit
import simd
import GameCore

/// Owns the map SCNScene. Renders only when something changes (pins, selection, camera).
final class MapBoardController: NSObject {
    static let shared = MapBoardController()

    let scene = SCNScene()
    private(set) weak var view: DioramaView?
    var onPick: ((Int) -> Void)?

    private let cameraNode = SCNNode()
    private let pinRoot = SCNNode()
    private let leaderRoot = SCNNode()
    private let selectionRoot = SCNNode()
    private var pinNodes: [SCNNode] = []
    private let positions = MapPins.layout()
    private var states: [MapPinState] = []
    private var selected = -1

    private var target = SIMD3<Float>(0, 0, 0.3)
    private var dist: Float = 13.5
    private var pitch: Float = 1.0
    private var zoomedDist: Float = 6.5
    private(set) var isOverview = false

    private var timer: Timer?
    private var lastTime = CACurrentMediaTime()
    private var animToken = 0
    private var paused = false

    override init() {
        super.init()
        let cam = SCNCamera()
        cam.fieldOfView = 40
        cam.zNear = 0.05
        cam.zFar = 100
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)

        let sun = SCNNode()
        let l = SCNLight()
        l.type = .directional
        l.intensity = 900
        l.color = DioramaKit.rgb(1, 0.95, 0.85)
        l.castsShadow = true
        l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048)
        l.shadowSampleCount = 4
        l.shadowRadius = 2
        l.shadowColor = NSColor(white: 0, alpha: 0.4)
        l.orthographicScale = 7
        l.automaticallyAdjustsShadowProjection = false
        l.zNear = 0.5; l.zFar = 40
        sun.light = l
        sun.eulerAngles = SCNVector3(-0.9, -0.55, 0)
        sun.position = SCNVector3(0, 0, 0)
        scene.rootNode.addChildNode(sun)

        let amb = SCNNode()
        amb.light = SCNLight()
        amb.light?.type = .ambient
        amb.light?.intensity = 430
        amb.light?.color = DioramaKit.rgb(0.95, 0.92, 1.0)
        scene.rootNode.addChildNode(amb)

        // A warm lamp glow on the table edge, purely painted.
        scene.background.contents = DioramaKit.rgb(0.08, 0.12, 0.18)
        scene.rootNode.addChildNode(MapTerrain.board())
        scene.rootNode.addChildNode(leaderRoot)
        scene.rootNode.addChildNode(pinRoot)
        scene.rootNode.addChildNode(selectionRoot)
        placeCamera()
    }

    // MARK: View lifecycle

    func attach(_ v: DioramaView) {
        view = v
        v.scene = scene
        v.pointOfView = cameraNode
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = false
        v.isPlaying = false
        v.backgroundColor = DioramaKit.rgb(0.08, 0.12, 0.18)
        v.leftDragPans = true
        v.onClick = { [weak self] p in self?.click(p) }
        v.onPan = { [weak self] dx, dy in self?.pan(Float(dx), Float(dy)) }
        v.onOrbit = { [weak self] _, dy in self?.tilt(Float(dy) * 0.006) }
        v.onZoom = { [weak self] d in self?.zoom(by: Float(d)) }
        timer?.invalidate()
        lastTime = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func detach() {
        timer?.invalidate()
        timer = nil
    }

    func setPaused(_ p: Bool) { paused = p }

    // MARK: Pins

    func apply(states newStates: [MapPinState], selected sel: Int, siteNames: [String]) {
        if newStates != states {
            states = newStates
            rebuildPins()
            if selected >= 0 { markSelection(selected, names: siteNames, fly: false) }
        }
        if sel != selected {
            selected = sel
            markSelection(sel, names: siteNames, fly: !isOverview)
        }
    }

    private func rebuildPins() {
        pinRoot.childNodes.forEach { $0.removeFromParentNode() }
        leaderRoot.childNodes.forEach { $0.removeFromParentNode() }
        pinNodes = []
        for (i, s) in states.enumerated() where i < positions.count {
            let p = positions[i].pin
            let n = MapPins.pin(index: i, state: s)
            n.position = SCNVector3(CGFloat(p.x), CGFloat(MapPins.ground(p)), CGFloat(p.y))
            pinRoot.addChildNode(n)
            pinNodes.append(n)
            let t = positions[i].truePos
            if simd_distance(p, t) > 0.06 {
                let y = max(MapPins.ground(p), MapPins.ground(t)) + 0.012
                leaderRoot.addChildNode(MapPins.leader(from: p, to: t, y: y))
            }
        }
        if !pinNodes.isEmpty {
            // The leaders all share one look; flatten them into one draw call.
            let flat = leaderRoot.flattenedClone()
            leaderRoot.childNodes.forEach { $0.removeFromParentNode() }
            leaderRoot.addChildNode(flat)
        }
    }

    private func markSelection(_ i: Int, names: [String], fly: Bool) {
        selectionRoot.childNodes.forEach { $0.removeFromParentNode() }
        beginAnimation(0.45)
        for (k, n) in pinNodes.enumerated() {
            let s: CGFloat = k == i ? 1.6 : 1
            n.scale = SCNVector3(s, s, s)
        }
        SCNTransaction.commit()
        guard pinNodes.indices.contains(i) else { return }
        let marker = MapPins.selectionMarker(name: names.indices.contains(i) ? names[i] : "")
        marker.position = pinNodes[i].position
        selectionRoot.addChildNode(marker)
        if fly {
            let p = pinNodes[i].position
            target = SIMD3(Float(p.x), Float(p.y), Float(p.z) + 0.25)
            dist = zoomedDist
            pitch = 0.95
            beginAnimation(0.6)
            placeCamera()
            SCNTransaction.commit()
        }
    }

    // MARK: Camera

    private func placeCamera() {
        let off = SIMD3<Float>(0, sin(pitch), cos(pitch)) * dist
        let eye = target + off
        cameraNode.position = SCNVector3(CGFloat(eye.x), CGFloat(eye.y), CGFloat(eye.z))
        cameraNode.look(at: SCNVector3(CGFloat(target.x), CGFloat(target.y), CGFloat(target.z)))
    }

    /// Start an animated change and keep the view drawing until it is done.
    private func beginAnimation(_ duration: Double) {
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animToken += 1
        let token = animToken
        view?.isPlaying = true
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.15) { [weak self] in
            guard let self, self.animToken == token else { return }
            self.view?.isPlaying = false
        }
    }

    func toggleOverview() {
        isOverview.toggle()
        if isOverview {
            target = SIMD3(0, 0, 0.35)
            dist = 13.5
            pitch = 1.0
        } else if pinNodes.indices.contains(selected) {
            let p = pinNodes[selected].position
            target = SIMD3(Float(p.x), Float(p.y), Float(p.z) + 0.25)
            dist = zoomedDist
            pitch = 0.95
        }
        beginAnimation(0.6)
        placeCamera()
        SCNTransaction.commit()
    }

    func zoom(by d: Float, animated: Bool = false) {
        dist = max(2.2, min(16, dist * exp(-d)))
        if !isOverview { zoomedDist = dist }
        if dist > 11 { isOverview = true } else if dist < 9 { isOverview = false }
        if animated {
            beginAnimation(0.25); placeCamera(); SCNTransaction.commit()
        } else {
            placeCamera()
        }
    }

    func pan(_ dx: Float, _ dy: Float) {
        let k = dist * 0.0016
        target.x -= dx * k
        target.z -= dy * k
        clampTarget()
        placeCamera()
    }

    func tilt(_ d: Float) {
        pitch = max(0.45, min(1.45, pitch + d))
        placeCamera()
    }

    private func clampTarget() {
        target.x = max(-MapGeo.boardHalfWidth, min(MapGeo.boardHalfWidth, target.x))
        target.z = max(-MapGeo.boardHalfDepth, min(MapGeo.boardHalfDepth + 0.5, target.z))
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.1, now - lastTime))
        lastTime = now
        guard !paused, NSApp.isActive else { return }
        let s = InputRouter.shared.rightStick
        guard simd_length(s) > 0.18 else { return }
        // Right stick pans the board.
        let speed = dist * 0.55 * dt
        target.x += s.x * speed
        target.z -= s.y * speed
        clampTarget()
        placeCamera()
    }

    // MARK: Picking

    private func click(_ p: CGPoint) {
        guard let v = view else { return }
        let hits = v.hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
        for h in hits {
            var n: SCNNode? = h.node
            while let c = n {
                if let name = c.name, name.hasPrefix("pin:"), let i = Int(name.dropFirst(4)) {
                    onPick?(i); return
                }
                n = c.parent
            }
        }
    }
}

/// Hosts the map SCNView in SwiftUI.
struct MapSceneView: NSViewRepresentable {
    let controller: MapBoardController
    let states: [MapPinState]
    let selected: Int
    let names: [String]
    let paused: Bool

    func makeCoordinator() -> MapBoardController { controller }

    func makeNSView(context: Context) -> DioramaView {
        let v = DioramaView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        controller.attach(v)
        controller.apply(states: states, selected: selected, siteNames: names)
        controller.setPaused(paused)
        return v
    }

    func updateNSView(_ v: DioramaView, context: Context) {
        if controller.view !== v { controller.attach(v) }
        controller.apply(states: states, selected: selected, siteNames: names)
        controller.setPaused(paused)
    }

    static func dismantleNSView(_ v: DioramaView, coordinator: MapBoardController) {
        coordinator.detach()
        v.scene = nil
    }
}
