import SceneKit
import QuartzCore
import GameCore

/// Short-lived physics chunks and dust. Hard-capped, and every chunk shrinks away once it settles
/// (or after a few seconds regardless), so nothing jitters or piles up forever.
final class DebrisSystem {
    static let maxBodies = 60
    static let maxAge: Double = 4.5

    let root = SCNNode()

    private struct Chunk {
        let node: SCNNode
        let born: Double
        var restSince: Double?
        var dying: Double?
    }
    private var chunks: [Chunk] = []
    private var emitters: [(node: SCNNode, until: Double)] = []

    private static var geometryCache: [String: SCNGeometry] = [:]
    private static var shapeCache: [String: SCNPhysicsShape] = [:]
    private static var dustTemplates: [UInt32: SCNParticleSystem] = [:]

    var liveCount: Int { chunks.count }
    var isBusy: Bool { !chunks.isEmpty || !emitters.isEmpty }

    // MARK: Chunks

    private static func chunkGeometry(_ m: Material, size: CGFloat, variant: Int, big: Bool) -> (SCNGeometry, SCNPhysicsShape) {
        let feel = MaterialFeel.of(m)
        let key = "\(m.rawValue)-\(Int(size * 100))-\(variant)-\(big)"
        if let g = geometryCache[key], let s = shapeCache[key] { return (g, s) }
        let g: SCNGeometry
        if feel.round {
            let s = SCNSphere(radius: size / 2)
            s.segmentCount = 6
            g = s
        } else if m == .mudbrick {
            g = SCNBox(width: size * 1.6, height: size * 0.7, length: size * 0.9, chamferRadius: size * 0.05)
        } else if m == .crust {
            g = SCNBox(width: size * 1.4, height: size * 0.4, length: size * 1.1, chamferRadius: 0)
        } else if big {
            g = SCNBox(width: size, height: size * 0.85, length: size * 0.95, chamferRadius: size * 0.06)
        } else {
            let k: [CGFloat] = [1, 0.75, 0.6]
            g = SCNBox(width: size, height: size * k[variant % 3], length: size * k[(variant + 1) % 3], chamferRadius: size * 0.08)
        }
        let mat = DigMaterials.top(m, hint: 0)
        g.materials = [mat]
        let simpleShape: SCNPhysicsShape
        if let sph = g as? SCNSphere {
            simpleShape = SCNPhysicsShape(geometry: SCNSphere(radius: sph.radius), options: nil)
        } else if let b = g as? SCNBox {
            simpleShape = SCNPhysicsShape(geometry: SCNBox(width: b.width, height: b.height, length: b.length, chamferRadius: 0), options: nil)
        } else {
            simpleShape = SCNPhysicsShape(geometry: g, options: [.type: SCNPhysicsShape.ShapeType.boundingBox])
        }
        geometryCache[key] = g
        shapeCache[key] = simpleShape
        return (g, simpleShape)
    }

    /// Throws `count` chunks of material `m` from `origin`. `spread` scales launch speed; `toward` biases direction (xz).
    func spawn(_ m: Material, at origin: SCNVector3, count: Int, spread: CGFloat = 1, toward: SCNVector3? = nil,
               sizeScale: CGFloat = 1, now: Double) {
        let feel = MaterialFeel.of(m)
        for i in 0..<count {
            makeRoom(now: now)
            let size = feel.chunkSize * sizeScale * CGFloat.random(in: 0.75...1.25)
            let (g, shape) = Self.chunkGeometry(m, size: (size * 50).rounded() / 50, variant: i % 3, big: false)
            let n = SCNNode(geometry: g)
            n.position = SCNVector3(origin.x + .random(in: -0.25...0.25), origin.y + .random(in: 0.02...0.12), origin.z + .random(in: -0.25...0.25))
            n.eulerAngles = SCNVector3(.random(in: 0...3), .random(in: 0...3), .random(in: 0...3))
            let body = SCNPhysicsBody(type: .dynamic, shape: shape)
            body.mass = feel.mass * sizeScale
            body.friction = feel.friction
            body.restitution = feel.restitution
            body.rollingFriction = feel.round ? (m.isLoose ? 0.6 : 0.05) : 0.3
            body.damping = feel.damping
            body.angularDamping = m.isLoose ? 0.8 : 0.3
            body.continuousCollisionDetectionThreshold = size * 0.5
            let a = CGFloat.random(in: 0...(2 * .pi))
            var dir = SCNVector3(cos(a), 0, sin(a))
            if let t = toward {
                let l = max(0.001, sqrt(t.x * t.x + t.z * t.z))
                dir = SCNVector3(dir.x * 0.35 + t.x / l, 0, dir.z * 0.35 + t.z / l)
            }
            let speed = CGFloat.random(in: 0.8...1.6) * feel.scatter * spread
            body.velocity = SCNVector3(dir.x * speed, CGFloat.random(in: 1.6...2.8) * spread * (m.isLoose ? 0.7 : 1), dir.z * speed)
            body.angularVelocity = SCNVector4(CGFloat.random(in: -1...1), 1, CGFloat.random(in: -1...1), CGFloat.random(in: 2...9) * (m.isLoose ? 0.3 : 1))
            n.physicsBody = body
            n.castsShadow = sizeScale > 1.5
            root.addChildNode(n)
            chunks.append(Chunk(node: n, born: now))
        }
    }

