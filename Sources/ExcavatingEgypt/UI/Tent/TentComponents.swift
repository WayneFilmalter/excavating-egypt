import SwiftUI
import GameCore

// MARK: - Multiple-choice questions (decipher, catalogue, lessons, quiz)

/// One multiple-choice question, from either a `ChoiceStep` or a `QuizQuestion`.
struct TentChoice: Identifiable {
    let id: String
    let prompt: String
    let glyphs: String
    let choices: [String]
    let answer: Int
    let explanation: String
    let glyphID: String?

    init(step: ChoiceStep) {
        id = step.id; prompt = step.prompt; glyphs = step.glyphs; choices = step.choices
        answer = step.answer; explanation = step.explanation; glyphID = step.glyphID
    }
    init(question: QuizQuestion) {
        id = question.id; prompt = question.prompt; glyphs = ""; choices = question.choices
        answer = question.answer; explanation = question.explanation; glyphID = nil
    }
}

/// Drives a run of multiple-choice questions: one answer per question, then the explanation.
@Observable
final class TentChoiceSession {
    let items: [TentChoice]
    private(set) var index = 0
    /// Answer picked for the current question (nil until answered).
    private(set) var selected: Int?
    var focus = 0
    private(set) var correctCount = 0
    private(set) var finished = false

    @ObservationIgnored var onAnswer: (TentChoice, Bool) -> Void = { _, _ in }
    @ObservationIgnored var onFinish: () -> Void = {}

    init(items: [TentChoice]) {
        self.items = items
        if items.isEmpty { finished = true }
    }

    var current: TentChoice? { items.indices.contains(index) ? items[index] : nil }
    var isAnswered: Bool { selected != nil }
    var isLast: Bool { index >= items.count - 1 }
    var share: Double { items.isEmpty ? 0 : Double(correctCount) / Double(items.count) }

    func choose(_ i: Int) {
        guard selected == nil, let c = current, c.choices.indices.contains(i) else { return }
        selected = i
        focus = i
        let ok = i == c.answer
        if ok { correctCount += 1 }
        onAnswer(c, ok)
    }

    func next() {
        guard selected != nil, !finished else { return }
        if index + 1 < items.count {
            index += 1
            selected = nil
            focus = 0
            AudioDirector.shared.play(.uiMove)
        } else {
            finished = true
            onFinish()
        }
    }

    /// Handles d-pad and confirm. Returns true when used.
    func handle(_ action: InputAction) -> Bool {
        guard let c = current, !finished else { return false }
        let n = c.choices.count
        switch action {
        case .left, .right, .up, .down:
            guard selected == nil, n > 0 else { return true }
            var col = focus % 2, row = focus / 2
            switch action {
            case .left: col = max(0, col - 1)
            case .right: col = min(1, col + 1)
            case .up: row = max(0, row - 1)
            default: row += 1
            }
            let i = row * 2 + col
            if i < n && i != focus { focus = i; AudioDirector.shared.play(.uiMove) }
            return true
        case .confirm:
            if selected == nil { choose(focus) } else { next() }
            return true
        default:
            return false
        }
    }
}

/// Question card with four big answer buttons in a 2 x 2 grid.
struct TentChoiceView: View {
    let session: TentChoiceSession
    var showGlyphs = true
    var glyphSize: CGFloat = 76

    var body: some View {
        if let item = session.current {
            VStack(spacing: 14) {
                HStack {
                    Text("Question \(session.index + 1) of \(session.items.count)")
                        .font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
                    Spacer()
                    HStack(spacing: 4) {
                        ForEach(0..<session.items.count, id: \.self) { i in
                            Circle()
                                .fill(i < session.index || (i == session.index && session.isAnswered) ? Theme.gold : Theme.ink.opacity(0.15))
                                .frame(width: 8, height: 8)
                        }
                    }
                }
                if showGlyphs && !item.glyphs.isEmpty {
                    GlyphText(item.glyphs, size: glyphSize)
                        .padding(.vertical, 8).padding(.horizontal, 24)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.sand.opacity(0.6)))
                }
                Text(item.prompt)
                    .font(Theme.body(19)).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(Array(item.choices.enumerated()), id: \.offset) { i, choice in
                        answerButton(i, choice, item: item)
                    }
                }

