import AppKit
import Foundation
import GameController
import IOKit.hid
import simd

/// Fallback for game pads the GameController framework does not recognise (many cheap
/// third-party USB and Bluetooth pads). Reads raw HID buttons, hat switch and axes, and turns
/// them into actions through a per-model `ControllerMapping` that the player can remap.
///
/// Devices that GameController supports are left to `GameControllerSource`, so one pad never
/// produces double input. If GameController claims a device but no controller shows up within
/// a couple of seconds, the HID path takes it after all.
final class HIDGamepadSource {
    private unowned let router: InputRouter
    private var manager: IOHIDManager?
    private var pads: [ObjectIdentifier: HIDPad] = [:]
    /// Devices GameController says it supports, waiting to see whether it really picks them up.
    private var deferred: [ObjectIdentifier: IOHIDDevice] = [:]
    private var nextID = 1

    static let claimGracePeriod: TimeInterval = 2.0

    init(router: InputRouter) { self.router = router }

    deinit {
        if let m = manager { IOHIDManagerClose(m, IOOptionBits(kIOHIDOptionsTypeNone)) }
    }

    func start() {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let usages = [kHIDUsage_GD_GamePad, kHIDUsage_GD_Joystick, kHIDUsage_GD_MultiAxisController]
        let matching = usages.map { usage -> [String: Any] in
            [kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
             kIOHIDDeviceUsageKey as String: usage]
        }
        IOHIDManagerSetDeviceMatchingMultiple(m, matching as CFArray)

        let context = Unmanaged.passUnretained(self).toOpaque()
        IOHIDManagerRegisterDeviceMatchingCallback(m, { ctx, _, _, device in
            guard let ctx else { return }
            Unmanaged<HIDGamepadSource>.fromOpaque(ctx).takeUnretainedValue().deviceAdded(device)
        }, context)
        IOHIDManagerRegisterDeviceRemovalCallback(m, { ctx, _, _, device in
            guard let ctx else { return }
            Unmanaged<HIDGamepadSource>.fromOpaque(ctx).takeUnretainedValue().deviceRemoved(device)
        }, context)
        IOHIDManagerRegisterInputValueCallback(m, { ctx, _, _, value in
            guard let ctx else { return }
            Unmanaged<HIDGamepadSource>.fromOpaque(ctx).takeUnretainedValue().valueChanged(value)
        }, context)

        IOHIDManagerScheduleWithRunLoop(m, CFRunLoopGetMain(), CFRunLoopMode.commonModes.rawValue)
        let result = IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        if result != kIOReturnSuccess {
            NSLog("Excavating Egypt: generic controller support unavailable (IOHIDManagerOpen 0x%08x)", result)
        }
        manager = m
    }

    // MARK: Devices

