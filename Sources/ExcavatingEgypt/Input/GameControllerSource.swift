import Foundation
import GameController
import CoreHaptics
import simd

/// Controllers that macOS recognises through the GameController framework: Xbox, PlayStation,
/// Switch Pro, MFi and other pads with a system profile.
///
/// Mapping: d-pad / left stick move, A (south) confirm, B (east) back, X (west) secondary,
/// Y (north) tertiary, LB / RB tools, LT / RT screens, Menu / Options pause,
/// right stick click zoom in, left stick click zoom out, right stick camera.
final class GameControllerSource {
    private unowned let router: InputRouter
    private var observers: [NSObjectProtocol] = []
    private var attached: [ObjectIdentifier: GCController] = [:]
    /// Trigger hysteresis per controller (left, right).
    private var triggerOn: [ObjectIdentifier: (l: Bool, r: Bool)] = [:]
    private let rumbler = Rumbler()

    static let triggerPress: Float = 0.5
    static let triggerRelease: Float = 0.3

    init(router: InputRouter) { self.router = router }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    func start() {
        GCController.shouldMonitorBackgroundEvents = false
        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            if let c = note.object as? GCController { self?.attach(c) }
        })
        observers.append(nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            if let c = note.object as? GCController { self?.detach(c) }
        })
        for c in GCController.controllers() { attach(c) }
    }

    /// Number of standard controllers attached (used by the HID fallback to avoid double input).
    var count: Int { attached.count }

    static func key(_ c: GCController) -> String { "gc:\(ObjectIdentifier(c).hashValue)" }

    static func displayName(_ c: GCController) -> String {
        if let v = c.vendorName, !v.trimmingCharacters(in: .whitespaces).isEmpty { return v }
        let cat = c.productCategory
        return cat.isEmpty ? "Controller" : cat
    }

    private func attach(_ c: GCController) {
        let oid = ObjectIdentifier(c)
        guard attached[oid] == nil else { return }
        attached[oid] = c
        c.handlerQueue = .main
        let source = Self.key(c)

        if let pad = c.extendedGamepad {
            pad.buttonMenu.preferredSystemGestureState = .disabled
            pad.buttonOptions?.preferredSystemGestureState = .disabled
            pad.valueChangedHandler = { [weak self] pad, element in
                self?.readExtended(pad, element: element, id: oid, source: source)
            }
        } else if let pad = c.microGamepad {
            pad.reportsAbsoluteDpadValues = true
            pad.allowsRotation = false
            pad.valueChangedHandler = { [weak self] pad, element in
                self?.readMicro(pad, element: element, source: source)
            }
        } else {
            c.physicalInputProfile.valueDidChangeHandler = { [weak self] profile, element in
                self?.readProfile(profile, element: element, source: source)
            }
        }

        router.controllerConnected(ConnectedController(
            id: source, name: Self.displayName(c), kind: .standard,
            supportsRumble: c.haptics != nil))
    }

    private func detach(_ c: GCController) {
        let oid = ObjectIdentifier(c)
        guard attached.removeValue(forKey: oid) != nil else { return }
        triggerOn.removeValue(forKey: oid)
        c.extendedGamepad?.valueChangedHandler = nil
        c.microGamepad?.valueChangedHandler = nil
        rumbler.forget(oid)
        router.controllerDisconnected(id: Self.key(c))
    }

    /// Forget trigger hysteresis; the next change re-reads the whole pad.
    func resetState() {
        triggerOn.removeAll()
    }

    // MARK: Reading

    private func noteElement(_ element: GCControllerElement) {
        if let b = element as? GCControllerButtonInput, b.isPressed {
            router.noteControl(b.localizedName ?? b.sfSymbolsName ?? "Button")
        } else if let d = element as? GCControllerDirectionPad {
            if d.up.isPressed || d.down.isPressed || d.left.isPressed || d.right.isPressed {
                router.noteControl(d.localizedName ?? "D-pad")
            }
        }
    }

    private func readExtended(_ pad: GCExtendedGamepad, element: GCControllerElement, id: ObjectIdentifier, source: String) {
        noteElement(element)
        var s = Set<InputAction>()
        if pad.dpad.up.isPressed { s.insert(.up) }
        if pad.dpad.down.isPressed { s.insert(.down) }
        if pad.dpad.left.isPressed { s.insert(.left) }
        if pad.dpad.right.isPressed { s.insert(.right) }
        if pad.buttonA.isPressed { s.insert(.confirm) }
        if pad.buttonB.isPressed { s.insert(.back) }
        if pad.buttonX.isPressed { s.insert(.secondary) }
        if pad.buttonY.isPressed { s.insert(.tertiary) }
        if pad.leftShoulder.isPressed { s.insert(.toolPrev) }
        if pad.rightShoulder.isPressed { s.insert(.toolNext) }
        if pad.buttonMenu.isPressed || (pad.buttonOptions?.isPressed ?? false) { s.insert(.pause) }
        if pad.rightThumbstickButton?.isPressed ?? false { s.insert(.zoomIn) }
        if pad.leftThumbstickButton?.isPressed ?? false { s.insert(.zoomOut) }

        var t = triggerOn[id] ?? (false, false)
        let lt = pad.leftTrigger.value, rt = pad.rightTrigger.value
        t.l = t.l ? lt > Self.triggerRelease : lt > Self.triggerPress
        t.r = t.r ? rt > Self.triggerRelease : rt > Self.triggerPress
        triggerOn[id] = t
        if t.l { s.insert(.pagePrev) }
        if t.r { s.insert(.pageNext) }

        router.setActions(s, source: source, fromController: true)
        router.setSticks(
            left: SIMD2(pad.leftThumbstick.xAxis.value, pad.leftThumbstick.yAxis.value),
            right: SIMD2(pad.rightThumbstick.xAxis.value, pad.rightThumbstick.yAxis.value),
            source: source)
    }

    private func readMicro(_ pad: GCMicroGamepad, element: GCControllerElement, source: String) {
        noteElement(element)
        var s = Set<InputAction>()
        // The micro d-pad is analogue (Siri Remote touch surface); treat it like a stick.
        if pad.buttonA.isPressed { s.insert(.confirm) }
        if pad.buttonX.isPressed { s.insert(.back) }
        if pad.buttonMenu.isPressed { s.insert(.pause) }
        router.setActions(s, source: source, fromController: true)
        router.setSticks(left: SIMD2(pad.dpad.xAxis.value, pad.dpad.yAxis.value), right: .zero, source: source)
    }

    private func readProfile(_ p: GCPhysicalInputProfile, element: GCControllerElement, source: String) {
        noteElement(element)
        func pressed(_ name: String) -> Bool { p.buttons[name]?.isPressed ?? false }
        var s = Set<InputAction>()
        if pressed(GCInputButtonA) { s.insert(.confirm) }
        if pressed(GCInputButtonB) { s.insert(.back) }
        if pressed(GCInputButtonX) { s.insert(.secondary) }
        if pressed(GCInputButtonY) { s.insert(.tertiary) }
        if pressed(GCInputLeftShoulder) { s.insert(.toolPrev) }
        if pressed(GCInputRightShoulder) { s.insert(.toolNext) }
        if (p.buttons[GCInputLeftTrigger]?.value ?? 0) > Self.triggerPress { s.insert(.pagePrev) }
        if (p.buttons[GCInputRightTrigger]?.value ?? 0) > Self.triggerPress { s.insert(.pageNext) }
        if pressed(GCInputButtonMenu) || pressed(GCInputButtonOptions) { s.insert(.pause) }
        if pressed(GCInputRightThumbstickButton) { s.insert(.zoomIn) }
        if pressed(GCInputLeftThumbstickButton) { s.insert(.zoomOut) }
        if let d = p.dpads[GCInputDirectionPad] {
            if d.up.isPressed { s.insert(.up) }
            if d.down.isPressed { s.insert(.down) }
            if d.left.isPressed { s.insert(.left) }
            if d.right.isPressed { s.insert(.right) }
        }
        router.setActions(s, source: source, fromController: true)
        let l = p.dpads[GCInputLeftThumbstick].map { SIMD2($0.xAxis.value, $0.yAxis.value) } ?? .zero
        let r = p.dpads[GCInputRightThumbstick].map { SIMD2($0.xAxis.value, $0.yAxis.value) } ?? .zero
        router.setSticks(left: l, right: r, source: source)
    }

    // MARK: Rumble

    func rumble(preferredID: String?, intensity: Float, duration: TimeInterval) {
        let candidates = attached.values.filter { $0.haptics != nil }
        guard !candidates.isEmpty else { return }
        let target = candidates.first { Self.key($0) == preferredID } ?? candidates.first!
        rumbler.play(on: target, intensity: intensity, duration: duration)
    }
}

