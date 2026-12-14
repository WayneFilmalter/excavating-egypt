import Foundation

/// Researched quiz questions and journal entries on history, law, religion,
/// writing, archaeology and daily life. Sources are listed in docs/sources/knowledge.md.
/// The `.artifact` quiz topic is reserved and not used here.
public enum KnowledgeContent {
    public static let quiz: [QuizQuestion] =
        historyQuiz + lawQuiz + religionQuiz + writingQuiz + archaeologyQuiz + dailyLifeQuiz

    /// Sorted by unlock site so the journal reads in campaign order.
    public static let journal: [JournalEntry] =
        (lawJournal + archaeologyJournal + generalJournal)
            .sorted { $0.unlockSiteIndex < $1.unlockSiteIndex }
}
