import SwiftUI
import SceneKit
import GameCore

/// A large find hanging from a tripod winch. The swing is a damped pendulum in the camera's
/// left/right plane: raising jostles it, gusts push it, the player steadies it, and knocks
/// against the trench sides cost handling.
final class WinchSim {
    let index: Int
    let rig = SCNNode()
    let pivot = SCNNode()
    let load = SCNNode()
    let rope: SCNNode
    let ropeGeo: SCNCylinder
    let crank = SCNNode()
    let artifact: SCNNode
    let axis: (x: CGFloat, z: CGFloat)
    let apexY: CGFloat
    let startLength: CGFloat
    let endLength: CGFloat
    let rimY: CGFloat
    let clearance: CGFloat
    let loadDepth: CGFloat
    let raiseSpeed: CGFloat
    var length: CGFloat
    var theta: CGFloat = 0
    var omega: CGFloat = 0
    var handling = 1.0
    var knocks = 0
    var lastKnock = 0.0
    var nextGust = 0.0
    var lastClick = 0.0
    var finishing = false
    var started: Double

    init(index: Int, artifact: SCNNode, center: SCNVector3, footprint: (w: Int, h: Int), layout: DigLayout,
         rimY: CGFloat, axis: (x: CGFloat, z: CGFloat), now: Double) {
        self.index = index
        self.artifact = artifact
        self.axis = axis
        self.rimY = rimY
        apexY = max(rimY, layout.groundY) + 2.4
        let (mn, mx) = ArtKit.bounds(of: artifact, in: artifact.parent ?? artifact)
        loadDepth = max(0.1, mx.y - mn.y)
        let topY = mx.y
        startLength = apexY - topY
        endLength = 0.65
        length = startLength
        raiseSpeed = (startLength - endLength) / 10.5
        // Room to swing inside the cut, measured across the camera's view.
        let across = abs(axis.x) > abs(axis.z) ? CGFloat(footprint.h) : CGFloat(footprint.w)
        clearance = max(0.22, across * 0.18 + 0.12)
        started = now
        nextGust = now + 1.2

        rig.position = SCNVector3(center.x, 0, center.z)
        let wood = DigMaterials.flat(0x8A6440)
        let iron = ArtKit.mat(ArtKit.color(0x5E6268), shiny: true)
        let apex = SCNVector3(0, apexY, 0)
        let spread = CGFloat(max(footprint.w, footprint.h)) * 0.5 + 0.9
        for k in 0..<3 {
            let a = CGFloat(k) / 3 * 2 * .pi + 0.5
            let fx = cos(a) * spread, fz = sin(a) * spread
            let fy = layout.cell(atX: center.x + fx, z: center.z + fz) != nil ? rimY : layout.groundY
            ArtKit.bar(from: apex, to: SCNVector3(fx, fy, fz), radius: 0.06, wood, in: rig)
        }
        ArtKit.add(ArtKit.box(0.2, 0.14, 0.2, chamfer: 0.03), iron, to: rig, at: SCNVector3(0, apexY + 0.02, 0))
        // Winch drum and crank on one leg.
        let a0: CGFloat = 0.5
        let drumPos = SCNVector3(cos(a0) * spread * 0.55, apexY * 0.45 + layout.groundY * 0.3, sin(a0) * spread * 0.55)
        ArtKit.add(ArtKit.cyl(0.12, 0.34, seg: 10), wood, to: rig, at: drumPos, euler: SCNVector3(0, 0, CGFloat.pi / 2))
        crank.position = ArtKit.add(drumPos, SCNVector3(0.2, 0, 0))
        ArtKit.add(ArtKit.box(0.04, 0.3, 0.04), iron, to: crank, at: SCNVector3(0, 0.12, 0))
        ArtKit.add(ArtKit.cyl(0.03, 0.14, seg: 6), wood, to: crank, at: SCNVector3(0.06, 0.26, 0), euler: SCNVector3(0, 0, CGFloat.pi / 2))
        rig.addChildNode(crank)

        pivot.position = apex
        rig.addChildNode(pivot)
        ropeGeo = SCNCylinder(radius: 0.022, height: 1)
        ropeGeo.radialSegmentCount = 5
        ropeGeo.firstMaterial = DigMaterials.flat(0xCDB98F)
        rope = SCNNode(geometry: ropeGeo)
        pivot.addChildNode(rope)
        pivot.addChildNode(load)
        // Hook and straps.
        ArtKit.add(ArtKit.torus(0.06, 0.015, seg: 10), iron, to: load, at: SCNVector3(0, 0.03, 0), euler: SCNVector3(CGFloat.pi / 2, 0, 0))
        rig.enumerateHierarchy { n, _ in n.castsShadow = true }

        // Hang the artifact under the hook, keeping its orientation.
        let holderY = artifact.position.y
        artifact.removeFromParentNode()
        load.addChildNode(artifact)
        artifact.transform = SCNMatrix4Identity
        artifact.position = SCNVector3(0, -(topY - holderY) - 0.02, 0)
        apply()
    }

