import Foundation

/// Which physical control on a generic (HID) pad produces which action.
///
/// Control keys:
///   "b<n>"           button n (1-based, as the pad numbers them)
///   "hat.up" ...     hat switch direction (diagonals press both neighbours)
///   "dpad.up" ...    separate d-pad usages some pads report
///   "trig.<usage>"   an axis that rests at one end (analogue trigger), pressed past half way
///   "axis.<usage>.+" / "axis.<usage>.-"  a centred axis pushed past half way (only via remap)
///
/// Stored in UserDefaults per vendor/product id so every pad model keeps its own layout.
struct ControllerMapping: Codable, Equatable, Sendable {
    var controls: [String: InputAction]

    /// Generic USB / Bluetooth gamepad layout. Layouts vary a lot between cheap pads, which is
    /// why the pause menu offers a remap.
    static let genericDefault = ControllerMapping(controls: [
        "b1": .confirm,
        "b2": .back,
        "b3": .secondary,
        "b4": .tertiary,
        "b5": .toolPrev,
        "b6": .toolNext,
        "b7": .pagePrev,
        "b8": .pageNext,
        // b9 is Select / Back on most pads: unused by default.
        "b10": .pause,
        "b11": .zoomOut,   // left stick click
        "b12": .zoomIn,    // right stick click
        "hat.up": .up, "hat.down": .down, "hat.left": .left, "hat.right": .right,
        "dpad.up": .up, "dpad.down": .down, "dpad.left": .left, "dpad.right": .right,
        // Analogue triggers: Z / Rx on the left, Rz / Ry on the right (whichever rest at one end).
        "trig.50": .pagePrev, "trig.51": .pagePrev,
        "trig.53": .pageNext, "trig.52": .pageNext,
    ])

    /// True when the player mapped directions onto the left-stick axes (X 0x30 / Y 0x31) during a
    /// remap, e.g. a pad whose d-pad reports as an axis. Then the stick no longer also produces
    /// directions on its own, to avoid double moves.
    var mapsLeftStickAxes: Bool {
        controls.contains { key, action in
            action.isDirection && (key.hasPrefix("axis.48.") || key.hasPrefix("axis.49."))
        }
    }

    /// Assign `control` to `action`, removing the action's old controls and the control's old action.
    mutating func assign(_ control: String, to action: InputAction) {
        controls = controls.filter { $0.value != action }
        controls[control] = action
    }

    func controls(for action: InputAction) -> [String] {
        controls.filter { $0.value == action }.map(\.key).sorted()
    }

    // MARK: Storage

    private static func key(vendor: Int, product: Int) -> String {
        "controllerMapping.\(vendor).\(product)"
    }

    static func load(vendor: Int, product: Int) -> ControllerMapping {
        guard let data = UserDefaults.standard.data(forKey: key(vendor: vendor, product: product)),
              let m = try? JSONDecoder().decode(ControllerMapping.self, from: data),
              !m.controls.isEmpty
        else { return .genericDefault }
        return m
    }

    static func hasCustom(vendor: Int, product: Int) -> Bool {
        UserDefaults.standard.data(forKey: key(vendor: vendor, product: product)) != nil
    }

    func save(vendor: Int, product: Int) {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key(vendor: vendor, product: product))
        }
    }

    static func remove(vendor: Int, product: Int) {
        UserDefaults.standard.removeObject(forKey: key(vendor: vendor, product: product))
    }

    /// Readable name of a control key, e.g. "Button 3", "Hat up", "Axis Z +".
    static func displayName(_ control: String) -> String {
        if control.hasPrefix("b"), let n = Int(control.dropFirst()) { return "Button \(n)" }
        if control.hasPrefix("hat.") { return "Hat " + control.dropFirst(4) }
        if control.hasPrefix("dpad.") { return "D-pad " + control.dropFirst(5) }
        if control.hasPrefix("trig."), let u = Int(control.dropFirst(5)) { return "Trigger " + axisName(u) }
        if control.hasPrefix("axis.") {
            let parts = control.split(separator: ".")
            if parts.count == 3, let u = Int(parts[1]) { return "Axis \(axisName(u)) \(parts[2])" }
        }
        return control
    }

    static func axisName(_ usage: Int) -> String {
        switch usage {
        case 0x30: return "X"
        case 0x31: return "Y"
        case 0x32: return "Z"
        case 0x33: return "Rx"
        case 0x34: return "Ry"
        case 0x35: return "Rz"
        case 0x36: return "Slider"
        case 0x37: return "Dial"
        case 0x38: return "Wheel"
        default: return String(format: "0x%02X", usage)
        }
    }
}
