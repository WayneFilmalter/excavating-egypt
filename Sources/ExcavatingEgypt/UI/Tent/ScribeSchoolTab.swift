import SwiftUI
import GameCore

private enum SchoolPage: Equatable {
    case lesson(Int)
    case quiz
}

/// Lessons in reading hieroglyphs, and general-knowledge quizzes.
struct ScribeSchoolTab: View {
    @State private var app = AppModel.shared
    @State private var focus = MenuFocus()
    @State private var page: SchoolPage?

    /// Row 0 is the quiz; rows 1... are the lessons in order.
    private var lessons: [LessonSpec] { Content.lessons }

    var body: some View {
        VStack(spacing: 10) {
            if let page {
                switch page {
                case .lesson(let id):
                    if let lesson = Content.lessons.first(where: { $0.id == id }) {
                        LessonPage(lesson: lesson) { self.page = nil }
                    }
                case .quiz:
                    QuizPage { self.page = nil }
                }
            } else {
                home
            }
        }
        .panel(padding: 18)
        .onAppear { focus.count = lessons.count + 1 }
        .tentLayer("tent.school", depth: 1) { action in
            guard page == nil else { return false }
            focus.count = lessons.count + 1
            switch action {
            case .up: focus.move(-1); return true
            case .down: focus.move(1); return true
            case .confirm: open(focus.index); return true
            default: return false
            }
        }
    }

    private func open(_ row: Int) {
        if row == 0 { page = .quiz; AudioDirector.shared.play(.uiSelect); return }
        guard let lesson = lessons[tentSafe: row - 1] else { return }
        if isOpen(lesson) {
            page = .lesson(lesson.id)
            AudioDirector.shared.play(.uiSelect)
        } else {
            AudioDirector.shared.play(.error)
        }
    }

    private func isOpen(_ l: LessonSpec) -> Bool { app.game.availableLessons.contains { $0.id == l.id } }

    private var home: some View {
        VStack(spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Scribe School").font(Theme.title(24))
                Spacer()
                Text("Every new sign and every first correct answer earns Knowledge.")
                    .font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
            }
            SchoolProgress()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        quizRow.id(0)
                            .onTapGesture { focus.index = 0; open(0) }
                        if lessons.isEmpty {
                            TentEmptyNote(icon: "graduationcap", title: "No lessons yet", text: "Lessons in reading hieroglyphs will appear here.")
                        }
                        ForEach(Array(lessons.enumerated()), id: \.element.id) { i, l in
                            lessonRow(l, focused: focus.index == i + 1)
                                .id(i + 1)
                                .onTapGesture { focus.index = i + 1; open(i + 1) }
                        }
                    }
                    .padding(4)
                }
                .onChange(of: focus.index) { _, i in
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(i, anchor: .center) }
                }
            }
            TentHintBar([(.move, "Choose"), (.confirm, "Open"), (.tabs, "Tabs"), (.back, "Back to dig")])
        }
    }

    private var quizRow: some View {
        let game = app.game
        let quizIDs = Set(Content.quiz.map(\.id))
        let done = game.state.correctQuestionIDs.intersection(quizIDs).count
        return HStack(spacing: 14) {
            Image(systemName: "questionmark.bubble.fill").font(.system(size: 26)).foregroundStyle(Theme.lapis)
                .frame(width: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text("Quiz").font(Theme.title(17))
                Text("History, law, religion, daily life and more, five questions at a time.")
                    .font(Theme.body(13)).foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            Text("\(done) / \(Content.quiz.count) answered").font(Theme.number(13))
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.turquoise.opacity(0.18)))
        .focusRing(focus.index == 0)
    }

    private func lessonRow(_ l: LessonSpec, focused: Bool) -> some View {
        let game = app.game
        let open = isOpen(l)
        let glyphs = Content.glyphs(inLesson: l.id)
        let learned = glyphs.filter { game.state.learnedGlyphIDs.contains($0.id) }.count
        let complete = game.state.completedLessons.contains(l.id)
        return HStack(spacing: 14) {
            Text("\(l.id)").font(Theme.title(22)).frame(width: 54)
                .foregroundStyle(open ? Theme.gold : Theme.ink.opacity(0.35))
            VStack(alignment: .leading, spacing: 3) {
                Text(l.title).font(Theme.title(17))
                if open {
                    GlyphText(glyphs.prefix(8).map(\.char).joined(), size: 22, color: Theme.inkSoft)
                } else {
                    Label("Opens at a later site", systemImage: "lock.fill").font(Theme.label(12)).foregroundStyle(Theme.inkSoft)
                }
            }
            Spacer()
            if open {
                VStack(alignment: .trailing, spacing: 3) {
                    if complete {
                        Label("Complete", systemImage: "checkmark.seal.fill").font(Theme.label(12)).foregroundStyle(Theme.good)
                    }
                    Text("\(learned) / \(glyphs.count) signs").font(Theme.number(12)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(open ? Theme.sand.opacity(0.55) : Theme.ink.opacity(0.06)))
        .opacity(open ? 1 : 0.6)
        .focusRing(focused)
    }
}

/// Signs learned, quiz questions answered, lessons done, Knowledge.
private struct SchoolProgress: View {
    @State private var app = AppModel.shared

    var body: some View {
        let s = app.game.state
        let quizIDs = Set(Content.quiz.map(\.id))
        HStack(spacing: 12) {
            tile("Signs learned", s.learnedGlyphIDs.count, Content.glyphs.count, Theme.lapis)
            tile("Questions answered", s.correctQuestionIDs.intersection(quizIDs).count, Content.quiz.count, Theme.turquoise)
            tile("Lessons complete", s.completedLessons.count, Content.lessons.count, Theme.gold)
            VStack(spacing: 2) {
                Text("Knowledge").font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Label("\(s.knowledge)", systemImage: "book.fill").font(Theme.number(22)).foregroundStyle(Theme.turquoise)
                    .contentTransition(.numericText())
            }
            .frame(width: 130)
        }
        .animation(.easeOut, value: s.knowledge)
    }

    private func tile(_ label: String, _ have: Int, _ total: Int, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(Theme.label(11)).foregroundStyle(Theme.inkSoft)
                Spacer()
                Text("\(have) / \(total)").font(Theme.number(13))
            }
            MeterBar(value: total > 0 ? Double(have) / Double(total) : 0, color: c, height: 8)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Theme.sand.opacity(0.5)))
    }
}