    /// A single heavy body (a levered or toppling stone block).
    func spawnBlock(at origin: SCNVector3, velocity: SCNVector3, spin: SCNVector4, size: CGFloat, now: Double) {
        makeRoom(now: now)
        let (g, shape) = Self.chunkGeometry(.block, size: size, variant: 0, big: true)
        let n = SCNNode(geometry: g)
        n.position = origin
        let body = SCNPhysicsBody(type: .dynamic, shape: shape)
        body.mass = 30
        body.friction = 0.7
        body.restitution = 0.05
        body.rollingFriction = 0.1
        body.damping = 0.05
        body.angularDamping = 0.15
        body.velocity = velocity
        body.angularVelocity = spin
        body.continuousCollisionDetectionThreshold = size * 0.3
        n.physicsBody = body
        n.castsShadow = true
        root.addChildNode(n)
        chunks.append(Chunk(node: n, born: now - 1.0))  // heavy pieces still clear away within the age limit
    }

    private func makeRoom(now: Double) {
        let alive = chunks.filter { $0.dying == nil }.count
        guard alive >= Self.maxBodies else { return }
        if let i = chunks.firstIndex(where: { $0.dying == nil }) { kill(i, now: now, fast: true) }
    }

    private func kill(_ i: Int, now: Double, fast: Bool) {
        guard chunks[i].dying == nil else { return }
        let n = chunks[i].node
        n.physicsBody = nil
        chunks[i].dying = now
        let d = fast ? 0.12 : 0.35
        n.runAction(.sequence([.scale(to: 0.01, duration: d), .removeFromParentNode()]))
    }

    /// Called every frame while the scene is awake.
    func update(now: Double) {
        var i = 0
        while i < chunks.count {
            var c = chunks[i]
            if let d = c.dying {
                if now - d > 0.45 {
                    c.node.removeAllActions()
                    c.node.removeFromParentNode()
                    chunks.remove(at: i)
                    continue
                }
                i += 1
                continue
            }
            let age = now - c.born
            let p = c.node.presentation.position
            if p.y < -2 || age > Self.maxAge {
                kill(i, now: now, fast: false); i += 1; continue
            }
            if let b = c.node.physicsBody {
                let v = b.velocity
                let speed = sqrt(v.x * v.x + v.y * v.y + v.z * v.z)
                if speed < 0.06 || b.isResting {
                    if c.restSince == nil { c.restSince = now }
                    if now - (c.restSince ?? now) > 0.9, age > 0.6 { chunks[i] = c; kill(i, now: now, fast: false); i += 1; continue }
                } else {
                    c.restSince = nil
                }
            }
            chunks[i] = c
            i += 1
        }
        emitters.removeAll { e in
            if now > e.until { e.node.removeFromParentNode(); return true }
            return false
        }
    }

    func clear() {
        for c in chunks { c.node.removeFromParentNode() }
        chunks.removeAll()
        for e in emitters { e.node.removeFromParentNode() }
        emitters.removeAll()
    }

    // MARK: Particles

