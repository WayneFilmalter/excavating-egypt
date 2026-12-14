import SwiftUI
import GameCore

/// Buy, upgrade and repair digging tools.
struct ToolsTab: View {
    @State private var app = AppModel.shared
    @State private var focus = MenuFocus()
    private let columns = 3

    private var tools: [ToolSpec] {
        var list = app.game.shopTools
        if let hands = Tools.spec(Tools.handsID) { list.insert(hands, at: 0) }
        return list
    }

    var body: some View {
        let list = tools
        VStack(spacing: 10) {
            HStack {
                Text("Tools").font(Theme.title(24))
                Spacer()
                Text("Gentle tools (green) are safe next to a find. Rough tools are fast but chip anything they strike.")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: columns), spacing: 12) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { i, spec in
                            ToolCard(spec: spec, focused: focus.index == i)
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
            TentHintBar([(.move, "Choose"), (.confirm, "Buy / Upgrade"), (.secondary, "Repair"), (.tabs, "Tabs"), (.back, "Back to dig")])
        }
        .panel(padding: 18)
        .onAppear { focus.count = list.count }
        .onChange(of: list.count) { _, n in focus.count = n }
        .tentLayer("tent.tools", depth: 1) { action in
            let current = tools
            focus.count = current.count
            switch action {
            case .left: focus.moveGrid(dx: -1, dy: 0, columns: columns); return true
            case .right: focus.moveGrid(dx: 1, dy: 0, columns: columns); return true
            case .up: focus.moveGrid(dx: 0, dy: -1, columns: columns); return true
            case .down: focus.moveGrid(dx: 0, dy: 1, columns: columns); return true
            case .confirm:
                guard let spec = current[tentSafe: focus.index] else { return true }
                TentToolActions.primary(spec, game: app.game)
                return true
            case .secondary:
                guard let spec = current[tentSafe: focus.index] else { return true }
                TentToolActions.repair(spec, game: app.game)
                return true
            default: return false
            }
        }
    }
}

enum TentToolActions {
    static func owned(_ spec: ToolSpec, game: Game) -> OwnedTool? { game.state.tools[spec.id] }

    /// Buy when not owned, otherwise upgrade.
    static func primary(_ spec: ToolSpec, game: Game) {
        if owned(spec, game: game) == nil { game.buyTool(spec.id) } else { game.upgradeTool(spec.id) }
    }
    static func repair(_ spec: ToolSpec, game: Game) {
        guard owned(spec, game: game) != nil, game.repairCost(spec.id) > 0 else { return }
        game.repairTool(spec.id)
    }

    /// 0...5 dots from raw power, on a log-like scale.
    static func pips(_ power: Double) -> Int {
        let steps: [Double] = [0.15, 0.8, 3, 9, 25]
        return steps.filter { power >= $0 }.count
    }

    static func icon(_ id: String) -> String {
        switch id {
        case "hands": return "hand.raised.fill"
        case "brush": return "paintbrush.fill"
        case "trowel": return "triangle.fill"
        case "scoop": return "tray.fill"
        case "handpick": return "hammer.fill"
        case "finekit": return "eyedropper.halffull"
        case "turiya": return "rectangle.portrait.bottomhalf.filled"
        case "crowbar": return "wrench.adjustable.fill"
        case "pickaxe": return "hammer.circle.fill"
        default: return "wrench.and.screwdriver.fill"
        }
    }

    /// One plain sentence describing what the tool is for.
    static func summary(_ spec: ToolSpec, level: Int) -> String {
        let powers = Material.allCases.map { ($0, Balance.toolPower(spec, level: level, material: $0)) }.filter { $0.1 > 0 }
        guard let best = powers.max(by: { $0.1 < $1.1 }) else { return "" }
        let strong = powers.filter { pips($0.1) >= max(1, pips(best.1) - 1) }.map { $0.0.displayName.lowercased() }
        let useless = Material.allCases.filter { m in pips(Balance.toolPower(spec, level: level, material: m)) == 0 }
            .map { $0.displayName.lowercased() }
        var s = "Best on " + strong.prefix(3).joined(separator: ", ") + "."
        if !useless.isEmpty { s += " Barely touches " + useless.prefix(3).joined(separator: ", ") + "." }
        return s
    }
}

