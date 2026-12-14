import Foundation

extension SiteContent {
    static let site20 = SiteBundle(
        site: SiteSpec(
            id: "rosetta", index: 20, name: "Fort Julien, Rosetta (Rashid)", ancientName: nil,
            modernLocation: "Near Rashid, Beheira Governorate",
            latitude: 31.4397, longitude: 30.3894, terrain: .delta, hazard: .rubbleFill,
            era: "Ptolemaic decree of 196 BC, reused in a Mamluk fort of the 1470s",
            intro: "Near the mouth of the Rosetta branch of the Nile stands a fort built by the Mamluk sultan Qaitbay and later renamed Fort Julien by the French. In July 1799 French soldiers strengthening its walls found an inscribed slab built into it: the Rosetta Stone.",
            journal: "Every reader of hieroglyphs owes something to this spot. In July 1799 Lieutenant Pierre-François Bouchard noticed writing on a stone in the old wall his men were rebuilding. It had been carved for a temple, probably somewhere inland, and reused as building material centuries later. Its three scripts let Champollion crack hieroglyphs in 1822. You have been reading signs with me all campaign; this is where that became possible.",
            facts: [
                "The fort was built for Sultan Qaitbay and finished, by one account, in 1479.",
                "French soldiers under Colonel d'Hautpoul were strengthening the fort in July 1799.",
                "The British took the stone under the Capitulation of Alexandria in 1801.",
                "Later searches of the site found no more pieces of the original stele.",
            ],
            headlineArtifactID: "rosetta_rosetta_stone"),
        artifacts: [
            ArtifactSpec(
                id: "rosetta_rosetta_stone", name: "Rosetta Stone",
                siteID: "rosetta", isHeadline: true,
                shape: .stele, size: .large, material: "Granodiorite",
                period: "Ptolemaic Period", dynasty: "Ptolemaic Dynasty (Ptolemy V)", dateText: "196 BC",
                discovery: "Found in July 1799 by French soldiers under Lieutenant Pierre-François Bouchard, built into an old wall of Fort Julien near Rashid (Rosetta).",
                currentLocation: "British Museum, London (EA 24)",
                summary: "Part of a stele carrying a decree issued by a council of priests at Memphis in 196 BC in honour of Ptolemy V. The same text is written in hieroglyphs, demotic and Greek, which let scholars use the Greek to unlock the Egyptian scripts.",
                facts: [
                    "It is 112.3 cm high, 75.7 cm wide and weighs about 760 kg.",
                    "It is only a fragment; the original stele was taller, with more hieroglyphic lines.",
                    "Champollion announced his decipherment of the hieroglyphs in Paris in 1822.",
                    "It has been on display in the British Museum almost continuously since 1802.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "Q3", char: "\u{132AA}", reading: "p"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "V4", char: "\u{1336F}", reading: "wA"),
                        InscriptionSign(gardiner: "E23", char: "\u{130ED}", reading: "l"),
                        InscriptionSign(gardiner: "Aa15", char: "\u{1341D}", reading: "m"),
                        InscriptionSign(gardiner: "M17", char: "\u{131CB}", reading: "i"),
                        InscriptionSign(gardiner: "M17", char: "\u{131CB}", reading: "i"),
                        InscriptionSign(gardiner: "S29", char: "\u{132F4}", reading: "s"),
                    ],
                    transliteration: "ptwlmys",
                    translation: "Ptolemy",
                    isOnObject: true,
                    note: "The name Ptolemy as written in the cartouches of the Rosetta Stone, the name Young and Champollion used to start decipherment; the lion stands for Greek 'l'."),
                catalogueQuestions: [
                    QuizQuestion(id: "rosetta_rosetta_stone.q1", topic: .artifact,
                                 prompt: "Which three scripts are carved on the Rosetta Stone?",
                                 choices: ["Hieroglyphs, hieratic and Latin", "Hieroglyphs, demotic and Greek", "Demotic, Coptic and Aramaic", "Greek, Latin and Arabic"],
                                 answer: 1,
                                 explanation: "The decree is written in hieroglyphs, demotic and Greek."),
                    QuizQuestion(id: "rosetta_rosetta_stone.q2", topic: .artifact,
                                 prompt: "In which year was the Rosetta Stone found?",
                                 choices: ["1822", "1801", "1799", "1896"],
                                 answer: 2,
                                 explanation: "French soldiers found it at Fort Julien in July 1799."),
                    QuizQuestion(id: "rosetta_rosetta_stone.q3", topic: .artifact,
                                 prompt: "In honour of which king was the decree issued?",
                                 choices: ["Ramesses II", "Cleopatra VII", "Alexander the Great", "Ptolemy V"],
                                 answer: 3,
                                 explanation: "Priests at Memphis issued the decree in 196 BC in honour of Ptolemy V."),
                ],
                colorHex: 0x3C3D40, accentHex: 0xB8B2A6),
        ])
}
