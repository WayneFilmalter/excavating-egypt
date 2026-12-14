import SwiftUI
import GameCore

/// Field and tent upgrades. (Museum upgrades are bought on the museum screen.)
struct UpgradesTab: View {
    @State private var app = AppModel.shared
    @State private var focus = MenuFocus()
    private let columns = 2

    private var upgrades: [UpgradeSpec] {
        app.game.shopUpgrades.filter { $0.category == .field || $0.category == .tent }
    }

    var body: some View {
        let list = upgrades
        VStack(spacing: 10) {
            HStack {
                Text("Upgrades").font(Theme.title(24))
                Spacer()
                Text("Museum improvements are bought at the museum.").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            if list.isEmpty {
                TentEmptyNote(icon: "shippingbox", title: "Nothing to buy yet", text: "New equipment arrives as you reach new sites.")
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: columns), spacing: 12) {
                            ForEach(Array(list.enumerated()), id: \.element.id) { i, spec in
                                UpgradeRow(spec: spec, focused: focus.index == i)
                                    .id(i)
                                    .onTapGesture { focus.index = i }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: focus.index) { _, i in
                        withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(i, anchor: .center) }
                    }
                }
            }
            TentHintBar([(.move, "Choose"), (.confirm, "Buy"), (.tabs, "Tabs"), (.back, "Back to dig")])
        }
        .panel(padding: 18)
        .onAppear { focus.count = list.count }
        .onChange(of: list.count) { _, n in focus.count = n }
        .tentLayer("tent.upgrades", depth: 1) { action in
            let current = upgrades
            focus.count = current.count
            switch action {
            case .left: focus.moveGrid(dx: -1, dy: 0, columns: columns); return true
            case .right: focus.moveGrid(dx: 1, dy: 0, columns: columns); return true
            case .up: focus.moveGrid(dx: 0, dy: -1, columns: columns); return true
            case .down: focus.moveGrid(dx: 0, dy: 1, columns: columns); return true
            case .confirm:
                if let spec = current[tentSafe: focus.index], !app.game.isMaxed(spec.id) { app.game.buyUpgrade(spec.id) }
                return true
            default: return false
            }
        }
    }
}

private struct UpgradeRow: View {
    let spec: UpgradeSpec
    let focused: Bool
    @State private var app = AppModel.shared

    var body: some View {
        let game = app.game
        let level = game.state.upgradeLevel(spec.id)
        let maxed = game.isMaxed(spec.id)
        let cost = game.upgradeCost(spec.id)
        let affordable = game.state.cash >= cost

        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(spec.name).font(Theme.title(17))
                Text(spec.category == .tent ? "TENT" : "FIELD")
                    .font(Theme.label(9)).tracking(1)
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(Capsule().fill(spec.category == .tent ? Theme.turquoise.opacity(0.3) : Theme.gold.opacity(0.35)))
                Spacer()
                Text("Level \(level) / \(spec.maxLevel)").font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
            }
            Text(spec.blurb).font(Theme.body(12)).foregroundStyle(Theme.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)
            Label(spec.effect, systemImage: "sparkles")
                .font(Theme.label(12)).foregroundStyle(Theme.lapis)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                if spec.maxLevel <= 12 {
                    TentPips(filled: level, total: spec.maxLevel, color: Theme.gold, size: 8)
                } else {
                    MeterBar(value: Double(level) / Double(max(1, spec.maxLevel)), color: Theme.gold, height: 7).frame(width: 120)
                }
                Spacer()
                if maxed {
                    Label("Fully upgraded", systemImage: "checkmark.seal.fill").font(Theme.label(12)).foregroundStyle(Theme.good)
                } else {
                    Button("Buy  \(Format.cash(cost))") { game.buyUpgrade(spec.id) }
                        .buttonStyle(GameButtonStyle(kind: affordable ? .primary : .disabled, compact: true))
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.sand.opacity(maxed ? 0.3 : 0.55)))
        .opacity(maxed || affordable ? 1 : 0.8)
        .focusRing(focused)
    }
}
