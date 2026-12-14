import SwiftUI
import GameCore

// PLACEHOLDER: replaced by the real pause/settings menu.
struct PauseMenu: View {
    var body: some View {
        ZStack {
            Color.black.opacity(0.5).ignoresSafeArea()
            Button("Resume") { AppModel.shared.isPaused = false }.buttonStyle(GameButtonStyle())
        }
    }
}
