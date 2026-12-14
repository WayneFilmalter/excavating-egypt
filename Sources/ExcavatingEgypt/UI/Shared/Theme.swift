import SwiftUI
import GameCore

/// Shared look of the game. Every screen uses these so the UI reads as one piece.
enum Theme {
    static let sand = Color(hex: 0xE8D3A2)
    static let papyrus = Color(hex: 0xF3E6C4)
    static let papyrusDark = Color(hex: 0xDCC79A)
    static let ink = Color(hex: 0x2B1D0E)
    static let inkSoft = Color(hex: 0x5C4630)
    static let lapis = Color(hex: 0x1F4E8C)
    static let turquoise = Color(hex: 0x2AA7A0)
    static let gold = Color(hex: 0xD9A441)
    static let carnelian = Color(hex: 0xB5452C)
    static let night = Color(hex: 0x14202E)
    static let good = Color(hex: 0x3F8F4F)

    static let glyphFontName = "Noto Sans Egyptian Hieroglyphs"

    static func title(_ size: CGFloat = 28) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .medium, design: .rounded) }
    static func label(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
    static func number(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .bold, design: .rounded).monospacedDigit() }
    static func glyph(_ size: CGFloat) -> Font { .custom(glyphFontName, size: size) }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// Hieroglyphs drawn with the system hieroglyph font.
struct GlyphText: View {
    let text: String
    var size: CGFloat = 48
    var color: Color = Theme.ink
    init(_ text: String, size: CGFloat = 48, color: Color = Theme.ink) {
        self.text = text; self.size = size; self.color = color
    }
    var body: some View {
        Text(text).font(Theme.glyph(size)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.3)
    }
}

/// Papyrus card used for every panel.
struct PanelBackground: ViewModifier {
    var padding: CGFloat = 16
    func body(content: PanelBackground.Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.papyrus)
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
            )
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.ink.opacity(0.35), lineWidth: 2))
            .foregroundStyle(Theme.ink)
    }
}

extension View {
    func panel(padding: CGFloat = 16) -> some View { modifier(PanelBackground(padding: padding)) }

    /// Highlight ring for the item a controller or keyboard is currently on.
    func focusRing(_ focused: Bool, radius: CGFloat = 12) -> some View {
        overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(Theme.turquoise, lineWidth: focused ? 3.5 : 0)
        )
        .scaleEffect(focused ? 1.02 : 1)
        .animation(.easeOut(duration: 0.12), value: focused)
    }
}

/// Chunky cartoon button. `kind` picks the colour.
struct GameButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, danger, disabled }
    var kind: Kind = .primary
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        let fill: Color = {
            switch kind {
            case .primary: return Theme.gold
            case .secondary: return Theme.papyrusDark
            case .danger: return Theme.carnelian
            case .disabled: return Color.gray.opacity(0.35)
            }
        }()
        return configuration.label
            .font(Theme.label(compact ? 12 : 14))
            .foregroundStyle(kind == .danger ? Color.white : Theme.ink.opacity(kind == .disabled ? 0.5 : 1))
            .padding(.horizontal, compact ? 10 : 16)
            .padding(.vertical, compact ? 6 : 9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(fill)
                    .shadow(color: .black.opacity(0.3), radius: 0, y: configuration.isPressed ? 1 : 3)
            )
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.ink.opacity(0.5), lineWidth: 1.5))
            .offset(y: configuration.isPressed ? 2 : 0)
    }
}

/// Small pill showing a controller button or key, e.g. KeyHint("A", "Dig").
struct KeyHint: View {
    let key: String
    let label: String
    init(_ key: String, _ label: String) { self.key = key; self.label = label }
    var body: some View {
        HStack(spacing: 5) {
            Text(key)
                .font(Theme.label(11))
                .padding(.horizontal, 6).padding(.vertical, 2)
                .background(Capsule().fill(Theme.ink.opacity(0.85)))
                .foregroundStyle(Theme.papyrus)
            Text(label).font(Theme.label(11)).foregroundStyle(Theme.ink.opacity(0.8))
        }
    }
}

/// Thin progress bar (durability, layer hit points, quality).
struct MeterBar: View {
    var value: Double
    var color: Color = Theme.turquoise
    var height: CGFloat = 8
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink.opacity(0.18))
                Capsule().fill(color).frame(width: max(0, min(1, value)) * g.size.width)
            }
        }
        .frame(height: height)
    }
}

/// Keeps track of which row/tile a controller is on inside a menu.
@Observable
final class MenuFocus {
    var index = 0
    var count = 0 { didSet { if index >= count { index = max(0, count - 1) } } }

    init(count: Int = 0) { self.count = count }

    /// Move through a vertical or horizontal list, wrapping at the ends.
    func move(_ delta: Int) {
        guard count > 0 else { return }
        index = (index + delta + count) % count
        AudioDirector.shared.play(.uiMove)
    }

    /// Move inside a grid laid out in rows of `columns`.
    func moveGrid(dx: Int, dy: Int, columns: Int) {
        guard count > 0, columns > 0 else { return }
        var i = index + dx + dy * columns
        if i < 0 { i = index } else if i >= count { i = dy > 0 ? count - 1 : index }
        if i != index { index = i; AudioDirector.shared.play(.uiMove) }
    }
}

extension View {
    /// Route controller/keyboard actions to this view while it is on screen.
    /// Return true from the handler when the action was used.
    func inputHandler(_ id: String, _ handler: @escaping (InputAction) -> Bool) -> some View {
        onAppear { InputRouter.shared.push(id, handler) }
            .onDisappear { InputRouter.shared.pop(id) }
    }
}
