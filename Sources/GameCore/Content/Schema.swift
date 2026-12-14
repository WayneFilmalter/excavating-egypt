import Foundation

// MARK: - Content schema
//
// Everything in Content/ is factual reference data. Gameplay numbers (costs, values,
// hit points) are NOT stored here; they are derived in Economy/Balance.swift from the
// site index, so researchers only ever write facts.

/// Ground type of a site. Drives the layer recipe and the look of the 3D scene.
public enum Terrain: String, Codable, CaseIterable, Sendable {
    case desertSand      // open desert, drifted sand
    case village         // mudbrick settlement
    case necropolis      // cemetery / mastaba field
    case cliffTomb       // rock-cut tombs, wadi
    case temple          // stone temple precinct
    case delta           // Nile delta silt
    case riverbank       // Nile island / bank
    case rubbishMound    // ancient town dump (papyrus sites)
    case seabed          // submerged site
    case harbour         // coastal / harbour works
}

/// A site-specific digging complication.
public enum SiteHazard: String, Codable, CaseIterable, Sendable {
    case none
    case sandSlump          // loose drift sand flows back in easily
    case collapsedMudbrick  // fallen walls add mudbrick layers
    case waterTable         // ground water makes the deepest layer heavy going (pump helps)
    case rockCutShaft       // a deep central shaft
    case sealedDoorway      // a line of blocking stones
    case rubbleFill         // deliberate rubble fill
    case fallenBlocks       // toppled masonry on the surface
    case saltCrust          // hard salt/gypsum crust on top
    case underwaterSilt     // silt resettles
}

/// Rough silhouette used to build the cartoon 3D model of an artifact.
public enum ArtifactShape: String, Codable, CaseIterable, Sendable {
    case stele, statue, seatedStatue, pairStatue, groupStatue, bust, colossalHead
    case mask, palette, papyrus, ostracon, tablet, jewellery, pectoral
    case coffin, boat, portraitPanel, reliefSlab, vessel, statuette, block
}

/// Footprint in the dig grid.
public enum ArtifactSize: String, Codable, CaseIterable, Sendable {
    case small   // 1 x 1
    case medium  // 2 x 1
    case large   // 2 x 2
    case huge    // 3 x 2

    public var footprint: (w: Int, h: Int) {
        switch self {
        case .small: return (1, 1)
        case .medium: return (2, 1)
        case .large: return (2, 2)
        case .huge: return (3, 2)
        }
    }
}

/// One hieroglyphic sign inside an inscription.
public struct InscriptionSign: Codable, Sendable, Equatable {
    /// Gardiner sign-list code, e.g. "G1".
    public let gardiner: String
    /// The Unicode character (Egyptian Hieroglyphs block, U+13000...).
    public let char: String
    /// How the sign reads here, in simple Latin letters (e.g. "p", "nfr", "ra"), or "(det.)" for a silent determinative.
    public let reading: String

    public init(gardiner: String, char: String, reading: String) {
        self.gardiner = gardiner; self.char = char; self.reading = reading
    }
}

public struct InscriptionSpec: Codable, Sendable, Equatable {
    public let signs: [InscriptionSign]
    /// Egyptological transliteration or simplified reading, e.g. "ptwlmys".
    public let transliteration: String
    /// English meaning.
    public let translation: String
    /// true = this text really appears on the object; false = a related, real Egyptian word/name chosen for teaching.
    public let isOnObject: Bool
    /// One-sentence honest note, e.g. "The name Ptolemy as written in the cartouches of the Rosetta Stone."
    public let note: String

    public init(signs: [InscriptionSign], transliteration: String, translation: String, isOnObject: Bool, note: String) {
        self.signs = signs; self.transliteration = transliteration; self.translation = translation
        self.isOnObject = isOnObject; self.note = note
    }
}

public enum QuizTopic: String, Codable, CaseIterable, Sendable {
    case artifact, history, law, religion, writing, archaeology, dailyLife
}

