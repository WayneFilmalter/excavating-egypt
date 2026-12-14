import SceneKit
import simd

/// Visitors who come in, wander between exhibits, look, maybe buy a souvenir, and leave.
/// Hand-rolled steering: seek + separation + circular obstacles + wall segments. No physics engine.
final class MuseumCrowd {
    enum Phase: Equatable {
        case toExhibit(Int)
        case looking(Int)
        case toShop
        case shopping
        case leaving
        /// The guide waiting by the door while there is nothing to show.
        case waiting
    }

    final class Agent {
        let node: SCNNode
        let body: SCNNode
        var pos: SIMD2<Float>
        var vel = SIMD2<Float>(0, 0)
        var heading: Float = .pi
        var phase: Phase
        var timer: Float = 0
        var stuck: Float = 0
        var visitsLeft: Int
        let speed: Float
        let isGuide: Bool
        var step: Float = 0
        var viewAngle: Float = 0
        var exitX: Float
        init(node: SCNNode, body: SCNNode, pos: SIMD2<Float>, phase: Phase, visits: Int, speed: Float, isGuide: Bool, exitX: Float) {
            self.node = node; self.body = body; self.pos = pos; self.phase = phase
            self.visitsLeft = visits; self.speed = speed; self.isGuide = isGuide; self.exitX = exitX
        }
    }

    let root = SCNNode()
    private(set) var agents: [Agent] = []
    private var layout = MuseumLayout(plinths: 4)
    /// Plinth slots that currently hold an exhibit.
    private var exhibitSlots: [Int] = []
    private var obstacles: [(c: SIMD2<Float>, r: Float)] = []
    private var hasShop = false
    private var wantGuide = false
    private var spawnClock: Float = 0
    private var seed = 1

    /// How many visitors we want on screen.
    var targetCount = 0
    /// Seconds between arrivals.
    var arrivalInterval: Float = 8
    /// Called when a visitor finishes admiring something (for the coin pop).
    var onAdmired: ((SIMD3<Float>) -> Void)?

    private let radius: Float = 0.28
    private var spawnZ: Float { layout.frontZ + 11 }

    // MARK: Configuration

    func configure(layout: MuseumLayout, exhibitSlots: [Int], cabinet: SIMD2<Float>?, hasShop: Bool, wantGuide: Bool) {
        self.layout = layout
        self.exhibitSlots = exhibitSlots
        self.hasShop = hasShop
        self.wantGuide = wantGuide
        var obs: [(SIMD2<Float>, Float)] = layout.slots.map { ($0, MuseumLayout.plinthRadius) }
        obs += layout.columns.map { ($0, MuseumLayout.columnRadius) }
        if let cabinet {
            for dz: Float in [-1.1, 0, 1.1] { obs.append((cabinet + SIMD2(0.15, dz), 0.45)) }
        }
        // Guard and palms outside, the empty-hall easel.
        obs.append((SIMD2(-1.9, layout.frontZ + 0.9), 0.35))
        obs.append((SIMD2(-5.2, 7.0), 0.3))
        if exhibitSlots.isEmpty { obs.append((SIMD2(0, 0.3), 0.9)) }
        if hasShop {
            obs.append((SIMD2(3.3, layout.frontZ + 2.0), 0.5))
            obs.append((SIMD2(3.3, layout.frontZ + 3.2), 0.5))
        }
        obstacles = obs.map { (c: $0.0, r: $0.1) }

        // Re-target anyone heading for a plinth that is no longer filled.
        for a in agents {
            switch a.phase {
            case .toExhibit(let s), .looking(let s):
                if !exhibitSlots.contains(s) { chooseNext(a) }
            default: break
            }
        }
        // Guide comes and goes with the upgrade.
        if wantGuide, !agents.contains(where: \.isGuide) {
            spawn(guide: true, inside: true)
        } else if !wantGuide {
            for a in agents where a.isGuide { a.node.removeFromParentNode() }
            agents.removeAll { $0.isGuide }
        }
    }

    /// Put a few visitors already inside so the hall does not open empty.
    func prepopulate() {
        let n = min(targetCount, max(0, targetCount * 2 / 3))
        for _ in 0..<n { spawn(guide: false, inside: true) }
    }

    func removeAll() {
        for a in agents { a.node.removeFromParentNode() }
        agents.removeAll()
    }

    // MARK: Spawning

