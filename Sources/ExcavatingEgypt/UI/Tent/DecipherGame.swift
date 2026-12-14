import SwiftUI
import GameCore

/// Read an inscription sign by sign, then its meaning. The heart of the learning.
@Observable
final class TentDecipherModel {
    let instanceID: UUID
    let puzzle: DecipherPuzzle?
    let session: TentChoiceSession
    /// Steps on which the sign list was opened (each costs a little quality).
    private(set) var signListSteps: Set<Int> = []
    var showSignList = false
    private(set) var result: TentWorkResult?
    private(set) var knowledgeAtStart: Int

    static let signListCost = 0.06

    init(instanceID: UUID, spec: ArtifactSpec) {
        self.instanceID = instanceID
        var rng = SystemRandomNumberGenerator()
        let p = PuzzleFactory.decipher(for: spec, using: &rng)
        puzzle = p
        session = TentChoiceSession(items: (p?.steps ?? []).map { TentChoice(step: $0) })
        knowledgeAtStart = AppModel.shared.game.state.knowledge
        session.onAnswer = { item, correct in
            if let g = item.glyphID { AppModel.shared.game.practiceGlyph(g, correct: correct) }
            else { AudioDirector.shared.play(correct ? .correct : .wrong) }
        }
        session.onFinish = { [weak self] in self?.finish() }
    }

    var quality: Double {
        guard !session.items.isEmpty else { return 0 }
        return max(0, session.share - Self.signListCost * Double(signListSteps.count))
    }

    func openSignList() {
        guard result == nil, !session.finished else { return }
        if !session.isAnswered { signListSteps.insert(session.index) }
        showSignList = true
        AudioDirector.shared.play(.uiSelect)
    }

    private func finish() {
        guard result == nil else { return }
        result = TentWork.complete(AppModel.shared.game, .decipher, on: instanceID, rawQuality: quality)
    }

    /// Index into the inscription's signs that the current step asks about, if any.
    var highlightedSign: Int? {
        guard let p = puzzle, let item = session.current, item.id.hasSuffix(".meaning") == false, !session.finished else { return nil }
        return p.inscription.signs.firstIndex { $0.char == item.glyphs }
    }
}

struct DecipherGameView: View {
    let instanceID: UUID
    let spec: ArtifactSpec
    let onClose: () -> Void
    @State private var model: TentDecipherModel
    @State private var app = AppModel.shared

    init(instanceID: UUID, spec: ArtifactSpec, onClose: @escaping () -> Void) {
        self.instanceID = instanceID
        self.spec = spec
        self.onClose = onClose
        _model = State(initialValue: TentDecipherModel(instanceID: instanceID, spec: spec))
    }

