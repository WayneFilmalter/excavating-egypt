import SwiftUI
import GameCore

/// Curator's side panel: overview, storeroom, museum upgrades and the study collection.
struct MuseumPanel: View {
    @Bindable var model: MuseumModel
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared

    var body: some View {
        VStack(spacing: 10) {
            tabs
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        switch model.section {
                        case .overview: overview
                        case .storeroom: storeroom
                        case .upgrades: upgrades
                        case .study: study
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.bottom, 12)
                }
                .onChange(of: model.row) { _, r in
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(r, anchor: .center) }
                }
            }
        }
        .padding(12)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.papyrus)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.gold.opacity(0.7)).frame(width: 3) }
        .foregroundStyle(Theme.ink)
    }

    // MARK: Tabs

    private var tabs: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(MuseumSection.allCases, id: \.self) { s in
                    Button {
                        model.setSection(s)
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: s.icon)
                            Text(s.title).font(Theme.label(10))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(GameButtonStyle(kind: model.section == s ? .primary : .secondary, compact: true))
                }
            }
            HStack {
                KeyHint(input.usingController ? "LB" : "Q", "")
                Spacer()
                Text(model.section.title).font(Theme.title(18))
                Spacer()
                KeyHint(input.usingController ? "RB" : "R", "")
            }
        }
    }

    private func isFocused(_ i: Int) -> Bool { model.area == .panel && model.row == i }

    // MARK: Overview

    private var overview: some View {
        let g = app.game
        let offlineHours = g.offlineCapSeconds / 3600
        return VStack(alignment: .leading, spacing: 10) {
            statRow("building.columns.fill", "On display", "\(g.exhibits.count) of \(g.museumCapacity)")
            MeterBar(value: Double(g.exhibits.count) / Double(max(1, g.museumCapacity)), color: Theme.gold, height: 10)
            statRow("figure.walk", "Visitors", "\(Format.number(g.visitorsPerMinute)) per minute")
            statRow("banknote.fill", "Ticket income", Format.cash(g.museumIncomePerSecond) + " / s")
            statRow("sparkles", "Total multiplier", "×" + String(format: "%.2f", g.museumMultiplier))
            statRow("moon.stars.fill", "While you are away",
                    String(format: offlineHours == offlineHours.rounded() ? "%.0f hours" : "%.1f hours", offlineHours)
                    + " at \(Int(Balance.offlineEfficiency * 100))%")
            Divider()
            if g.exhibits.isEmpty {
                note("The hall is bare. Lift artifacts at the dig, then use the Storeroom tab to put them on display. Every exhibit brings visitors and ticket income.")
            } else {
                note("Income is a share of the value of what is on show. Cleaning, restoring, deciphering and cataloguing in the tent raise an artifact's value.")
            }
            if !g.storeroom.isEmpty && g.museumHasSpace {
                Button("\(g.storeroom.count) in the storeroom: show them") { model.setSection(.storeroom) }
                    .buttonStyle(GameButtonStyle(kind: .primary, compact: true))
            }
        }
    }

    private func statRow(_ icon: String, _ title: String, _ value: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(Theme.lapis).frame(width: 22)
            Text(title).font(Theme.label(13))
            Spacer()
            Text(value).font(Theme.number(14))
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(Theme.body(12)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Storeroom

    private var storeroom: some View {
        let g = app.game
        let items = model.storeroomItems()
        return VStack(alignment: .leading, spacing: 8) {
            if items.isEmpty {
                note("Nothing in the storeroom. Everything you have lifted is on display, or you have not lifted anything yet.")
            } else {
                note(g.museumHasSpace
                     ? "\(g.museumCapacity - g.exhibits.count) empty plinth(s). Put the most valuable pieces on show."
                     : "Every plinth is taken. Buy a New Gallery under Upgrades, or move an exhibit back here.")
            }
            ForEach(Array(items.enumerated()), id: \.element.id) { i, inst in
                storeroomRow(inst, focused: isFocused(i)).id(i)
            }
        }
    }

    private func storeroomRow(_ inst: ArtifactInstance, focused: Bool) -> some View {
        let g = app.game
        let spec = Content.artifact(inst.specID)
        let todo = WorkbenchAction.allCases.filter { inst.quality($0) == nil }
        let earn = g.value(of: inst) * Balance.museumRate * g.museumMultiplier
        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(spec?.name ?? "Unknown find").font(Theme.label(14))
                if spec?.isHeadline == true {
                    Image(systemName: "star.fill").font(.system(size: 10)).foregroundStyle(Theme.gold)
                }
                Spacer()
                Text(Format.cash(g.value(of: inst))).font(Theme.number(13))
            }
            HStack(spacing: 8) {
                Text("Condition \(Int(inst.condition * 100))%").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Text("Would earn \(Format.cash(earn))/s").font(Theme.label(11)).foregroundStyle(Theme.good)
            }
            if !todo.isEmpty {
                Text("Still to do in the tent: " + todo.map(\.title).joined(separator: ", "))
                    .font(Theme.label(11)).foregroundStyle(Theme.carnelian)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Fully processed").font(Theme.label(11)).foregroundStyle(Theme.good)
            }
            Button("Put on display") { model.display(inst.id) }
                .buttonStyle(GameButtonStyle(kind: g.museumHasSpace ? .primary : .disabled, compact: true))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.papyrusDark.opacity(focused ? 0.8 : 0.45)))
        .focusRing(focused)
    }

    // MARK: Upgrades

    private var upgrades: some View {
        let ups = model.museumUpgrades()
        return VStack(alignment: .leading, spacing: 8) {
            if ups.isEmpty { note("Museum upgrades appear as your expedition reaches new sites.") }
            ForEach(Array(ups.enumerated()), id: \.element.id) { i, u in
                upgradeRow(u, focused: isFocused(i)).id(i)
            }
        }
    }

    private func upgradeRow(_ u: UpgradeSpec, focused: Bool) -> some View {
        let g = app.game
        let level = g.state.upgradeLevel(u.id)
        let maxed = g.isMaxed(u.id)
        let cost = g.upgradeCost(u.id)
        let afford = g.state.cash >= cost
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(u.name).font(Theme.label(14))
                Spacer()
                Text("Lv \(level)/\(u.maxLevel)").font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
            }
            Text(u.blurb).font(Theme.body(11)).foregroundStyle(Theme.inkSoft).fixedSize(horizontal: false, vertical: true)
            Text(u.effect).font(Theme.label(11)).foregroundStyle(Theme.lapis).fixedSize(horizontal: false, vertical: true)
            MeterBar(value: Double(level) / Double(max(1, u.maxLevel)), color: Theme.turquoise, height: 5)
            HStack {
                Spacer()
                Button(maxed ? "Maxed" : "Buy  " + Format.cash(cost)) { model.buy(u) }
                    .buttonStyle(GameButtonStyle(kind: maxed || !afford ? .disabled : .primary, compact: true))
                    .disabled(maxed)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.papyrusDark.opacity(focused ? 0.8 : 0.45)))
        .focusRing(focused)
    }

    // MARK: Study collection

    private var study: some View {
        let counts = app.game.state.minorFindCounts
        let all = Content.minorFinds
        let found = all.filter { (counts[$0.id] ?? 0) > 0 }.count
        return VStack(alignment: .leading, spacing: 8) {
            note("Small finds from every dig: \(found) of \(all.count) kinds collected. Each kind adds +0.5% to ticket income. One of each stands in the cabinet in the hall.")
            ForEach(Array(all.enumerated()), id: \.element.id) { i, f in
                let n = counts[f.id] ?? 0
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        Circle().fill(n > 0 ? Color(hex: f.colorHex) : Theme.ink.opacity(0.15)).frame(width: 26, height: 26)
                        if n == 0 { Text("?").font(Theme.label(14)).foregroundStyle(Theme.inkSoft) }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(n > 0 ? f.name : "?").font(Theme.label(13))
                            Spacer()
                            if n > 0 { Text("×\(n)").font(Theme.number(12)) }
                        }
                        if n > 0 {
                            Text(f.blurb).font(Theme.body(11)).foregroundStyle(Theme.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            Text("Not found yet. Keep digging.").font(Theme.body(11)).foregroundStyle(Theme.inkSoft.opacity(0.7))
                        }
                    }
                }
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrusDark.opacity(isFocused(i) ? 0.8 : 0.35)))
                .focusRing(isFocused(i), radius: 10)
                .id(i)
            }
        }
    }
}
