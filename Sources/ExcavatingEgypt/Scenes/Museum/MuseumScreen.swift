import SwiftUI
import GameCore

/// The museum: a 3D hall on the left, the curator's panel on the right.
struct MuseumScreen: View {
    @State private var app = AppModel.shared
    @State private var input = InputRouter.shared
    @State private var model = MuseumModel()

    var body: some View {
        let game = app.game
        let hall = MuseumHallState.from(game)
        HStack(spacing: 0) {
            ZStack {
                MuseumSceneView(controller: model.hall, hall: hall, visitorsPerMinute: game.visitorsPerMinute,
                                paused: app.isPaused, focused: model.focused)

                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        hallBadge(game)
                        Spacer()
                    }
                    Spacer()
                    if let id = model.focused, !model.labelOpen, let inst = game.instance(id), let spec = Content.artifact(inst.specID) {
                        focusChip(spec.name)
                    }
                    hints
                }
                .padding(14)

                if model.labelOpen, let id = model.focused, let inst = game.instance(id), inst.inMuseum {
                    HStack {
                        MuseumLabelCard(instance: inst, model: model)
                            .frame(width: 430)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                        Spacer()
                    }
                    .padding(.leading, 14).padding(.vertical, 60)
                }
            }
            .animation(.easeOut(duration: 0.2), value: model.labelOpen)
            .clipped()

            MuseumPanel(model: model)
                .frame(width: 370)
        }
        .inputHandler("museum") { model.handle($0) }
        .onChange(of: hall.exhibits.map(\.id)) { _, ids in
            if let f = model.focused, !ids.contains(f) {
                model.focused = nil
                model.labelOpen = false
            }
        }
    }

    private func hallBadge(_ game: Game) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "building.columns.fill").foregroundStyle(Theme.gold)
            VStack(alignment: .leading, spacing: 1) {
                Text(game.exhibits.isEmpty ? "The museum is empty" : "Your Museum")
                    .font(Theme.label(14))
                Text("\(game.exhibits.count) of \(game.museumCapacity) plinths filled  ·  \(Int(game.visitorsPerMinute.rounded())) visitors/min")
                    .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(Theme.papyrus.opacity(0.92)))
        .overlay(Capsule().strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1.5))
        .foregroundStyle(Theme.ink)
    }

    private func focusChip(_ name: String) -> some View {
        HStack(spacing: 10) {
            Text(name).font(Theme.label(15))
            KeyHint(input.usingController ? "A" : "Space", "Read label")
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Capsule().fill(Theme.papyrus.opacity(0.95)))
        .overlay(Capsule().strokeBorder(Theme.turquoise, lineWidth: 2))
        .foregroundStyle(Theme.ink)
        .padding(.bottom, 8)
    }

    private var hints: some View {
        let pad = input.usingController
        return HStack(spacing: 12) {
            KeyHint(pad ? "◀ ▶" : "← →", "Exhibits")
            KeyHint(pad ? "▲ ▼" : "↑ ↓", model.labelOpen ? "Scroll label" : "List")
            KeyHint(pad ? "A" : "Space", "Select")
            if model.labelOpen { KeyHint(pad ? "X" : "E", "To storeroom") }
            KeyHint(pad ? "B" : "Esc", model.labelOpen || model.focused != nil ? "Back" : "To the dig")
            KeyHint(pad ? "LB RB" : "Q R", "Panel")
            KeyHint(pad ? "R-stick" : "Right-drag", "Orbit")
            KeyHint(pad ? "R3 / L3" : "Scroll  = -", "Zoom")
            KeyHint(pad ? "Y" : "T", "Whole hall")
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(Theme.papyrus.opacity(0.88)))
        .fixedSize()
    }
}

// MARK: - Model

enum MuseumSection: Int, CaseIterable {
    case overview, storeroom, upgrades, study

    var title: String {
        switch self {
        case .overview: return "Overview"
        case .storeroom: return "Storeroom"
        case .upgrades: return "Upgrades"
        case .study: return "Study"
        }
    }
    var icon: String {
        switch self {
        case .overview: return "chart.bar.fill"
        case .storeroom: return "shippingbox.fill"
        case .upgrades: return "hammer.fill"
        case .study: return "magnifyingglass"
        }
    }
}

/// UI state of the museum screen and its controller/keyboard handling.
@Observable
final class MuseumModel {
    enum Area { case hall, panel }

    var section: MuseumSection = .overview
    var row = 0
    var area: Area = .panel
    var focused: UUID?
    var labelOpen = false
    var labelRow = 0