/// Plays short haptic events on a controller. Engines are created lazily, reused, and driven
/// from a private queue so starting an engine never stalls the frame. Rapid requests (every
/// dig hit) are coalesced instead of queuing up.
final class Rumbler {
    private let queue = DispatchQueue(label: "excavating-egypt.rumble", qos: .userInitiated)
    // Main thread only.
    private var busyUntil: CFTimeInterval = 0
    private var busyIntensity: Float = 0
    private var lastStart: CFTimeInterval = 0
    // Queue only.
    private var engines: [ObjectIdentifier: CHHapticEngine] = [:]
    private var running: Set<ObjectIdentifier> = []
    private var unsupported: Set<ObjectIdentifier> = []

    static let minGap: CFTimeInterval = 0.07

    func play(on controller: GCController, intensity: Float, duration: TimeInterval) {
        let i = max(0, min(1, intensity))
        guard i > 0.01 else { return }
        let d = max(0.02, min(1.5, duration))
        let now = CACurrentMediaTimeShim.now()
        // Drop requests that would not be felt over what is already playing.
        if now < busyUntil && i <= busyIntensity { return }
        if now - lastStart < Self.minGap && i <= busyIntensity + 0.2 { return }
        lastStart = now
        busyUntil = now + d
        busyIntensity = i

        let oid = ObjectIdentifier(controller)
        queue.async { [weak self, weak controller] in
            guard let self, let controller else { return }
            self.playOnQueue(controller, oid: oid, intensity: i, duration: d)
        }
    }

