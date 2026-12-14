import SwiftUI
import GameCore

enum TentTab: Int, CaseIterable {
    case tools, upgrades, workbench, school, journal

    var title: String {
        switch self {
        case .tools: return "Tools"
        case .upgrades: return "Upgrades"
        case .workbench: return "Workbench"
        case .school: return "Scribe School"
        case .journal: return "Journal"
        }
    }
    var icon: String {
        switch self {
        case .tools: return "hammer.fill"
        case .upgrades: return "arrow.up.circle.fill"
        case .workbench: return "wrench.and.screwdriver.fill"
        case .school: return "graduationcap.fill"
        case .journal: return "book.closed.fill"
        }
    }
}

/// Something that takes over the whole tent: a workbench mini-game or a study session.
enum TentActivity: Equatable {
    case work(UUID, WorkbenchAction)
    case drill(Int)
    case quiz(QuizTopic?)
}

/// Tent-wide UI state. Lives as long as the app so the tent reopens where you left it.
@Observable
final class TentModel {
    static let shared = TentModel()
    private init() {}

    var tab: TentTab = .tools
    var activity: TentActivity?
    /// Bumped on every tab switch so the props in the backdrop wobble.
    var nudge = 0

    func step(_ delta: Int) {
        let all = TentTab.allCases
        select(all[(tab.rawValue + delta + all.count) % all.count])
    }

    func select(_ t: TentTab) {
        guard t != tab else { return }
        tab = t
        nudge += 1
        AudioDirector.shared.play(.uiMove)
    }

    func open(_ a: TentActivity) {
        activity = a
        nudge += 1
        AudioDirector.shared.play(.uiSelect)
    }

    func close() {
        guard activity != nil else { return }
        activity = nil
        AudioDirector.shared.play(.uiBack)
    }
}

/// The expedition tent: buy and mend tools, buy upgrades, work on finds, study, read the journal.
struct TentScreen: View {
    @State private var app = AppModel.shared
    @State private var model = TentModel.shared

    var body: some View {
        ZStack {
            TentBackdrop(nudge: model.nudge)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 10) {
                tabBar
                Group {
                    switch model.tab {
                    case .tools: ToolsTab()
                    case .upgrades: UpgradesTab()
                    case .workbench: WorkbenchTab()
                    case .school: ScribeSchoolTab()
                    case .journal: JournalTab()
                    }
                }
                .frame(maxWidth: 1240, maxHeight: .infinity)
                .id(model.tab)
                .transition(.opacity)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .opacity(model.activity == nil ? 1 : 0)
            .allowsHitTesting(model.activity == nil)

            if let activity = model.activity {
                Color.black.opacity(0.45).ignoresSafeArea()
                TentActivityView(activity: activity)
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.18), value: model.tab)
        .animation(.easeOut(duration: 0.2), value: model.activity)
        .inputHandler("tent") { TentInput.shared.dispatch($0) }
        .tentLayer("tent.root", depth: 0) { action in
            guard model.activity == nil else { return false }
            switch action {
            case .toolPrev: model.step(-1); return true
            case .toolNext: model.step(1); return true
            case .back: app.go(.dig); return true
            default: return false
            }
        }
        .onDisappear { model.activity = nil }
    }

    private var tabBar: some View {
        HStack(spacing: 8) {
            TentHintKeyPill(.tabs, prefix: true)
            ForEach(TentTab.allCases, id: \.self) { t in
                Button { model.select(t) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: t.icon)
                        Text(t.title)
                        if let badge = badge(for: t) {
                            Text("\(badge)")
                                .font(Theme.label(10))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Capsule().fill(Theme.carnelian))
                                .foregroundStyle(Color.white)
                        }
                    }
                }
                .buttonStyle(GameButtonStyle(kind: model.tab == t ? .primary : .secondary))
            }
            TentHintKeyPill(.tabs, prefix: false)
        }
        .padding(8)
        .background(Capsule().fill(Theme.ink.opacity(0.55)))
    }

    /// Small counters: finds with work left to do, unread journal entries.
    private func badge(for t: TentTab) -> Int? {
        let game = app.game
        switch t {
        case .workbench:
            let n = game.state.artifacts.filter { !$0.isFullyProcessed }.count
            return n > 0 ? n : nil
        case .journal:
            let n = game.availableJournal.filter { !game.state.readJournalIDs.contains($0.id) }.count
            return n > 0 ? n : nil
        default:
            return nil
        }
    }
}

/// The LB / RB (Q / R) pill at either end of the tab bar.
private struct TentHintKeyPill: View {
    let key: TentKey
    let prefix: Bool
    @State private var input = InputRouter.shared
    init(_ key: TentKey, prefix: Bool) { self.key = key; self.prefix = prefix }

    var body: some View {
        let both = key.name(controller: input.usingController).components(separatedBy: " / ")
        Text(prefix ? (both.first ?? "") : (both.last ?? ""))
            .font(Theme.label(11))
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(Capsule().fill(Theme.papyrus.opacity(0.9)))
            .foregroundStyle(Theme.ink)
    }
}

/// Shows whichever activity is running.
private struct TentActivityView: View {
    let activity: TentActivity
    @State private var app = AppModel.shared

    var body: some View {
        let close = { TentModel.shared.close() }
        switch activity {
        case .work(let id, let action):
            if let inst = app.game.instance(id), let spec = Content.artifact(inst.specID) {
                switch action {
                case .clean: CleanGameView(instanceID: id, spec: spec, onClose: close)
                case .restore: RestoreGameView(instanceID: id, spec: spec, onClose: close)
                case .decipher: DecipherGameView(instanceID: id, spec: spec, onClose: close)
                case .catalogue: CatalogueGameView(instanceID: id, spec: spec, onClose: close)
                }
            } else {
                TentActivityFrame(title: "Find not available", hints: [(.back, "Close")], maxWidth: 520, onClose: close) {
                    TentEmptyNote(icon: "questionmark.folder", title: "This find is missing",
                                  text: "Its record could not be found. It may come from older game content.")
                }
                .tentLayer("tent.missing", depth: 3) { a in
                    if a == .back || a == .confirm { close(); return true }
                    return true
                }
            }
        case .drill(let lesson):
            LessonDrillView(lessonID: lesson, onClose: close)
        case .quiz(let topic):
            QuizRoundView(topic: topic, onClose: close)
        }
    }
}