    @ObservationIgnored let hall = MuseumHallController.shared

    init() {
        hall.onPick = { [weak self] id in self?.pick(id) }
    }

    private var game: Game { AppModel.shared.game }

    // MARK: Section contents

    func storeroomItems() -> [ArtifactInstance] { game.storeroom.reversed() }
    func museumUpgrades() -> [UpgradeSpec] { game.shopUpgrades.filter { $0.category == .museum } }

    func rowCount(_ s: MuseumSection) -> Int {
        switch s {
        case .overview: return 0
        case .storeroom: return storeroomItems().count
        case .upgrades: return museumUpgrades().count
        case .study: return Content.minorFinds.count
        }
    }

    static let labelRows = 5

    // MARK: Actions

    func pick(_ id: UUID?) {
        if let id {
            if focused != id { AudioDirector.shared.play(.uiSelect) }
            focused = id
            labelOpen = true
            labelRow = 0
            area = .hall
        } else if focused != nil {
            focused = nil
            labelOpen = false
            AudioDirector.shared.play(.uiBack)
        }
    }

    func setSection(_ s: MuseumSection) {
        guard s != section else { return }
        section = s
        row = 0
        area = .panel
        AudioDirector.shared.play(.uiMove)
    }

    func browseExhibits(_ step: Int) {
        let ids = hall.exhibitOrder
        guard !ids.isEmpty else { return }
        area = .hall
        labelRow = 0
        if let f = focused, let i = ids.firstIndex(of: f) {
            focused = ids[(i + step + ids.count) % ids.count]
        } else {
            focused = step > 0 ? ids[0] : ids[ids.count - 1]
        }
        AudioDirector.shared.play(.uiMove)
    }

    func display(_ id: UUID) {
        guard game.museumHasSpace else {
            AudioDirector.shared.play(.error)
            AppModel.shared.showToast("Every plinth is taken. Buy a New Gallery, or move something to the storeroom.")
            return
        }
        if game.placeInMuseum(id) {
            focused = id
            labelOpen = false
            row = min(row, max(0, rowCount(.storeroom) - 1))
        }
    }

    func moveToStoreroom(_ id: UUID) {
        game.removeFromMuseum(id)
        AudioDirector.shared.play(.uiBack)
        labelOpen = false
        focused = nil
    }

    func buy(_ spec: UpgradeSpec) {
        guard !game.isMaxed(spec.id) else { AudioDirector.shared.play(.error); return }
        game.buyUpgrade(spec.id)
    }

    private func activateRow() {
        switch section {
        case .overview:
            break
        case .storeroom:
            let items = storeroomItems()
            if items.indices.contains(row) { display(items[row].id) }
        case .upgrades:
            let ups = museumUpgrades()
            if ups.indices.contains(row) { buy(ups[row]) }
        case .study:
            break
        }
    }

    // MARK: Input

    func handle(_ action: InputAction) -> Bool {
        switch action {
        case .toolPrev, .toolNext:
            let all = MuseumSection.allCases
            let step = action == .toolNext ? 1 : -1
            setSection(all[(section.rawValue + step + all.count) % all.count])
            return true
        case .left, .right:
            browseExhibits(action == .right ? 1 : -1)
            return true
        case .up, .down:
            let step = action == .down ? 1 : -1
            if labelOpen {
                labelRow = max(0, min(Self.labelRows - 1, labelRow + step))
            } else {
                area = .panel
                let n = rowCount(section)
                guard n > 0 else { return true }
                row = (row + step + n) % n
                AudioDirector.shared.play(.uiMove)
            }
            return true
        case .confirm:
            if labelOpen { return true }
            if area == .hall, focused != nil {
                labelOpen = true
                labelRow = 0
                AudioDirector.shared.play(.uiSelect)
            } else {
                activateRow()
            }
            return true
        case .secondary:
            if labelOpen, let f = focused { moveToStoreroom(f) }
            return true
        case .tertiary:
            focused = nil
            labelOpen = false
            hall.overview()
            AudioDirector.shared.play(.uiMove)
            return true
        case .zoomIn:
            hall.zoom(by: 0.3)
            return true
        case .zoomOut:
            hall.zoom(by: -0.3)
            return true
        case .back:
            if labelOpen {
                labelOpen = false
                AudioDirector.shared.play(.uiBack)
            } else if focused != nil {
                focused = nil
                AudioDirector.shared.play(.uiBack)
            } else {
                AppModel.shared.go(.dig)
            }
            return true
        default:
            return false
        }
    }
}