    func forget(_ oid: ObjectIdentifier) {
        queue.async { [weak self] in
            guard let self else { return }
            self.engines[oid]?.stop(completionHandler: nil)
            self.engines.removeValue(forKey: oid)
            self.running.remove(oid)
            self.unsupported.remove(oid)
        }
    }

    private func playOnQueue(_ controller: GCController, oid: ObjectIdentifier, intensity: Float, duration: TimeInterval) {
        guard !unsupported.contains(oid) else { return }
        let engine: CHHapticEngine
        if let e = engines[oid] {
            engine = e
        } else {
            guard let haptics = controller.haptics,
                  let e = haptics.createEngine(withLocality: .default) else {
                unsupported.insert(oid)
                return
            }
            e.playsHapticsOnly = true
            e.isAutoShutdownEnabled = true
            e.stoppedHandler = { [weak self] _ in
                self?.queue.async { self?.running.remove(oid) }
            }
            e.resetHandler = { [weak self] in
                self?.queue.async { self?.running.remove(oid) }
            }
            engines[oid] = e
            engine = e
        }
        func attempt() throws {
            if !running.contains(oid) {
                try engine.start()
                running.insert(oid)
            }
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4),
                ],
                relativeTime: 0,
                duration: duration)
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        }
        do {
            try attempt()
        } catch {
            // The engine may have auto-shut down since the last hit: restart once, then give up
            // quietly (rumble is never worth an error).
            running.remove(oid)
            if (try? attempt()) == nil { running.remove(oid) }
        }
    }
}

/// Monotonic seconds without pulling in QuartzCore just for CACurrentMediaTime.
enum CACurrentMediaTimeShim {
    static func now() -> CFTimeInterval { ProcessInfo.processInfo.systemUptime }
}
