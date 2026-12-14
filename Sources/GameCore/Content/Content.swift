import Foundation

/// Single entry point for all reference content.
public enum Content {
    public static let bundles: [SiteBundle] = SiteContent.bundles.sorted { $0.site.index < $1.site.index }
    public static let sites: [SiteSpec] = bundles.map(\.site)
    public static let artifacts: [ArtifactSpec] = bundles.flatMap(\.artifacts)
    public static let minorFinds: [MinorFindSpec] = SiteContent.minorFinds

    public static let glyphs: [GlyphSpec] = GlyphContent.glyphs
    public static let words: [WordSpec] = GlyphContent.words
    public static let lessons: [LessonSpec] = GlyphContent.lessons.sorted { $0.id < $1.id }

    public static let quiz: [QuizQuestion] = KnowledgeContent.quiz
    public static let journal: [JournalEntry] = KnowledgeContent.journal

    private static let siteByID = Dictionary(uniqueKeysWithValues: sites.map { ($0.id, $0) })
    private static let artifactByID = Dictionary(uniqueKeysWithValues: artifacts.map { ($0.id, $0) })
    private static let minorByID = Dictionary(uniqueKeysWithValues: minorFinds.map { ($0.id, $0) })
    private static let glyphByID = Dictionary(uniqueKeysWithValues: glyphs.map { ($0.id, $0) })
    private static let questionByID: [String: QuizQuestion] = {
        var d: [String: QuizQuestion] = [:]
        for q in quiz { d[q.id] = q }
        for a in artifacts { for q in a.catalogueQuestions { d[q.id] = q } }
        return d
    }()

    public static func site(_ id: String) -> SiteSpec? { siteByID[id] }
    public static func site(index: Int) -> SiteSpec? { sites.indices.contains(index) ? sites[index] : nil }
    public static func artifact(_ id: String) -> ArtifactSpec? { artifactByID[id] }
    public static func minorFind(_ id: String) -> MinorFindSpec? { minorByID[id] }
    public static func glyph(_ id: String) -> GlyphSpec? { glyphByID[id] }
    public static func question(_ id: String) -> QuizQuestion? { questionByID[id] }

    public static func artifacts(atSite siteID: String) -> [ArtifactSpec] {
        artifacts.filter { $0.siteID == siteID }
    }
    public static func headline(ofSite siteID: String) -> ArtifactSpec? {
        guard let s = site(siteID) else { return nil }
        return artifact(s.headlineArtifactID)
    }
    public static func glyphs(inLesson n: Int) -> [GlyphSpec] { glyphs.filter { $0.lesson == n } }
    public static func words(inLesson n: Int) -> [WordSpec] { words.filter { $0.lesson == n } }
}
