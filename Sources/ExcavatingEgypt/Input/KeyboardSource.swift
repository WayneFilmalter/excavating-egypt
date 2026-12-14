import AppKit

/// Keyboard (and mouse activity) for the router.
///
/// Keys: arrows / WASD move, Space / Return confirm, Escape back, E secondary, T tertiary,
/// Q / R previous / next tool, [ / ] previous / next screen, P pause, = / - zoom.
/// Number keys and anything with Command, Control or Option are left alone for the
/// screens and menus. While a text field is being edited every key passes through.
final class KeyboardSource {
    private unowned let router: InputRouter
    private var keyMonitor: Any?
    private var mouseMonitor: Any?
    /// Key codes currently held, with the action each one is holding.
    private var down: [UInt16: InputAction] = [:]

    init(router: InputRouter) { self.router = router }

    deinit {
        if let m = keyMonitor { NSEvent.removeMonitor(m) }
        if let m = mouseMonitor { NSEvent.removeMonitor(m) }
    }

    func start() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            return self.handle(event)
        }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel]
        ) { [weak self] event in
            self?.router.noteKeyboardOrMouse()
            return event
        }
    }

    /// Forget held keys (the router has already released their actions).
    func reset() { down.removeAll() }

    private func source(_ keyCode: UInt16) -> String { "kb:\(keyCode)" }

    private func handle(_ event: NSEvent) -> NSEvent? {
        switch event.type {
        case .flagsChanged:
            // keyUp is not reliably delivered while Command is down: release everything held.
            if event.modifierFlags.contains(.command) { releaseAll() }
            return event

        case .keyUp:
            if let action = down.removeValue(forKey: event.keyCode) {
                router.setPressed(action, false, source: source(event.keyCode), fromController: false)
            }
            return event

        case .keyDown:
            if Self.isEditingText() { return event }
            let mods = event.modifierFlags.intersection([.command, .control, .option])
            if !mods.isEmpty { return event }
            guard let action = Self.action(for: event) else { return event }

            router.noteKeyboardOrMouse()
            // Our own repeat handles directions; other actions must not auto-repeat.
            if event.isARepeat { return nil }

            down[event.keyCode] = action
            let consumed = router.setPressed(action, true, source: source(event.keyCode), fromController: false)
            if consumed { return nil }
            // Unused Return / Escape keep working for default and cancel buttons in sheets.
            let passThroughCodes: Set<UInt16> = [36, 76, 53]
            return passThroughCodes.contains(event.keyCode) ? event : nil

        default:
            return event
        }
    }

    private func releaseAll() {
        let held = down
        down.removeAll()
        for (code, action) in held {
            router.setPressed(action, false, source: source(code), fromController: false)
        }
    }

    private static func isEditingText() -> Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        if let tv = responder as? NSTextView { return tv.isEditable }
        return responder is NSTextField
    }

    static func action(for event: NSEvent) -> InputAction? {
        switch event.keyCode {
        case 123: return .left
        case 124: return .right
        case 125: return .down
        case 126: return .up
        case 36, 76, 49: return .confirm      // Return, keypad Enter, Space
        case 53: return .back                 // Escape
        case 69: return .zoomIn               // keypad +
        case 78: return .zoomOut              // keypad -
        default: break
        }
        guard let chars = event.charactersIgnoringModifiers?.lowercased(), chars.count == 1 else { return nil }
        switch chars {
        case "w": return .up
        case "a": return .left
        case "s": return .down
        case "d": return .right
        case "e": return .secondary
        case "t": return .tertiary
        case "q": return .toolPrev
        case "r": return .toolNext
        case "[", "{": return .pagePrev
        case "]", "}": return .pageNext
        case "p": return .pause
        case "=", "+": return .zoomIn
        case "-", "_": return .zoomOut
        default: return nil
        }
    }
}
