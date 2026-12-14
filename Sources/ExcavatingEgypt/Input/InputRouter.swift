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
///   zoomIn, zoomOut         right stick click, - / = and -
enum InputAction: Hashable, Sendable {
    case up, down, left, right
    case confirm, back, secondary, tertiary
    case toolPrev, toolNext
    case pagePrev, pageNext
    case pause
    case zoomIn, zoomOut
}

/// Collects input from every device and hands actions to whichever screen is on top.
///
/// Screens register with `push(id, handler)` (see `View.inputHandler`). The most recently
/// pushed handler gets each action first; if it returns false the action falls through to
/// the one beneath it.
@Observable
final class InputRouter {
    static let shared = InputRouter()

    /// Name of the connected controller, or nil when playing with keyboard and mouse.
    private(set) var controllerName: String?
    /// true when the last input came from a controller (use to choose which button hints to show).
    private(set) var usingController = false

    /// Analog sticks, each axis -1...1, y up. Left moves the cursor, right orbits the camera.
    @ObservationIgnored private(set) var leftStick = SIMD2<Float>(0, 0)
    @ObservationIgnored private(set) var rightStick = SIMD2<Float>(0, 0)

    @ObservationIgnored private var handlers: [(id: String, handler: (InputAction) -> Bool)] = []
    @ObservationIgnored private var held: Set<InputAction> = []

    private init() {}

    /// Begin listening to controllers and the keyboard. Called once at launch.
    func start() {
        // Implemented by the input layer.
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
        for h in handlers.reversed() where h.handler(action) { return true }
        return false
    }

    /// Whether a button is currently held (for hold-to-dig).
    func isHeld(_ action: InputAction) -> Bool { held.contains(action) }

    /// Short controller rumble. Does nothing without a controller that supports haptics.
    func rumble(intensity: Float, duration: TimeInterval) {
        // Implemented by the input layer.
    }
}