    private func spawn(guide: Bool, inside: Bool) {
        seed += 1
        let node = SCNNode()
        let body = guide ? MuseumPeople.guide() : MuseumPeople.visitor(seed: seed &* 31 &+ Int.random(in: 0..<1000))
        node.addChildNode(body)
        let child = !guide && Int.random(in: 0..<5) == 0
        let scale: CGFloat = child ? 0.72 : CGFloat(Float.random(in: 0.94...1.06))
        node.scale = SCNVector3(scale, scale, scale)
        var pos: SIMD2<Float>
        if inside, let p = randomFreeInsidePoint() {
            pos = p
        } else {
            pos = SIMD2(Float.random(in: -2.5...2.5), spawnZ)
        }
        let visits = guide ? Int.max : Int.random(in: 2...4)
        let a = Agent(node: node, body: body, pos: pos, phase: .leaving, visits: visits,
                      speed: guide ? 0.9 : Float.random(in: 0.95...1.35) * (child ? 1.15 : 1),
                      isGuide: guide, exitX: Float.random(in: -2.5...2.5))
        node.position = SCNVector3(CGFloat(pos.x), 0, CGFloat(pos.y))
        root.addChildNode(node)
        agents.append(a)
        chooseNext(a)
    }

    private func randomFreeInsidePoint() -> SIMD2<Float>? {
        for _ in 0..<30 {
            guard let b = layout.bays.randomElement() else { return nil }
            let c = layout.bayCenter(b)
            let p = c + SIMD2(Float.random(in: -3.2...3.2), Float.random(in: -3.2...3.2))
            if obstacles.allSatisfy({ simd_distance($0.c, p) > $0.r + 0.6 }) { return p }
        }
        return nil
    }

    private func chooseNext(_ a: Agent) {
        if !a.isGuide {
            if a.visitsLeft <= 0 || exhibitSlots.isEmpty {
                if a.phase != .shopping && a.phase != .toShop && hasShop && Int.random(in: 0..<10) < 4 {
                    a.phase = .toShop
                } else {
                    a.phase = .leaving
                }
                a.stuck = 0
                return
            }
            a.visitsLeft -= 1
        }
        guard !exhibitSlots.isEmpty else { a.phase = a.isGuide ? .waiting : .leaving; a.timer = 3; return }
        // Prefer something nearby that is not already crowded.
        var best = exhibitSlots[0]
        var bestScore = Float.greatestFiniteMagnitude
        for s in exhibitSlots {
            let d = simd_distance(layout.slots[s], a.pos)
            let crowd = Float(agents.filter { if case .looking(let t) = $0.phase { return t == s }; return false }.count)
            let score = d * 0.4 + crowd * 4 + Float.random(in: 0...5)
            if score < bestScore { bestScore = score; best = s }
        }
        a.phase = .toExhibit(best)
        // Stand on the front side of the plinth, a little to one side.
        a.viewAngle = Float.random(in: -1.2...1.2)
        a.stuck = 0
    }

    private func viewPoint(_ slot: Int, _ angle: Float) -> SIMD2<Float> {
        let c = layout.slots[slot]
        return c + SIMD2(sin(angle), cos(angle)) * 1.05
    }

    private func isInsideFor(_ p: SIMD2<Float>) -> Bool { p.y < layout.frontZ && layout.isInside(p) }

    // MARK: Update