    var body: some View {
        TentActivityFrame(title: "Decipher: \(spec.name)",
                          subtitle: "Read the signs one at a time, then the whole text.",
                          hints: hints,
                          onClose: onClose) {
            if let puzzle = model.puzzle {
                ZStack {
                    ScrollView {
                        VStack(spacing: 16) {
                            inscriptionBand(puzzle)
                            if let r = model.result {
                                fullReading(puzzle.inscription)
                                TentWorkResultCard(result: r, onDone: onClose).frame(maxWidth: 460)
                            } else {
                                HStack {
                                    Spacer()
                                    if !model.signListSteps.isEmpty {
                                        Text("Sign list used \(model.signListSteps.count)× (−\(Int(TentDecipherModel.signListCost * 100))% each)")
                                            .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                                    }
                                    Button { model.openSignList() } label: { Label("Sign list", systemImage: "list.bullet.rectangle") }
                                        .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                                        .help("Look up the signs you have learned. Costs a little quality.")
                                }
                                TentChoiceView(session: model.session, showGlyphs: true, glyphSize: 84)
                                    .frame(maxWidth: 760)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(4)
                    }
                    if model.showSignList {
                        TentSignListOverlay { model.showSignList = false }
                    }
                }
            } else {
                TentEmptyNote(icon: "character.book.closed", title: "No inscription to read",
                              text: "There is no text on this find to decipher.")
            }
        }
        .tentLayer("tent.decipher", depth: 3) { action in
            if model.puzzle == nil || model.result != nil {
                if action == .confirm || action == .back { onClose() }
                return true
            }
            if model.showSignList { return true }   // the overlay handles its own keys
            switch action {
            case .back: onClose(); return true
            case .tertiary: model.openSignList(); return true
            default: _ = model.session.handle(action); return true
            }
        }
    }

    private var hints: [(TentKey, String)] {
        if model.result != nil || model.puzzle == nil { return [(.confirm, "Done")] }
        if model.showSignList { return [(.back, "Close sign list")] }
        return model.session.isAnswered
            ? [(.confirm, "Next"), (.tertiary, "Sign list"), (.back, "Leave")]
            : [(.move, "Choose"), (.confirm, "Answer"), (.tertiary, "Sign list"), (.back, "Leave")]
    }

    private func inscriptionBand(_ p: DecipherPuzzle) -> some View {
        let hi = model.highlightedSign
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                ForEach(Array(p.inscription.signs.enumerated()), id: \.offset) { i, s in
                    GlyphText(s.char, size: 56, color: hi == i ? Theme.lapis : Theme.ink)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 8).fill(hi == i ? Theme.turquoise.opacity(0.25) : Color.clear))
                        .scaleEffect(hi == i ? 1.08 : 1)
                }
            }
            .animation(.easeOut(duration: 0.2), value: hi)
            Text(p.inscription.isOnObject ? "Inscription on the object" : "A related Egyptian word for practice")
                .font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
        }
        .padding(.horizontal, 20).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.sand.opacity(0.65)))
    }

    private func fullReading(_ ins: InscriptionSpec) -> some View {
        VStack(spacing: 12) {
            Text("The full reading").font(Theme.title(20))
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(ins.signs.enumerated()), id: \.offset) { _, s in
                    VStack(spacing: 2) {
                        GlyphText(s.char, size: 44)
                        Text(s.reading).font(Theme.label(13)).foregroundStyle(Theme.lapis)
                        Text(s.gardiner).font(Theme.label(9)).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
            Text(ins.transliteration).font(.system(size: 22, weight: .semibold, design: .serif)).italic()
            Text("\u{201C}\(ins.translation)\u{201D}").font(Theme.title(22)).multilineTextAlignment(.center)
            Label(ins.isOnObject ? "This text really appears on the object." : "This is not the object's own text: it is a real Egyptian word chosen for practice.",
                  systemImage: ins.isOnObject ? "checkmark.seal" : "info.circle")
                .font(Theme.label(12)).foregroundStyle(ins.isOnObject ? Theme.good : Theme.inkSoft)
            if !ins.note.isEmpty {
                Text(ins.note).font(Theme.body(14)).multilineTextAlignment(.center).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("You answered \(model.session.correctCount) of \(model.session.items.count) correctly first time.")
                .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            let gained = app.game.state.knowledge - model.knowledgeAtStart
            if gained > 0 {
                Label("+\(gained) Knowledge", systemImage: "book.fill")
                    .font(Theme.title(18)).foregroundStyle(Theme.turquoise)
            }
        }
        .frame(maxWidth: 760)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.sand.opacity(0.5)))
    }
}

/// The signs you have learned so far, for reference while deciphering.
struct TentSignListOverlay: View {
    let onClose: () -> Void
    @State private var app = AppModel.shared

    var body: some View {
        let learned = Content.glyphs.filter { app.game.state.learnedGlyphIDs.contains($0.id) }
        VStack(spacing: 10) {
            HStack {
                Text("Sign list").font(Theme.title(20))
                Spacer()
                Button("Close", action: onClose).buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
            }
            if learned.isEmpty {
                TentEmptyNote(icon: "graduationcap", title: "No signs learned yet",
                              text: "Signs you get right in the Scribe School or while deciphering are added here.")
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(learned) { g in
                            VStack(spacing: 2) {
                                GlyphText(g.char, size: 38)
                                Text(g.sound).font(Theme.title(15)).foregroundStyle(Theme.lapis)
                                Text(g.depicts).font(Theme.label(10)).foregroundStyle(Theme.inkSoft).lineLimit(2)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 104)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sand.opacity(0.6)))
                        }
                    }
                }
            }
        }
        .panel(padding: 18)
        .frame(maxWidth: 640, maxHeight: 520)
        .shadow(radius: 20)
        .tentLayer("tent.signlist", depth: 4) { action in
            if action == .back || action == .confirm || action == .tertiary { onClose(); return true }
            return true
        }
    }
}