                if let sel = session.selected {
                    let right = sel == item.answer
                    VStack(alignment: .leading, spacing: 6) {
                        Label(right ? "Correct!" : "Not quite. The answer is \"\(item.choices[tentSafe: item.answer] ?? "")\".",
                              systemImage: right ? "checkmark.seal.fill" : "lightbulb.fill")
                            .font(Theme.label(15))
                            .foregroundStyle(right ? Theme.good : Theme.carnelian)
                        Text(item.explanation)
                            .font(Theme.body(15)).foregroundStyle(Theme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(Theme.sand.opacity(0.55)))
                    .transition(.opacity.combined(with: .move(edge: .bottom)))

                    Button(session.isLast ? "Finish" : "Next") { session.next() }
                        .buttonStyle(GameButtonStyle())
                        .focusRing(true, radius: 10)
                }
            }
            .animation(.easeOut(duration: 0.18), value: session.selected)
        }
    }

    private func answerButton(_ i: Int, _ text: String, item: TentChoice) -> some View {
        let answered = session.selected != nil
        let isAnswer = i == item.answer
        let isPicked = session.selected == i
        let fill: Color = {
            if !answered { return Theme.papyrusDark }
            if isAnswer { return Theme.good.opacity(0.85) }
            if isPicked { return Theme.carnelian.opacity(0.85) }
            return Theme.papyrusDark.opacity(0.5)
        }()
        return Button {
            session.focus = i
            session.choose(i)
        } label: {
            Text(text)
                .font(Theme.body(17))
                .multilineTextAlignment(.center)
                .foregroundStyle(answered && (isAnswer || isPicked) ? Color.white : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 58)
                .padding(.horizontal, 10)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.ink.opacity(0.35), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusRing(!answered && session.focus == i)
    }
}

extension Array {
    subscript(tentSafe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Activity chrome

/// Full-tent frame for a mini-game or drill: title, close button, content, hints.
struct TentActivityFrame<C: View>: View {
    let title: String
    var subtitle: String = ""
    var hints: [(TentKey, String)] = []
    var maxWidth: CGFloat = 1100
    let onClose: () -> Void
    @ViewBuilder let content: () -> C

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(Theme.title(24))
                    if !subtitle.isEmpty {
                        Text(subtitle).font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
                    }
                }
                Spacer()
                Button { onClose() } label: { Label("Close", systemImage: "xmark") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
            }
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if !hints.isEmpty { TentHintBar(hints) }
        }
        .panel(padding: 20)
        .frame(maxWidth: maxWidth)
        .padding(18)
    }
}

// MARK: - Work results

struct TentWorkResult {
    let action: WorkbenchAction
    /// Quality of this attempt after the magnifier bonus.
    let quality: Double
    /// Best quality before this attempt, if the action had been done.
    let previous: Double?
    let grant: Double
    let oldValue: Double
    let newValue: Double
    var improved: Bool { previous == nil || quality > (previous ?? 0) }
}

enum TentWork {
    /// Record finished work and gather everything the result card shows.
    static func complete(_ game: Game, _ action: WorkbenchAction, on id: UUID, rawQuality: Double) -> TentWorkResult {
        let before = game.instance(id)
        let previous = before?.quality(action)
        let oldValue = before.map { game.value(of: $0) } ?? 0
        let grant = game.completeWork(action, on: id, quality: rawQuality)
        let after = game.instance(id)
        return TentWorkResult(action: action, quality: game.adjustedQuality(rawQuality), previous: previous,
                          grant: grant, oldValue: oldValue, newValue: after.map { game.value(of: $0) } ?? oldValue)
    }

    static func percent(_ q: Double) -> String { "\(Int((q * 100).rounded()))%" }
}

struct TentWorkResultCard: View {
    let result: TentWorkResult
    let onDone: () -> Void
    @State private var shown = false