private struct ToolCard: View {
    let spec: ToolSpec
    let focused: Bool
    @State private var app = AppModel.shared

    var body: some View {
        let game = app.game
        let owned = game.state.tools[spec.id]
        let level = owned?.level ?? 0
        let gentle = spec.fineness >= 0.65
        let selected = game.state.selectedToolID == spec.id

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: TentToolActions.icon(spec.id))
                    .font(.system(size: 22, weight: .bold))
                    .frame(width: 42, height: 42)
                    .background(Circle().fill(owned != nil ? Theme.gold.opacity(0.85) : Theme.ink.opacity(0.12)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(spec.name).font(Theme.title(16)).lineLimit(1)
                    HStack(spacing: 6) {
                        if owned != nil {
                            Text("Level \(level)").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                        } else {
                            Text("Not owned").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                        }
                        if selected { Text("In hand").font(Theme.label(10)).padding(.horizontal, 5)
                            .background(Capsule().fill(Theme.turquoise.opacity(0.3))) }
                    }
                }
                Spacer(minLength: 0)
            }

            Text(spec.blurb).font(Theme.body(12)).foregroundStyle(Theme.ink.opacity(0.85))
                .fixedSize(horizontal: false, vertical: true)

            Label(gentle ? "Gentle: safe on finds" : "Rough: damages finds it strikes",
                  systemImage: gentle ? "leaf.fill" : "exclamationmark.triangle.fill")
                .font(Theme.label(11))
                .foregroundStyle(gentle ? Theme.good : Theme.carnelian)

            // Strength per material.
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Material.allCases, id: \.self) { m in
                    let n = TentToolActions.pips(Balance.toolPower(spec, level: level, material: m))
                    HStack(spacing: 6) {
                        Text(m.displayName).font(Theme.label(10)).foregroundStyle(Theme.ink.opacity(n == 0 ? 0.35 : 0.8))
                            .frame(width: 96, alignment: .leading)
                        TentPips(filled: n, total: 5, color: Theme.lapis, size: 6)
                    }
                }
            }
            Text(TentToolActions.summary(spec, level: level)).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)

            if let owned, spec.maxDurability > 0 {
                let frac = game.durabilityFraction(spec.id)
                HStack(spacing: 6) {
                    Text("Wear").font(Theme.label(10)).frame(width: 34, alignment: .leading)
                    MeterBar(value: frac, color: frac < 0.25 ? Theme.carnelian : (frac < 0.5 ? Theme.gold : Theme.good), height: 7)
                    Text("\(Int(owned.durability.rounded()))/\(Int(game.maxDurability(spec).rounded()))")
                        .font(Theme.number(10)).foregroundStyle(Theme.inkSoft)
                }
            } else if owned != nil {
                Text("Never wears out").font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
            }

            Spacer(minLength: 0)
            actions(owned: owned)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 330, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(owned != nil ? Theme.sand.opacity(0.55) : Theme.papyrusDark.opacity(0.35)))
        .focusRing(focused)
    }

    @ViewBuilder
    private func actions(owned: OwnedTool?) -> some View {
        let game = app.game
        let cash = game.state.cash
        HStack(spacing: 8) {
            if owned == nil {
                let cost = spec.baseCost
                Button("Buy  \(Format.cash(cost))") { game.buyTool(spec.id) }
                    .buttonStyle(GameButtonStyle(kind: cash >= cost ? .primary : .disabled, compact: true))
            } else {
                let cost = game.toolUpgradeCost(spec.id)
                Button("Upgrade +12%  \(Format.cash(cost))") { game.upgradeTool(spec.id) }
                    .buttonStyle(GameButtonStyle(kind: cash >= cost ? .primary : .disabled, compact: true))
                    .help("Raises the tool's power on every material by 12%.")
                let repair = game.repairCost(spec.id)
                if repair > 0 {
                    Button("Repair  \(Format.cash(repair))") { game.repairTool(spec.id) }
                        .buttonStyle(GameButtonStyle(kind: cash >= repair ? .secondary : .disabled, compact: true))
                }
            }
        }
    }
}
