import SwiftUI
import AppKit
import GameCore

/// One sherd of the broken picture.
struct TentSherd: Identifiable {
    let id: Int
    /// Outline in picture coordinates (0...360 x 0...440).
    let polygon: [CGPoint]
    /// Centre of the outline in picture coordinates; where it belongs relative to the frame.
    let home: CGPoint
    /// Current centre on the board.
    var pos: CGPoint
    /// Quarter turns clockwise, 0...3. 0 is upright.
    var turns: Int
    var placed = false
}

/// Put the broken pieces back together. Mouse: drag, click or scroll to turn.
/// Controller: move the hand, A picks up / drops, LB / RB turn.
@Observable
final class TentRestoreModel {
    static let board = CGSize(width: 900, height: 560)
    static let frameOrigin = CGPoint(x: 40, y: 60)
    static let snapDistance: CGFloat = 30

    let instanceID: UUID
    let spec: ArtifactSpec
    let image: CGImage?

    private(set) var pieces: [TentSherd] = []
    /// Draw order, last on top.
    private(set) var order: [Int] = []
    private(set) var held: Int?
    private(set) var cursor = CGPoint(x: 680, y: 280)
    private(set) var wrongDrops = 0
    private(set) var secondsShown = 0
    private(set) var result: TentWorkResult?
    private(set) var lastSnap: Int?
    var showHand = false

    @ObservationIgnored private var grabOffset = CGVector(dx: 0, dy: 0)
    @ObservationIgnored private var grabStart = CGPoint.zero
    @ObservationIgnored private var grabTurnsAtStart = 0
    @ObservationIgnored private var elapsed = 0.0
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var scrollMonitor: Any?
    @ObservationIgnored private var scrollAccum: CGFloat = 0
    @ObservationIgnored var hover: CGPoint?

    init(instanceID: UUID, spec: ArtifactSpec) {
        self.instanceID = instanceID
        self.spec = spec
        let img = MainActor.assumeIsolated { TentArtifactImageCache.image(for: spec) }
        self.image = img
        pieces = Self.breakUp(image: img, count: PuzzleFactory.fragmentCount(for: spec))
        order = pieces.map(\.id)
    }

    var frameRect: CGRect { CGRect(origin: Self.frameOrigin, size: TentArtifactPainter.size) }
    var placedCount: Int { pieces.filter(\.placed).count }
    var parTime: Double { 15 + 7 * Double(pieces.count) }

    /// Quality from time taken and wrong drops.
    var quality: Double {
        let late = max(0, elapsed - parTime) / (parTime * 2)
        return max(0.15, 1 - min(0.4, late) - min(0.5, Double(wrongDrops) * 0.07))
    }

    // MARK: Breaking the picture