// MARK: - Lesson page

private struct LessonPage: View {
    let lesson: LessonSpec
    let onBack: () -> Void
    @State private var app = AppModel.shared
    @State private var row = MenuFocus()

    var body: some View {
        let glyphs = Content.glyphs(inLesson: lesson.id)
        let words = Content.words(inLesson: lesson.id)
        let learned = app.game.state.learnedGlyphIDs
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Button { onBack() } label: { Label("Lessons", systemImage: "chevron.left") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                Text("Lesson \(lesson.id): \(lesson.title)").font(Theme.title(22))
                if app.game.state.completedLessons.contains(lesson.id) {
                    Label("Complete", systemImage: "checkmark.seal.fill").font(Theme.label(12)).foregroundStyle(Theme.good)
                }
                Spacer()
                Button { TentModel.shared.open(.drill(lesson.id)) } label: { Label("Practise", systemImage: "pencil.and.outline") }
                    .buttonStyle(GameButtonStyle(kind: glyphs.isEmpty && words.isEmpty ? .disabled : .primary))
                    .disabled(glyphs.isEmpty && words.isEmpty)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(lesson.intro).font(Theme.body(16)).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 820, alignment: .leading)
                        if glyphs.isEmpty {
                            Text("The signs for this lesson are still being prepared.").font(Theme.body(14)).foregroundStyle(Theme.inkSoft)
                        } else {
                            TentSectionTitle(text: "Signs")
                            HStack(spacing: 0) {
                                header("Sign", 90); header("Sound", 110); header("Say it", 160); header("Picture of", 170); header("Remember", nil)
                            }
                            ForEach(Array(glyphs.enumerated()), id: \.element.id) { i, g in
                                glyphRow(g, learned: learned.contains(g.id), focused: row.index == i).id(i)
                            }
                        }
                        if !words.isEmpty {
                            TentSectionTitle(text: "Words").padding(.top, 6)
                            ForEach(Array(words.enumerated()), id: \.element.id) { j, w in
                                wordRow(w, focused: row.index == glyphs.count + j).id(glyphs.count + j)
                            }
                        }
                    }
                    .padding(4)
                }
                .onChange(of: row.index) { _, i in
                    withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(i, anchor: .center) }
                }
            }
            TentHintBar([(.move, "Read down the chart"), (.confirm, "Practise"), (.back, "Lessons")])
        }
        .onAppear { row.count = glyphs.count + words.count }
        .tentLayer("tent.lesson", depth: 2) { action in
            row.count = glyphs.count + words.count
            switch action {
            case .up: row.move(-1); return true
            case .down: row.move(1); return true
            case .confirm:
                if !(glyphs.isEmpty && words.isEmpty) { TentModel.shared.open(.drill(lesson.id)) }
                return true
            case .back: onBack(); AudioDirector.shared.play(.uiBack); return true
            case .left, .right: return true
            default: return false
            }
        }
    }

    private func header(_ t: String, _ w: CGFloat?) -> some View {
        Text(t.uppercased()).font(Theme.label(10)).tracking(1).foregroundStyle(Theme.inkSoft)
            .frame(width: w, alignment: .leading)
            .frame(maxWidth: w == nil ? .infinity : nil, alignment: .leading)
    }

    private func glyphRow(_ g: GlyphSpec, learned: Bool, focused: Bool) -> some View {
        HStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                GlyphText(g.char, size: 44).frame(width: 80, height: 56)
                if learned {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 12)).foregroundStyle(Theme.good)
                }
            }
            .frame(width: 90, alignment: .leading)
            VStack(alignment: .leading, spacing: 1) {
                Text(g.kind == .determinative ? "(silent)" : g.sound).font(Theme.title(18)).foregroundStyle(Theme.lapis)
                if g.egyptological != g.sound && !g.egyptological.isEmpty {
                    Text(g.egyptological).font(.system(size: 14, design: .serif)).italic().foregroundStyle(Theme.inkSoft)
                }
            }
            .frame(width: 110, alignment: .leading)
            Text(g.sayAs).font(Theme.body(13)).frame(width: 160, alignment: .leading)
            Text(g.depicts).font(Theme.body(13)).frame(width: 170, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(g.note).font(Theme.body(13)).foregroundStyle(Theme.ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(g.id) · \(kindName(g.kind))").font(Theme.label(10)).foregroundStyle(Theme.inkSoft)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 6).padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: 10).fill(focused ? Theme.gold.opacity(0.22) : Theme.sand.opacity(0.4)))
        .focusRing(focused, radius: 10)
    }

    private func wordRow(_ w: WordSpec, focused: Bool) -> some View {
        HStack(alignment: .center, spacing: 14) {
            GlyphText(w.display, size: 40).frame(minWidth: 90, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(w.transliteration).font(.system(size: 18, weight: .semibold, design: .serif)).italic()
                    Text("\u{201C}\(w.meaning)\u{201D}").font(Theme.title(16))
                }
                Text(w.signs.map { "\($0.char) \($0.reading)" }.joined(separator: "  +  "))
                    .font(Theme.body(12)).foregroundStyle(Theme.inkSoft)
                if !w.note.isEmpty {
                    Text(w.note).font(Theme.body(13)).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 10).fill(focused ? Theme.gold.opacity(0.22) : Theme.sand.opacity(0.4)))
        .focusRing(focused, radius: 10)
    }

    private func kindName(_ k: GlyphKind) -> String {
        switch k {
        case .uniliteral: return "one sound"
        case .biliteral: return "two sounds"
        case .triliteral: return "three sounds"
        case .logogram: return "word sign"
        case .determinative: return "silent meaning sign"
        case .numeral: return "number"
        }
    }
}

