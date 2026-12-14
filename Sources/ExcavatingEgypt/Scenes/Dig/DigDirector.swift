import SwiftUI
import SceneKit
import QuartzCore
import GameCore

/// Runs the dig scene: builds it from the game, turns input into strikes, animates results,
/// keeps the scene in step with the simulation (crew digs on its own) and sleeps when idle.
///
/// The director outlives the SwiftUI view so the scene is kept when you pop into the tent and back.
@MainActor
final class DigDirector {
    static let shared = DigDirector()

    let model = DigModel()
    var game: Game { AppModel.shared.game }

    // Scene pieces
    private(set) var scene = SCNScene()
    private(set) weak var view: DigSCNView?
    private(set) var trench: TrenchNode?
    private(set) var surroundings: Surroundings?
    let debris = DebrisSystem()
    let tool = ToolRig()
    let crew = CrewRig()
    let cam = CameraRig()
    let effects = SCNNode()
    private let cursorNode = SCNNode()
    private var cursorBars: [SCNNode] = []
    private var cursorColor: UInt32 = 0

    private var builtKey = ""

    // Interaction state
    var cursor = (x: 0, y: 0)
    var mouseHeld = false
    private var confirmHeld = false
    private var holdStartedOnArtifact = false
    private var nextStrikeTime = 0.0
    private var pendingImpact: (x: Int, y: Int, at: Double, kind: DigToolKind, toolID: String)?
    private var playerStriking = false
    private var lastEventCell: (x: Int, y: Int)?
    private var lastPlayerHP: [Int: Double] = [:]

    // Lifting (see DigDirector+Lift.swift)
    var winch: WinchSim?
    var popLift: (index: Int, node: SCNNode, at: Double)?
    var uiRaiseHeld = false
    var uiSteer: CGFloat = 0
    var cardIndexPending: Int?

    // Loop
    private var listenerToken: Int?
    private var timer: Timer?
    private var timerFast = false
    private(set) var awake = false
    private var wakeUntil = 0.0
    private var lastFrame = CACurrentMediaTime()
    private var lastReconcile = 0.0
    private var appActive = true
    private var observers: [NSObjectProtocol] = []
    private var tipShownAt = 0.0
    private var strikesThisSession = 0

    private init() {}

    var now: Double { CACurrentMediaTime() }

    // MARK: - View lifecycle

    func makeView() -> DigSCNView {
        let v = DigSCNView(frame: .zero, options: nil)
        v.director = self
        v.antialiasingMode = .multisampling4X
        v.preferredFramesPerSecond = 60
        v.rendersContinuously = false
        v.isPlaying = false
        v.allowsCameraControl = false
        v.isJitteringEnabled = false
        v.autoenablesDefaultLighting = false
        v.backgroundColor = NSColor(srgbRed: 0.08, green: 0.12, blue: 0.18, alpha: 1)
        view = v
        rebuildIfNeeded(force: builtKey.isEmpty)
        v.scene = scene
        v.pointOfView = cam.camera
        attach()
        return v
    }

