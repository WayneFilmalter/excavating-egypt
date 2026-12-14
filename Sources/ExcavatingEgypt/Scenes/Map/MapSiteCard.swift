import SwiftUI
import GameCore

/// Everything about the chosen site: what it is, whether you can dig there, and what it takes to get a permit.
struct MapSiteCard: View {
    let site: SiteSpec
    let state: MapPinState
    @Bindable var model: MapModel
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared

    var body: some View {
        let g = app.game
        let unlocked = g.isUnlocked(site.id)
        let isHere = g.state.currentSiteID == site.id
        VStack(alignment: .leading, spacing: 10) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        details.id(0)
                        if !site.intro.isEmpty { block("About the site", site.intro).id(1) }
                        facts(unlocked: unlocked).id(2)
                        status(g, unlocked: unlocked).id(3)
                    }
                    .padding(.trailing, 4)
                }
                .onChange(of: model.cardRow) { _, r in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(r, anchor: .top) }
                }
                .onChange(of: site.id) { _, _ in proxy.scrollTo(0, anchor: .top) }
            }
            Divider()
            actions(g, unlocked: unlocked, isHere: isHere)
        }
        .padding(14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.papyrus)
        .overlay(alignment: .leading) { Rectangle().fill(Theme.gold.opacity(0.7)).frame(width: 3) }
        .foregroundStyle(Theme.ink)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Site \(site.index + 1) of \(Content.sites.count)").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Spacer()
                Text(state.title)
                    .font(Theme.label(11))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color(hex: state.hex).opacity(state == .locked ? 0.35 : 0.9)))
                    .foregroundStyle(state == .locked ? Theme.ink : .white)
            }
            HStack(spacing: 6) {
                Button { model.select(site.index - 1) } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                    .disabled(site.index == 0)
                Text(site.name).font(Theme.title(24)).lineLimit(2).minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                Button { model.select(site.index + 1) } label: { Image(systemName: "chevron.right") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                    .disabled(site.index >= Content.sites.count - 1)
            }
            if let ancient = site.ancientName, !ancient.isEmpty {
                Text(ancient).font(Theme.body(13).italic()).foregroundStyle(Theme.inkSoft)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 4) {
            row("mappin.and.ellipse", "Where", site.modernLocation)
            row("hourglass", "Era", site.era)
            row("location.north.line", "Position", String(format: "%.2f°N  %.2f°E", site.latitude, site.longitude))
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.papyrusDark.opacity(0.5)))
    }

    @ViewBuilder
    private func row(_ icon: String, _ k: String, _ v: String) -> some View {
        if !v.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: icon).foregroundStyle(Theme.lapis).frame(width: 18)
                Text(k).font(Theme.label(11)).foregroundStyle(Theme.inkSoft).frame(width: 60, alignment: .leading)
                Text(v).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func block(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased()).font(Theme.label(11)).foregroundStyle(Theme.lapis)
            Text(text).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func facts(unlocked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("FACTS").font(Theme.label(11)).foregroundStyle(Theme.lapis)
            if !unlocked {
                Label("Facts are revealed once you hold the permit.", systemImage: "lock.fill")
                    .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
            } else if site.facts.isEmpty {
                Text("No notes yet.").font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
            } else {
                ForEach(Array(site.facts.enumerated()), id: \.offset) { _, f in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Circle().fill(Theme.gold).frame(width: 6, height: 6)
                        Text(f).font(Theme.body(12)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func status(_ g: Game, unlocked: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if g.isCompleted(site.id) {
                Label("Headline find recovered" + (Content.headline(ofSite: site.id).map { ": \($0.name)" } ?? ""),
                      systemImage: "star.fill")
                    .font(Theme.label(12)).foregroundStyle(Theme.good)
            } else if unlocked {
                Label("Headline find not yet recovered. It lies in the first trench.", systemImage: "star")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            if !unlocked { permit(g) }
        }
    }

    private func permit(_ g: Game) -> some View {
        let cost = g.unlockCost(site)
        let need = g.knowledgeRequired(site)
        let have = g.state.knowledge
        let blocker = g.unlockBlocker(site)
        return VStack(alignment: .leading, spacing: 6) {
            Text("DIG PERMIT").font(Theme.label(11)).foregroundStyle(Theme.lapis)
            HStack {
                Image(systemName: "banknote.fill").foregroundStyle(Theme.gold)
                Text("Cost").font(Theme.label(12))
                Spacer()
                Text(Format.cash(cost)).font(Theme.number(13))
                    .foregroundStyle(g.state.cash >= cost ? Theme.good : Theme.carnelian)
            }
            HStack {
                Image(systemName: "book.fill").foregroundStyle(Theme.turquoise)
                Text("Knowledge").font(Theme.label(12))
                Spacer()
                Text("\(have) / \(need)").font(Theme.number(13))
                    .foregroundStyle(have >= need ? Theme.good : Theme.carnelian)
            }
            MeterBar(value: need == 0 ? 1 : Double(have) / Double(need), color: Theme.turquoise, height: 6)
            if let blocker {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Theme.carnelian)
                    Text(MapModel.blockerText(blocker, site: site, game: g))
                        .font(Theme.body(12)).fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Label("You can buy this permit now.", systemImage: "checkmark.seal.fill")
                    .font(Theme.label(12)).foregroundStyle(Theme.good)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).strokeBorder(Theme.gold.opacity(0.7), lineWidth: 1.5))
    }

    private func actions(_ g: Game, unlocked: Bool, isHere: Bool) -> some View {
        let pad = input.usingController
        return HStack(spacing: 8) {
            if !unlocked {
                let canBuy = g.unlockBlocker(site) == nil
                Button { model.buyPermit() } label: {
                    Label("Buy permit  " + Format.cash(g.unlockCost(site)), systemImage: "doc.text.fill")
                }
                .buttonStyle(GameButtonStyle(kind: canBuy ? .primary : .disabled))
                KeyHint(pad ? "A" : "Space", "")
            } else if isHere {
                Button { model.travel() } label: { Label("Back to the dig", systemImage: "hammer.fill") }
                    .buttonStyle(GameButtonStyle(kind: .primary))
                KeyHint(pad ? "A" : "Space", "")
            } else {
                Button { model.travel() } label: { Label("Travel here", systemImage: "airplane") }
                    .buttonStyle(GameButtonStyle(kind: .primary))
                KeyHint(pad ? "A" : "Space", "")
            }
            Spacer()
        }
    }
}