public struct QuizQuestion: Codable, Identifiable, Sendable, Equatable {
    public let id: String
    public let topic: QuizTopic
    public let prompt: String
    /// Exactly four choices.
    public let choices: [String]
    /// Index into `choices` of the correct answer.
    public let answer: Int
    /// Shown after answering; one or two factual sentences.
    public let explanation: String

    public init(id: String, topic: QuizTopic, prompt: String, choices: [String], answer: Int, explanation: String) {
        self.id = id; self.topic = topic; self.prompt = prompt; self.choices = choices
        self.answer = answer; self.explanation = explanation
    }
}

public struct ArtifactSpec: Identifiable, Sendable {
    public let id: String
    public let name: String
    public let siteID: String
    /// The star find of the site. Exactly one per site.
    public let isHeadline: Bool
    public let shape: ArtifactShape
    public let size: ArtifactSize
    /// e.g. "Painted limestone"
    public let material: String
    /// e.g. "Old Kingdom"
    public let period: String
    /// e.g. "4th Dynasty"
    public let dynasty: String
    /// e.g. "c. 2600 BC"
    public let dateText: String
    /// Who found it, when and how. One or two sentences.
    public let discovery: String
    /// Where the real object is today.
    public let currentLocation: String
    /// Two or three sentences for the museum label.
    public let summary: String
    /// 3-5 short stand-alone facts.
    public let facts: [String]
    public let inscription: InscriptionSpec?
    /// Three catalogue questions answerable from the fields above.
    public let catalogueQuestions: [QuizQuestion]
    /// Dominant colour of the real object, 0xRRGGBB, for the cartoon model.
    public let colorHex: UInt32
    /// Secondary/accent colour, 0xRRGGBB.
    public let accentHex: UInt32

    public init(id: String, name: String, siteID: String, isHeadline: Bool, shape: ArtifactShape, size: ArtifactSize,
                material: String, period: String, dynasty: String, dateText: String, discovery: String,
                currentLocation: String, summary: String, facts: [String], inscription: InscriptionSpec?,
                catalogueQuestions: [QuizQuestion], colorHex: UInt32, accentHex: UInt32) {
        self.id = id; self.name = name; self.siteID = siteID; self.isHeadline = isHeadline; self.shape = shape
        self.size = size; self.material = material; self.period = period; self.dynasty = dynasty
        self.dateText = dateText; self.discovery = discovery; self.currentLocation = currentLocation
        self.summary = summary; self.facts = facts; self.inscription = inscription
        self.catalogueQuestions = catalogueQuestions; self.colorHex = colorHex; self.accentHex = accentHex
    }
}

public struct SiteSpec: Identifiable, Sendable {
    public let id: String
    /// 0-based order in the campaign.
    public let index: Int
    public let name: String
    /// Ancient name with meaning if known, e.g. "Set Maat, 'The Place of Truth'".
    public let ancientName: String?
    /// Modern governorate / nearest town.
    public let modernLocation: String
    public let latitude: Double
    public let longitude: Double
    public let terrain: Terrain
    public let hazard: SiteHazard
    /// Main period of the remains, e.g. "New Kingdom, c. 1550-1070 BC".
    public let era: String
    /// What the place is and why it matters. 2-3 sentences.
    public let intro: String
    /// In-world field-journal entry from the mentor on arrival. May have a fictional voice, but every claim about the past must be true.
    public let journal: String
    /// 3-5 short stand-alone facts.
    public let facts: [String]
    public let headlineArtifactID: String

    public init(id: String, index: Int, name: String, ancientName: String?, modernLocation: String,
                latitude: Double, longitude: Double, terrain: Terrain, hazard: SiteHazard, era: String,
                intro: String, journal: String, facts: [String], headlineArtifactID: String) {
        self.id = id; self.index = index; self.name = name; self.ancientName = ancientName
        self.modernLocation = modernLocation; self.latitude = latitude; self.longitude = longitude
        self.terrain = terrain; self.hazard = hazard; self.era = era; self.intro = intro
        self.journal = journal; self.facts = facts; self.headlineArtifactID = headlineArtifactID
    }
}