// MARK: - Quiz page

private struct QuizPage: View {
    let onBack: () -> Void
    @State private var app = AppModel.shared
    @State private var topicIndex = 0

    /// nil = all topics. Only topics with questions are offered.
    private var topics: [QuizTopic?] {
        [nil] + QuizTopic.allCases.filter { t in Content.quiz.contains { $0.topic == t } }
    }

    var body: some View {
        let list = topics
        let topic = list[tentSafe: topicIndex] ?? nil
        let pool = Content.quiz.filter { topic == nil || $0.topic == topic }
        let done = pool.filter { app.game.state.correctQuestionIDs.contains($0.id) }.count
        VStack(spacing: 14) {
            HStack {
                Button { onBack() } label: { Label("School", systemImage: "chevron.left") }
                    .buttonStyle(GameButtonStyle(kind: .secondary, compact: true))
                Text("Quiz").font(Theme.title(24))
                Spacer()
            }
            Text("Pick a topic. Each round has five questions, favouring ones you have not yet got right. Each first correct answer earns \(Balance.knowledgePerQuizAnswer) Knowledge.")
                .font(Theme.body(14)).foregroundStyle(Theme.inkSoft).frame(maxWidth: 700)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(Array(list.enumerated()), id: \.offset) { i, t in
                    Button {
                        topicIndex = i
                    } label: {
                        Label(t?.tentTitle ?? "All topics", systemImage: t?.tentIcon ?? "sparkles")
                    }
                    .buttonStyle(GameButtonStyle(kind: i == topicIndex ? .primary : .secondary, compact: true))
                }
            }
            VStack(spacing: 6) {
                Text("\(done) of \(pool.count) answered correctly").font(Theme.number(16))
                MeterBar(value: pool.isEmpty ? 0 : Double(done) / Double(pool.count), color: Theme.turquoise, height: 10)
                    .frame(width: 320)
            }
            .padding(.top, 10)
            Button { start(topic, poolEmpty: pool.isEmpty) } label: { Label("Start a round", systemImage: "play.fill") }
                .buttonStyle(GameButtonStyle(kind: pool.isEmpty ? .disabled : .primary))
                .disabled(pool.isEmpty)
                .focusRing(true, radius: 10)
            if pool.isEmpty {
                Text("No questions on this topic yet.").font(Theme.body(14)).foregroundStyle(Theme.inkSoft)
            }
            Spacer()
            TentHintBar([(.move, "Topic"), (.confirm, "Start"), (.back, "School")])
        }
        .tentLayer("tent.quizpage", depth: 2) { action in
            let n = topics.count
            switch action {
            case .left: if n > 0 { topicIndex = (topicIndex - 1 + n) % n; AudioDirector.shared.play(.uiMove) }; return true
            case .right: if n > 0 { topicIndex = (topicIndex + 1) % n; AudioDirector.shared.play(.uiMove) }; return true
            case .confirm:
                let t = topics[tentSafe: topicIndex] ?? nil
                start(t, poolEmpty: !Content.quiz.contains { t == nil || $0.topic == t })
                return true
            case .back: onBack(); AudioDirector.shared.play(.uiBack); return true
            case .up, .down: return true
            default: return false
            }
        }
    }

    private func start(_ t: QuizTopic?, poolEmpty: Bool) {
        guard !poolEmpty else { AudioDirector.shared.play(.error); return }
        TentModel.shared.open(.quiz(t))
    }
}