    private var stars: Int {
        let q = result.quality
        return q >= 0.9 ? 3 : (q >= 0.65 ? 2 : (q >= 0.35 ? 1 : 0))
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("\(result.action.title) finished").font(Theme.title(22))
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < stars ? "star.fill" : "star")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(i < stars ? Theme.gold : Theme.ink.opacity(0.25))
                        .scaleEffect(shown && i < stars ? 1 : 0.6)
                        .animation(.spring(response: 0.35, dampingFraction: 0.5).delay(0.12 * Double(i)), value: shown)
                }
            }
            Text("Quality \(TentWork.percent(result.quality))").font(Theme.number(26))
            MeterBar(value: result.quality, color: Theme.gold, height: 10).frame(width: 260)

            if result.improved {
                HStack(spacing: 18) {
                    VStack(spacing: 2) {
                        Text("Grant paid").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                        Text("+" + Format.cash(result.grant)).font(Theme.number(20)).foregroundStyle(Theme.good)
                    }
                    VStack(spacing: 2) {
                        Text("Value").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                        Text("\(Format.cash(result.oldValue)) → \(Format.cash(result.newValue))").font(Theme.number(20))
                    }
                }
                if let p = result.previous {
                    Text("Up from \(TentWork.percent(p)).").font(Theme.label(13)).foregroundStyle(Theme.inkSoft)
                }
            } else {
                Text("Your earlier result (\(TentWork.percent(result.previous ?? 0))) was better, so it stands and no grant is paid.")
                    .font(Theme.body(14)).multilineTextAlignment(.center).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("Done", action: onDone).buttonStyle(GameButtonStyle()).focusRing(true, radius: 10)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.sand.opacity(0.7)))
        .onAppear { shown = true }
    }
}

// MARK: - Small pieces

/// Filled / empty dots, e.g. tool strength or upgrade level.
struct TentPips: View {
    let filled: Int
    let total: Int
    var color: Color = Theme.lapis
    var size: CGFloat = 7

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max(total, 0), id: \.self) { i in
                Circle().fill(i < filled ? color : Theme.ink.opacity(0.14)).frame(width: size, height: size)
            }
        }
    }
}

struct TentSectionTitle: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(Theme.label(11)).tracking(1.2)
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A pleasant empty state.
struct TentEmptyNote: View {
    let icon: String
    let title: String
    let text: String
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 34)).foregroundStyle(Theme.inkSoft.opacity(0.6))
            Text(title).font(Theme.title(18))
            Text(text).font(Theme.body(14)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 420)
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension QuizTopic {
    var tentTitle: String {
        switch self {
        case .artifact: return "Artifacts"
        case .history: return "History"
        case .law: return "Law"
        case .religion: return "Religion"
        case .writing: return "Writing"
        case .archaeology: return "Archaeology"
        case .dailyLife: return "Daily life"
        }
    }
    var tentIcon: String {
        switch self {
        case .artifact: return "archivebox.fill"
        case .history: return "crown.fill"
        case .law: return "scalemass.fill"
        case .religion: return "sun.max.fill"
        case .writing: return "pencil.and.scribble"
        case .archaeology: return "magnifyingglass"
        case .dailyLife: return "house.fill"
        }
    }
}

extension WorkbenchAction {
    var tentIcon: String {
        switch self {
        case .clean: return "paintbrush.fill"
        case .restore: return "puzzlepiece.fill"
        case .decipher: return "character.book.closed.fill"
        case .catalogue: return "list.clipboard.fill"
        }
    }
    var tentVerb: String {
        switch self {
        case .clean: return "Brush away dirt and crust"
        case .restore: return "Fit the broken pieces together"
        case .decipher: return "Read the hieroglyphs"
        case .catalogue: return "Record the find for the archive"
        }
    }
}

/// Plays a gentle sound at most every `interval` seconds (for brushing and similar).
final class TentSoundThrottle {
    private var last = Date.distantPast
    let interval: TimeInterval
    init(interval: TimeInterval) { self.interval = interval }
    func play(_ sfx: Sfx, volume: Float = 1) {
        let now = Date()
        guard now.timeIntervalSince(last) >= interval else { return }
        last = now
        AudioDirector.shared.play(sfx, volume: volume, pitch: Float.random(in: 0.9...1.1))
    }
}