    func update(dt rawDt: Float) {
        let dt = min(rawDt, 0.05)
        // Arrivals.
        let visitors = agents.filter { !$0.isGuide }.count
        spawnClock += dt
        if visitors < targetCount, spawnClock >= arrivalInterval {
            spawnClock = 0
            spawn(guide: false, inside: false)
        }

        var removed: [Agent] = []
        for a in agents {
            let goal: SIMD2<Float>
            var arriveRadius: Float = 0.2
            switch a.phase {
            case .toExhibit(let s):
                goal = viewPoint(s, a.viewAngle)
            case .looking(let s):
                goal = viewPoint(s, a.viewAngle)
                a.timer -= dt
                if a.timer <= 0 {
                    if !a.isGuide {
                        let head = SIMD3<Float>(a.pos.x, 1.45 * Float(a.node.scale.y), a.pos.y)
                        onAdmired?(head)
                    }
                    chooseNext(a)
                }
            case .toShop:
                goal = MuseumHallBuilder.shopFront
            case .shopping:
                goal = MuseumHallBuilder.shopFront
                a.timer -= dt
                if a.timer <= 0 {
                    onAdmired?(SIMD3(a.pos.x, 1.45, a.pos.y))
                    a.phase = .leaving
                }
            case .leaving:
                goal = SIMD2(a.exitX, spawnZ + 1)
                arriveRadius = 0.6
            case .waiting:
                goal = SIMD2(-1.8, layout.frontZ - 1.3)
                a.timer -= dt
                if a.timer <= 0, !exhibitSlots.isEmpty { chooseNext(a) } else if a.timer <= 0 { a.timer = 3 }
            }

            // Route through the door if the goal is on the other side of the front wall.
            let here = isInsideFor(a.pos)
            let there = isInsideFor(goal)
            var aim = goal
            if here != there {
                let dz = layout.frontZ
                let inDoorLane = abs(a.pos.x - layout.doorX) < MuseumLayout.doorHalfWidth - 0.35
                if here {
                    aim = inDoorLane && a.pos.y > dz - 1.2 ? SIMD2(layout.doorX, dz + 1.2) : SIMD2(layout.doorX, dz - 0.9)
                } else {
                    aim = inDoorLane && a.pos.y < dz + 1.2 ? SIMD2(layout.doorX, dz - 1.2) : SIMD2(layout.doorX, dz + 0.9)
                }
            }

            let toGoal = goal - a.pos
            let dist = simd_length(toGoal)
            let arrived = here == there && dist < arriveRadius

            if arrived {
                switch a.phase {
                case .toExhibit(let s):
                    a.phase = .looking(s)
                    a.timer = a.isGuide ? Float.random(in: 4...7) : Float.random(in: 2.5...6)
                case .toShop:
                    a.phase = .shopping
                    a.timer = Float.random(in: 1.5...3)
                case .leaving:
                    removed.append(a)
                    continue
                default: break
                }
            }

            // Steering.
            let looking: Bool = {
                switch a.phase {
                case .looking, .shopping: return true
                case .waiting: return simd_distance(a.pos, goal) < 0.3
                default: return false
                }
            }()
            var desired = SIMD2<Float>(0, 0)
            if !looking {
                let d = aim - a.pos
                let len = simd_length(d)
                if len > 0.001 { desired = d / len * a.speed * min(1, len / 0.5 + 0.3) }
            }
            var force = (desired - a.vel) * 4
            let dir = simd_length(desired) > 0.01 ? simd_normalize(desired) : SIMD2<Float>(0, 0)
            // Separation from other people.
            for b in agents where b !== a {
                let d = a.pos - b.pos
                let l = simd_length(d)
                if l < 0.75, l > 0.0001 { force += d / l * (0.75 - l) * 9 }
            }
            // Obstacles: push out and slide round.
            for o in obstacles {
                let d = a.pos - o.c
                let l = simd_length(d)
                let reach = o.r + radius + 0.45
                if l < reach, l > 0.0001 {
                    let n = d / l
                    let k = (reach - l)
                    force += n * k * 10
                    var t = SIMD2<Float>(-n.y, n.x)
                    if simd_dot(t, dir) < 0 { t = -t }
                    if simd_dot(dir, -n) > 0 { force += t * k * 8 }
                }
            }
            a.vel += force * dt
            let sp = simd_length(a.vel)
            let maxSp = a.speed * 1.3
            if sp > maxSp { a.vel = a.vel / sp * maxSp }
            if looking { a.vel *= max(0, 1 - dt * 6) }
            a.pos += a.vel * dt

            // Hard constraints: never inside a plinth or through a wall.
            for o in obstacles {
                let d = a.pos - o.c
                let l = simd_length(d)
                let minD = o.r + radius
                if l < minD { a.pos = o.c + (l > 0.0001 ? d / l : SIMD2(1, 0)) * minD }
            }
            for w in layout.walls {
                let ab = w.b - w.a
                let t = max(0, min(1, simd_dot(a.pos - w.a, ab) / max(simd_length_squared(ab), 0.0001)))
                let q = w.a + ab * t
                let d = a.pos - q
                let l = simd_length(d)
                let minD = radius + 0.17
                if l < minD {
                    let n = l > 0.0001 ? d / l : SIMD2(-ab.y, ab.x) / max(simd_length(ab), 0.0001)
                    a.pos = q + n * minD
                    a.vel -= n * min(0, simd_dot(a.vel, n))
                }
            }

            // Give up on a target that cannot be reached.
            if !looking {
                a.stuck += dt
                if a.stuck > 25 { chooseNext(a); a.stuck = 0 }
            }

            // Pose.
            let moving = simd_length(a.vel) > 0.08
            var faceDir = a.vel
            if case .looking(let s) = a.phase { faceDir = layout.slots[s] - a.pos }
            if a.phase == .waiting, looking { faceDir = SIMD2(0, 1) }
            if a.phase == .shopping { faceDir = SIMD2(1, 0) }
            if simd_length(faceDir) > 0.01 {
                let target = atan2(faceDir.x, faceDir.y)
                var diff = target - a.heading
                while diff > .pi { diff -= 2 * .pi }
                while diff < -.pi { diff += 2 * .pi }
                a.heading += diff * min(1, dt * 8)
            }
            if moving { a.step += dt * simd_length(a.vel) * 9 } else { a.step *= 0.9 }
            let bob = moving ? abs(sin(a.step)) * 0.06 : 0
            let sway = moving ? sin(a.step) * 0.08 : (looking ? sin(Float(CACurrentMediaTime()) * 1.3 + a.speed * 10) * 0.04 : 0)
            a.node.position = SCNVector3(CGFloat(a.pos.x), CGFloat(bob), CGFloat(a.pos.y))
            a.node.eulerAngles = SCNVector3(0, CGFloat(a.heading), CGFloat(sway))
        }
        for r in removed {
            r.node.removeFromParentNode()
        }
        if !removed.isEmpty { agents.removeAll { a in removed.contains { $0 === a } } }
    }
}
