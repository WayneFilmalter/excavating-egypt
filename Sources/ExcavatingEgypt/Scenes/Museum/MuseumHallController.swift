import SceneKit
import AppKit
import simd
import GameCore

/// Everything about the hall that the SwiftUI screen needs to tell the scene.
struct MuseumHallState: Equatable {
    struct Exhibit: Equatable {
        let id: UUID
        let specID: String
        let condition: Double
    }
    var capacity: Int
    var exhibits: [Exhibit]
    var lightingLevel: Int
    var guidesLevel: Int
    var giftShopLevel: Int
    var watchmanLevel: Int
    var foundMinorIDs: [String]

    @MainActor static func from(_ game: Game) -> MuseumHallState {
        let s = game.state
        return MuseumHallState(
            capacity: game.museumCapacity,
            exhibits: game.exhibits.map { Exhibit(id: $0.id, specID: $0.specID, condition: $0.condition) },
            lightingLevel: s.upgradeLevel(Upgrades.lighting),
            guidesLevel: s.upgradeLevel(Upgrades.guides),
            giftShopLevel: s.upgradeLevel(Upgrades.giftShop),
            watchmanLevel: s.upgradeLevel(Upgrades.watchman),
            foundMinorIDs: Content.minorFinds.map(\.id).filter { (s.minorFindCounts[$0] ?? 0) > 0 })
    }
}

/// Owns the museum SCNScene: builds it from `MuseumHallState`, runs the visitors and the camera.
final class MuseumHallController: NSObject {
    /// One hall for the whole session, so visitors and the camera carry on where you left them.
    static let shared = MuseumHallController()

    let scene = SCNScene()
    private(set) weak var view: DioramaView?

    /// Exhibit chosen by clicking (nil when clicking empty floor).
    var onPick: ((UUID?) -> Void)?

    private let cameraNode = SCNNode()
    private let sun = SCNNode()
    private let ambient = SCNNode()
    private let buildingRoot = SCNNode()
    private let exhibitRoot = SCNNode()
    private let lightRoot = SCNNode()
    private let propRoot = SCNNode()
    private let effectsRoot = SCNNode()
    private let crowd = MuseumCrowd()
    private var walls: [MuseumLayout.Facing: SCNNode] = [:]
    private var fadedWalls: Set<MuseumLayout.Facing> = []

    private var state: MuseumHallState?
    private(set) var layout = MuseumLayout(plinths: 4)
    /// Which plinth each exhibit stands on. Stable across rebuilds.
    private var slotOf: [UUID: Int] = [:]
    private var exhibitNodes: [UUID: SCNNode] = [:]

    // Camera rig (current and goal values).
    private var yaw: Float = 0.35, pitch: Float = 0.72, dist: Float = 16
    private var target = SIMD3<Float>(0, 1, 0)
    private var goalYaw: Float = 0.35, goalPitch: Float = 0.72, goalDist: Float = 16
    private var goalTarget = SIMD3<Float>(0, 1, 0)
    private var focused: UUID?
    private var idleTime: Float = 0

    private var timer: Timer?
    private var lastTime = CACurrentMediaTime()
    private var lastCoinSound = 0.0
    private var paused = false
    private var appActive = true
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        let cam = SCNCamera()
        cam.fieldOfView = 45
        cam.zNear = 0.1
        cam.zFar = 300
        cam.wantsHDR = false
        cameraNode.camera = cam
        scene.rootNode.addChildNode(cameraNode)

        let l = SCNLight()
        l.type = .directional
        l.intensity = 850
        l.color = DioramaKit.rgb(1, 0.96, 0.88)
        l.castsShadow = true
        l.shadowMode = .forward
        l.shadowMapSize = CGSize(width: 2048, height: 2048)
        l.shadowSampleCount = 4
        l.shadowRadius = 2.5
        l.shadowColor = NSColor(white: 0, alpha: 0.35)
        l.orthographicScale = 22
        l.automaticallyAdjustsShadowProjection = false
        l.zNear = 1; l.zFar = 120
        sun.light = l
        sun.eulerAngles = SCNVector3(-1.0, 0.6, 0)
        scene.rootNode.addChildNode(sun)

