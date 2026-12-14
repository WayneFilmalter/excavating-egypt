import SwiftUI
import GameCore

/// Brush dirt and crust off a find. Painted or flaking patches are damaged by fast scrubbing.
@Observable
final class TentCleanModel {
    static let cols = 36, rows = 44
    static let cell: CGFloat = 10                       // board units per cell (board is 360 x 440)
    static let board = CGSize(width: 360, height: 440)
    static let duration = 45.0
    static let brushRadius: CGFloat = 26
    /// Strokes faster than this (board units per second) chip fragile paint.
    static let safeSpeed: CGFloat = 170

    let instanceID: UUID
    let spec: ArtifactSpec
    let image: CGImage?

    // Grid data (not observed; `frame` is bumped when it changes so the canvas redraws).
    @ObservationIgnored private(set) var dirt: [Float]
    @ObservationIgnored private(set) var thick: [Float]
    @ObservationIgnored private(set) var fragile: [Bool]
    @ObservationIgnored private(set) var damage: [Float]
    @ObservationIgnored private(set) var mask: [Bool]
    @ObservationIgnored private(set) var tint: [UInt8]
    @ObservationIgnored private(set) var particles: [TentCleanParticle] = []
    @ObservationIgnored private var totalDirt: Float = 1
    @ObservationIgnored private var fragileCount = 0

    private(set) var frame = 0
    private(set) var brush = CGPoint(x: 180, y: 220)
    var mouseDown = false
    private(set) var speed: CGFloat = 0
    private(set) var cleanShare: Double = 0
    private(set) var damageShare: Double = 0
    private(set) var secondsLeft = Int(TentCleanModel.duration)
    private(set) var started = false
    private(set) var overFragileTooFast = false
    private(set) var result: TentWorkResult?

    @ObservationIgnored private var lastBrush = CGPoint(x: 180, y: 220)
    @ObservationIgnored private var elapsed = 0.0
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var confirmPulse = 0.0
    @ObservationIgnored private let sound = TentSoundThrottle(interval: 0.15)
    @ObservationIgnored private let hurtSound = TentSoundThrottle(interval: 0.6)

    init(instanceID: UUID, spec: ArtifactSpec) {
        self.instanceID = instanceID
        self.spec = spec
        let img = MainActor.assumeIsolated { TentArtifactImageCache.image(for: spec) }
        self.image = img
        let n = Self.cols * Self.rows
        let alpha = img.map { TentArtifactImageCache.alphaGrid($0, cols: Self.cols, rows: Self.rows) } ?? [Float](repeating: 1, count: n)
        var rng = SystemRandomNumberGenerator()
        mask = alpha.map { $0 > 0.3 }
        thick = [Float](repeating: 0, count: n)
        dirt = thick
        fragile = [Bool](repeating: false, count: n)
        damage = [Float](repeating: 0, count: n)
        tint = (0..<n).map { _ in UInt8.random(in: 0...3, using: &rng) }

        let inside = (0..<n).filter { mask[$0] }
        // Encrusted lumps and fragile painted patches, as blobs centred on random cells of the object.
        func blobs(_ count: Int, radius: ClosedRange<Double>) -> [(Double, Double, Double)] {
            (0..<count).compactMap { _ in
                guard let c = inside.randomElement(using: &rng) else { return nil }
                return (Double(c % Self.cols), Double(c / Self.cols), Double.random(in: radius, using: &rng))
            }
        }
        let crusts = blobs(4, radius: 2.5...4.5)
        let paints = blobs(Int.random(in: 2...3, using: &rng), radius: 3...4.5)
        for i in inside {
            let x = Double(i % Self.cols), y = Double(i / Self.cols)
            var t = Float.random(in: 0.7...1.0, using: &rng)
            for (cx, cy, r) in crusts where hypot(x - cx, y - cy) < r { t = max(t, Float.random(in: 1.6...2.0, using: &rng)) }
            thick[i] = t
            for (cx, cy, r) in paints where hypot(x - cx, y - cy) < r * (0.8 + 0.3 * sin(x * 1.3 + y)) { fragile[i] = true }
        }
        dirt = thick
        totalDirt = max(0.001, thick.reduce(0, +))
        fragileCount = fragile.filter { $0 }.count
    }