    private static func dustTemplate(_ color: UInt32) -> SCNParticleSystem {
        if let t = dustTemplates[color] { return t }
        let p = SCNParticleSystem()
        p.particleImage = DigTextures.puff()
        p.particleColor = ArtKit.color(color, alpha: 0.75)
        p.particleColorVariation = SCNVector4(0, 0, 0.08, 0.15)
        p.birthRate = 0
        p.emissionDuration = 0.08
        p.loops = false
        p.particleLifeSpan = 0.9
        p.particleLifeSpanVariation = 0.3
        p.particleSize = 0.16
        p.particleSizeVariation = 0.08
        p.particleVelocity = 1.4
        p.particleVelocityVariation = 0.8
        p.spreadingAngle = 70
        p.emittingDirection = SCNVector3(0, 1, 0)
        p.acceleration = SCNVector3(0, -2.6, 0)
        p.dampingFactor = 1.2
        p.blendMode = .alpha
        p.isLightingEnabled = false
        p.sortingMode = .none
        p.isAffectedByGravity = false
        let fade = CAKeyframeAnimation()
        fade.values = [1, 0.9, 0]
        fade.keyTimes = [0, 0.4, 1]
        p.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        dustTemplates[color] = p
        return p
    }

    /// Burst of dust or sand grains. `amount` scales particle count.
    func dust(_ color: UInt32, at p: SCNVector3, amount: CGFloat, now: Double, direction: SCNVector3? = nil, speed: CGFloat = 1) {
        guard amount > 0 else { return }
        let sys = Self.dustTemplate(color).copy() as! SCNParticleSystem
        sys.birthRate = 120 * amount
        sys.particleVelocity = 1.4 * speed
        if let d = direction {
            sys.emittingDirection = d
            sys.spreadingAngle = 25
        }
        emit(sys, at: p, life: 1.4, now: now)
    }

    /// Bright sparks for stone-on-stone or a hit on a find.
    func sparks(_ color: UInt32, at p: SCNVector3, count: CGFloat, now: Double) {
        let s = SCNParticleSystem()
        s.particleImage = DigTextures.sparkle()
        s.particleColor = ArtKit.color(color)
        s.birthRate = count * 20
        s.emissionDuration = 0.05
        s.loops = false
        s.particleLifeSpan = 0.35
        s.particleSize = 0.07
        s.particleVelocity = 3
        s.particleVelocityVariation = 1.5
        s.spreadingAngle = 80
        s.emittingDirection = SCNVector3(0, 1, 0)
        s.acceleration = SCNVector3(0, -6, 0)
        s.blendMode = .additive
        s.isLightingEnabled = false
        emit(s, at: p, life: 0.6, now: now)
    }

    /// Slow golden twinkle for reveals and lifts.
    func twinkle(at p: SCNVector3, radius: CGFloat, now: Double) {
        let s = SCNParticleSystem()
        s.particleImage = DigTextures.sparkle()
        s.particleColor = ArtKit.color(0xFFE08A)
        s.birthRate = 60
        s.emissionDuration = 0.5
        s.loops = false
        s.particleLifeSpan = 0.9
        s.particleSize = 0.09
        s.particleSizeVariation = 0.05
        s.particleVelocity = 0.8
        s.spreadingAngle = 60
        s.emittingDirection = SCNVector3(0, 1, 0)
        s.acceleration = SCNVector3(0, 0.4, 0)
        s.blendMode = .additive
        s.isLightingEnabled = false
        s.emitterShape = SCNBox(width: radius * 2, height: 0.1, length: radius * 2, chamferRadius: 0)
        s.birthLocation = .volume
        emit(s, at: p, life: 1.6, now: now)
    }

    /// Sand pouring from one point toward another (a slump).
    func pour(_ color: UInt32, from a: SCNVector3, to b: SCNVector3, now: Double) {
        let d = SCNVector3(b.x - a.x, (b.y - a.y) * 0.3, b.z - a.z)
        let s = Self.dustTemplate(color).copy() as! SCNParticleSystem
        s.birthRate = 160
        s.emissionDuration = 0.7
        s.particleLifeSpan = 0.8
        s.particleSize = 0.09
        s.particleVelocity = 1.6
        s.emittingDirection = d
        s.spreadingAngle = 18
        s.acceleration = SCNVector3(0, -5, 0)
        s.emitterShape = SCNBox(width: 0.7, height: 0.05, length: 0.7, chamferRadius: 0)
        s.birthLocation = .surface
        emit(s, at: a, life: 1.8, now: now)
    }

    private func emit(_ s: SCNParticleSystem, at p: SCNVector3, life: Double, now: Double) {
        let n = SCNNode()
        n.position = p
        n.addParticleSystem(s)
        root.addChildNode(n)
        emitters.append((n, now + life))
        if emitters.count > 24, let first = emitters.first {
            first.node.removeFromParentNode()
            emitters.removeFirst()
        }
    }
}