// MARK: - Practice runs (activities)

/// A run of questions with a summary at the end. Used for lesson practice and quiz rounds.
@Observable
final class TentStudyRun {
    private(set) var session: TentChoiceSession
    private(set) var knowledgeAtStart: Int
    @ObservationIgnored private let make: () -> [TentChoice]
    @ObservationIgnored private let answer: (TentChoice, Bool) -> Void
    @ObservationIgnored var onDone: (TentStudyRun) -> Void = { _ in }

    init(make: @escaping () -> [TentChoice], answer: @escaping (TentChoice, Bool) -> Void) {
        self.make = make
        self.answer = answer
        session = TentChoiceSession(items: make())
        knowledgeAtStart = AppModel.shared.game.state.knowledge
        wire()
    }

    private func wire() {
        session.onAnswer = answer
        session.onFinish = { [weak self] in
            guard let self else { return }
            self.onDone(self)
        }
    }

    func again() {
        session = TentChoiceSession(items: make())
        knowledgeAtStart = AppModel.shared.game.state.knowledge
        wire()
        AudioDirector.shared.play(.uiSelect)
    }
}

struct LessonDrillView: View {
    let lessonID: Int
    let onClose: () -> Void
    @State private var run: TentStudyRun
    @State private var passed = false
    @State private var app = AppModel.shared

    init(lessonID: Int, onClose: @escaping () -> Void) {
        self.lessonID = lessonID
        self.onClose = onClose
        _run = State(initialValue: TentStudyRun(
            make: {
                var rng = SystemRandomNumberGenerator()
                return PuzzleFactory.lessonDrill(lesson: lessonID, using: &rng).map { TentChoice(step: $0) }
            },
            answer: { item, correct in
                if let g = item.glyphID { AppModel.shared.game.practiceGlyph(g, correct: correct) }
                else { AudioDirector.shared.play(correct ? .correct : .wrong) }
            }))
    }