    private static func breakUp(image: CGImage?, count: Int) -> [TentSherd] {
        var rng = SystemRandomNumberGenerator()
        // Fit the pieces to the painted part of the picture.
        var bounds = CGRect(origin: .zero, size: TentArtifactPainter.size)
        if let image {
            let cols = 36, rows = 44
            let a = TentArtifactImageCache.alphaGrid(image, cols: cols, rows: rows)
            var minX = cols, minY = rows, maxX = -1, maxY = -1
            for i in a.indices where a[i] > 0.1 {
                let x = i % cols, y = i / cols
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
            if maxX >= minX {
                bounds = CGRect(x: CGFloat(minX) * 10, y: CGFloat(minY) * 10,
                                width: CGFloat(maxX - minX + 1) * 10, height: CGFloat(maxY - minY + 1) * 10)
            }
        }
        // Seeds spread out over the bounds (best of several random tries each).
        var seeds: [CGPoint] = []
        for _ in 0..<count {
            var best = CGPoint(x: bounds.midX, y: bounds.midY)
            var bestD: CGFloat = -1
            for _ in 0..<24 {
                let c = CGPoint(x: CGFloat.random(in: bounds.minX...bounds.maxX, using: &rng),
                                y: CGFloat.random(in: bounds.minY...bounds.maxY, using: &rng))
                let d = seeds.map { hypot($0.x - c.x, $0.y - c.y) }.min() ?? 999
                if d > bestD { bestD = d; best = c }
            }
            seeds.append(best)
        }
        // Voronoi cells: clip the bounds by the half-plane nearer each seed.
        var out: [TentSherd] = []
        let start = [CGPoint(x: bounds.minX, y: bounds.minY), CGPoint(x: bounds.maxX, y: bounds.minY),
                     CGPoint(x: bounds.maxX, y: bounds.maxY), CGPoint(x: bounds.minX, y: bounds.maxY)]
        for (i, s) in seeds.enumerated() {
            var poly = start
            for (j, o) in seeds.enumerated() where j != i {
                poly = clip(poly, keepNearer: s, than: o)
                if poly.count < 3 { break }
            }
            guard poly.count >= 3 else { continue }
            poly = roughen(poly, using: &rng)
            let c = centroid(poly)
            out.append(TentSherd(id: out.count, polygon: poly, home: c, pos: c, turns: 0))
        }
        // Scatter them on the right of the board, turned.
        let slots = scatterSlots(out.count)
        for k in out.indices {
            out[k].pos = slots[k]
            out[k].turns = Int.random(in: 1...3, using: &rng)
            if k % 3 == 2 { out[k].turns = 0 }       // a few already upright, to get started
        }
        return out
    }

    private static func scatterSlots(_ n: Int) -> [CGPoint] {
        let area = CGRect(x: 470, y: 40, width: 400, height: 480)
        let cols = n <= 4 ? 2 : 3
        let rows = Int(ceil(Double(n) / Double(cols)))
        var pts: [CGPoint] = []
        for i in 0..<n {
            let c = i % cols, r = i / cols
            pts.append(CGPoint(x: area.minX + (CGFloat(c) + 0.5) * area.width / CGFloat(cols) + CGFloat.random(in: -18...18),
                               y: area.minY + (CGFloat(r) + 0.5) * area.height / CGFloat(rows) + CGFloat.random(in: -14...14)))
        }
        return pts.shuffled()
    }

    private static func clip(_ poly: [CGPoint], keepNearer a: CGPoint, than b: CGPoint) -> [CGPoint] {
        // Keep points p with (p - m) . (b - a) <= 0, m the midpoint.
        let m = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let n = CGPoint(x: b.x - a.x, y: b.y - a.y)
        func side(_ p: CGPoint) -> CGFloat { (p.x - m.x) * n.x + (p.y - m.y) * n.y }
        var out: [CGPoint] = []
        for i in poly.indices {
            let p = poly[i], q = poly[(i + 1) % poly.count]
            let sp = side(p), sq = side(q)
            if sp <= 0 { out.append(p) }
            if (sp < 0 && sq > 0) || (sp > 0 && sq < 0) {
                let t = sp / (sp - sq)
                out.append(CGPoint(x: p.x + (q.x - p.x) * t, y: p.y + (q.y - p.y) * t))
            }
        }
        return out
    }

    /// Adds a jagged point in the middle of long edges so pieces look broken, not cut.
    /// Shared edges get the same kink because the offset is derived from the edge itself.
    private static func roughen(_ poly: [CGPoint], using rng: inout SystemRandomNumberGenerator) -> [CGPoint] {
        var out: [CGPoint] = []
        for i in poly.indices {
            let p = poly[i], q = poly[(i + 1) % poly.count]
            out.append(p)
            let len = hypot(q.x - p.x, q.y - p.y)
            guard len > 50 else { continue }
            // Deterministic for the edge regardless of direction.
            let key = Int((min(p.x, q.x) * 7 + min(p.y, q.y) * 13 + max(p.x, q.x) * 3 + max(p.y, q.y)).rounded())
            let sign: CGFloat = key % 2 == 0 ? 1 : -1
            // Normal pointing the same way whichever end comes first.
            let (a, b) = (p.x < q.x || (p.x == q.x && p.y < q.y)) ? (p, q) : (q, p)
            let nx = -(b.y - a.y) / len, ny = (b.x - a.x) / len
            let amt = sign * min(14, len * 0.12)
            out.append(CGPoint(x: (p.x + q.x) / 2 + nx * amt, y: (p.y + q.y) / 2 + ny * amt))
        }
        return out
    }

    private static func centroid(_ poly: [CGPoint]) -> CGPoint {
        let n = CGFloat(poly.count)
        return CGPoint(x: poly.map(\.x).reduce(0, +) / n, y: poly.map(\.y).reduce(0, +) / n)
    }

    // MARK: Geometry

    /// Board point -> picture point for a piece, undoing its position and turn.
    func local(_ p: CGPoint, in s: TentSherd) -> CGPoint {
        let dx = p.x - s.pos.x, dy = p.y - s.pos.y
        let a = -CGFloat(s.turns) * .pi / 2
        let rx = dx * cos(a) - dy * sin(a), ry = dx * sin(a) + dy * cos(a)
        return CGPoint(x: rx + s.home.x, y: ry + s.home.y)
    }

    func pieceAt(_ p: CGPoint) -> Int? {
        for id in order.reversed() {
            guard let s = pieces.first(where: { $0.id == id }), !s.placed else { continue }
            if Self.contains(s.polygon, local(p, in: s)) { return id }
        }
        return nil
    }

    private static func contains(_ poly: [CGPoint], _ p: CGPoint) -> Bool {
        var inside = false
        var j = poly.count - 1
        for i in poly.indices {
            let a = poly[i], b = poly[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
            j = i
        }
        return inside
    }

    private func index(_ id: Int) -> Int? { pieces.firstIndex { $0.id == id } }

    // MARK: Actions

    func pickUp(at p: CGPoint) -> Bool {
        guard result == nil, let id = pieceAt(p), let i = index(id) else { return false }
        held = id
        grabOffset = CGVector(dx: pieces[i].pos.x - p.x, dy: pieces[i].pos.y - p.y)
        grabStart = pieces[i].pos
        grabTurnsAtStart = pieces[i].turns
        order.removeAll { $0 == id }
        order.append(id)
        AudioDirector.shared.play(.uiMove)
        return true
    }

    func drag(to p: CGPoint) {
        guard let id = held, let i = index(id) else { return }
        pieces[i].pos = clamp(CGPoint(x: p.x + grabOffset.dx, y: p.y + grabOffset.dy))
    }

    private func clamp(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(Self.board.width - 10, max(10, p.x)), y: min(Self.board.height - 10, max(10, p.y)))
    }

    /// Let go of the held piece: snap it home if close and upright, else count a wrong drop on the frame.
    func drop() {
        guard let id = held, let i = index(id) else { return }
        held = nil
        let s = pieces[i]
        let target = CGPoint(x: Self.frameOrigin.x + s.home.x, y: Self.frameOrigin.y + s.home.y)
        if s.turns % 4 == 0 && hypot(s.pos.x - target.x, s.pos.y - target.y) < Self.snapDistance {
            pieces[i].pos = target
            pieces[i].placed = true
            lastSnap = id
            AudioDirector.shared.play(.uiSelect, volume: 1, pitch: 1.2)
            InputRouter.shared.rumble(intensity: 0.3, duration: 0.06)
            if pieces.allSatisfy(\.placed) { finish() }
        } else if frameRect.insetBy(dx: -10, dy: -10).contains(s.pos) {
            wrongDrops += 1
            AudioDirector.shared.play(.uiBack)
        } else {
            AudioDirector.shared.play(.uiMove, volume: 0.6)
        }
    }

    /// Ended a mouse press that barely moved: treat it as a click that turns the piece.
    func endMouse(at p: CGPoint) {
        guard let id = held, let i = index(id) else { return }
        if hypot(pieces[i].pos.x - grabStart.x, pieces[i].pos.y - grabStart.y) < 4 {
            held = nil
            pieces[i].pos = grabStart
            turn(id: id, by: 1)
        } else {
            drop()
        }
    }

    func turn(id: Int, by d: Int) {
        guard let i = index(id), !pieces[i].placed else { return }
        pieces[i].turns = ((pieces[i].turns + d) % 4 + 4) % 4
        AudioDirector.shared.play(.scrape, volume: 0.4, pitch: 1.4)
    }

    /// Turn the held piece, or else the one under the cursor/mouse.
    func turnCurrent(_ d: Int) {
        if let h = held { turn(id: h, by: d); return }
        let p = showHand ? cursor : (hover ?? cursor)
        if let id = pieceAt(p) { turn(id: id, by: d) }
    }

    func moveCursor(by v: CGVector) {
        showHand = true
        cursor = clamp(CGPoint(x: cursor.x + v.dx, y: cursor.y + v.dy))
        if let id = held, let i = index(id) {
            pieces[i].pos = clamp(CGPoint(x: cursor.x + grabOffset.dx, y: cursor.y + grabOffset.dy))
        }
    }

    func handle(_ action: InputAction) -> Bool {
        guard result == nil else { return true }
        let stick = InputRouter.shared.leftStick
        let stickIdle = abs(stick.x) < 0.2 && abs(stick.y) < 0.2
        switch action {
        case .left: if stickIdle { moveCursor(by: CGVector(dx: -24, dy: 0)) }
        case .right: if stickIdle { moveCursor(by: CGVector(dx: 24, dy: 0)) }
        case .up: if stickIdle { moveCursor(by: CGVector(dx: 0, dy: -24)) }
        case .down: if stickIdle { moveCursor(by: CGVector(dx: 0, dy: 24)) }
        case .confirm:
            showHand = true
            if held != nil { drop() } else if !pickUp(at: cursor) { AudioDirector.shared.play(.error, volume: 0.4) }
        case .toolPrev: showHand = true; turnCurrent(-1)
        case .toolNext: showHand = true; turnCurrent(1)
        case .secondary: hint()
        default: break
        }
        return true
    }

    /// Bring the cursor to a piece that still needs placing.
    private func hint() {
        guard held == nil, let s = pieces.first(where: { !$0.placed }) else { return }
        showHand = true
        cursor = s.pos
        AudioDirector.shared.play(.uiMove)
    }

    // MARK: Time

    func start() {
        stop()
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.tick(1.0 / 30) }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            guard let self, self.result == nil, self.hover != nil || self.held != nil else { return e }
            self.scrollAccum += e.scrollingDeltaY * (e.hasPreciseScrollingDeltas ? 0.1 : 1)
            if abs(self.scrollAccum) >= 1 {
                self.turnCurrent(self.scrollAccum > 0 ? 1 : -1)
                self.scrollAccum = 0
            }
            return nil
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let m = scrollMonitor { NSEvent.removeMonitor(m) }
        scrollMonitor = nil
    }