    func apply() {
        ropeGeo.height = max(0.05, length)
        rope.position = SCNVector3(0, -length / 2, 0)
        load.position = SCNVector3(0, -length, 0)
        pivot.rotation = SCNVector4(axis.x, 0, axis.z, -theta)
    }

    var lateral: CGFloat { length * sin(theta) }
    var loadBottom: CGFloat { apexY - length - loadDepth }
    var progress: Double { Double((startLength - length) / max(0.01, startLength - endLength)) }
}

extension DigDirector {

    // MARK: Start

    func startLift(_ ai: Int) {
        let g = game.grid
        guard game.canLift(artifactIndex: ai), winch == nil, popLift == nil, let t = trench,
              let spec = Content.artifact(g.artifacts[ai].specID), let node = t.detachArtifact(ai) else { return }
        mouseHeld = false
        model.busyLifting = true
        let a = g.artifacts[ai]
        if spec.size == .large || spec.size == .huge {
            // Rim: the highest ground around the find decides how far it must clear.
            var rim: CGFloat = 0
            for y in (a.y - 1)...(a.y + a.h) {
                for x in (a.x - 1)...(a.x + a.w) where !a.contains(x, y) {
                    rim = max(rim, g.inBounds(x, y) ? t.layout.surfaceY(layers: g.cell(x, y).layers.count) : t.layout.groundY)
                }
            }
            let f = cam.forwardXZ
            let w = WinchSim(index: ai, artifact: node, center: t.footprintCenter(a), footprint: (a.w, a.h), layout: t.layout,
                             rimY: rim, axis: (f.x, f.z), now: now)
            effects.addChildNode(w.rig)
            winch = w
            model.winch = DigWinchState(height: 0, sway: 0, handling: 1, knocks: 0, name: spec.name)
            tool.setVisible(false)
            AudioDirector.shared.play(.uiSelect)
            wake(1)
        } else {
            AudioDirector.shared.play(.reveal)
            let rise = SCNAction.moveBy(x: 0, y: 1.1 + t.layout.groundY * 0.5, z: 0, duration: 0.5)
            rise.timingMode = .easeOut
            let spin = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 0.9)
            spin.timingMode = .easeInEaseOut
            let pop = SCNAction.sequence([.scale(to: 1.3, duration: 0.25), .scale(to: 1.1, duration: 0.2)])
            node.runAction(.group([rise, spin, pop]))
            let c = t.footprintCenter(a)
            debris.twinkle(at: SCNVector3(c.x, 0.5, c.z), radius: 0.5, now: now)
            popLift = (ai, node, now + 1.0)
            tool.setVisible(false)
            wake(1.5)
        }
    }

    func updatePopLift() {
        guard let p = popLift, now >= p.at else { return }
        popLift = nil
        p.node.removeFromParentNode()
        effects.addChildNode(p.node)
        p.node.runAction(.sequence([.scale(to: 0.01, duration: 0.2), .removeFromParentNode()]))
        completeLift(p.index, handling: 1)
    }

    // MARK: Winch

    func nudgeWinch(_ dir: CGFloat) {
        winch?.omega += dir * 0.35
    }

    func updateWinch(dt: Double) {
        guard let w = winch, let t = trench else { return }
        wake(0.5)
        let tnow = now
        let input = InputRouter.shared
        if w.finishing { return }

        let raising = input.isHeld(.confirm) || mouseHeld || uiRaiseHeld
        var steer = uiSteer + CGFloat(input.leftStick.x)
        if input.isHeld(.right) { steer += 1 }
        if input.isHeld(.left) { steer -= 1 }
        steer = max(-1, min(1, steer))
        let d = CGFloat(dt)

        if raising {
            w.length = max(w.endLength, w.length - w.raiseSpeed * d)
            w.omega += CGFloat.random(in: -1...1) * 1.1 * d
            w.crank.eulerAngles.x -= 9 * d
            if tnow - w.lastClick > 0.22 {
                w.lastClick = tnow
                AudioDirector.shared.play(.uiMove, volume: 0.3, pitch: 0.6)
            }
        }
        if tnow >= w.nextGust {
            w.omega += (Bool.random() ? 1 : -1) * CGFloat.random(in: 0.25...0.6) * (raising ? 1.2 : 0.7)
            w.nextGust = tnow + Double.random(in: 1.1...2.3)
        }
        let alpha = -(9.8 / max(0.4, w.length)) * sin(w.theta) * 0.6 - 0.45 * w.omega + steer * 2.4
        w.omega += alpha * d
        w.theta = max(-1.1, min(1.1, w.theta + w.omega * d))

        // Knocks against the sides while still inside the cut.
        if w.loadBottom < w.rimY - 0.02, abs(w.lateral) > w.clearance, tnow - w.lastKnock > 0.45 {
            w.lastKnock = tnow
            w.knocks += 1
            w.handling = max(0, w.handling - 0.08)
            let s: CGFloat = w.lateral > 0 ? 1 : -1
            w.theta = s * asin(min(0.99, w.clearance / max(0.1, w.length)))
            w.omega = -w.omega * 0.4
            cam.shake(0.07)
            let wp = w.load.presentation.worldPosition
            debris.dust(0xCDBB95, at: wp, amount: 0.6, now: tnow)
            debris.sparks(0xFF7A4A, at: wp, count: 3, now: tnow)
            AudioDirector.shared.play(.digStone, volume: 0.6)
            InputRouter.shared.rumble(intensity: 0.6, duration: 0.15)
            model.damageFlash += 1
        }
        w.apply()

        let sway = min(1.5, Double(abs(w.lateral) / max(0.05, w.clearance)))
        let state = DigWinchState(height: min(1, w.progress), sway: sway, handling: w.handling, knocks: w.knocks,
                                  name: model.winch?.name ?? "")
        if state != model.winch { model.winch = state }

        if w.length <= w.endLength + 0.0001 { finishWinch(w, layout: t.layout) }
    }

    private func finishWinch(_ w: WinchSim, layout: DigLayout) {
        w.finishing = true
        // Swing the load across and set it down beside the trench.
        let r = cam.rightXZ
        let world = w.artifact.presentation.worldTransform
        w.artifact.removeFromParentNode()
        w.artifact.transform = world
        effects.addChildNode(w.artifact)
        let side: CGFloat = layout.radius + 1.4
        let dest = SCNVector3(r.x * side * 0.8 + w.rig.position.x * 0.2, layout.groundY + 0.05, r.z * side * 0.8 + w.rig.position.z * 0.2)
        let over = SCNAction.move(to: SCNVector3(dest.x, layout.groundY + 1.6, dest.z), duration: 0.7)
        over.timingMode = .easeInEaseOut
        let down = SCNAction.move(to: dest, duration: 0.35)
        down.timingMode = .easeIn
        let settle = SCNAction.sequence([.moveBy(x: 0, y: 0.06, z: 0, duration: 0.08), .moveBy(x: 0, y: -0.06, z: 0, duration: 0.1)])
        w.artifact.runAction(.sequence([over, down, settle]))
        w.rope.runAction(.fadeOut(duration: 0.3))
        let handling = w.handling
        let index = w.index
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.debris.twinkle(at: dest, radius: 0.6, now: self.now)
                self.cam.shake(0.05)
                w.rig.runAction(.sequence([.fadeOut(duration: 0.4), .removeFromParentNode()]))
                w.artifact.runAction(.sequence([.wait(duration: 0.8), .fadeOut(duration: 0.4), .removeFromParentNode()]))
                self.winch = nil
                self.model.winch = nil
                self.completeLift(index, handling: handling)
            }
        }
    }

    func abortWinch() {
        guard let w = winch, !w.finishing, let t = trench else { return }
        winch = nil
        model.winch = nil
        model.busyLifting = false
        w.rig.removeFromParentNode()
        t.heldArtifacts.remove(w.index)
        // Rebuild the artifact in place.
        t.forgetArtifact(w.index)
        reconcile()
        tool.setVisible(true)
        AudioDirector.shared.play(.uiBack)
    }

    // MARK: Finish

    func completeLift(_ ai: Int, handling: Double) {
        trench?.heldArtifacts.remove(ai)
        trench?.forgetArtifact(ai)
        model.busyLifting = false
        tool.setVisible(true)
        let g = game.grid
        guard g.artifacts.indices.contains(ai), let spec = Content.artifact(g.artifacts[ai].specID),
              let inst = game.lift(artifactIndex: ai, handling: handling) else { reconcile(); return }
        model.liftCard = DigLiftCard(name: spec.name, dateText: spec.dateText,
                                     fact: spec.facts.first(where: { !$0.isEmpty }) ?? spec.summary,
                                     condition: inst.condition, isHeadline: spec.isHeadline)
        if !game.hasFlag(DigTip.lift.rawValue) { game.setFlag(DigTip.lift.rawValue) }
        if model.tip == .lift { model.tip = nil }
        reconcile()
    }

    func dismissCard() {
        model.liftCard = nil
        AudioDirector.shared.play(.uiSelect)
        mouseHeld = false
        publishHUD()
    }

    /// Leaving the screen mid-lift: finish a pop lift, abandon a winch (the find goes back in the ground).
    func finishLiftsOnLeave() {
        if let p = popLift {
            popLift = nil
            p.node.removeFromParentNode()
            completeLift(p.index, handling: 1)
        }
        if winch != nil, !(winch?.finishing ?? false) { abortWinch() }
    }
}
