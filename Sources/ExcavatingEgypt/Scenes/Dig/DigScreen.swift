import SwiftUI
import GameCore

/// The main dig screen: a real-time SceneKit trench with a SwiftUI overlay on top.
struct DigScreen: View {
    private let director = DigDirector.shared

    var body: some View {
        ZStack {
            DigSceneView(director: director)
            DigOverlay(director: director, model: director.model)
        }
        .clipped()
        .inputHandler("dig") { action in director.handle(action) }
    }
}
