import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site01 = SiteBundle(
        site: SiteSpec(
            id: "saqqara", index: 1, name: "Saqqara", ancientName: nil,
            modernLocation: "Giza Governorate, west of ancient Memphis",
            latitude: 29.8713, longitude: 31.2165, terrain: .necropolis, hazard: .sandSlump,
            era: "Early Dynastic Period to Roman times",
            intro: "Saqqara was the main cemetery of Memphis, Egypt's first capital, for about 3,000 years. Kings and officials were buried here from the 1st Dynasty onward, and Djoser's Step Pyramid, the earliest large building made entirely of stone, still towers over the plateau.",
            journal: "Week two, and you have earned a trowel. In 1850 Auguste Mariette came here and uncovered the buried avenue of sphinxes leading to the Serapeum, the catacomb of the sacred Apis bulls. Near that avenue he found a painted scribe whose crystal eyes still seem alive. His excavation journal was later lost, so nobody knows exactly where the statue lay. That is why I make you write everything down, every day.",
            facts: [
                "Djoser's Step Pyramid is traditionally credited to his official Imhotep.",
                "Mariette began uncovering the Serapeum, burial place of the Apis bulls, in 1850.",
                "The Pyramid of Unas at Saqqara contains the earliest known Pyramid Texts.",
                "Saqqara is part of the UNESCO World Heritage Site 'Memphis and its Necropolis'.",
            ],
            headlineArtifactID: "saqqara_seated_scribe"),
        artifacts: [
            ArtifactSpec(
                id: "saqqara_seated_scribe", name: "The Seated Scribe",
                siteID: "saqqara", isHeadline: true,
                shape: .seatedStatue, size: .medium,
                material: "Painted limestone; eyes of magnesite and rock crystal held by copper",
                period: "Old Kingdom", dynasty: "4th or 5th Dynasty",
                dateText: "c. 2600-2350 BC",
                discovery: "Found by Auguste Mariette at Saqqara in 1850, north of the avenue of sphinxes leading to the Serapeum. His excavation journal was lost, so the exact findspot is unknown.",
                currentLocation: "Musée du Louvre, Paris (E 3023)",
                summary: "A scribe sits cross-legged with a partly unrolled papyrus on his lap; the reed pen once in his right hand is lost. His inlaid eyes give him an unusually lifelike gaze. His name and title, probably carved on a separate base, do not survive.",
                facts: [
                    "It stands 53.7 cm high.",
                    "The French name 'Scribe accroupi' (crouching scribe) is misleading: he sits cross-legged.",
                    "Each eye is held in place by two small copper clips.",
                    "His skin is painted reddish-brown and his kilt white.",
                    "In 2022-23 it was lent to the Louvre-Lens for that museum's 10th anniversary.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "Y3", char: "\u{133DE}", reading: "ssh"),
                        InscriptionSign(gardiner: "A1", char: "\u{13000}", reading: "(det.)"),
                    ],
                    transliteration: "sš",
                    translation: "scribe",
                    isOnObject: false,
                    note: "The word for 'scribe', written with the scribe's palette, water pot and pen case plus a seated man; the statue's own name label is lost."),
                catalogueQuestions: [
                    QuizQuestion(id: "saqqara_seated_scribe.q1", topic: .artifact,
                                 prompt: "What does the scribe hold open on his lap?",
                                 choices: ["A wooden tablet", "A clay tablet", "A leather scroll", "A papyrus"], answer: 3,
                                 explanation: "He holds a partly unrolled papyrus on his lap."),
                    QuizQuestion(id: "saqqara_seated_scribe.q2", topic: .artifact,
                                 prompt: "Who found the Seated Scribe?",
                                 choices: ["Flinders Petrie", "Auguste Mariette", "Howard Carter", "Ludwig Borchardt"], answer: 1,
                                 explanation: "Auguste Mariette found it at Saqqara in 1850."),
                    QuizQuestion(id: "saqqara_seated_scribe.q3", topic: .artifact,
                                 prompt: "Why is the exact findspot of the statue unknown?",
                                 choices: ["It was bought from a dealer", "It was found by tomb robbers", "Mariette's excavation journal was lost", "It was found underwater"], answer: 2,
                                 explanation: "Mariette's excavation journal was lost, so the precise spot was never recorded for us."),
                ],
                colorHex: 0xA8553A, accentHex: 0xF2EEE3),
        ])
}
