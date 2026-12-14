import Foundation

/// A multiple-choice step used by the decipher puzzle and the scribe school.
public struct ChoiceStep: Identifiable, Sendable, Equatable {
    public let id: String
    public let prompt: String
    /// Hieroglyphs to show large above the prompt (may be empty).
    public let glyphs: String
    public let choices: [String]
    public let answer: Int
    public let explanation: String
    /// Set when this step teaches a sign from the sign list (pass to `Game.practiceGlyph`).
    public let glyphID: String?
}

public struct DecipherPuzzle: Sendable, Equatable {
    public let artifactID: String
    public let inscription: InscriptionSpec
    public let steps: [ChoiceStep]
}

public enum PuzzleFactory {

    private static func shuffledChoices<R: RandomNumberGenerator>(correct: String, pool: [String], using rng: inout R) -> ([String], Int) {
        var seen: Set<String> = [correct.lowercased()]
        var wrong: [String] = []
        for p in pool.shuffled(using: &rng) where wrong.count < 3 {
            if seen.insert(p.lowercased()).inserted { wrong.append(p) }
        }
        var filler = ["m", "n", "r", "s", "t", "k", "nb", "ankh"].makeIterator()
        while wrong.count < 3, let f = filler.next() { if seen.insert(f).inserted { wrong.append(f) } }
        var all = wrong + [correct]
        all.shuffle(using: &rng)
        return (all, all.firstIndex(of: correct) ?? 0)
    }

    /// The inscription to study for an artifact: its own, or failing that a word from the lessons.
    public static func inscription(for artifact: ArtifactSpec) -> InscriptionSpec? {
        if let i = artifact.inscription, !i.signs.isEmpty { return i }
        let words = Content.words
        guard !words.isEmpty else { return nil }
        let w = words[Int(stableHash(artifact.id) % UInt64(words.count))]
        return InscriptionSpec(signs: w.signs, transliteration: w.transliteration, translation: w.meaning,
                               isOnObject: false, note: "A common Egyptian word for practice. " + w.note)
    }

    /// Sign-by-sign reading questions, then the meaning of the whole text.
    public static func decipher<R: RandomNumberGenerator>(for artifact: ArtifactSpec, using rng: inout R) -> DecipherPuzzle? {
        guard let ins = inscription(for: artifact) else { return nil }
        let soundPool = Content.glyphs.filter { $0.kind != .determinative && $0.kind != .numeral }.map(\.sound)
            + Content.artifacts.compactMap(\.inscription).flatMap(\.signs).map(\.reading).filter { !$0.hasPrefix("(") }

        var steps: [ChoiceStep] = []
        var seenSigns: Set<String> = []
        for s in ins.signs where !s.reading.hasPrefix("(") && seenSigns.insert(s.gardiner).inserted {
            guard steps.count < 5 else { break }
            let (choices, ans) = shuffledChoices(correct: s.reading, pool: soundPool, using: &rng)
            let g = Content.glyph(s.gardiner)
            let about = g.map { "This sign shows \($0.depicts.lowercased()). \($0.note)" } ?? "Gardiner sign \(s.gardiner)."
            steps.append(ChoiceStep(id: "\(artifact.id).sign.\(s.gardiner)", prompt: "How does this sign read here?",
                                    glyphs: s.char, choices: choices, answer: ans,
                                    explanation: "It reads \"\(s.reading)\". " + about, glyphID: g?.id))
        }

        let meaningPool = Content.artifacts.compactMap(\.inscription).map(\.translation) + Content.words.map(\.meaning)
        let (choices, ans) = shuffledChoices(correct: ins.translation, pool: meaningPool, using: &rng)
        steps.append(ChoiceStep(id: "\(artifact.id).meaning", prompt: "Read together as \"\(ins.transliteration)\", what does it say?",
                                glyphs: ins.signs.map(\.char).joined(), choices: choices, answer: ans,
                                explanation: "\"\(ins.translation)\". " + ins.note, glyphID: nil))
        return DecipherPuzzle(artifactID: artifact.id, inscription: ins, steps: steps)
    }

    /// Practice questions for one scribe-school lesson: every sign once, then its words.
    public static func lessonDrill<R: RandomNumberGenerator>(lesson n: Int, using rng: inout R) -> [ChoiceStep] {
        let glyphs = Content.glyphs(inLesson: n)
        var steps: [ChoiceStep] = glyphs.shuffled(using: &rng).map { g in
            // Wrong answers come from signs of the same kind, so a numeral is never offered as a sound.
            let pool = Content.glyphs.filter { $0.kind == g.kind }.map(\.sound)
            let (choices, ans) = shuffledChoices(correct: g.sound, pool: pool, using: &rng)
            let prompt = g.kind == .numeral ? "What number is this sign?" :
                (g.kind == .determinative ? "What idea does this silent sign mark?" : "What does this sign read?")
            return ChoiceStep(id: "lesson\(n).\(g.id)", prompt: prompt, glyphs: g.char, choices: choices, answer: ans,
                              explanation: "\(g.depicts): \"\(g.sound)\" (\(g.sayAs)). \(g.note)", glyphID: g.id)
        }
        let meanings = Content.words.map(\.meaning)
        for w in Content.words(inLesson: n).shuffled(using: &rng) {
            let (choices, ans) = shuffledChoices(correct: w.meaning, pool: meanings, using: &rng)
            steps.append(ChoiceStep(id: "lesson\(n).word.\(w.id)", prompt: "This word reads \"\(w.transliteration)\". What does it mean?",
                                    glyphs: w.display, choices: choices, answer: ans,
                                    explanation: "\"\(w.meaning)\". \(w.note)", glyphID: nil))
        }
        return steps
    }

    /// General-knowledge questions, favouring ones not yet answered correctly.
    public static func quizRound<R: RandomNumberGenerator>(count: Int, answered: Set<String>, topic: QuizTopic? = nil, using rng: inout R) -> [QuizQuestion] {
        let pool = Content.quiz.filter { topic == nil || $0.topic == topic }
        let fresh = pool.filter { !answered.contains($0.id) }.shuffled(using: &rng)
        let old = pool.filter { answered.contains($0.id) }.shuffled(using: &rng)
        return Array((fresh + old).prefix(count))
    }

    /// Number of fragments in the restore puzzle for an artifact.
    public static func fragmentCount(for artifact: ArtifactSpec) -> Int {
        switch artifact.size { case .small: return 4; case .medium: return 6; case .large: return 8; case .huge: return 10 }
    }
}
