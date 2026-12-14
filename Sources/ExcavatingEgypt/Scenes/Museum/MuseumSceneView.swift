import SwiftUI
import SceneKit
import GameCore

/// Hosts the museum hall SCNView inside SwiftUI and forwards state changes to the controller.
struct MuseumSceneView: NSViewRepresentable {
    let controller: MuseumHallController
    let hall: MuseumHallState
    let visitorsPerMinute: Double
    let paused: Bool
    let focused: UUID?

    func makeCoordinator() -> MuseumHallController { controller }

    func makeNSView(context: Context) -> DioramaView {
        let v = DioramaView(frame: .zero, options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
        controller.attach(v)
        controller.apply(hall, visitorsPerMinute: visitorsPerMinute)
        controller.setPaused(paused)
        controller.focus(on: focused)
        return v
    }

    func updateNSView(_ v: DioramaView, context: Context) {
        if controller.view !== v { controller.attach(v) }
        controller.apply(hall, visitorsPerMinute: visitorsPerMinute)
        controller.setPaused(paused)
        controller.focus(on: focused)
    }

    static func dismantleNSView(_ v: DioramaView, coordinator: MuseumHallController) {
        coordinator.detach()
        v.scene = nil
    }
}