    var cleanFraction: Double { cleanShare }

    /// Quality: how clean, minus damage done to the painted patches.
    var quality: Double { min(1, max(0, cleanShare * 1.02 - 0.9 * damageShare)) }

    // MARK: Control

    func start() {
        stop()
        let t = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.tick(1.0 / 30) }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func setBrush(_ p: CGPoint) {
        brush = CGPoint(x: min(Self.board.width, max(0, p.x)), y: min(Self.board.height, max(0, p.y)))
    }

    func handle(_ action: InputAction) -> Bool {
        if let _ = result {
            if action == .confirm || action == .back { return false }  // the view closes
            return true
        }
        let stick = InputRouter.shared.leftStick
        let stickIdle = abs(stick.x) < 0.2 && abs(stick.y) < 0.2
        switch action {
        case .left: if stickIdle { setBrush(CGPoint(x: brush.x - 14, y: brush.y)) }
        case .right: if stickIdle { setBrush(CGPoint(x: brush.x + 14, y: brush.y)) }
        case .up: if stickIdle { setBrush(CGPoint(x: brush.x, y: brush.y - 14)) }
        case .down: if stickIdle { setBrush(CGPoint(x: brush.x, y: brush.y + 14)) }
        case .confirm: confirmPulse = 0.3
        case .secondary: finish()
        default: break
        }
        return true
    }

    // MARK: Simulation

    private func tick(_ dt: Double) {
        guard result == nil else { return }
        if confirmPulse > 0 { confirmPulse -= dt }
        let input = InputRouter.shared
        let stick = input.leftStick
        if abs(stick.x) > 0.12 || abs(stick.y) > 0.12 {
            setBrush(CGPoint(x: brush.x + CGFloat(stick.x) * 330 * CGFloat(dt), y: brush.y - CGFloat(stick.y) * 330 * CGFloat(dt)))
        }
        let brushing = mouseDown || input.isHeld(.confirm) || confirmPulse > 0
        let moved = hypot(brush.x - lastBrush.x, brush.y - lastBrush.y)
        let inst = moved / CGFloat(dt)
        let newSpeed = speed * 0.6 + inst * 0.4
        var changed = false
        if abs(newSpeed - speed) > 0.5 || (speed > 0 && newSpeed < 0.5) { speed = newSpeed < 0.5 ? 0 : newSpeed; changed = true }

        var removed: Float = 0
        var hurt: Float = 0
        var crust = false
        if brushing {
            if !started { started = true }
            // Walk the stroke in short steps so fast mouse moves still sweep every cell they cross.
            let steps = max(1, Int(ceil(moved / 6)))
            let sub = Float(dt) / Float(steps)
            for s in 1...steps {
                let t = CGFloat(s) / CGFloat(steps)
                let p = CGPoint(x: lastBrush.x + (brush.x - lastBrush.x) * t, y: lastBrush.y + (brush.y - lastBrush.y) * t)
                let r = brushAt(p, dt: sub)
                removed += r.removed
                hurt += r.hurt
                crust = crust || r.crust
            }
        }
        lastBrush = brush

        let tooFast = brushing && speed > Self.safeSpeed && overFragile(brush)
        if tooFast != overFragileTooFast { overFragileTooFast = tooFast }

        if removed > 0.0005 {
            changed = true
            sound.play(crust ? .scrape : .brush, volume: 0.7)
            spawnDust(count: crust ? 3 : 2, crust: crust)
        }
        if hurt > 0 {
            changed = true
            hurtSound.play(.artifactDamage, volume: 0.6)
            input.rumble(intensity: 0.4, duration: 0.08)
        }
        if !particles.isEmpty {
            changed = true
            let g: CGFloat = 520
            particles = particles.compactMap { p in
                var q = p
                q.life -= dt
                guard q.life > 0 else { return nil }
                q.pos.x += q.vel.dx * CGFloat(dt)
                q.pos.y += q.vel.dy * CGFloat(dt)
                q.vel.dy += g * CGFloat(dt)
                return q
            }
        }
        if changed {
            recompute()
            frame &+= 1
        }

        if started {
            elapsed += dt
            let left = max(0, Int(ceil(Self.duration - elapsed)))
            if left != secondsLeft { secondsLeft = left }
            if elapsed >= Self.duration || cleanShare >= 0.985 { finish() }
        }
    }

