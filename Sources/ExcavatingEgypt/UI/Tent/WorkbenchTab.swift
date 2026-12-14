import SwiftUI
import GameCore

/// The player's finds: pick one, turn it over in 3D, and clean, restore, decipher and catalogue it.
struct WorkbenchTab: View {
    @State private var app = AppModel.shared
    @State private var listFocus = MenuFocus()
    @State private var actionFocus = MenuFocus(count: 5)
    @State private var inActions = false

    /// Newest first.
    private var finds: [ArtifactInstance] { Array(app.game.state.artifacts.reversed()) }

    var body: some View {
        let list = finds
        VStack(spacing: 10) {
            HStack {
                Text("Workbench").font(Theme.title(24))
                Spacer()
                Text("Each task raises a find's value and pays a grant. Redo a task to beat your best.")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            if list.isEmpty {
                TentEmptyNote(icon: "archivebox", title: "No finds yet",
                              text: "Lift artifacts out of the trench at the dig and they come here to be cleaned, restored, read and recorded.")
            } else {
                HStack(alignment: .top, spacing: 14) {
                    findList(list).frame(width: 340)
                    if let inst = list[tentSafe: listFocus.index] {
                        FindDetail(inst: inst, focusedAction: inActions ? actionFocus.index : nil) { i in
                            actionFocus.index = i
                            inActions = true
                            activate(i, inst: inst)
                        }
                    }
                }
            }
            TentHintBar(inActions
                        ? [(.move, "Choose task"), (.confirm, "Start"), (.rightStick, "Turn find"), (.back, "Back to list")]
                        : [(.move, "Choose find"), (.confirm, "Work on it"), (.rightStick, "Turn find"), (.tabs, "Tabs"), (.back, "Back to dig")])
        }
        .panel(padding: 18)
        .onAppear { listFocus.count = list.count }
        .onChange(of: list.count) { _, n in listFocus.count = n }
        .tentLayer("tent.workbench", depth: 1) { action in handle(action) }
    }

    private func findList(_ list: [ArtifactInstance]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { i, inst in
                        FindRow(inst: inst, focused: listFocus.index == i && !inActions, selected: listFocus.index == i)
                            .id(i)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if listFocus.index != i { AudioDirector.shared.play(.uiMove) }
                                listFocus.index = i
                                inActions = false
                            }
                    }
                }
                .padding(4)
            }
            .onChange(of: listFocus.index) { _, i in
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(i, anchor: .center) }
            }
        }
    }

    private func handle(_ action: InputAction) -> Bool {
        let list = finds
        listFocus.count = list.count
        guard let inst = list[tentSafe: listFocus.index] else { return false }
        if inActions {
            switch action {
            case .left:
                if actionFocus.index % 2 == 0 || actionFocus.index == 4 { inActions = false; AudioDirector.shared.play(.uiBack) }
                else { actionFocus.moveGrid(dx: -1, dy: 0, columns: 2) }
                return true
            case .right: actionFocus.moveGrid(dx: 1, dy: 0, columns: 2); return true
            case .up: actionFocus.moveGrid(dx: 0, dy: -1, columns: 2); return true
            case .down: actionFocus.moveGrid(dx: 0, dy: 1, columns: 2); return true
            case .confirm: activate(actionFocus.index, inst: inst); return true
            case .back: inActions = false; AudioDirector.shared.play(.uiBack); return true
            default: return false
            }
        }
        switch action {
        case .up: listFocus.move(-1); return true
        case .down: listFocus.move(1); return true
        case .confirm, .right:
            inActions = true
            AudioDirector.shared.play(.uiSelect)
            return true
        default: return false
        }
    }

    /// 0...3 are the workbench actions, 4 is "put on display".
    private func activate(_ i: Int, inst: ArtifactInstance) {
        let game = app.game
        guard let spec = Content.artifact(inst.specID) else { AudioDirector.shared.play(.error); return }
        if i == 4 {
            if !inst.inMuseum && game.museumHasSpace { game.placeInMuseum(inst.id) } else { AudioDirector.shared.play(.error) }
            return
        }
        let action = WorkbenchAction.allCases[i]
        if action == .decipher && PuzzleFactory.inscription(for: spec) == nil {
            AudioDirector.shared.play(.error)
            return
        }
        TentModel.shared.open(.work(inst.id, action))
    }
}

private struct FindRow: View {
    let inst: ArtifactInstance
    let focused: Bool
    let selected: Bool
    @State private var app = AppModel.shared