    var body: some View {
        let title = Content.lessons.first { $0.id == lessonID }?.title ?? "Lesson"
        StudyRunFrame(run: run, title: "Practise: \(title)", onClose: onClose) {
            VStack(spacing: 6) {
                if passed {
                    Label("Lesson complete!", systemImage: "checkmark.seal.fill").font(Theme.title(22)).foregroundStyle(Theme.good)
                } else {
                    Text("Get 80% right to complete the lesson.").font(Theme.body(15)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
        .onAppear {
            run.onDone = { r in
                if r.session.share >= 0.8 {
                    app.game.completeLesson(lessonID)
                    passed = true
                } else {
                    passed = false
                }
            }
        }
    }
}

struct QuizRoundView: View {
    let topic: QuizTopic?
    let onClose: () -> Void
    @State private var run: TentStudyRun

    init(topic: QuizTopic?, onClose: @escaping () -> Void) {
        self.topic = topic
        self.onClose = onClose
        _run = State(initialValue: TentStudyRun(
            make: {
                var rng = SystemRandomNumberGenerator()
                return PuzzleFactory.quizRound(count: 5, answered: AppModel.shared.game.state.correctQuestionIDs, topic: topic, using: &rng)
                    .map { TentChoice(question: $0) }
            },
            answer: { item, correct in AppModel.shared.game.answer(questionID: item.id, correct: correct) }))
    }

    var body: some View {
        StudyRunFrame(run: run, title: "Quiz: \(topic?.tentTitle ?? "All topics")", onClose: onClose) { EmptyView() }
    }
}

/// Frame, questions and the end-of-run summary shared by lesson practice and quizzes.
private struct StudyRunFrame<Extra: View>: View {
    let run: TentStudyRun
    let title: String
    let onClose: () -> Void
    @ViewBuilder let extra: () -> Extra
    @State private var app = AppModel.shared

    var body: some View {
        let s = run.session
        TentActivityFrame(title: title, hints: hints(s), maxWidth: 980, onClose: onClose) {
            ScrollView {
                VStack(spacing: 16) {
                    if s.items.isEmpty {
                        TentEmptyNote(icon: "questionmark.circle", title: "Nothing to practise yet",
                                      text: "There are no questions here yet. Check back after the next site.")
                    } else if s.finished {
                        summary(s)
                    } else {
                        TentChoiceView(session: s, showGlyphs: true, glyphSize: 92).frame(maxWidth: 760)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(4)
            }
        }
        .tentLayer("tent.study", depth: 3) { action in
            if action == .back { onClose(); return true }
            if s.items.isEmpty { if action == .confirm { onClose() }; return true }
            if s.finished {
                if action == .confirm { onClose() }
                if action == .secondary { run.again() }
                return true
            }
            _ = s.handle(action)
            return true
        }
    }

    private func hints(_ s: TentChoiceSession) -> [(TentKey, String)] {
        if s.items.isEmpty { return [(.confirm, "Close")] }
        if s.finished { return [(.confirm, "Done"), (.secondary, "Go again")] }
        return s.isAnswered ? [(.confirm, "Next"), (.back, "Stop")] : [(.move, "Choose"), (.confirm, "Answer"), (.back, "Stop")]
    }

    private func summary(_ s: TentChoiceSession) -> some View {
        let gained = app.game.state.knowledge - run.knowledgeAtStart
        let pct = Int((s.share * 100).rounded())
        return VStack(spacing: 14) {
            Text("\(s.correctCount) of \(s.items.count) correct").font(Theme.title(28))
            Text("\(pct)%").font(Theme.number(44)).foregroundStyle(pct >= 80 ? Theme.good : Theme.gold)
            extra()
            if gained > 0 {
                Label("+\(gained) Knowledge", systemImage: "book.fill")
                    .font(Theme.title(24)).foregroundStyle(Theme.turquoise)
                    .padding(.horizontal, 18).padding(.vertical, 8)
                    .background(Capsule().fill(Theme.turquoise.opacity(0.15)))
                    .transition(.scale.combined(with: .opacity))
            } else {
                Text("No new Knowledge this time: it is paid for the first correct answer to each question or sign.")
                    .font(Theme.body(13)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 12) {
                Button("Go again") { run.again() }.buttonStyle(GameButtonStyle(kind: .secondary))
                Button("Done", action: onClose).buttonStyle(GameButtonStyle()).focusRing(true, radius: 10)
            }
        }
        .padding(24)
        .frame(maxWidth: 600)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.sand.opacity(0.55)))
    }
}
