import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site03 = SiteBundle(
        site: SiteSpec(
            id: "hierakonpolis", index: 3, name: "Hierakonpolis",
            ancientName: "Nekhen; Greek Hierakonpolis, 'City of the Hawk'",
            modernLocation: "Kom el-Ahmar, west bank of the Nile between Esna and Edfu",
            latitude: 25.0975, longitude: 32.7795, terrain: .village, hazard: .rubbleFill,
            era: "Predynastic and Early Dynastic Periods, before c. 2700 BC",
            intro: "Nekhen, called Hierakonpolis ('City of the Hawk') by the Greeks, was one of the great centres of Upper Egypt while the Egyptian state was forming. Its falcon god, a form of Horus, became the god of kingship, and its temple held some of the earliest royal monuments ever found.",
            journal: "Hierakonpolis teaches patience. In 1897-98 James Quibell and Frederick Green dug a mass of early temple objects here, the 'Main Deposit'. Among them was the Narmer Palette. Their two accounts do not agree exactly on where it lay, which is why from today you record every find with a measured position and depth. The volunteer who arrived with bare hands is becoming a recorder. I'm proud of you.",
            facts: [
                "Nekhen's falcon god was a form of Horus, the god linked with kingship.",
                "The Main Deposit also held the Scorpion Macehead, named after an early king.",
                "Tomb 100, the 'Painted Tomb', found here in the late 1890s, has very early wall paintings.",
                "Across the river lay Nekheb (El-Kab), home of the vulture goddess Nekhbet.",
            ],
            headlineArtifactID: "hierakonpolis_narmer_palette"),
        artifacts: [
            ArtifactSpec(
                id: "hierakonpolis_narmer_palette", name: "The Narmer Palette",
                siteID: "hierakonpolis", isHeadline: true,
                shape: .palette, size: .medium,
                material: "Siltstone",
                period: "Early Dynastic Period", dynasty: "Dynasty 0 / early 1st Dynasty",
                dateText: "c. 3100 BC",
                discovery: "Found in 1897-98 by James Quibell and Frederick Green in the 'Main Deposit' of the early temple at Nekhen. Green's report places it in a different layer, a metre or two away.",
                currentLocation: "Egyptian Museum, Cairo (JE 32169)",
                summary: "A shield-shaped ceremonial palette carved on both faces. On one side King Narmer, in the White Crown, strikes a kneeling captive; on the other he wears the Red Crown, and two long-necked beasts entwine around the circle where cosmetics could be ground.",
                facts: [
                    "It is about 64 cm tall.",
                    "Narmer's name appears in a serekh at the top of both sides, between two cow heads.",
                    "His name is written with a catfish (nꜥr) and a chisel (mr).",
                    "The long-necked creatures with entwined necks are called serpopards.",
                    "It is one of the earliest monuments to show a named Egyptian king.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "K8", char: "\u{131A2}", reading: "nar"),
                        InscriptionSign(gardiner: "U23", char: "\u{1334B}", reading: "mr"),
                    ],
                    transliteration: "nꜥr-mr",
                    translation: "Narmer",
                    isOnObject: true,
                    note: "The king's name in the serekh at the top of both faces of the palette: a catfish above a chisel."),
                catalogueQuestions: [
                    QuizQuestion(id: "hierakonpolis_narmer_palette.q1", topic: .artifact,
                                 prompt: "Which crown does Narmer wear while striking the captive?",
                                 choices: ["Red Crown", "White Crown", "Double Crown", "Blue Crown"], answer: 1,
                                 explanation: "On the smiting side Narmer wears the White Crown of Upper Egypt."),
                    QuizQuestion(id: "hierakonpolis_narmer_palette.q2", topic: .artifact,
                                 prompt: "What stone is the palette carved from?",
                                 choices: ["Granite", "Ivory", "Limestone", "Siltstone"], answer: 3,
                                 explanation: "The palette is carved from dark grey-green siltstone."),
                    QuizQuestion(id: "hierakonpolis_narmer_palette.q3", topic: .artifact,
                                 prompt: "Which two signs spell Narmer's name?",
                                 choices: ["A catfish and a chisel", "A hawk and a sun disc", "A cobra and a reed", "A bull and a mace"], answer: 0,
                                 explanation: "Narmer's name is written with a catfish (nꜥr) and a chisel (mr)."),
                ],
                colorHex: 0x5E6656, accentHex: 0x8A9180),
        ])
}