        let a = SCNLight()
        a.type = .ambient
        a.intensity = 420
        ambient.light = a
        scene.rootNode.addChildNode(ambient)

        scene.background.contents = Self.skyImage
        scene.fogStartDistance = 45
        scene.fogEndDistance = 110
        scene.fogColor = DioramaKit.rgb(0.95, 0.84, 0.66)

        scene.rootNode.addChildNode(MuseumHallBuilder.grounds())
        for n in [buildingRoot, lightRoot, exhibitRoot, propRoot, crowd.root, effectsRoot] { scene.rootNode.addChildNode(n) }

        crowd.onAdmired = { [weak self] p in self?.coinPop(at: p) }

        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.appActive = false; self?.applyPause()
        })
        observers.append(nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.appActive = true; self?.applyPause()
        })
    }

    /// Equirectangular sky: blue overhead, warm haze at the horizon, sand below.
    static let skyImage: CGImage? = DioramaKit.image(width: 8, height: 256) { ctx, size in
        let colors = [DioramaKit.rgb(0.93, 0.80, 0.58).cgColor, DioramaKit.rgb(0.99, 0.88, 0.70).cgColor,
                      DioramaKit.rgb(0.62, 0.78, 0.93).cgColor, DioramaKit.rgb(0.36, 0.58, 0.86).cgColor] as CFArray
        guard let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.5, 0.62, 1]) else { return }
        ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
    }

    deinit {
        timer?.invalidate()
        for o in observers { NotificationCenter.default.removeObserver(o) }
    }

    // MARK: View lifecycle

    func attach(_ v: DioramaView) {
        view = v
        v.scene = scene
        v.pointOfView = cameraNode
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = true
        v.isJitteringEnabled = false
        v.backgroundColor = DioramaKit.rgb(0.95, 0.84, 0.66)
        v.onClick = { [weak self] p in self?.click(p) }
        v.onOrbit = { [weak self] dx, dy in self?.orbit(Float(dx) * 0.008, Float(dy) * 0.006) }
        v.onPan = { [weak self] dx, dy in self?.pan(Float(dx), Float(dy)) }
        v.onZoom = { [weak self] d in self?.zoom(by: Float(d)) }
        startTimer()
        applyPause()
    }

    func detach() {
        timer?.invalidate()
        timer = nil
        view?.isPlaying = false
    }

    private func startTimer() {
        timer?.invalidate()
        lastTime = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func setPaused(_ p: Bool) {
        guard p != paused else { return }
        paused = p
        applyPause()
    }

    private func applyPause() {
        let stop = paused || !appActive
        scene.isPaused = stop
        view?.isPlaying = !stop
        view?.rendersContinuously = !stop
        lastTime = CACurrentMediaTime()
    }

    // MARK: Building the hall

    func apply(_ s: MuseumHallState, visitorsPerMinute: Double) {
        if state != s {
            rebuild(from: state, to: s)
            state = s
        }
        // Visitors on screen follow the visitors-per-minute figure.
        let want = s.exhibits.isEmpty ? 0 : min(20, max(2, Int((visitorsPerMinute / 6).rounded())))
        let first = crowd.targetCount == 0 && want > 0
        crowd.targetCount = want
        crowd.arrivalInterval = Float(max(1.2, 60 / max(visitorsPerMinute, 1)))
        if first { crowd.prepopulate() }
    }

    private func rebuild(from old: MuseumHallState?, to s: MuseumHallState) {
        let newLayout = MuseumLayout(plinths: s.capacity)
        let layoutChanged = old == nil || newLayout != layout || old?.giftShopLevel != s.giftShopLevel
            || old?.watchmanLevel != s.watchmanLevel || old?.exhibits.isEmpty != s.exhibits.isEmpty
        layout = newLayout

        // Assign plinths: keep existing places, new exhibits take the lowest free plinth.
        let ids = Set(s.exhibits.map(\.id))
        slotOf = slotOf.filter { ids.contains($0.key) && $0.value < layout.slots.count }
        var used = Set(slotOf.values)
        for e in s.exhibits where slotOf[e.id] == nil {
            if let free = (0..<layout.slots.count).first(where: { !used.contains($0) }) {
                slotOf[e.id] = free
                used.insert(free)
            }
        }

        if layoutChanged {
            buildingRoot.childNodes.forEach { $0.removeFromParentNode() }
            buildingRoot.addChildNode(MuseumHallBuilder.floor(layout))
            walls = MuseumHallBuilder.walls(layout)
            for w in walls.values { buildingRoot.addChildNode(w) }
            fadedWalls = []
            buildingRoot.addChildNode(MuseumHallBuilder.columns(layout))
            buildingRoot.addChildNode(MuseumHallBuilder.plinths(layout))
            if s.exhibits.isEmpty { buildingRoot.addChildNode(MuseumHallBuilder.emptyNotice()) }

            let c = layout.center
            let span = layout.span
            sun.light?.orthographicScale = CGFloat(span * 0.75 + 8)
            sun.position = SCNVector3(CGFloat(c.x), 0, CGFloat(c.y))
            if focused == nil {
                goalTarget = SIMD3(c.x, 0.8, c.y + 1)
                goalDist = span * 1.05 + 9
            }
        }

        // Props for upgrades.
        if layoutChanged || old?.guidesLevel != s.guidesLevel || old?.foundMinorIDs != s.foundMinorIDs {
            propRoot.childNodes.forEach { $0.removeFromParentNode() }
            if s.giftShopLevel > 0 { propRoot.addChildNode(MuseumHallBuilder.giftShop(level: s.giftShopLevel, layout: layout)) }
            if s.watchmanLevel > 0 {
                let w = MuseumPeople.watchman()
                w.position = SCNVector3(-1.9, 0, CGFloat(layout.frontZ) + 0.9)
                propRoot.addChildNode(w)
            }
            let found = s.foundMinorIDs.compactMap { Content.minorFind($0) }
            propRoot.addChildNode(MuseumHallBuilder.studyCabinet(found: found, layout: layout))
        }

        // Exhibits.
        let oldExhibits = old?.exhibits ?? []
        if layoutChanged || oldExhibits != s.exhibits {
            let current = Dictionary(uniqueKeysWithValues: s.exhibits.map { ($0.id, $0) })
            for (id, n) in exhibitNodes where current[id] == nil || oldExhibits.first(where: { $0.id == id }) != current[id] || layoutChanged {
                n.removeFromParentNode()
                exhibitNodes[id] = nil
            }
            for e in s.exhibits where exhibitNodes[e.id] == nil {
                guard let slot = slotOf[e.id], let spec = Content.artifact(e.specID) else { continue }
                let n = exhibitNode(spec: spec, condition: e.condition, id: e.id, slot: slot)
                exhibitRoot.addChildNode(n)
                exhibitNodes[e.id] = n
                if old != nil && !oldExhibits.contains(where: { $0.id == e.id }) {
                    // Freshly placed: a little drop-in.
                    let finalY = n.position.y
                    n.position.y = finalY + 1.2
                    n.opacity = 0
                    let drop = SCNAction.group([.move(to: SCNVector3(n.position.x, finalY, n.position.z), duration: 0.5),
                                                .fadeIn(duration: 0.3)])
                    drop.timingMode = .easeOut
                    n.runAction(drop)
                }
            }
        }

        // Lighting: brighter and warmer with the upgrade; gloomy while empty.
        if layoutChanged || oldExhibits.map(\.id) != s.exhibits.map(\.id) || old?.lightingLevel != s.lightingLevel {
            let warmth = min(1, Float(s.lightingLevel) / 10)
            lightRoot.childNodes.forEach { $0.removeFromParentNode() }
            let occupied = s.exhibits.compactMap { slotOf[$0.id] }
            lightRoot.addChildNode(MuseumHallBuilder.spotlights(layout, occupied: occupied, warmth: warmth))
            let empty = s.exhibits.isEmpty
            ambient.light?.intensity = empty ? 330 : CGFloat(430 + 18 * min(s.lightingLevel, 12))
            ambient.light?.color = empty ? DioramaKit.rgb(0.72, 0.78, 0.92) : DioramaKit.rgb(1, 0.95 - 0.05 * CGFloat(warmth), 0.88 - 0.12 * CGFloat(warmth))
            sun.light?.intensity = empty ? 620 : 850
        }

        let filled = s.exhibits.compactMap { slotOf[$0.id] }
        crowd.configure(layout: layout, exhibitSlots: filled, cabinet: layout.cabinetSpot,
                        hasShop: s.giftShopLevel > 0, wantGuide: s.guidesLevel > 0)
        if s.exhibits.isEmpty { crowd.targetCount = 0 }
    }

    private func exhibitNode(spec: ArtifactSpec, condition: Double, id: UUID, slot: Int) -> SCNNode {
        let holder = SCNNode()
        holder.name = "exhibit:\(id.uuidString)"
        let model = ArtifactModelFactory.node(for: spec, condition: condition)
        let s: CGFloat
        switch spec.size {
        case .small: s = 1.1
        case .medium: s = 1.35
        case .large: s = 1.6
        case .huge: s = 1.9
        }
        model.scale = SCNVector3(s, s, s)
        holder.addChildNode(model)
        let p = layout.slots[slot]
        holder.position = SCNVector3(CGFloat(p.x), CGFloat(MuseumLayout.plinthTop), CGFloat(p.y))
        return holder
    }

    /// Exhibit ids in plinth order (for left/right browsing).
    var exhibitOrder: [UUID] {
        slotOf.sorted { $0.value < $1.value }.map(\.key)
    }

    // MARK: Coins

    private static let coinGeometry: SCNGeometry = {
        let g = SCNCylinder(radius: 0.11, height: 0.025)
        g.radialSegmentCount = 12
        g.materials = [DioramaKit.material(0xF2C14E, emission: 0.45)]
        return g
    }()

    private func coinPop(at p: SIMD3<Float>) {
        guard Int.random(in: 0..<10) < 4, effectsRoot.childNodes.count < 12 else { return }
        let n = SCNNode(geometry: Self.coinGeometry)
        n.position = SCNVector3(CGFloat(p.x), CGFloat(p.y), CGFloat(p.z))
        n.eulerAngles.x = .pi / 2
        effectsRoot.addChildNode(n)
        let up = SCNAction.moveBy(x: 0, y: 0.8, z: 0, duration: 0.9)
        up.timingMode = .easeOut
        let spin = SCNAction.rotateBy(x: 0, y: .pi * 4, z: 0, duration: 0.9)
        n.runAction(.sequence([.group([up, spin, .sequence([.wait(duration: 0.5), .fadeOut(duration: 0.4)])]), .removeFromParentNode()]))
        let now = CACurrentMediaTime()
        if now - lastCoinSound > 7 {
            lastCoinSound = now
            AudioDirector.shared.play(.coin, volume: 0.12, pitch: Float.random(in: 1.1...1.3))
        }
    }

    // MARK: Camera

    func focus(on id: UUID?) {
        guard id != focused else { return }
        focused = id
        idleTime = 0
        if let id, let slot = slotOf[id] {
            let p = layout.slots[slot]
            goalTarget = SIMD3(p.x, MuseumLayout.plinthTop + 0.5, p.y)
            goalDist = 4.2
            goalPitch = 0.38
            // Come round to the front of the plinth, keeping the side we are nearest.
            var y = goalYaw.truncatingRemainder(dividingBy: 2 * .pi)
            if y > .pi { y -= 2 * .pi }
            if y < -.pi { y += 2 * .pi }
            goalYaw = max(-0.6, min(0.6, y))
            if abs(goalYaw) < 0.15 { goalYaw = 0.25 }
        } else {
            overview()
        }
    }

    func overview() {
        let c = layout.center
        goalTarget = SIMD3(c.x, 0.8, c.y + 1)
        goalDist = layout.span * 1.05 + 9
        goalPitch = 0.72
    }

    func orbit(_ dYaw: Float, _ dPitch: Float) {
        goalYaw -= dYaw
        goalPitch = max(0.12, min(1.4, goalPitch + dPitch))
        idleTime = 0
    }

    func pan(_ dx: Float, _ dy: Float) {
        let k = goalDist * 0.0025
        let right = SIMD3<Float>(cos(yaw), 0, -sin(yaw))
        let fwd = SIMD3<Float>(-sin(yaw), 0, -cos(yaw))
        goalTarget += right * (-dx * k) + fwd * (dy * k)
        clampTarget()
        idleTime = 0
    }

    func zoom(by d: Float) {
        goalDist = max(2.5, min(layout.span * 2.2 + 14, goalDist * exp(-d)))
        idleTime = 0
    }

    private func clampTarget() {
        goalTarget.x = max(layout.minX - 4, min(layout.maxX + 4, goalTarget.x))
        goalTarget.z = max(layout.minZ - 4, min(layout.maxZ + 10, goalTarget.z))
    }

    private func updateCamera(dt: Float) {
        // Right stick orbits (x) and tilts (y).
        let stick = InputRouter.shared.rightStick
        if simd_length(stick) > 0.15 {
            goalYaw -= stick.x * 1.5 * dt
            goalPitch = max(0.12, min(1.4, goalPitch - stick.y * 0.9 * dt))
            idleTime = 0
        }
        idleTime += dt
        if focused == nil && idleTime > 12 { goalYaw += 0.03 * dt }

        let k = 1 - exp(-dt * 4)
        yaw += (goalYaw - yaw) * k
        pitch += (goalPitch - pitch) * k
        dist += (goalDist - dist) * k
        target += (goalTarget - target) * k

        let off = SIMD3<Float>(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * dist
        let eye = target + off
        cameraNode.position = SCNVector3(CGFloat(eye.x), CGFloat(eye.y), CGFloat(eye.z))
        cameraNode.look(at: SCNVector3(CGFloat(target.x), CGFloat(target.y), CGFloat(target.z)))

        // Fade walls standing between the camera and the room.
        let d = SIMD2<Float>(sin(yaw), cos(yaw))
        var fade: Set<MuseumLayout.Facing> = []
        if d.y > 0.25 { fade.insert(.front) }
        if d.y < -0.25 { fade.insert(.back) }
        if d.x > 0.25 { fade.insert(.east) }
        if d.x < -0.25 { fade.insert(.west) }
        if fade != fadedWalls {
            fadedWalls = fade
            SCNTransaction.begin()
            SCNTransaction.animationDuration = 0.35
            for (f, n) in walls { n.opacity = fade.contains(f) ? 0.22 : 1 }
            SCNTransaction.commit()
        }
    }

    // MARK: Frame

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.1, now - lastTime))
        lastTime = now
        guard !(paused || !appActive) else { return }
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        crowd.update(dt: dt)
        updateCamera(dt: dt)
        SCNTransaction.commit()
    }

    // MARK: Picking

    private func click(_ p: CGPoint) {
        guard let v = view else { return }
        let hits = v.hitTest(p, options: [.searchMode: SCNHitTestSearchMode.all.rawValue, .ignoreHiddenNodes: true])
        for h in hits {
            var n: SCNNode? = h.node
            while let c = n {
                if let name = c.name, name.hasPrefix("exhibit:"), let id = UUID(uuidString: String(name.dropFirst(8))) {
                    onPick?(id); return
                }
                if c.name == "plinths" {
                    let w = h.worldCoordinates
                    let q = SIMD2<Float>(Float(w.x), Float(w.z))
                    let slots = layout.slots
                    if let best = slotOf.min(by: { simd_distance(slots[$0.value], q) < simd_distance(slots[$1.value], q) }),
                       simd_distance(slots[best.value], q) < 0.8 {
                        onPick?(best.key); return
                    }
                }
                n = c.parent
            }
            // The first solid thing that is not an exhibit ends the search (except see-through walls and people).
            if h.node.name == "walls" || h.node.name == "grounds" { continue }
        }
        onPick?(nil)
    }
}
