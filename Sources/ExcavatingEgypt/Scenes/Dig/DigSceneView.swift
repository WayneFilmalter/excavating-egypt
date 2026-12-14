import SwiftUI
import SceneKit
import AppKit

/// SCNView that forwards mouse input to the director. Keyboard is left to the input layer.
final class DigSCNView: SCNView {
    weak var director: DigDirector?
    private var tracking: NSTrackingArea?
    private var orbitDrag = false
    private var lastDrag = CGPoint.zero

    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    private func local(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }

    override func mouseMoved(with event: NSEvent) { director?.mouseHover(local(event)) }
    override func mouseExited(with event: NSEvent) { director?.mouseExited() }

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.option) {
            orbitDrag = true
            lastDrag = local(event)
            return
        }
        director?.mouseDown(local(event))
    }
    override func mouseDragged(with event: NSEvent) {
        if orbitDrag { drag(event); return }
        director?.mouseHover(local(event))
    }
    override func mouseUp(with event: NSEvent) {
        if orbitDrag { orbitDrag = false; return }
        director?.mouseUp()
    }

    override func rightMouseDown(with event: NSEvent) { lastDrag = local(event) }
    override func rightMouseDragged(with event: NSEvent) { drag(event) }
    override func otherMouseDown(with event: NSEvent) { lastDrag = local(event) }
    override func otherMouseDragged(with event: NSEvent) { drag(event) }

    private func drag(_ event: NSEvent) {
        let p = local(event)
        let d = CGPoint(x: p.x - lastDrag.x, y: p.y - lastDrag.y)
        lastDrag = p
        director?.mouseOrbit(dx: d.x, dy: d.y)
    }

    override func scrollWheel(with event: NSEvent) {
        let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY * 0.01 : event.scrollingDeltaY * 0.08
        director?.mouseZoom(dy)
    }

    override func magnify(with event: NSEvent) {
        director?.mouseZoom(event.magnification * 2)
    }
}

/// Hosts the director's SCNView inside SwiftUI.
struct DigSceneView: NSViewRepresentable {
    let director: DigDirector

    func makeNSView(context: Context) -> DigSCNView {
        director.makeView()
    }

    func updateNSView(_ nsView: DigSCNView, context: Context) {}

    static func dismantleNSView(_ nsView: DigSCNView, coordinator: ()) {
        nsView.director?.detach(from: nsView)
    }
}