/// One site plus everything found there. Each Sites/SiteNN_*.swift file defines one of these.
public struct SiteBundle: Sendable {
    public let site: SiteSpec
    public let artifacts: [ArtifactSpec]
    public init(site: SiteSpec, artifacts: [ArtifactSpec]) { self.site = site; self.artifacts = artifacts }
}

/// Everyday small finds that turn up at any dig.
public struct MinorFindSpec: Identifiable, Sendable {
    public let id: String
    public let name: String
    /// One factual sentence about this kind of object.
    public let blurb: String
    /// Relative worth, 3 (common sherd) ... 40 (rare).
    public let valueFactor: Double
    /// Relative frequency weight, 1 (rare) ... 10 (very common).
    public let weight: Double
    public let colorHex: UInt32

    public init(id: String, name: String, blurb: String, valueFactor: Double, weight: Double, colorHex: UInt32) {
        self.id = id; self.name = name; self.blurb = blurb; self.valueFactor = valueFactor
        self.weight = weight; self.colorHex = colorHex
    }
}

// MARK: - Hieroglyphs

public enum GlyphKind: String, Codable, CaseIterable, Sendable {
    case uniliteral, biliteral, triliteral, logogram, determinative, numeral
}

public struct GlyphSpec: Identifiable, Sendable {
    /// Gardiner code, e.g. "G1". Unique.
    public let id: String
    public let char: String
    public let kind: GlyphKind
    /// Transliteration in simple Latin letters as used in the game (e.g. "a", "nfr"); for numerals the value ("10").
    public let sound: String
    /// Egyptological transliteration symbol where it differs (e.g. "ꜣ"), else same as sound.
    public let egyptological: String
    /// Rough pronunciation help, e.g. "a as in father".
    public let sayAs: String
    /// What the picture shows, e.g. "Egyptian vulture".
    public let depicts: String
    /// A short memory hook or usage note.
    public let note: String
    /// 1-based lesson that introduces it.
    public let lesson: Int

    public init(id: String, char: String, kind: GlyphKind, sound: String, egyptological: String,
                sayAs: String, depicts: String, note: String, lesson: Int) {
        self.id = id; self.char = char; self.kind = kind; self.sound = sound
        self.egyptological = egyptological; self.sayAs = sayAs; self.depicts = depicts
        self.note = note; self.lesson = lesson
    }
}

public struct WordSpec: Identifiable, Sendable {
    public let id: String
    public let signs: [InscriptionSign]
    public let transliteration: String
    public let meaning: String
    public let note: String
    public let lesson: Int

    /// The signs joined for display.
    public var display: String { signs.map(\.char).joined() }

    public init(id: String, signs: [InscriptionSign], transliteration: String, meaning: String, note: String, lesson: Int) {
        self.id = id; self.signs = signs; self.transliteration = transliteration
        self.meaning = meaning; self.note = note; self.lesson = lesson
    }
}

public struct LessonSpec: Identifiable, Sendable {
    /// 1-based.
    public let id: Int
    public let title: String
    /// What this lesson teaches and why, 2-4 sentences. Factual.
    public let intro: String
    /// Site index at which the lesson becomes available in the tent.
    public let unlockSiteIndex: Int

    public init(id: Int, title: String, intro: String, unlockSiteIndex: Int) {
        self.id = id; self.title = title; self.intro = intro; self.unlockSiteIndex = unlockSiteIndex
    }
}

// MARK: - Knowledge

public struct JournalEntry: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let topic: QuizTopic
    /// 80-160 words, factual.
    public let body: String
    /// Site index at which this entry appears in the journal.
    public let unlockSiteIndex: Int

    public init(id: String, title: String, topic: QuizTopic, body: String, unlockSiteIndex: Int) {
        self.id = id; self.title = title; self.topic = topic; self.body = body; self.unlockSiteIndex = unlockSiteIndex
    }
}