    var body: some View {
        let spec = Content.artifact(inst.specID)
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                if spec?.isHeadline == true {
                    Image(systemName: "star.fill").foregroundStyle(Theme.gold).font(.system(size: 12))
                }
                Text(spec?.name ?? "Unknown find").font(Theme.title(15)).lineLimit(1)
                Spacer()
                if inst.inMuseum {
                    Image(systemName: "building.columns.fill").foregroundStyle(Theme.lapis).help("On display in the museum")
                }
            }
            HStack(spacing: 6) {
                ForEach(WorkbenchAction.allCases, id: \.self) { a in
                    let q = inst.quality(a)
                    HStack(spacing: 2) {
                        Image(systemName: a.tentIcon).font(.system(size: 9))
                        Text(q.map { TentWork.percent($0) } ?? "–").font(Theme.number(10))
                    }
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Capsule().fill(q == nil ? Theme.ink.opacity(0.08) : Theme.good.opacity(0.25)))
                    .foregroundStyle(q == nil ? Theme.ink.opacity(0.45) : Theme.ink)
                    .help(a.title)
                }
            }
            HStack {
                Text("Condition \(TentWork.percent(inst.condition))").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Spacer()
                Text(Format.cash(app.game.value(of: inst))).font(Theme.number(13))
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(selected ? Theme.gold.opacity(0.3) : Theme.sand.opacity(0.5)))
        .focusRing(focused, radius: 10)
    }
}

private struct FindDetail: View {
    let inst: ArtifactInstance
    let focusedAction: Int?
    let onAction: (Int) -> Void
    @State private var app = AppModel.shared

    var body: some View {
        let game = app.game
        if let spec = Content.artifact(inst.specID) {
            let canRead = PuzzleFactory.inscription(for: spec) != nil
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 14) {
                        TentArtifactViewer(spec: spec, condition: inst.condition, key: inst.id)
                            .frame(width: 260, height: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.ink.opacity(0.3), lineWidth: 1.5))
                        VStack(alignment: .leading, spacing: 6) {
                            Text(spec.name).font(Theme.title(22)).fixedSize(horizontal: false, vertical: true)
                            Text([Content.site(spec.siteID)?.name, spec.period, spec.dateText]
                                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                            if !spec.material.isEmpty {
                                Text(spec.material).font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                            }
                            HStack(spacing: 18) {
                                stat("Condition", TentWork.percent(inst.condition))
                                stat("Value", Format.cash(game.value(of: inst)))
                                stat("Tasks done", "\(WorkbenchAction.allCases.filter { inst.quality($0) != nil }.count) / 4")
                            }
                            .padding(.top, 4)
                            displayRow(game: game)
                        }
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        ForEach(Array(WorkbenchAction.allCases.enumerated()), id: \.offset) { i, a in
                            actionButton(i, a, spec: spec, enabled: a != .decipher || canRead)
                        }
                    }
                }
                .padding(4)
            }
        } else {
            TentEmptyNote(icon: "questionmark.folder", title: "Unknown find",
                          text: "This object's record is missing from the archive, so there is no work to do on it.")
        }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
            Text(value).font(Theme.number(16))
        }
    }

    @ViewBuilder
    private func displayRow(game: Game) -> some View {
        Group {
            if inst.inMuseum {
                Label("On display in the museum", systemImage: "building.columns.fill")
                    .font(Theme.label(13)).foregroundStyle(Theme.lapis)
            } else if game.museumHasSpace {
                Button { onAction(4) } label: { Label("Put on display", systemImage: "building.columns") }
                    .buttonStyle(GameButtonStyle(kind: .primary, compact: true))
            } else {
                Label("The museum is full. Buy a New Gallery at the museum to show more.", systemImage: "exclamationmark.circle")
                    .font(Theme.label(12)).foregroundStyle(Theme.carnelian)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(4)
        .focusRing(focusedAction == 4, radius: 10)
    }

    private func actionButton(_ i: Int, _ a: WorkbenchAction, spec: ArtifactSpec, enabled: Bool) -> some View {
        let q = inst.quality(a)
        return Button { onAction(i) } label: {
            HStack(spacing: 10) {
                Image(systemName: a.tentIcon)
                    .font(.system(size: 20, weight: .bold))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(q != nil ? Theme.good.opacity(0.3) : Theme.gold.opacity(0.5)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.title).font(Theme.title(15))
                    if !enabled {
                        Text("No inscription to read").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                    } else if let q {
                        Text("Best \(TentWork.percent(q)) · play again to improve").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                        MeterBar(value: q, color: Theme.good, height: 5)
                    } else {
                        Text(a.tentVerb).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                        Text("Value bonus up to +\(Int(Balance.workBonus(a) * 100))%").font(Theme.label(10)).foregroundStyle(Theme.lapis)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.sand.opacity(enabled ? 0.6 : 0.25)))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink.opacity(0.25), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.6)
        .focusRing(focusedAction == i)
    }
}
