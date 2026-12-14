import AppKit
import Foundation
import Observation
import simd

/// Device-independent actions. Controller buttons, keys and on-screen buttons all become these.
///
/// Default mapping (controller / keyboard):
///   up, down, left, right   d-pad or left stick / arrow keys or WASD
///   confirm                 A (south)            / Space or Return
///   back                    B (east)             / Escape
///   secondary               X (west)             / E
///   tertiary                Y (north)            / T
///   toolPrev, toolNext      LB, RB               / Q, R   (also number keys select a tool directly)
///   pagePrev, pageNext      LT, RT               / [ , ]  (previous / next screen)
///   pause                   Menu/Options/Start   / P
///   zoomIn, zoomOut         right / left stick click / = and -
enum InputAction: String, Hashable, Sendable, CaseIterable, Codable {
    case up, down, left, right
    case confirm, back, secondary, tertiary
    case toolPrev, toolNext
    case pagePrev, pageNext
    case pause
    case zoomIn, zoomOut

    var isDirection: Bool { self == .up || self == .down || self == .left || self == .right }

    /// Human name used in the controls table, the input test and the remap flow.
    var displayName: String {
        switch self {
        case .up: return "Up"
        case .down: return "Down"
        case .left: return "Left"
        case .right: return "Right"
        case .confirm: return "Confirm / Dig"
        case .back: return "Back"
        case .secondary: return "Secondary"
        case .tertiary: return "Tertiary"
        case .toolPrev: return "Previous tool"
        case .toolNext: return "Next tool"
        case .pagePrev: return "Previous screen"
        case .pageNext: return "Next screen"
        case .pause: return "Pause / Menu"
        case .zoomIn: return "Zoom in"
        case .zoomOut: return "Zoom out"
        }
    }

    /// Default button on a standard (Xbox / PlayStation / Switch / MFi) controller.
    var controllerHint: String {
        switch self {
        case .up, .down, .left, .right: return "D-pad / Left stick"
        case .confirm: return "A  (Cross, Switch B)"
        case .back: return "B  (Circle, Switch A)"
        case .secondary: return "X  (Square, Switch Y)"
        case .tertiary: return "Y  (Triangle, Switch X)"
        case .toolPrev: return "LB / L1"
        case .toolNext: return "RB / R1"
        case .pagePrev: return "LT / L2"
        case .pageNext: return "RT / R2"
        case .pause: return "Menu / Options / Start"
        case .zoomIn: return "Right stick click"
        case .zoomOut: return "Left stick click"
        }
    }

    /// Default keys.
    var keyboardHint: String {
        switch self {
        case .up: return "Up arrow / W"
        case .down: return "Down arrow / S"
        case .left: return "Left arrow / A"
        case .right: return "Right arrow / D"
        case .confirm: return "Space / Return"
        case .back: return "Escape"
        case .secondary: return "E"
        case .tertiary: return "T"
        case .toolPrev: return "Q"
        case .toolNext: return "R"
        case .pagePrev: return "["
        case .pageNext: return "]"
        case .pause: return "P"
        case .zoomIn: return "="
        case .zoomOut: return "-"
        }
    }
}

/// A connected controller as shown in the pause menu.
struct ConnectedController: Identifiable, Equatable, Sendable {
    enum Kind: Sendable { case standard, generic }
    /// Router source key, e.g. "gc:..." or "hid:3".
    let id: String
    let name: String
    let kind: Kind
    var vendorID: Int = 0
    var productID: Int = 0
    var supportsRumble = false
}

/// Collects input from every device and hands actions to whichever screen is on top.
///
/// Screens register with `push(id, handler)` (see `View.inputHandler`). The most recently
/// pushed handler gets each action first; if it returns false the action falls through to
/// the one beneath it.
///
/// Devices feed the router through `setPressed` / `setActions` / `setSticks`, each under a
/// "source" key (one per key, controller or stick) so the same action held on two devices
/// stays held until both let go. All of that runs on the main thread.
@Observable
final class InputRouter {
    static let shared = InputRouter()

