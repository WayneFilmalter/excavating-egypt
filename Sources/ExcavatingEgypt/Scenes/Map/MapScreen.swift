import SwiftUI
import GameCore

/// The expedition map: a 3D relief of Egypt with a flag for every site, and a card for the chosen one.
struct MapScreen: View {
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared
    @State private var model = MapModel()

    var body: some View {
        let game = app.game
        let states = MapPinState.all(for: game)
        let sites = Content.sites
        let completed = sites.filter { game.isCompleted($0.id) }.count
        HStack(spacing: 0) {
            ZStack {
                MapSceneView(controller: model.board, states: states, selected: model.selected,
                             names: sites.map(\.name), paused: app.isPaused)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        progress(completed: completed, total: sites.count)
                        Spacer()
                        legend
                    }
                    Spacer()
                    hints
                }
                .padding(14)

                if game.campaignComplete && !model.congratsDismissed {
                    MapCongratsCard(total: sites.count) { model.dismissCongrats() }
                }
            }
            .clipped()

            if sites.indices.contains(model.selected) {
                MapSiteCard(site: sites[model.selected], state: states[model.selected], model: model)
                    .frame(width: 390)
            }
        }
        .inputHandler("map") { model.handle($0) }
        .onAppear { model.selectCurrent() }
    }

    private func progress(completed: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: "map.fill").foregroundStyle(Theme.lapis)
                Text("Campaign").font(Theme.label(13))
                Spacer(minLength: 12)
                Text("\(completed) of \(total) sites completed").font(Theme.number(13))
            }
            MeterBar(value: Double(completed) / Double(max(1, total)), color: Theme.gold, height: 8)
        }
        .frame(width: 300)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.papyrus.opacity(0.94)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1.5))
        .foregroundStyle(Theme.ink)
    }

    private var legend: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach([MapPinState.current, .completed, .unlocked, .next, .locked], id: \.title) { s in
                HStack(spacing: 6) {
                    if s == .locked {
                        Text("?").font(Theme.label(11)).frame(width: 12, height: 12)
                            .background(Circle().fill(Color(hex: s.hex).opacity(0.4)))
                    } else {
                        RoundedRectangle(cornerRadius: 2).fill(Color(hex: s.hex)).frame(width: 14, height: 10)
                    }
                    Text(s.title).font(Theme.label(11))
                }
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.papyrus.opacity(0.9)))
        .foregroundStyle(Theme.ink)
    }

    private var hints: some View {
        let pad = input.usingController
        _ = model.overviewTick
        return HStack(spacing: 12) {
            KeyHint(pad ? "◀ ▶" : "← →", "Sites")
            KeyHint(pad ? "A" : "Space", "Permit / Travel")
            KeyHint(pad ? "LB" : "Q", "Here")
            KeyHint(pad ? "RB" : "R", "Next permit")
            KeyHint(pad ? "Y" : "T", model.board.isOverview ? "Close up" : "Whole map")
            KeyHint(pad ? "R-stick" : "Drag", "Pan")
            KeyHint(pad ? "R3 / L3" : "Scroll  = -", "Zoom")
            KeyHint(pad ? "B" : "Esc", "To the dig")
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(Theme.papyrus.opacity(0.88)))
        .fixedSize()
    }
}

// MARK: - Model

@Observable
final class MapModel {
    var selected = -1
    var congratsDismissed = false
    var cardRow = 0
    /// Bumped to make SwiftUI re-read the board's overview flag.
    var overviewTick = 0

    @ObservationIgnored let board = MapBoardController.shared

    init() {
        board.onPick = { [weak self] i in self?.select(i) }
    }

    private var game: Game { AppModel.shared.game }
    static let cardRows = 4

    func selectCurrent() {
        if let s = Content.site(game.state.currentSiteID) { selected = s.index } else { selected = 0 }
    }

    func select(_ i: Int) {
        guard Content.sites.indices.contains(i), i != selected else { return }
        selected = i
        cardRow = 0
        AudioDirector.shared.play(.uiMove)
    }

    func dismissCongrats() {
        congratsDismissed = true
        AudioDirector.shared.play(.uiBack)
    }

    var selectedSite: SiteSpec? { Content.site(index: selected) }

    func buyPermit() {
        guard let s = selectedSite else { return }
        if game.unlockBlocker(s) == nil {
            game.unlock(s)
        } else {
            AudioDirector.shared.play(.error)
            if let b = game.unlockBlocker(s) { AppModel.shared.showToast(Self.blockerText(b, site: s, game: game)) }
        }
    }

    func travel() {
        guard let s = selectedSite, game.isUnlocked(s.id) else { return }
        if s.id != game.state.currentSiteID { game.travel(to: s.id) }
        AppModel.shared.go(.dig)
    }

    /// Confirm does the obvious next thing for the chosen site.
    func primaryAction() {
        guard let s = selectedSite else { return }
        if game.isUnlocked(s.id) { travel() } else { buyPermit() }
    }

    static func blockerText(_ b: UnlockBlocker, site: SiteSpec, game: Game) -> String {
        switch b {
        case .alreadyUnlocked:
            return "You already hold this permit."
        case .previousSiteUnfinished(let name):
            return "Finish \(name) first: recover its headline find."
        case .needKnowledge(let have, let need):
            return "You need \(need - have) more Knowledge (\(have) of \(need)). Earn it at the workbench and in the scribe school in the tent."
        case .needCash(let have, let need):
            return "You need \(Format.cash(need - have)) more cash (\(Format.cash(have)) of \(Format.cash(need)))."
        }
    }

    func handle(_ action: InputAction) -> Bool {
        if game.campaignComplete && !congratsDismissed {
            if action == .confirm || action == .back { dismissCongrats(); return true }
        }
        let n = Content.sites.count
        switch action {
        case .left, .right:
            guard n > 0 else { return true }
            let step = action == .right ? 1 : -1
            select(((selected < 0 ? 0 : selected) + step + n) % n)
            return true
        case .up, .down:
            cardRow = max(0, min(Self.cardRows - 1, cardRow + (action == .down ? 1 : -1)))
            return true
        case .confirm:
            primaryAction()
            return true
        case .secondary:
            buyPermit()
            return true
        case .toolPrev:
            selectCurrent()
            AudioDirector.shared.play(.uiMove)
            return true
        case .toolNext:
            if let next = Content.sites.first(where: { !game.isUnlocked($0.id) }) { select(next.index) }
            return true
        case .tertiary:
            board.toggleOverview()
            overviewTick += 1
            AudioDirector.shared.play(.uiMove)
            return true
        case .zoomIn:
            board.zoom(by: 0.3, animated: true)
            overviewTick += 1
            return true
        case .zoomOut:
            board.zoom(by: -0.3, animated: true)
            overviewTick += 1
            return true
        case .back:
            AppModel.shared.go(.dig)
            return true
        default:
            return false
        }
    }
}

// MARK: - Congratulations

struct MapCongratsCard: View {
    let total: Int
    let dismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 12) {
                GlyphText("𓋹𓂀𓋹", size: 44, color: Theme.gold)
                Text("The campaign is complete!").font(Theme.title(26))
                Text("All \(total) headline finds have been recovered, from \(Content.sites.first?.name ?? "the first site") to \(Content.sites.last?.name ?? "the last"). Your museum now tells the story of thousands of years of Egypt.")
                    .font(Theme.body(14)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text("Keep digging new trenches at any site to fill the galleries.")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                Button("Wonderful", action: dismiss).buttonStyle(GameButtonStyle())
            }
            .panel(padding: 26)
            .frame(maxWidth: 480)
        }
    }
}
