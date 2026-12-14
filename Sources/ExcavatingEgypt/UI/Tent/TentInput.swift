import SwiftUI
import GameCore

/// Input layering inside the tent.
///
/// The tent registers a single handler with `InputRouter` ("tent") and dispatches here, so the
/// order of layers never depends on the order SwiftUI calls `onAppear`. Higher `depth` wins;
/// at equal depth the most recently registered wins.
///
/// Depths used: 0 tab root, 1 tab content, 2 detail page, 3 activity (mini-game), 4 overlay on an activity.
final class TentInput {
    static let shared = TentInput()
    private init() {}

    private struct Layer {
        let token: UUID
        let name: String
        let depth: Int
        let seq: Int
        var handler: (InputAction) -> Bool
    }
    private var layers: [Layer] = []
    private var seq = 0

    func push(_ token: UUID, name: String, depth: Int, handler: @escaping (InputAction) -> Bool) {
        layers.removeAll { $0.token == token }
        seq += 1
        layers.append(Layer(token: token, name: name, depth: depth, seq: seq, handler: handler))
    }

    /// Refresh the closure of an already registered layer (keeps its place in the order).
    func update(_ token: UUID, handler: @escaping (InputAction) -> Bool) {
        guard let i = layers.firstIndex(where: { $0.token == token }) else { return }
        layers[i].handler = handler
    }

    func pop(_ token: UUID) { layers.removeAll { $0.token == token } }

    @discardableResult
    func dispatch(_ action: InputAction) -> Bool {
        // pause and screen paging always belong to the app.
        switch action {
        case .pause, .pagePrev, .pageNext: return false
        default: break
        }
        let ordered = layers.sorted { ($0.depth, $0.seq) > ($1.depth, $1.seq) }
        for l in ordered where l.handler(action) { return true }
        return false
    }
}

private struct TentLayerModifier: ViewModifier {
    let name: String
    let depth: Int
    let handler: (InputAction) -> Bool
    @State private var token = UUID()

    func body(content: Self.Content) -> some View {
        TentInput.shared.update(token, handler: handler)
        return content
            .onAppear { TentInput.shared.push(token, name: name, depth: depth, handler: handler) }
            .onDisappear { TentInput.shared.pop(token) }
    }
}

extension View {
    /// Register an input layer inside the tent. Return true from the handler when the action was used.
    func tentLayer(_ name: String, depth: Int, _ handler: @escaping (InputAction) -> Bool) -> some View {
        modifier(TentLayerModifier(name: name, depth: depth, handler: handler))
    }
}

// MARK: - Button hints

enum TentKey {
    case confirm, back, secondary, tertiary, tabs, move, rotate, stick, rightStick, hold

    func name(controller: Bool) -> String {
        switch self {
        case .confirm: return controller ? "A" : "Space"
        case .back: return controller ? "B" : "Esc"
        case .secondary: return controller ? "X" : "E"
        case .tertiary: return controller ? "Y" : "T"
        case .tabs: return controller ? "LB / RB" : "Q / R"
        case .move: return controller ? "D-pad" : "Arrows"
        case .rotate: return controller ? "LB / RB" : "Q / R"
        case .stick: return controller ? "L-stick" : "Mouse"
        case .rightStick: return controller ? "R-stick" : "Drag"
        case .hold: return controller ? "Hold A" : "Hold Space"
        }
    }
}

/// Row of key hints that follows whether a controller is in use.
struct TentHintBar: View {
    let items: [(TentKey, String)]
    var dark = false
    @State private var input = InputRouter.shared

    init(_ items: [(TentKey, String)], dark: Bool = false) {
        self.items = items
        self.dark = dark
    }

    var body: some View {
        HStack(spacing: 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                KeyHint(item.0.name(controller: input.usingController), item.1)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Capsule().fill(dark ? Theme.papyrus.opacity(0.92) : Theme.papyrusDark.opacity(0.55)))
    }
}