    private func overFragile(_ p: CGPoint) -> Bool {
        let cx = Int(p.x / Self.cell), cy = Int(p.y / Self.cell)
        for y in (cy - 2)...(cy + 2) where y >= 0 && y < Self.rows {
            for x in (cx - 2)...(cx + 2) where x >= 0 && x < Self.cols {
                if fragile[y * Self.cols + x] { return true }
            }
        }
        return false
    }

    private func brushAt(_ p: CGPoint, dt: Float) -> (removed: Float, hurt: Float, crust: Bool) {
        let R = Self.brushRadius
        let x0 = max(0, Int((p.x - R) / Self.cell)), x1 = min(Self.cols - 1, Int((p.x + R) / Self.cell))
        let y0 = max(0, Int((p.y - R) / Self.cell)), y1 = min(Self.rows - 1, Int((p.y + R) / Self.cell))
        guard x0 <= x1, y0 <= y1 else { return (0, 0, false) }
        let pace = Float(min(speed / 250, 1))
        let rate: Float = 2.2 * (0.7 + 0.6 * pace)
        let excess = Float(max(0, speed - Self.safeSpeed) / 120)
        var removed: Float = 0, hurt: Float = 0
        var crust = false
        for y in y0...y1 {
            for x in x0...x1 {
                let i = y * Self.cols + x
                guard mask[i] else { continue }
                let cx = (CGFloat(x) + 0.5) * Self.cell, cy = (CGFloat(y) + 0.5) * Self.cell
                let d = hypot(cx - p.x, cy - p.y) / R
                guard d < 1 else { continue }
                let fall = Float(1 - d * d)
                if dirt[i] > 0 {
                    // Crust comes off more slowly.
                    let k: Float = thick[i] > 1.4 ? 0.55 : 1
                    let take = min(dirt[i], rate * k * fall * dt)
                    dirt[i] -= take
                    removed += take
                    if thick[i] > 1.4 { crust = true }
                }
                if fragile[i], excess > 0, damage[i] < 1 {
                    let h = min(1 - damage[i], excess * 1.3 * fall * dt)
                    damage[i] += h
                    hurt += h
                }
            }
        }
        return (removed, hurt, crust)
    }

    private func spawnDust(count: Int, crust: Bool) {
        guard particles.count < 140 else { return }
        for _ in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi))
            let v = CGFloat.random(in: 40...140)
            particles.append(TentCleanParticle(
                pos: CGPoint(x: brush.x + CGFloat.random(in: -10...10), y: brush.y + CGFloat.random(in: -10...10)),
                vel: CGVector(dx: cos(a) * v + (brush.x - lastBrush.x) * 4, dy: sin(a) * v - 90),
                life: Double.random(in: 0.35...0.8), size: CGFloat.random(in: 1.5...(crust ? 4.5 : 3)), crust: crust))
        }
    }

    private func recompute() {
        let left = dirt.reduce(0, +)
        cleanShare = Double(1 - left / totalDirt)
        if fragileCount > 0 {
            var d: Float = 0
            for i in fragile.indices where fragile[i] { d += damage[i] }
            damageShare = Double(d / Float(fragileCount))
        }
    }

    func finish() {
        guard result == nil else { return }
        stop()
        particles.removeAll()
        result = TentWork.complete(AppModel.shared.game, .clean, on: instanceID, rawQuality: quality)
        frame &+= 1
    }
}