    /// Name of the connected controller, or nil when playing with keyboard and mouse.
    private(set) var controllerName: String?
    /// true when the last input came from a controller (use to choose which button hints to show).
    private(set) var usingController = false

    /// Every connected controller (standard and generic).
    private(set) var controllers: [ConnectedController] = []
    /// Observable copy of the held set, for the input test in the pause menu.
    private(set) var heldActions: Set<InputAction> = []
    /// Name of the last physical control pressed on any controller (input test).
    private(set) var lastControlName: String?

    /// Analog sticks, each axis -1...1, y up. Left moves the cursor, right orbits the camera.
    @ObservationIgnored private(set) var leftStick = SIMD2<Float>(0, 0)
    @ObservationIgnored private(set) var rightStick = SIMD2<Float>(0, 0)

    @ObservationIgnored private var handlers: [(id: String, handler: (InputAction) -> Bool)] = []
    @ObservationIgnored private var held: Set<InputAction> = []

    // Per-source state.
    @ObservationIgnored private var pressedBy: [String: Set<InputAction>] = [:]
    @ObservationIgnored private var sticks: [String: (left: SIMD2<Float>, right: SIMD2<Float>)] = [:]
    @ObservationIgnored private var stickDirection: [String: InputAction] = [:]

    // Direction auto-repeat.
    @ObservationIgnored private var repeatAction: InputAction?
    @ObservationIgnored private var repeatTimer: Timer?
    static let repeatDelay: TimeInterval = 0.30
    static let repeatInterval: TimeInterval = 0.11

    // Devices.
    @ObservationIgnored private var started = false
    @ObservationIgnored private var keyboard: KeyboardSource?
    @ObservationIgnored private(set) var gameControllers: GameControllerSource?
    @ObservationIgnored private(set) var hid: HIDGamepadSource?
    @ObservationIgnored private var lastActiveControllerID: String?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    /// When set, generic (HID) pads deliver raw controls here instead of actions (remap flow).
    @ObservationIgnored private(set) var captureHandler: ((_ control: String, _ name: String) -> Void)?

    static let stickDeadZone: Float = 0.15
    static let stickPressThreshold: Float = 0.5
    static let stickReleaseThreshold: Float = 0.4

    private init() {}

    /// Begin listening to controllers and the keyboard. Called once at launch.
    func start() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !started else { return }
        started = true

        let kb = KeyboardSource(router: self)
        kb.start()
        keyboard = kb

        let gc = GameControllerSource(router: self)
        gc.start()
        gameControllers = gc

        let h = HIDGamepadSource(router: self)
        h.start()
        hid = h