    private func tick(_ dt: Double) {
        guard result == nil else { return }
        elapsed += dt
        let s = Int(elapsed)
        if s != secondsShown { secondsShown = s }
        let stick = InputRouter.shared.leftStick
        if abs(stick.x) > 0.15 || abs(stick.y) > 0.15 {
            moveCursor(by: CGVector(dx: CGFloat(stick.x) * 520 * CGFloat(dt), dy: -CGFloat(stick.y) * 520 * CGFloat(dt)))
        }
    }

    func finish() {
        guard result == nil else { return }
        stop()
        held = nil
        result = TentWork.complete(AppModel.shared.game, .restore, on: instanceID, rawQuality: quality)
    }
}

struct RestoreGameView: View {
    let instanceID: UUID
    let spec: ArtifactSpec
    let onClose: () -> Void
    @State private var model: TentRestoreModel
    @State private var input = InputRouter.shared

    init(instanceID: UUID, spec: ArtifactSpec, onClose: @escaping () -> Void) {
        self.instanceID = instanceID
        self.spec = spec
        self.onClose = onClose
        _model = State(initialValue: TentRestoreModel(instanceID: instanceID, spec: spec))
    }

    var body: some View {
        TentActivityFrame(title: "Restore: \(spec.name)",
                          subtitle: "Fit the broken pieces back into the outline. Turn each piece upright first.",
                          hints: model.result == nil
                            ? [(.stick, "Move hand"), (.confirm, "Pick up / drop"), (.rotate, "Turn"), (.secondary, "Find a piece"), (.back, "Leave")]
                            : [(.confirm, "Done")],
                          maxWidth: 1240,
                          onClose: close) {
            ZStack(alignment: .topTrailing) {
                board
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color(hex: 0x5A3E26)))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                if let r = model.result {
                    TentWorkResultCard(result: r, onDone: close)
                        .frame(width: 340)
                        .padding(16)
                } else {
                    status.padding(12)
                }
            }
        }
        .tentLayer("tent.restore", depth: 3) { action in
            if action == .back || (model.result != nil && action == .confirm) { close(); return true }
            return model.handle(action)
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private func close() {
        model.stop()
        onClose()
    }

    private var status: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text("Pieces \(model.placedCount) / \(model.pieces.count)").font(Theme.number(15))
            Text("Time \(model.secondsShown) s · target \(Int(model.parTime)) s").font(Theme.label(12))
            Text("Wrong drops \(model.wrongDrops)").font(Theme.label(12)).foregroundStyle(model.wrongDrops > 0 ? Theme.carnelian : Theme.ink)
            Text(input.usingController ? "LB / RB turn the piece" : "Click or scroll a piece to turn it")
                .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrus.opacity(0.92)))
        .foregroundStyle(Theme.ink)
    }

    private var board: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / TentRestoreModel.board.width, geo.size.height / TentRestoreModel.board.height)
            let ox = (geo.size.width - TentRestoreModel.board.width * s) / 2
            let oy = (geo.size.height - TentRestoreModel.board.height * s) / 2
            let toBoard = { (p: CGPoint) in CGPoint(x: (p.x - ox) / s, y: (p.y - oy) / s) }
            // Read the drawn state here so changes redraw the canvas.
            let _ = (model.pieces.count, model.pieces.map(\.pos.x), model.order, model.held, model.cursor, model.showHand, model.result == nil)
            Canvas { ctx, _ in draw(ctx, scale: s, ox: ox, oy: oy) }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let p = toBoard(v.location)
                        model.showHand = false
                        if model.held == nil {
                            if hypot(v.translation.width, v.translation.height) < 1 { _ = model.pickUp(at: p) }
                        } else {
                            model.drag(to: p)
                        }
                    }
                    .onEnded { v in model.endMouse(at: toBoard(v.location)) })
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p): model.hover = toBoard(p)
                    case .ended: model.hover = nil
                    }
                }
        }
    }

    private func draw(_ base: GraphicsContext, scale s: CGFloat, ox: CGFloat, oy: CGFloat) {
        let m = model
        var ctx = base
        ctx.translateBy(x: ox, y: oy)
        ctx.scaleBy(x: s, y: s)

        // Work mat and the outline to fill.
        let frame = m.frameRect
        ctx.fill(Path(roundedRect: frame.insetBy(dx: -14, dy: -14), cornerRadius: 12), with: .color(Color(hex: 0xE8D3A2).opacity(0.9)))
        ctx.fill(Path(roundedRect: CGRect(x: 450, y: 20, width: 435, height: 520), cornerRadius: 12), with: .color(Color.black.opacity(0.12)))
        if let img = m.image {
            var ghost = ctx
            ghost.opacity = 0.13
            ghost.draw(Image(decorative: img, scale: 2), in: frame)
        }
        let imgRect = CGRect(origin: .zero, size: TentArtifactPainter.size)
        let drawOrder = m.order.compactMap { id in m.pieces.first { $0.id == id } }
        // Placed pieces first, then loose ones in stacking order.
        for sherd in drawOrder.filter(\.placed) + drawOrder.filter({ !$0.placed }) {
            var p = ctx
            p.translateBy(x: sherd.pos.x, y: sherd.pos.y)
            p.rotate(by: .radians(Double(sherd.turns) * .pi / 2))
            p.translateBy(x: -sherd.home.x, y: -sherd.home.y)
            var outline = Path()
            outline.addLines(sherd.polygon)
            outline.closeSubpath()
            if !sherd.placed {
                var sh = p
                sh.translateBy(x: 3, y: 5)
                sh.fill(outline, with: .color(Color.black.opacity(m.held == sherd.id ? 0.35 : 0.22)))
            }
            p.fill(outline, with: .color(Color(hex: 0xC9A97A)))         // fired clay / stone core
            var clipped = p
            clipped.clip(to: outline)
            if let img = m.image { clipped.draw(Image(decorative: img, scale: 2), in: imgRect) }
            p.stroke(outline, with: .color(sherd.placed ? Theme.ink.opacity(0.18) : Theme.ink.opacity(0.55)),
                     lineWidth: sherd.placed ? 0.8 : 1.6)
            if m.held == sherd.id {
                p.stroke(outline, with: .color(Theme.turquoise), lineWidth: 3)
            }
        }

        // Controller hand.
        if m.showHand && m.result == nil {
            let c = m.cursor
            let hand = ctx.resolve(Image(systemName: m.held == nil ? "hand.point.up.left.fill" : "hand.raised.fill"))
            var h = ctx
            h.addFilter(.shadow(color: .black.opacity(0.5), radius: 2, y: 2))
            h.draw(hand, in: CGRect(x: c.x - 4, y: c.y - 2, width: 34, height: 34))
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)), with: .color(Theme.turquoise))
        }
    }
}
