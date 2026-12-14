import SwiftUI
import GameCore

/// Read the excavation record card, then answer questions about it from memory.
@Observable
final class TentCatalogueModel {
    enum Phase { case reading, questions, done }

    let instanceID: UUID
    let session: TentChoiceSession
    private(set) var phase: Phase = .reading
    private(set) var result: TentWorkResult?
    let knowledgeAtStart: Int

    init(instanceID: UUID, spec: ArtifactSpec) {
        self.instanceID = instanceID
        session = TentChoiceSession(items: spec.catalogueQuestions.map { TentChoice(question: $0) })
        knowledgeAtStart = AppModel.shared.game.state.knowledge
        session.onAnswer = { item, correct in AppModel.shared.game.answer(questionID: item.id, correct: correct) }
        session.onFinish = { [weak self] in self?.finish() }
    }

    var hasQuestions: Bool { !session.items.isEmpty }

    /// With no questions written for this find, filing the record is the whole task.
    var quality: Double { hasQuestions ? session.share : 1 }

    func beginQuestions() {
        guard phase == .reading else { return }
        if hasQuestions {
            phase = .questions
            AudioDirector.shared.play(.uiSelect)
        } else {
            finish()
        }
    }

    private func finish() {
        guard result == nil else { return }
        phase = .done
        result = TentWork.complete(AppModel.shared.game, .catalogue, on: instanceID, rawQuality: quality)
    }
}

struct CatalogueGameView: View {
    let instanceID: UUID
    let spec: ArtifactSpec
    let onClose: () -> Void
    @State private var model: TentCatalogueModel
    @State private var app = AppModel.shared

    init(instanceID: UUID, spec: ArtifactSpec, onClose: @escaping () -> Void) {
        self.instanceID = instanceID
        self.spec = spec
        self.onClose = onClose
        _model = State(initialValue: TentCatalogueModel(instanceID: instanceID, spec: spec))
    }

    var body: some View {
        TentActivityFrame(title: "Catalogue: \(spec.name)",
                          subtitle: subtitle,
                          hints: hints,
                          onClose: onClose) {
            ScrollView {
                VStack(spacing: 16) {
                    switch model.phase {
                    case .reading:
                        TentRecordCard(spec: spec)
                        Button(model.hasQuestions ? "I've read it: test me" : "File the record") { model.beginQuestions() }
                            .buttonStyle(GameButtonStyle())
                            .focusRing(true, radius: 10)
                    case .questions:
                        TentChoiceView(session: model.session, showGlyphs: false).frame(maxWidth: 760)
                    case .done:
                        if let r = model.result {
                            if model.hasQuestions {
                                Text("\(model.session.correctCount) of \(model.session.items.count) answered correctly")
                                    .font(Theme.title(18))
                            }
                            let gained = app.game.state.knowledge - model.knowledgeAtStart
                            if gained > 0 {
                                Label("+\(gained) Knowledge", systemImage: "book.fill")
                                    .font(Theme.title(18)).foregroundStyle(Theme.turquoise)
                            }
                            TentWorkResultCard(result: r, onDone: onClose).frame(maxWidth: 460)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(4)
            }
        }
        .tentLayer("tent.catalogue", depth: 3) { action in
            switch model.phase {
            case .reading:
                if action == .confirm { model.beginQuestions() }
                if action == .back { onClose() }
            case .questions:
                if action == .back { onClose() } else { _ = model.session.handle(action) }
            case .done:
                if action == .confirm || action == .back { onClose() }
            }
            return true
        }
    }

    private var subtitle: String {
        switch model.phase {
        case .reading: return model.hasQuestions ? "Study the record card. Then it is put away and you answer from memory." : "Check the record card and file it."
        case .questions: return "Answer from memory."
        case .done: return "Record filed."
        }
    }

    private var hints: [(TentKey, String)] {
        switch model.phase {
        case .reading: return [(.confirm, model.hasQuestions ? "Start questions" : "File"), (.back, "Leave")]
        case .questions: return model.session.isAnswered ? [(.confirm, "Next"), (.back, "Leave")] : [(.move, "Choose"), (.confirm, "Answer"), (.back, "Leave")]
        case .done: return [(.confirm, "Done")]
        }
    }
}

/// The excavation record card.
struct TentRecordCard: View {
    let spec: ArtifactSpec

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("EXCAVATION RECORD").font(Theme.label(11)).tracking(2).foregroundStyle(Theme.carnelian)
                Spacer()
                Text(Content.site(spec.siteID)?.name ?? "").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            Text(spec.name).font(Theme.title(24))
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                row("Material", spec.material)
                row("Period", spec.period)
                row("Dynasty", spec.dynasty)
                row("Date", spec.dateText)
                row("Discovery", spec.discovery)
                row("Now kept at", spec.currentLocation)
            }
            if !spec.summary.isEmpty {
                Divider()
                Text(spec.summary).font(Theme.body(15)).fixedSize(horizontal: false, vertical: true)
            }
            if !spec.facts.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(Array(spec.facts.enumerated()), id: \.offset) { _, f in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: "seal.fill").font(.system(size: 8)).foregroundStyle(Theme.gold)
                            Text(f).font(Theme.body(14)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: 760, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0xFBF4E2))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
        )
        .overlay(alignment: .leading) {
            Rectangle().fill(Theme.carnelian.opacity(0.5)).frame(width: 2).padding(.leading, 12)
        }
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String) -> some View {
        if !value.isEmpty {
            GridRow(alignment: .firstTextBaseline) {
                Text(label.uppercased()).font(Theme.label(10)).tracking(1).foregroundStyle(Theme.inkSoft)
                Text(value).font(Theme.body(15)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