struct TentCleanParticle {
    var pos: CGPoint
    var vel: CGVector
    var life: Double
    var size: CGFloat
    var crust: Bool
}

struct CleanGameView: View {
    let instanceID: UUID
    let spec: ArtifactSpec
    let onClose: () -> Void
    @State private var model: TentCleanModel

    init(instanceID: UUID, spec: ArtifactSpec, onClose: @escaping () -> Void) {
        self.instanceID = instanceID
        self.spec = spec
        self.onClose = onClose
        _model = State(initialValue: TentCleanModel(instanceID: instanceID, spec: spec))
    }

    var body: some View {
        TentActivityFrame(title: "Clean: \(spec.name)",
                          subtitle: "Brush away the dirt and crust. Go slowly over painted or flaking patches.",
                          hints: model.result == nil
                            ? [(.stick, "Move brush"), (.hold, "Brush"), (.secondary, "Finish"), (.back, "Leave")]
                            : [(.confirm, "Done")],
                          onClose: close) {
            HStack(alignment: .top, spacing: 18) {
                board
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.inkSoft.opacity(0.85)))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                sidePanel.frame(width: 280)
            }
        }
        .tentLayer("tent.clean", depth: 3) { action in
            if model.result != nil, action == .confirm || action == .back { close(); return true }
            if action == .back { close(); return true }
            return model.handle(action)
        }
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private func close() {
        model.stop()
        onClose()
    }

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let r = model.result {
                TentWorkResultCard(result: r, onDone: close)
            } else {
                meter("Clean", model.cleanShare, Theme.good)
                meter("Paint damaged", model.damageShare, Theme.carnelian)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Stroke speed").font(Theme.label(12))
                    MeterBar(value: Double(model.speed / (TentCleanModel.safeSpeed * 2)),
                             color: model.speed > TentCleanModel.safeSpeed ? Theme.carnelian : Theme.turquoise, height: 10)
                    Text(model.overFragileTooFast ? "Too fast over paint! Ease off." : (model.speed > TentCleanModel.safeSpeed ? "Fast" : "Gentle"))
                        .font(Theme.label(12))
                        .foregroundStyle(model.overFragileTooFast ? Theme.carnelian : Theme.inkSoft)
                }
                HStack {
                    Image(systemName: "hourglass")
                    Text(model.started ? "\(model.secondsLeft) s left" : "The clock starts with your first stroke")
                        .font(Theme.label(13))
                }
                Text("Painted or flaking surfaces show faint red flecks through the dirt. Scrubbing them fast lifts the paint; slow, gentle strokes are safe.")
                    .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Expected quality \(TentWork.percent(model.quality))").font(Theme.number(14))
                Spacer()
                Button("Finish cleaning") { model.finish() }
                    .buttonStyle(GameButtonStyle(kind: model.cleanShare > 0.05 ? .primary : .secondary))
            }
        }
    }

    private func meter(_ label: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(Theme.label(12))
                Spacer()
                Text(TentWork.percent(v)).font(Theme.number(13))
            }
            MeterBar(value: v, color: c, height: 10)
        }
    }

    private var board: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / TentCleanModel.board.width, geo.size.height / TentCleanModel.board.height) * 0.96
            let ox = (geo.size.width - TentCleanModel.board.width * s) / 2
            let oy = (geo.size.height - TentCleanModel.board.height * s) / 2
            let toBoard = { (p: CGPoint) in CGPoint(x: (p.x - ox) / s, y: (p.y - oy) / s) }
            // Read the drawn state here so changes redraw the canvas.
            let _ = (model.frame, model.brush, model.overFragileTooFast, model.result == nil)
            Canvas { ctx, _ in
                draw(ctx, scale: s, ox: ox, oy: oy)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    guard model.result == nil else { return }
                    model.mouseDown = true
                    model.setBrush(toBoard(v.location))
                }
                .onEnded { _ in model.mouseDown = false })
            .onContinuousHover { phase in
                if case .active(let p) = phase, model.result == nil { model.setBrush(toBoard(p)) }
            }
        }
    }

    private static let sandColours: [Color] = [Color(hex: 0xB48A5A), Color(hex: 0xA97F50), Color(hex: 0xBD9566), Color(hex: 0x9F7646)]
    private static let crustColours: [Color] = [Color(hex: 0x8C7A66), Color(hex: 0x7F6E5B), Color(hex: 0x958470), Color(hex: 0x86735F)]

    private func draw(_ base: GraphicsContext, scale s: CGFloat, ox: CGFloat, oy: CGFloat) {
        let m = model
        _ = m.frame
        var ctx = base
        ctx.translateBy(x: ox, y: oy)
        ctx.scaleBy(x: s, y: s)
        let cell = TentCleanModel.cell
        if let img = m.image {
            ctx.draw(Image(decorative: img, scale: 2), in: CGRect(origin: .zero, size: TentCleanModel.board))
        }
        let cols = TentCleanModel.cols
        for i in 0..<(cols * TentCleanModel.rows) where m.mask[i] {
            let r = CGRect(x: CGFloat(i % cols) * cell, y: CGFloat(i / cols) * cell, width: cell, height: cell)
            // Lifted paint.
            if m.damage[i] > 0.02 {
                ctx.fill(Path(r), with: .color(Color(hex: 0xD8CFC0).opacity(Double(min(0.85, m.damage[i] * 0.9)))))
            }
            let d = m.dirt[i]
            if d > 0.01 {
                let crust = m.thick[i] > 1.4
                let palette = crust ? Self.crustColours : Self.sandColours
                let a = Double(min(1, d / (crust ? 1.0 : 0.75))) * 0.97
                ctx.fill(Path(r.insetBy(dx: -0.6, dy: -0.6)), with: .color(palette[Int(m.tint[i])].opacity(a)))
                // Faint red flecks show where paint lies underneath.
                if m.fragile[i] && (i % 3 == 0) {
                    ctx.fill(Path(ellipseIn: CGRect(x: r.midX - 1.5, y: r.midY - 1.5, width: 3, height: 3)),
                             with: .color(Color(hex: 0xB5452C).opacity(0.45)))
                }
            }
        }
        for p in m.particles {
            let c = p.crust ? Self.crustColours[0] : Self.sandColours[2]
            ctx.fill(Path(ellipseIn: CGRect(x: p.pos.x - p.size / 2, y: p.pos.y - p.size / 2, width: p.size, height: p.size)),
                     with: .color(c.opacity(min(1, p.life * 2))))
        }
        guard m.result == nil else { return }
        // The brush.
        let b = m.brush
        let R = TentCleanModel.brushRadius
        let warn = m.overFragileTooFast
        ctx.stroke(Path(ellipseIn: CGRect(x: b.x - R, y: b.y - R, width: R * 2, height: R * 2)),
                   with: .color((warn ? Theme.carnelian : Theme.papyrus).opacity(0.9)), lineWidth: warn ? 3 : 2)
        for k in 0..<9 {
            let x = b.x - 12 + CGFloat(k) * 3
            var bristle = Path()
            bristle.move(to: CGPoint(x: x, y: b.y - 4))
            bristle.addLine(to: CGPoint(x: x + (k % 2 == 0 ? -1 : 1), y: b.y + 6))
            ctx.stroke(bristle, with: .color(Color(hex: 0x3A2A18)), lineWidth: 1.4)
        }
        ctx.fill(Path(roundedRect: CGRect(x: b.x - 14, y: b.y - 14, width: 28, height: 10), cornerRadius: 2), with: .color(Theme.gold))
        ctx.fill(Path(roundedRect: CGRect(x: b.x - 4, y: b.y - 42, width: 8, height: 30), cornerRadius: 3), with: .color(Color(hex: 0x7A5230)))
    }
}