    private func deviceAdded(_ device: IOHIDDevice) {
        let oid = ObjectIdentifier(device)
        guard pads[oid] == nil, deferred[oid] == nil else { return }
        if GCController.supportsHIDDevice(device) {
            deferred[oid] = device
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.claimGracePeriod) { [weak self] in
                self?.checkDeferred(oid)
            }
            return
        }
        activate(device)
    }

    private func checkDeferred(_ oid: ObjectIdentifier) {
        guard let device = deferred.removeValue(forKey: oid) else { return }
        // GameController said it supports this pad but nothing connected there: use HID.
        if (router.gameControllers?.count ?? 0) == 0 { activate(device) }
    }

    private func activate(_ device: IOHIDDevice) {
        let id = nextID
        nextID += 1
        let pad = HIDPad(device: device, id: id)
        pads[ObjectIdentifier(device)] = pad
        router.controllerConnected(ConnectedController(
            id: pad.source, name: pad.name, kind: .generic,
            vendorID: pad.vendorID, productID: pad.productID, supportsRumble: false))
    }

    private func deviceRemoved(_ device: IOHIDDevice) {
        let oid = ObjectIdentifier(device)
        deferred.removeValue(forKey: oid)
        guard let pad = pads.removeValue(forKey: oid) else { return }
        router.controllerDisconnected(id: pad.source)
    }

    /// Forget edge state; the next report re-syncs with the router.
    func resetState() {
        for pad in pads.values { pad.activeControls.removeAll() }
    }

    // MARK: Mapping

    private func pad(for controllerID: String) -> HIDPad? {
        pads.values.first { $0.source == controllerID }
    }

    func mapping(for controllerID: String) -> ControllerMapping? { pad(for: controllerID)?.mapping }

    func setMapping(_ mapping: ControllerMapping, for controllerID: String) {
        guard let pad = pad(for: controllerID) else { return }
        pad.mapping = mapping
        mapping.save(vendor: pad.vendorID, product: pad.productID)
        // Apply to every connected pad of the same model.
        for p in pads.values where p.vendorID == pad.vendorID && p.productID == pad.productID { p.mapping = mapping }
    }

    func resetMapping(for controllerID: String) {
        guard let pad = pad(for: controllerID) else { return }
        ControllerMapping.remove(vendor: pad.vendorID, product: pad.productID)
        for p in pads.values where p.vendorID == pad.vendorID && p.productID == pad.productID { p.mapping = .genericDefault }
    }

    // MARK: Input

    private func valueChanged(_ value: IOHIDValue) {
        let element = IOHIDValueGetElement(value)
        let device = IOHIDElementGetDevice(element)
        guard let pad = pads[ObjectIdentifier(device)] else { return }
        // Long report fields (vendor blobs) cannot be read as integers.
        guard IOHIDValueGetLength(value) <= 8 else { return }
        guard pad.update(element: element, value: IOHIDValueGetIntegerValue(value)) else { return }
        // Never act on a pad while another app is in front.
        guard NSApp.isActive else { return }
        publish(pad)
    }

    private func publish(_ pad: HIDPad) {
        let controls = pad.computeControls()
        let newly = controls.subtracting(pad.activeControls)
        pad.activeControls = controls

        if let capture = router.captureHandler {
            router.setActions([], source: pad.source, fromController: true)
            router.setSticks(left: pad.leftStick, right: pad.rightStick, source: pad.source, deriveDirections: false)
            for c in newly.sorted() {
                let name = ControllerMapping.displayName(c)
                router.noteControl(name)
                capture(c, name)
            }
            return
        }

        for c in newly.sorted() { router.noteControl(ControllerMapping.displayName(c)) }
        let actions = Set(controls.compactMap { pad.mapping.controls[$0] })
        router.setActions(actions, source: pad.source, fromController: true)
        router.setSticks(left: pad.leftStick, right: pad.rightStick, source: pad.source,
                         deriveDirections: !pad.mapping.mapsLeftStickAxes)
    }
}

/// State of one generic pad.
final class HIDPad {
    enum AxisKind { case unknown, stick, trigger }

    struct Axis {
        let usage: Int
        let min: Int
        let max: Int
        var value: Float = 0          // -1...1, HID orientation (y down)
        var kind: AxisKind
        var rest: Float = 0           // -1 or 1 for triggers
        var plusOn = false
        var minusOn = false
    }

    let device: IOHIDDevice
    let source: String
    let name: String
    let vendorID: Int
    let productID: Int
    var mapping: ControllerMapping

    private var axes: [Int: Axis] = [:]
    /// Only the first element with a given usage counts (some pads repeat usages).
    private var axisCookie: [Int: IOHIDElementCookie] = [:]
    private var buttons: Set<Int> = []
    private var hatDirection: Int?      // 0 = up, clockwise in eighths
    private var dpad: Set<Int> = []     // GD d-pad usages 0x90-0x93
    var activeControls: Set<String> = []

    static let gdX = 0x30, gdY = 0x31, gdZ = 0x32, gdRx = 0x33, gdRy = 0x34, gdRz = 0x35
    static let gdHat = 0x39