    private func attach() {
        if listenerToken == nil {
            listenerToken = game.addListener { [weak self] e in
                MainActor.assumeIsolated { self?.onEvent(e) }
            }
        }
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.appActive = true; self?.wake(0.5) }
        })
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.appActive = false; self?.mouseHeld = false; self?.sleep() }
        })
        appActive = NSApp.isActive
        rebuildIfNeeded(force: false)
        reconcile()
        checkIntro()
        lastFrame = now
        setTimer(fast: true)
        wake(1.0)
    }

    /// SwiftUI dismantled a view. Only tear down if it is the one we are driving.
    func detach(from v: DigSCNView) {
        v.isPlaying = false
        v.director = nil
        if v === view { detach() } else { v.scene = nil }
    }

    func detach() {
        if let t = listenerToken { game.removeListener(t) }
        listenerToken = nil
        for o in observers { NotificationCenter.default.removeObserver(o) }
        observers.removeAll()
        timer?.invalidate()
        timer = nil
        mouseHeld = false
        confirmHeld = false
        uiRaiseHeld = false
        finishLiftsOnLeave()
        awake = false
        view?.isPlaying = false
        view?.scene = nil
        view = nil
    }

    // MARK: - Building

    private func key() -> String {
        let g = game.grid
        return "\(game.state.currentSiteID)#\(game.currentProgress.trench)#\(g.width)x\(g.height)"
    }

    func rebuildIfNeeded(force: Bool) {
        let k = key()
        guard force || k != builtKey else { return }
        builtKey = k
        buildScene()
    }

    private func buildScene() {
        winch = nil
        popLift = nil
        model.winch = nil
        model.busyLifting = false
        debris.clear()
        for n in [debris.root, tool.root, crew.root, cam.root, effects, cursorNode] { n.removeFromParentNode() }
        effects.childNodes.forEach { $0.removeFromParentNode() }

        let s = SCNScene()
        s.physicsWorld.gravity = SCNVector3(0, -9.8, 0)
        s.physicsWorld.timeStep = 1.0 / 60
        s.physicsWorld.speed = 1

        let grid = game.grid
        let site = game.currentSite
        let t = TrenchNode(grid: grid)
        let tops = grid.cells.compactMap { $0.top?.material }
        let common = Dictionary(grouping: tops, by: { $0 }).max { $0.value.count < $1.value.count }?.key ?? .looseSand
        let sur = Surroundings(site: site, layout: t.layout, recipeTop: common, scene: s)
        s.rootNode.addChildNode(sur.root)
        s.rootNode.addChildNode(t.root)
        for n in [debris.root, effects, tool.root, crew.root, cam.root, cursorNode] { s.rootNode.addChildNode(n) }
        scene = s
        trench = t
        surroundings = sur

        cam.configure(for: t.layout)
        cursor = (grid.width / 2, grid.height / 2)
        buildCursor()
        t.sync(grid: grid, hintRadius: game.hintRadius, hintWindow: game.hintDepthWindow, liftable: liftableSet(grid))
        sur.setSpoil(layersCleared: game.state.stats.layersCleared, animated: false)
        tool.setTool(effectiveToolID)
        crew.update(count: game.crewSize, grid: grid, layout: t.layout, awake: false)
        placeCursor(instant: true)
        if let v = view {
            v.scene = s
            v.pointOfView = cam.camera
        }
        publishHUD()
        wake(0.5)
    }

    private func buildCursor() {
        cursorNode.childNodes.forEach { $0.removeFromParentNode() }
        cursorBars = []
        cursorColor = 0
        let w: CGFloat = 0.98, th: CGFloat = 0.06
        for (dx, dz, bw, bl) in [(0, w / 2, w, th), (0, -w / 2, w, th), (w / 2, 0, th, w), (-w / 2, 0, th, w)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let b = SCNBox(width: bw, height: 0.035, length: bl, chamferRadius: 0.01)
            let n = SCNNode(geometry: b)
            n.position = SCNVector3(dx, 0, dz)
            n.castsShadow = false
            cursorNode.addChildNode(n)
            cursorBars.append(n)
        }
        let fill = SCNPlane(width: 0.9, height: 0.9)
        fill.firstMaterial = DigMaterials.flat(0xFFFFFF, unlit: true, alpha: 0.12)
        let f = SCNNode(geometry: fill)
        f.eulerAngles.x = -.pi / 2
        f.castsShadow = false
        cursorNode.addChildNode(f)
        setCursorColor(0x3FE0D0)
    }

    private func setCursorColor(_ hex: UInt32) {
        guard hex != cursorColor else { return }
        cursorColor = hex
        let m = DigMaterials.flat(hex, unlit: true)
        for b in cursorBars { b.geometry?.firstMaterial = m }
    }

    // MARK: - Loop

    private func setTimer(fast: Bool) {
        if timer != nil && timerFast == fast { return }
        timer?.invalidate()
        timerFast = fast
        let t = Timer(timeInterval: fast ? 1.0 / 60 : 1.0 / 8, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func wake(_ seconds: Double) {
        guard view != nil, appActive, !AppModel.shared.isPaused else { return }
        wakeUntil = max(wakeUntil, now + seconds)
        guard !awake else { return }
        awake = true
        view?.isPlaying = true
        view?.rendersContinuously = true
        lastFrame = now
        setTimer(fast: true)
    }

    func sleep() {
        guard awake else { return }
        awake = false
        view?.isPlaying = false
        view?.rendersContinuously = false
        if view != nil { setTimer(fast: false) }
    }

    private var holding: Bool {
        mouseHeld || (confirmHeld && InputRouter.shared.isHeld(.confirm))
    }

    private func tick() {
        let t = now
        let dt = min(0.1, max(0, t - lastFrame))
        lastFrame = t
        let app = AppModel.shared
        if app.isPaused || !appActive || app.screen != .dig {
            if awake { sleep() }
            mouseHeld = false
            return
        }
        if key() != builtKey { rebuildIfNeeded(force: false); checkIntro() }

        // Right stick orbits.
        let rs = InputRouter.shared.rightStick
        if abs(rs.x) > 0.15 || abs(rs.y) > 0.15 {
            cam.orbit(dYaw: CGFloat(rs.x) * 2.2 * dt, dPitch: -CGFloat(rs.y) * 1.3 * dt)
            tool.follow(tool.root.position, yaw: cam.yaw, instant: true)
            wake(0.3)
        }
        if confirmHeld && !InputRouter.shared.isHeld(.confirm) { confirmHeld = false }

        if winch != nil { updateWinch(dt: dt) }
        updatePopLift()

        if let p = pendingImpact, t >= p.at {
            pendingImpact = nil
            impact(p.x, p.y, kind: p.kind, toolID: p.toolID)
        }
        if holding, winch == nil, pendingImpact == nil, t >= nextStrikeTime {
            requestStrike(fromHold: true)
        }

        if t - lastReconcile > (awake ? 0.2 : 0.25) { reconcile() }
        if awake { debris.update(now: t) }

        if awake, t > wakeUntil, !debris.isBusy, pendingImpact == nil, !holding, winch == nil, popLift == nil, !crew.isAnimating {
            sleep()
        }
    }

    // MARK: - Reconcile with the simulation

    func liftableSet(_ g: DigGrid) -> Set<Int> {
        var s = Set<Int>()
        for i in g.artifacts.indices where !g.artifacts[i].lifted && g.isExposed(artifact: i) { s.insert(i) }
        return s
    }

    func reconcile(fromPlayer: Bool = false) {
        lastReconcile = now
        guard let t = trench else { return }
        let g = game.grid
        guard g.width == t.layout.width, g.height == t.layout.height else { rebuildIfNeeded(force: true); return }
        let ch = t.sync(grid: g, hintRadius: game.hintRadius, hintWindow: game.hintDepthWindow, liftable: liftableSet(g))
        if ch.any { wake(0.4) }
        // Crew strikes we did not make ourselves: a puff and a clod.
        for d in ch.damaged where !fromPlayer {
            let p = t.layout.top(d.x, d.y, layers: g.cell(d.x, d.y).layers.count)
            debris.spawn(d.material, at: p, count: 1, spread: 0.7, sizeScale: 0.8, now: now)
            debris.dust(MaterialFeel.of(d.material).color, at: p, amount: 0.4, now: now)
            wake(1.0)
        }
        if tool.toolID != effectiveToolID { tool.setTool(effectiveToolID); wake(0.3) }
        crew.update(count: game.crewSize, grid: g, layout: t.layout, awake: awake || game.crewSize > 0)
        if crew.isAnimating { wake(0.5) }
        surroundings?.setSpoil(layersCleared: game.state.stats.layersCleared, animated: awake)
        placeCursor(instant: false)
        publishHUD()
        checkTips()
    }

    var effectiveToolID: String {
        let id = game.state.selectedToolID
        return game.isBroken(id) ? Tools.handsID : id
    }

    // MARK: - Cursor

    func placeCursor(instant: Bool) {
        guard let t = trench else { return }
        let g = game.grid
        guard g.inBounds(cursor.x, cursor.y) else { return }
        let n = g.cell(cursor.x, cursor.y).layers.count
        var p = t.layout.top(cursor.x, cursor.y, layers: n)
        p.y += 0.03
        if instant {
            cursorNode.position = p
        } else if cursorNode.position.x != p.x || cursorNode.position.y != p.y || cursorNode.position.z != p.z {
            cursorNode.removeAction(forKey: "move")
            let a = SCNAction.move(to: p, duration: 0.06)
            a.timingMode = .easeOut
            cursorNode.runAction(a, forKey: "move")
        }
        if popLift == nil && winch == nil {
            tool.follow(SCNVector3(p.x, p.y - 0.03, p.z), yaw: cam.yaw, instant: instant)
        }
        // Colour: gold over a liftable find, red when a rough tool is over delicate ground.
        let cell = g.cell(cursor.x, cursor.y)
        let rough = (Tools.spec(effectiveToolID)?.fineness ?? 1) < 0.65
        let hint = g.hintLevel(cursor.x, cursor.y, radius: game.hintRadius, depthWindow: game.hintDepthWindow)
        if let ai = cell.artifactIndex, cell.isCleared, game.canLift(artifactIndex: ai) {
            setCursorColor(0xFFD45A)
        } else if rough && (hint > 0 || (cell.artifactIndex != nil && cell.layers.count <= 1)) {
            setCursorColor(0xFF6A4A)
        } else {
            setCursorColor(0x3FE0D0)
        }
    }

    func moveCursor(_ a: InputAction) {
        let f = cam.forwardXZ, r = cam.rightXZ
        var vx: CGFloat = 0, vz: CGFloat = 0
        switch a {
        case .up: vx = f.x; vz = f.z
        case .down: vx = -f.x; vz = -f.z
        case .right: vx = r.x; vz = r.z
        case .left: vx = -r.x; vz = -r.z
        default: return
        }
        var dx = 0, dy = 0
        if abs(vx) > abs(vz) { dx = vx > 0 ? 1 : -1 } else { dy = vz > 0 ? 1 : -1 }
        let g = game.grid
        let nx = min(g.width - 1, max(0, cursor.x + dx)), ny = min(g.height - 1, max(0, cursor.y + dy))
        if nx != cursor.x || ny != cursor.y {
            cursor = (nx, ny)
            AudioDirector.shared.play(.uiMove, volume: 0.35)
            placeCursor(instant: false)
            publishHUD()
            wake(0.3)
        }
    }

    // MARK: - Mouse

    private func pickCell(_ p: CGPoint) -> (x: Int, y: Int)? {
        guard let v = view, let t = trench else { return nil }
        let a = v.unprojectPoint(SCNVector3(p.x, p.y, 0))
        let b = v.unprojectPoint(SCNVector3(p.x, p.y, 1))
        var d = ArtKit.sub(b, a)
        let len = ArtKit.len(d)
        guard len > 0, d.y < 0 else { return nil }
        d = ArtKit.scale(d, 1 / len)
        let g = game.grid
        let top = t.layout.surfaceY(layers: Balance.maxDepth + 2)
        let t0 = max(0, (top - a.y) / d.y)
        let t1 = (-0.01 - a.y) / d.y
        var s = t0
        while s <= t1 {
            let q = ArtKit.add(a, ArtKit.scale(d, s))
            if let c = t.layout.cell(atX: q.x, z: q.z) {
                if q.y <= t.layout.surfaceY(layers: g.cell(c.x, c.y).layers.count) + 0.001 { return c }
            }
            s += 0.025
        }
        return nil
    }

    private func hitsTent(_ p: CGPoint) -> Bool {
        guard let v = view else { return false }
        let hits = v.hitTest(p, options: [.categoryBitMask: Surroundings.tentCategory, .searchMode: SCNHitTestSearchMode.closest.rawValue])
        return hits.contains { $0.node.categoryBitMask & Surroundings.tentCategory != 0 }
    }

    func mouseHover(_ p: CGPoint) {
        let overTent = hitsTent(p)
        if model.hoverTent != overTent { model.hoverTent = overTent }
        guard !overTent, let c = pickCell(p) else { return }
        if c.x != cursor.x || c.y != cursor.y {
            cursor = c
            placeCursor(instant: false)
            publishHUD()
            wake(0.25)
        }
    }

    func mouseExited() {
        if model.hoverTent { model.hoverTent = false }
        mouseHeld = false
    }

    func mouseDown(_ p: CGPoint) {
        if blockingOverlay { return }
        if hitsTent(p) { openTent(); return }
        if winch != nil { mouseHeld = true; return }
        guard let c = pickCell(p) else { return }
        cursor = c
        placeCursor(instant: false)
        mouseHeld = true
        beginDig()
    }

    func mouseUp() { mouseHeld = false }

    func mouseOrbit(dx: CGFloat, dy: CGFloat) {
        cam.orbit(dYaw: -dx * 0.008, dPitch: dy * 0.006)
        tool.follow(tool.root.position, yaw: cam.yaw, instant: true)
        wake(0.3)
    }

    func mouseZoom(_ dy: CGFloat) {
        cam.zoom(by: exp(-dy))
        wake(0.3)
    }

    // MARK: - Actions

    var blockingOverlay: Bool { model.introSite != nil || model.liftCard != nil }

    func openTent() {
        mouseHeld = false
        AppModel.shared.go(.tent)
    }

    func handle(_ action: InputAction) -> Bool {
        switch action {
        case .pause, .pagePrev, .pageNext: return false
        default: break
        }
        if model.introSite != nil {
            if action == .confirm || action == .back { dismissIntro() }
            return true
        }
        if model.liftCard != nil {
            switch action {
            case .confirm, .back: dismissCard()
            case .tertiary: dismissCard(); openTent()
            default: break
            }
            return true
        }
        if winch != nil {
            switch action {
            case .back: abortWinch()
            case .left: nudgeWinch(-1)
            case .right: nudgeWinch(1)
            default: break
            }
            return true
        }
        if popLift != nil { return true }
        switch action {
        case .up, .down, .left, .right:
            moveCursor(action)
        case .confirm:
            confirmHeld = true
            beginDig()
        case .secondary:
            secondaryAction()
        case .tertiary:
            openTent()
        case .toolPrev:
            game.cycleTool(-1); AudioDirector.shared.play(.uiMove, volume: 0.5); toolChanged()
        case .toolNext:
            game.cycleTool(1); AudioDirector.shared.play(.uiMove, volume: 0.5); toolChanged()
        case .zoomIn:
            cam.zoom(by: 0.85); wake(0.3)
        case .zoomOut:
            cam.zoom(by: 1 / 0.85); wake(0.3)
        case .back:
            if model.tip != nil { dismissTip(); return true }
            return false
        default:
            return false
        }
        return true
    }

    func selectTool(_ id: String) {
        game.selectTool(id)
        AudioDirector.shared.play(.uiSelect, volume: 0.6)
        toolChanged()
    }

    private func toolChanged() {
        tool.setTool(effectiveToolID)
        placeCursor(instant: false)
        publishHUD()
        wake(0.4)
    }

    /// Lift what is under the cursor, jump to a liftable find, or open a new trench.
    func secondaryAction() {
        let g = game.grid
        if g.inBounds(cursor.x, cursor.y), let ai = g.cell(cursor.x, cursor.y).artifactIndex, game.canLift(artifactIndex: ai) {
            startLift(ai)
            return
        }
        if let ai = liftableSet(g).sorted().first {
            let a = g.artifacts[ai]
            cursor = (a.x, a.y)
            placeCursor(instant: false)
            publishHUD()
            wake(0.3)
            AudioDirector.shared.play(.uiMove, volume: 0.5)
            return
        }
        if game.canOpenNewTrench { openNewTrench() }
    }

    func openNewTrench() {
        guard game.openNewTrench() else { return }
        rebuildIfNeeded(force: true)
    }

    private func beginDig() {
        let g = game.grid
        guard g.inBounds(cursor.x, cursor.y) else { return }
        let cell = g.cell(cursor.x, cursor.y)
        if cell.isCleared, let ai = cell.artifactIndex, game.canLift(artifactIndex: ai) {
            mouseHeld = false
            confirmHeld = false
            startLift(ai)
            return
        }
        holdStartedOnArtifact = cell.isCleared && cell.artifactIndex != nil
        requestStrike(fromHold: false)
    }

    // MARK: - Strikes

    private func requestStrike(fromHold: Bool) {
        guard !blockingOverlay, winch == nil, popLift == nil else { return }
        let t = now
        guard t >= nextStrikeTime, pendingImpact == nil else { return }
        let g = game.grid
        guard g.inBounds(cursor.x, cursor.y) else { return }
        let cell = g.cell(cursor.x, cursor.y)
        if cell.isCleared {
            guard let ai = cell.artifactIndex, !g.artifacts[ai].lifted else { return }
            if game.canLift(artifactIndex: ai) { return }
            if fromHold && !holdStartedOnArtifact { return }
        }
        let id = effectiveToolID
        tool.setTool(id)
        let kind = DigToolKind.of(id)
        tool.strike(ineffectiveHint: false)
        pendingImpact = (cursor.x, cursor.y, t + kind.impactDelay, kind, id)
        nextStrikeTime = t + kind.interval
        wake(0.9)
    }

    private func impact(_ x: Int, _ y: Int, kind: DigToolKind, toolID: String) {
        guard let t = trench else { return }
        let before = game.grid
        guard before.inBounds(x, y) else { return }
        let oldCount = before.cell(x, y).layers.count
        let oldTop = t.layout.top(x, y, layers: oldCount)

        playerStriking = true
        let r = game.dig(x: x, y: y)
        playerStriking = false
        strikesThisSession += 1

        let tnow = now
        if !r.hit {
            debris.dust(0xCDBB95, at: oldTop, amount: 0.2, now: tnow)
            reconcile(fromPlayer: true)
            return
        }
        t.pulse(x, y, strength: kind.heavy ? 1 : 0.6)

        if let m = r.material {
            let feel = MaterialFeel.of(m)
            if r.ineffective {
                if feel.hard { debris.sparks(0xFFE6A0, at: oldTop, count: 4, now: tnow) }
                debris.dust(feel.color, at: oldTop, amount: 0.25, now: tnow)
                debris.spawn(m, at: oldTop, count: 1, spread: 0.5, sizeScale: 0.6, now: tnow)
            } else {
                debris.spawn(m, at: oldTop, count: kind.heavy ? 3 : 2, spread: kind.heavy ? 1.2 : 0.9, now: tnow)
                if feel.dusty { debris.dust(feel.color, at: oldTop, amount: kind.heavy ? 0.9 : 0.6, now: tnow) }
            }
            if kind.heavy && feel.hard && !r.ineffective {
                tool.hitPause(0.055)
                cam.shake(0.05)
                scene.physicsWorld.speed = 0.15
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                    MainActor.assumeIsolated { self?.scene.physicsWorld.speed = 1 }
                }
            }
            if r.layerCleared {
                let center = SCNVector3(oldTop.x, oldTop.y - DigLayout.layerHeight / 2, oldTop.z)
                if m == .block && toolID == "crowbar" {
                    leverBlockOut(from: center)
                } else {
                    let count = m == .block ? 6 : (feel.hard ? 6 : 5)
                    debris.spawn(m, at: center, count: count, spread: 1.3, sizeScale: m == .block ? 1.4 : 1.5, now: tnow)
                    debris.dust(feel.color, at: oldTop, amount: 1.4, now: tnow, speed: 1.3)
                    if feel.hard { cam.shake(m == .block ? 0.12 : 0.06) }
                }
            }
        }

        if r.artifactDamage > 0 { artifactHurt(index: r.damagedArtifactIndex, loss: r.artifactDamage, at: oldTop) }
        if r.cash > 0, let sp = screenPoint(oldTop) {
            model.popup("+" + Format.cash(r.cash), color: Theme.gold, at: sp)
        }
        if let fid = r.minorFindID { popMinorFind(fid, value: r.minorFindValue, x: x, y: y) }
        if let ai = r.exposedArtifactIndex { revealArtifact(ai) }
        for s in r.slumps { slumpEffect(s.fromX, s.fromY, s.toX, s.toY) }
        if r.blockToppled { toppleEffect(x, y) }
        if r.layerCleared, let tip = model.tip, tip == .dig, game.state.stats.layersCleared >= 3 { dismissTip() }
        reconcile(fromPlayer: true)
        wake(1.2)
    }

    func screenPoint(_ w: SCNVector3) -> CGPoint? {
        guard let v = view, v.bounds.height > 0 else { return nil }
        let p = v.projectPoint(w)
        guard p.z > 0, p.z < 1 else { return nil }
        return CGPoint(x: p.x, y: v.isFlipped ? p.y : v.bounds.height - p.y)
    }

    // MARK: - Effects

    private func leverBlockOut(from center: SCNVector3) {
        let r = cam.rightXZ
        let out = SCNVector3(center.x == 0 ? r.x : center.x, 0, center.z == 0 ? r.z : center.z)
        let l = max(0.01, sqrt(out.x * out.x + out.z * out.z))
        let v = SCNVector3(out.x / l * 1.6, 4.6, out.z / l * 1.6)
        debris.spawnBlock(at: SCNVector3(center.x, center.y + 0.1, center.z), velocity: v,
                          spin: SCNVector4(-out.z / l, 0, out.x / l, 3), size: 0.62, now: now)
        debris.dust(MaterialFeel.of(.block).color, at: center, amount: 1.0, now: now)
        cam.shake(0.08)
    }

    private func toppleEffect(_ x: Int, _ y: Int) {
        guard let t = trench else { return }
        let g = game.grid
        var dir = SCNVector3(1, 0, 0)
        for n in g.neighbours(x, y) {
            let c = g.cell(n.x, n.y)
            if c.isCleared, let ai = c.artifactIndex, !g.artifacts[ai].lifted {
                dir = SCNVector3(CGFloat(n.x - x), 0, CGFloat(n.y - y))
                break
            }
        }
        let p = t.layout.top(x, y, layers: g.cell(x, y).layers.count + 1)
        debris.spawnBlock(at: SCNVector3(p.x, p.y + 0.1, p.z), velocity: SCNVector3(dir.x * 2.2, 0.8, dir.z * 2.2),
                          spin: SCNVector4(dir.z, 0, -dir.x, 4), size: 0.7, now: now)
        cam.shake(0.15)
    }

    private func slumpEffect(_ fx: Int, _ fy: Int, _ tx: Int, _ ty: Int) {
        guard let t = trench else { return }
        let g = game.grid
        guard g.inBounds(fx, fy), g.inBounds(tx, ty) else { return }
        let from = t.layout.top(fx, fy, layers: g.cell(fx, fy).layers.count + 1)
        let to = t.layout.top(tx, ty, layers: max(0, g.cell(tx, ty).layers.count - 1))
        let edge = SCNVector3(from.x + (to.x - from.x) * 0.4, from.y, from.z + (to.z - from.z) * 0.4)
        let m = g.cell(tx, ty).top?.material ?? .looseSand
        debris.pour(MaterialFeel.of(m).color, from: edge, to: to, now: now)
        debris.spawn(m, at: edge, count: 4, spread: 0.6, toward: ArtKit.sub(to, from), now: now)
        if let sp = screenPoint(to) { model.popup("Sand slumped in!", color: Theme.sand, at: sp) }
        wake(2)
    }

    private func artifactHurt(index: Int?, loss: Double, at p: SCNVector3) {
        debris.sparks(0xFF5A3A, at: p, count: 6, now: now)
        cam.shake(0.04)
        model.damageFlash += 1
        let pct = max(1, Int((loss * 100).rounded()))
        let gentle = (Tools.spec(effectiveToolID)?.fineness ?? 1) >= 0.65
        model.damageText = gentle ? "The find was knocked: -\(pct)% condition."
                                  : "Careful! That tool damaged the find (-\(pct)%). Switch to a gentle tool."
        let token = model.damageFlash
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            MainActor.assumeIsolated {
                if self?.model.damageFlash == token { self?.model.damageText = nil }
            }
        }
    }

    private func popMinorFind(_ id: String, value: Double, x: Int, y: Int) {
        guard let spec = Content.minorFind(id), let t = trench else { return }
        let base = t.layout.top(x, y, layers: 0)
        let node = ArtifactModelFactory.minorFindNode(for: spec)
        node.scale = SCNVector3(0.3, 0.3, 0.3)
        node.position = SCNVector3(base.x, 0.03, base.z)
        effects.addChildNode(node)
        let rise = SCNAction.moveBy(x: 0, y: 1.0, z: 0, duration: 0.45)
        rise.timingMode = .easeOut
        let grow = SCNAction.scale(to: 2.2, duration: 0.3)
        grow.timingMode = .easeOut
        let spin = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 1.2)
        node.runAction(.group([spin, .sequence([.group([rise, grow]), .wait(duration: 0.55), .scale(to: 0.01, duration: 0.2), .removeFromParentNode()])]))
        debris.twinkle(at: SCNVector3(base.x, 0.4, base.z), radius: 0.3, now: now)
        if let sp = screenPoint(SCNVector3(base.x, 1.2, base.z)) {
            model.popup("\(spec.name)  +\(Format.cash(value))", color: Theme.turquoise, at: sp, big: true)
        }
        wake(1.6)
    }

    private func revealArtifact(_ i: Int) {
        guard let t = trench else { return }
        let g = game.grid
        guard g.artifacts.indices.contains(i) else { return }
        let a = g.artifacts[i]
        let c = t.footprintCenter(a)
        debris.twinkle(at: SCNVector3(c.x, 0.3, c.z), radius: CGFloat(max(a.w, a.h)) * 0.45, now: now)
        if let sp = screenPoint(SCNVector3(c.x, 0.6, c.z)) {
            let name = Content.artifact(a.specID)?.name ?? "A find"
            model.popup("\(name) exposed!", color: Theme.gold, at: sp, big: true)
        }
        wake(2)
    }

    // MARK: - Events from the simulation (crew, other screens)

    private func onEvent(_ e: GameEvent) {
        switch e {
        case .travelled, .trenchOpened:
            let force: Bool
            if case .travelled = e { force = true } else { force = false }
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated {
                    self?.rebuildIfNeeded(force: force)
                    self?.checkIntro()
                }
            }
            return
        default: break
        }
        guard !playerStriking, let t = trench else { return }
        let g = game.grid
        switch e {
        case .layerCleared(let m, let x, let y):
            guard g.inBounds(x, y) else { return }
            lastEventCell = (x, y)
            let p = t.layout.top(x, y, layers: g.cell(x, y).layers.count + 1)
            debris.spawn(m, at: SCNVector3(p.x, p.y - 0.15, p.z), count: 4, spread: 1.1, sizeScale: 1.3, now: now)
            debris.dust(MaterialFeel.of(m).color, at: p, amount: 0.9, now: now)
            wake(1.5)
        case .slump(let fx, let fy, let tx, let ty):
            slumpEffect(fx, fy, tx, ty)
        case .minorFind(let id, let value):
            if let c = lastEventCell { popMinorFind(id, value: value, x: c.x, y: c.y) }
        case .artifactExposed(let i):
            revealArtifact(i)
        case .artifactLifted:
            reconcile()
        default:
            break
        }
    }

    // MARK: - HUD

    static func verdict(power p: Double, layer: Layer?) -> (String, Int) {
        guard let l = layer else { return ("", -1) }
        if p <= 0 || p < l.maxHP / 60 { return ("Useless here", 0) }
        let hits = (l.maxHP / p).rounded(.up)
        if hits <= 3 { return ("Great", 3) }
        if hits <= 8 { return ("Good", 2) }
        if hits <= 20 { return ("Slow", 1) }
        return ("Very slow", 1)
    }

    func publishHUD() {
        let g = game.grid
        var h = DigHUD()
        var target = DigTargetInfo()
        if g.inBounds(cursor.x, cursor.y) {
            let cell = g.cell(cursor.x, cursor.y)
            target.x = cursor.x; target.y = cursor.y
            target.material = cell.top?.material
            if let top = cell.top { target.hpFraction = top.maxHP > 0 ? top.hp / top.maxHP : 0 }
            target.layersLeft = cell.layers.count
            target.originalDepth = cell.originalDepth
            target.hint = g.hintLevel(cursor.x, cursor.y, radius: game.hintRadius, depthWindow: game.hintDepthWindow)
            target.lastLayerOverFind = cell.artifactIndex != nil && cell.layers.count == 1
            var focus: Int?
            if let ai = cell.artifactIndex, !g.artifacts[ai].lifted, g.exposure(artifact: ai) > 0 { focus = ai }
            if focus == nil {
                focus = g.artifacts.indices.first { !g.artifacts[$0].lifted && g.exposure(artifact: $0) > 0 }
            }
            if let ai = focus, let spec = Content.artifact(g.artifacts[ai].specID) {
                let a = g.artifacts[ai]
                target.artifact = DigArtifactReadout(index: ai, name: spec.name, exposure: g.exposure(artifact: ai),
                                                     condition: a.condition,
                                                     canLift: game.canLift(artifactIndex: ai) && cell.artifactIndex == ai,
                                                     big: spec.size == .large || spec.size == .huge)
            }
            let layer = cell.top
            let selected = game.state.selectedToolID
            for (i, spec) in game.ownedTools.enumerated() {
                let broken = game.isBroken(spec.id)
                var (word, level) = Self.verdict(power: game.power(of: spec.id, on: layer?.material ?? .looseSand), layer: layer)
                if layer == nil {
                    if cell.artifactIndex != nil && !(cell.artifactIndex.map { g.artifacts[$0].lifted } ?? true) {
                        (word, level) = spec.fineness >= 0.65 ? ("Safe on the find", 2) : ("Would damage it", 0)
                    } else {
                        (word, level) = ("Nothing to dig", -1)
                    }
                }
                if broken { (word, level) = ("Worn out", 0) }
                h.tools.append(DigToolChip(id: spec.id, name: spec.name, durability: game.durabilityFraction(spec.id),
                                           wearsOut: spec.maxDurability > 0, broken: broken, selected: spec.id == selected,
                                           verdict: word, verdictLevel: level, gentle: spec.fineness >= 0.65, hotkey: i + 1))
            }
        }
        h.target = target
        h.progress = g.progress
        h.canOpenTrench = game.canOpenNewTrench
        h.headlineRecovered = game.currentProgress.headlineRecovered
        h.trench = game.currentProgress.trench
        h.crew = game.crewSize
        let eff = Tools.spec(effectiveToolID)
        h.selectedGentle = (eff?.fineness ?? 1) >= 0.65
        h.selectedName = eff?.name ?? ""
        h.artifactsLeft = g.artifacts.filter { !$0.lifted }.count
        model.setHUD(h)
    }

    // MARK: - Intro and tips

    func checkIntro() {
        let site = game.currentSite
        if !game.hasFlag("intro.\(site.id)") {
            if model.introSite?.id != site.id { model.introSite = site }
        }
    }

    func dismissIntro() {
        if let s = model.introSite { game.setFlag("intro.\(s.id)") }
        model.introSite = nil
        AudioDirector.shared.play(.uiSelect)
        confirmHeld = false
        nextStrikeTime = now + 0.3
        checkTips()
    }

    private func showTip(_ t: DigTip) {
        guard model.tip == nil else { return }
        model.tip = t
        tipShownAt = now
    }

    func dismissTip() {
        if let t = model.tip { game.setFlag(t.rawValue) }
        model.tip = nil
    }

    private func checkTips() {
        guard model.introSite == nil, model.liftCard == nil else { return }
        if let t = model.tip {
            if now - tipShownAt > 14 { dismissTip() }
            _ = t
            return
        }
        let g = game.grid
        if !game.hasFlag(DigTip.dig.rawValue), game.currentSite.index == 0 { showTip(.dig); return }
        if !game.hasFlag(DigTip.hint.rawValue), g.inBounds(cursor.x, cursor.y),
           g.hintLevel(cursor.x, cursor.y, radius: game.hintRadius, depthWindow: game.hintDepthWindow) > 0 {
            showTip(.hint); return
        }
        if !game.hasFlag(DigTip.lift.rawValue), g.artifacts.indices.contains(where: { !g.artifacts[$0].lifted && g.exposure(artifact: $0) > 0 }) {
            showTip(.lift); return
        }
        if !game.hasFlag(DigTip.tools.rawValue),
           game.state.stats.hits > 60 || game.ownedTools.contains(where: { $0.maxDurability > 0 && game.durabilityFraction($0.id) < 0.4 }) {
            showTip(.tools); return
        }
    }
}