        let nc = NotificationCenter.default
        observers.append(nc.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.clearAllHeld()
        })
    }

    func push(_ id: String, _ handler: @escaping (InputAction) -> Bool) {
        handlers.removeAll { $0.id == id }
        handlers.append((id, handler))
    }

    func pop(_ id: String) {
        handlers.removeAll { $0.id == id }
    }

    /// Deliver a press. Safe to call from on-screen buttons too.
    @discardableResult
    func send(_ action: InputAction) -> Bool {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in self?.send(action) }
            return false
        }
        for h in handlers.reversed() where h.handler(action) { return true }
        return false
    }

    /// Whether a button is currently held (for hold-to-dig).
    func isHeld(_ action: InputAction) -> Bool { held.contains(action) }

    /// Short controller rumble. Does nothing without a controller that supports haptics.
    func rumble(intensity: Float, duration: TimeInterval) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in self?.rumble(intensity: intensity, duration: duration) }
            return
        }
        gameControllers?.rumble(preferredID: lastActiveControllerID, intensity: intensity, duration: duration)
    }

    // MARK: - Device feed (main thread)

    /// Press or release one action for one source. Returns true when a press was consumed by a
    /// handler (or the action was already held by another source).
    @discardableResult
    func setPressed(_ action: InputAction, _ pressed: Bool, source: String, fromController: Bool) -> Bool {
        var set = pressedBy[source] ?? []
        if pressed { set.insert(action) } else { set.remove(action) }
        return setActions(set, source: source, fromController: fromController)
    }

    /// Replace the whole set of actions a source is holding. Returns true if any newly pressed
    /// action was consumed by a handler.
    @discardableResult
    func setActions(_ actions: Set<InputAction>, source: String, fromController: Bool) -> Bool {
        let old = pressedBy[source] ?? []
        guard old != actions else { return false }
        if actions.isEmpty { pressedBy.removeValue(forKey: source) } else { pressedBy[source] = actions }

        var consumed = false
        let released = old.subtracting(actions)
        let pressed = actions.subtracting(old)
        for a in released where !isHeldByAnySource(a) { release(a) }
        if !pressed.isEmpty {
            noteInput(fromController: fromController, source: source)
        }
        // Stable order so simultaneous presses are delivered predictably.
        for a in InputAction.allCases where pressed.contains(a) {
            if held.contains(a) { consumed = true; continue }
            if press(a) { consumed = true }
        }
        return consumed
    }

    /// Update analog sticks for one source. `deriveDirections` turns the left stick into
    /// up/down/left/right presses (with auto-repeat).
    func setSticks(left: SIMD2<Float>, right: SIMD2<Float>, source: String, deriveDirections: Bool = true) {
        let l = Self.applyDeadZone(left)
        let r = Self.applyDeadZone(right)
        let previous = sticks[source]
        if l == .zero && r == .zero { sticks.removeValue(forKey: source) } else { sticks[source] = (l, r) }
        if (l != .zero || r != .zero) && (previous == nil || simd_length(l) > 0.3 || simd_length(r) > 0.3) {
            noteInput(fromController: true, source: source)
        }
        recomputeSticks()

        let dirSource = source + ":stick"
        guard deriveDirections else {
            if stickDirection[source] != nil {
                stickDirection.removeValue(forKey: source)
                setActions([], source: dirSource, fromController: true)
            }
            return
        }
        let dir = Self.stickDirection(raw: left, current: stickDirection[source])
        if dir != stickDirection[source] {
            stickDirection[source] = dir
            setActions(dir.map { [$0] } ?? [], source: dirSource, fromController: true)
        }
    }

    /// A device went away (or was reset): release everything it held.
    func clearSource(_ source: String) {
        setActions([], source: source, fromController: true)
        setActions([], source: source + ":stick", fromController: true)
        stickDirection.removeValue(forKey: source)
        sticks.removeValue(forKey: source)
        recomputeSticks()
    }

    /// Release every held action on every device (app lost focus, controller vanished).
    func clearAllHeld() {
        pressedBy.removeAll()
        sticks.removeAll()
        stickDirection.removeAll()
        held.removeAll()
        stopRepeat()
        recomputeSticks()
        if !heldActions.isEmpty { heldActions = [] }
        keyboard?.reset()
        gameControllers?.resetState()
        hid?.resetState()
    }

    /// Keyboard or mouse used: switch hints back to keys.
    func noteKeyboardOrMouse() {
        if usingController { usingController = false }
    }

    /// Record the name of a physical control for the input test.
    func noteControl(_ name: String) {
        if lastControlName != name { lastControlName = name }
    }

    // MARK: - Controllers list

    func controllerConnected(_ c: ConnectedController) {
        controllers.removeAll { $0.id == c.id }
        controllers.append(c)
        lastActiveControllerID = c.id
        updateControllerName()
    }

    func controllerDisconnected(id: String) {
        controllers.removeAll { $0.id == id }
        clearSource(id)
        // A vanished pad may leave anything stuck: clear everything to be safe.
        clearAllHeld()
        if lastActiveControllerID == id { lastActiveControllerID = controllers.last?.id }
        if controllers.isEmpty, usingController { usingController = false }
        updateControllerName()
    }

    private func updateControllerName() {
        let active = controllers.first { $0.id == lastActiveControllerID } ?? controllers.last
        if controllerName != active?.name { controllerName = active?.name }
    }

    // MARK: - Remapping (generic pads)

    var genericControllers: [ConnectedController] { controllers.filter { $0.kind == .generic } }

    func beginCapture(_ handler: @escaping (_ control: String, _ name: String) -> Void) {
        captureHandler = handler
        // Release whatever the generic pads were holding so nothing sticks during capture.
        for c in genericControllers { clearSource(c.id) }
    }

    func endCapture() {
        captureHandler = nil
        hid?.resetState()
    }

    func mapping(for controllerID: String) -> ControllerMapping? { hid?.mapping(for: controllerID) }

    func setMapping(_ mapping: ControllerMapping, for controllerID: String) {
        hid?.setMapping(mapping, for: controllerID)
    }

    func resetMapping(for controllerID: String) {
        hid?.resetMapping(for: controllerID)
    }

    // MARK: - Internals

    private func isHeldByAnySource(_ a: InputAction) -> Bool {
        pressedBy.values.contains { $0.contains(a) }
    }

    private func noteInput(fromController: Bool, source: String) {
        if fromController {
            if !usingController { usingController = true }
            let base = Self.baseSource(source)
            if lastActiveControllerID != base, controllers.contains(where: { $0.id == base }) {
                lastActiveControllerID = base
                updateControllerName()
            }
        } else if usingController {
            usingController = false
        }
    }

    private static func baseSource(_ source: String) -> String {
        source.hasSuffix(":stick") ? String(source.dropLast(6)) : source
    }

    private func press(_ a: InputAction) -> Bool {
        held.insert(a)
        heldActions = held
        if a.isDirection { startRepeat(a) }
        return send(a)
    }

    private func release(_ a: InputAction) {
        held.remove(a)
        heldActions = held
        if a == repeatAction {
            stopRepeat()
            // Another direction still held (e.g. rolled from up to up+left): keep it repeating.
            if let other = [InputAction.up, .down, .left, .right].first(where: { held.contains($0) }) {
                startRepeat(other)
            }
        }
    }

    private func startRepeat(_ a: InputAction) {
        stopRepeat()
        repeatAction = a
        scheduleRepeat(after: Self.repeatDelay)
    }

    private func scheduleRepeat(after delay: TimeInterval) {
        let t = Timer(timeInterval: delay, repeats: false) { [weak self] _ in self?.repeatFired() }
        RunLoop.main.add(t, forMode: .common)
        repeatTimer = t
    }

    private func repeatFired() {
        repeatTimer = nil
        guard let a = repeatAction, held.contains(a) else { stopRepeat(); return }
        send(a)
        // The handler may have cleared state (e.g. a screen change).
        guard repeatAction == a, held.contains(a) else { return }
        scheduleRepeat(after: Self.repeatInterval)
    }

    private func stopRepeat() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        repeatAction = nil
    }

    private func recomputeSticks() {
        var l = SIMD2<Float>(0, 0), r = SIMD2<Float>(0, 0)
        for s in sticks.values {
            if simd_length(s.left) > simd_length(l) { l = s.left }
            if simd_length(s.right) > simd_length(r) { r = s.right }
        }
        leftStick = l
        rightStick = r
    }

    static func applyDeadZone(_ v: SIMD2<Float>) -> SIMD2<Float> {
        guard v.x.isFinite, v.y.isFinite else { return .zero }
        let m = simd_length(v)
        guard m > stickDeadZone else { return .zero }
        let scaled = min(1, (m - stickDeadZone) / (1 - stickDeadZone))
        return v / m * scaled
    }

    /// Dominant-axis direction with hysteresis.
    static func stickDirection(raw: SIMD2<Float>, current: InputAction?) -> InputAction? {
        func component(_ a: InputAction) -> Float {
            switch a {
            case .up: return raw.y
            case .down: return -raw.y
            case .left: return -raw.x
            case .right: return raw.x
            default: return 0
            }
        }
        let ax = abs(raw.x), ay = abs(raw.y)
        if let c = current, component(c) > stickReleaseThreshold {
            // Keep the current direction unless the other axis clearly dominates now.
            let otherDominates = (c == .up || c == .down) ? ax > stickPressThreshold && ax > ay * 1.3
                                                          : ay > stickPressThreshold && ay > ax * 1.3
            if !otherDominates { return c }
        }
        guard max(ax, ay) > stickPressThreshold else { return nil }
        if ax >= ay { return raw.x > 0 ? .right : .left }
        return raw.y > 0 ? .up : .down
    }
}