    init(device: IOHIDDevice, id: Int) {
        self.device = device
        self.source = "hid:\(id)"
        func prop(_ key: String) -> Any? { IOHIDDeviceGetProperty(device, key as CFString) }
        vendorID = (prop(kIOHIDVendorIDKey) as? NSNumber)?.intValue ?? 0
        productID = (prop(kIOHIDProductIDKey) as? NSNumber)?.intValue ?? 0
        let product = (prop(kIOHIDProductKey) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let maker = (prop(kIOHIDManufacturerKey) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let product, !product.isEmpty {
            name = product
        } else if let maker, !maker.isEmpty {
            name = maker + " gamepad"
        } else {
            name = String(format: "USB gamepad %04X:%04X", vendorID, productID)
        }
        mapping = ControllerMapping.load(vendor: vendorID, product: productID)

        let elements = (IOHIDDeviceCopyMatchingElements(device, nil, IOOptionBits(kIOHIDOptionsTypeNone)) as? [IOHIDElement]) ?? []
        for e in elements {
            let type = IOHIDElementGetType(e)
            guard type == kIOHIDElementTypeInput_Misc || type == kIOHIDElementTypeInput_Axis else { continue }
            let page = Int(IOHIDElementGetUsagePage(e))
            let usage = Int(IOHIDElementGetUsage(e))
            guard page == kHIDPage_GenericDesktop, (0x30...0x38).contains(usage), axisCookie[usage] == nil else { continue }
            let lo = IOHIDElementGetLogicalMin(e), hi = IOHIDElementGetLogicalMax(e)
            guard hi > lo else { continue }
            axisCookie[usage] = IOHIDElementGetCookie(e)
            // Left stick axes are assumed centred; others are classified from their first reading.
            let kind: AxisKind = (usage == Self.gdX || usage == Self.gdY) ? .stick : .unknown
            axes[usage] = Axis(usage: usage, min: lo, max: hi, kind: kind)
        }
    }

    /// Apply one element change. Returns false when the element is irrelevant.
    func update(element: IOHIDElement, value: Int) -> Bool {
        let page = Int(IOHIDElementGetUsagePage(element))
        let usage = Int(IOHIDElementGetUsage(element))

        if page == kHIDPage_Button {
            guard usage >= 1 else { return false }
            if value != 0 { buttons.insert(usage) } else { buttons.remove(usage) }
            return true
        }
        guard page == kHIDPage_GenericDesktop else { return false }

        switch usage {
        case Self.gdHat:
            let lo = IOHIDElementGetLogicalMin(element), hi = IOHIDElementGetLogicalMax(element)
            let count = hi - lo + 1
            if value < lo || value > hi || count < 4 {
                hatDirection = nil
            } else {
                hatDirection = ((value - lo) * 8 / count) % 8
            }
            return true

        case 0x90...0x93:
            if value != 0 { dpad.insert(usage) } else { dpad.remove(usage) }
            return true

        case 0x30...0x38:
            guard var a = axes[usage], axisCookie[usage] == IOHIDElementGetCookie(element) else { return false }
            let clamped = Swift.max(a.min, Swift.min(a.max, value))
            let n = Float(clamped - a.min) / Float(a.max - a.min) * 2 - 1
            a.value = n
            if a.kind == .unknown {
                if abs(n) < 0.25 {
                    a.kind = .stick
                } else if abs(n) > 0.85 {
                    a.kind = .trigger
                    a.rest = n < 0 ? -1 : 1
                }
            }
            // Digital state with hysteresis.
            switch a.kind {
            case .stick:
                a.plusOn = a.plusOn ? n > 0.4 : n > 0.6
                a.minusOn = a.minusOn ? n < -0.4 : n < -0.6
            case .trigger:
                let travel = (n - a.rest) * (a.rest < 0 ? 1 : -1)   // 0 at rest, 2 fully pressed
                a.plusOn = a.plusOn ? travel > 0.6 : travel > 1.0
                a.minusOn = false
            case .unknown:
                break
            }
            axes[usage] = a
            return true

        default:
            return false
        }
    }

    /// Every physical control currently active, as mapping keys.
    func computeControls() -> Set<String> {
        var s = Set<String>()
        for b in buttons { s.insert("b\(b)") }
        if let h = hatDirection {
            if h == 7 || h == 0 || h == 1 { s.insert("hat.up") }
            if h == 1 || h == 2 || h == 3 { s.insert("hat.right") }
            if h == 3 || h == 4 || h == 5 { s.insert("hat.down") }
            if h == 5 || h == 6 || h == 7 { s.insert("hat.left") }
        }
        if dpad.contains(0x90) { s.insert("dpad.up") }
        if dpad.contains(0x91) { s.insert("dpad.down") }
        if dpad.contains(0x92) { s.insert("dpad.right") }
        if dpad.contains(0x93) { s.insert("dpad.left") }
        for a in axes.values {
            switch a.kind {
            case .trigger:
                if a.plusOn { s.insert("trig.\(a.usage)") }
            case .stick:
                if a.plusOn { s.insert("axis.\(a.usage).+") }
                if a.minusOn { s.insert("axis.\(a.usage).-") }
            case .unknown:
                break
            }
        }
        return s
    }

    var leftStick: SIMD2<Float> {
        SIMD2(stickValue(Self.gdX), -stickValue(Self.gdY))
    }

    var rightStick: SIMD2<Float> {
        guard let (x, y) = rightStickAxes else { return .zero }
        return SIMD2(stickValue(x), -stickValue(y))
    }

    /// Z / Rz on DirectInput-style pads, Rx / Ry on XInput-style ones: whichever pair is centred.
    private var rightStickAxes: (Int, Int)? {
        for (x, y) in [(Self.gdZ, Self.gdRz), (Self.gdRx, Self.gdRy)] {
            if axes[x]?.kind == .stick, axes[y]?.kind == .stick { return (x, y) }
        }
        return nil
    }

    private func stickValue(_ usage: Int) -> Float {
        guard let a = axes[usage], a.kind == .stick else { return 0 }
        return a.value
    }
}
