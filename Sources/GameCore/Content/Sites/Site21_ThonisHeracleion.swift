import Foundation

extension SiteContent {
    static let site21 = SiteBundle(
        site: SiteSpec(
            id: "thonis_heracleion", index: 21, name: "Thonis-Heracleion", ancientName: "Thonis (Egyptian) and Heracleion (Greek), one city",
            modernLocation: "Under Abu Qir Bay, east of Alexandria",
            latitude: 31.3128, longitude: 30.1289, terrain: .seabed, hazard: .underwaterSilt,
            era: "Late Period to Ptolemaic, c. 6th-2nd centuries BC",
            intro: "Thonis-Heracleion was Egypt's great port of entry on the Mediterranean before Alexandria rose. Earthquakes, floods and soil liquefaction slowly drowned it, and the last of it was under the sea by the 8th century AD. Franck Goddio's IEASM team located it in Abu Qir Bay in 2000.",
            journal: "Check your air and your partner. Down here the silt settles back as fast as you fan it away, so work in short, patient strokes. Goddio's divers found a black stele on this seabed that settled an old puzzle: its text orders it set up in a town called Thonis, so Thonis and the Greeks' Heracleion were one place. It had been laid face down, its signs coated in clay, as if someone meant to protect it.",
            facts: [
                "Herodotus, Strabo and Diodorus mention the city, but its site was lost until 2000.",
                "Its great temple was dedicated to the god Amun-Gereb.",
                "Around 101 BC part of the city's ground collapsed through soil liquefaction.",
                "Two colossal Ptolemaic statues raised here are now displayed in the Grand Egyptian Museum.",
            ],
            headlineArtifactID: "thonis_heracleion_decree_of_sais"),
        artifacts: [
            ArtifactSpec(
                id: "thonis_heracleion_decree_of_sais", name: "Stele of Thonis-Heracleion (Decree of Saïs)",
                siteID: "thonis_heracleion", isHeadline: true,
                shape: .stele, size: .large, material: "Black granodiorite",
                period: "Late Period", dynasty: "30th Dynasty", dateText: "c. 380 BC (Year 1 of Nectanebo I)",
                discovery: "Discovered by Franck Goddio's IEASM team on the seabed at Thonis-Heracleion, in the area of the great temple, in 2000 or 2001 (sources differ on the year).",
                currentLocation: "National Museum of Alexandria (SCA 277)",
                summary: "A royal decree of Nectanebo I, first king of the 30th Dynasty, issued in his first year in favour of the temple of the goddess Neith at Saïs. It gives the temple a tenth of the customs dues collected at Thonis and of taxes on Greek trade at Naukratis.",
                facts: [
                    "The stele is nearly 2 m high.",
                    "A twin stele with the same decree was found at Naukratis in 1899.",
                    "The two texts differ only where each names the town where it was to stand.",
                    "It was found face down, with its hieroglyphs carefully coated in clay.",
                    "Its top shows Nectanebo I making offerings to the goddess Neith.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N35", char: "\u{13216}", reading: "n"),
                        InscriptionSign(gardiner: "M3", char: "\u{131B1}", reading: "kht"),
                        InscriptionSign(gardiner: "Aa1", char: "\u{1340D}", reading: "kh"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "D40", char: "\u{130A1}", reading: "(det.)"),
                        InscriptionSign(gardiner: "V30", char: "\u{1339F}", reading: "nb"),
                        InscriptionSign(gardiner: "I9", char: "\u{13191}", reading: "f"),
                    ],
                    transliteration: "nxt-nb.f",
                    translation: "Nakhtnebef (Nectanebo I), \"Strong one of his lord\"",
                    isOnObject: true,
                    note: "Nectanebo I's birth name, which the decree carries as its royal author; shown in a standard spelling that may differ in detail from the stele."),
                catalogueQuestions: [
                    QuizQuestion(id: "thonis_heracleion_decree_of_sais.q1", topic: .artifact,
                                 prompt: "Which king issued the Decree of Saïs?",
                                 choices: ["Nectanebo I", "Ptolemy V", "Psamtik I", "Ramesses II"],
                                 answer: 0,
                                 explanation: "The decree was issued by Nectanebo I in the first year of his reign, c. 380 BC."),
                    QuizQuestion(id: "thonis_heracleion_decree_of_sais.q2", topic: .artifact,
                                 prompt: "Which temple benefited from the decree?",
                                 choices: ["The temple of Amun at Karnak", "The temple of Hathor at Dendera", "The temple of Neith at Saïs", "The temple of Horus at Edfu"],
                                 answer: 2,
                                 explanation: "The decree granted the temple of Neith at Saïs a tenth of certain customs dues and taxes."),
                    QuizQuestion(id: "thonis_heracleion_decree_of_sais.q3", topic: .artifact,
                                 prompt: "Where was the twin of this stele found in 1899?",
                                 choices: ["Alexandria", "Naukratis", "Memphis", "Tanis"],
                                 answer: 1,
                                 explanation: "An almost identical stele was found at Naukratis in 1899."),
                ],
                colorHex: 0x1E1D1F, accentHex: 0x6E6A66),
        ])
}
