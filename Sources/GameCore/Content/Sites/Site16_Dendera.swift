import Foundation

extension SiteContent {
    static let site16 = SiteBundle(
        site: SiteSpec(
            id: "dendera", index: 16, name: "Dendera Temple Complex", ancientName: "Iunet (Greek Tentyris)",
            modernLocation: "Dendera, near Qena, Qena Governorate",
            latitude: 26.1418, longitude: 32.6703, terrain: .temple, hazard: .none,
            era: "Late Ptolemaic and Roman periods, 1st century BC - 2nd century AD",
            intro: "Dendera's great temple of the goddess Hathor was built in the last century of Ptolemaic rule and finished under the Roman emperors. It is one of the best preserved temples in Egypt, with roof chapels for Osiris and painted astronomical ceilings.",
            journal: "Climb up to the roof chapels with me. Up here, in a chapel of Osiris, a round sky map was carved into the ceiling. Vivant Denon drew it during Napoleon's expedition, and in 1821 men working for the dealer Saulnier cut it out with saws and gunpowder and shipped it to Paris. What you see overhead now is a cast. I want you to remember both halves of that story: the brilliance of the carving and the cost of taking it.",
            facts: [
                "The temple was dedicated to Hathor, goddess of love, music and joy.",
                "A relief on the back wall shows Cleopatra VII with her son Caesarion.",
                "The temple is surrounded by a massive mudbrick enclosure wall.",
                "Vivant Denon drew the zodiac during Napoleon's expedition and published it in 1802.",
            ],
            headlineArtifactID: "dendera_zodiac"),
        artifacts: [
            ArtifactSpec(
                id: "dendera_zodiac", name: "Dendera Zodiac",
                siteID: "dendera", isHeadline: true,
                shape: .reliefSlab, size: .huge, material: "Sandstone",
                period: "Ptolemaic Period", dynasty: "Late Ptolemaic", dateText: "c. 50 BC",
                discovery: "Carved in the ceiling of an Osiris chapel on the temple roof; cut out in 1821 by Claude Lelorrain for the dealer Sébastien Saulnier and taken to Paris.",
                currentLocation: "Musée du Louvre, Paris (D 38); a cast replaces it at Dendera",
                summary: "A round map of the sky, about 2.5 m across, showing the signs of the zodiac, constellations and the decans used to tell time at night. The Louvre dates it to about 50 BC. Its removal and its age set off a heated debate in 1820s France.",
                facts: [
                    "The zodiac includes the bull of Taurus and the scales of Libra.",
                    "It was blasted and sawn out of the ceiling in 1821 with the pasha's permission.",
                    "It was shown in the Royal Library in Paris from 1822 and moved to the Louvre in 1922.",
                    "Some early scholars wrongly argued it was thousands of years old.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "O28", char: "\u{1327A}", reading: "iwn"),
                        InscriptionSign(gardiner: "N35", char: "\u{13216}", reading: "n"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "O49", char: "\u{13296}", reading: "(det.)"),
                    ],
                    transliteration: "iwnt",
                    translation: "Iunet, the Egyptian name of Dendera",
                    isOnObject: false,
                    note: "The ancient name of Dendera, ending with the town sign; chosen for teaching, not copied from the zodiac."),
                catalogueQuestions: [
                    QuizQuestion(id: "dendera_zodiac.q1", topic: .artifact,
                                 prompt: "In which year was the Dendera Zodiac cut out of the temple ceiling?",
                                 choices: ["1799", "1821", "1922", "1954"],
                                 answer: 1,
                                 explanation: "Claude Lelorrain removed it in 1821 for the dealer Sébastien Saulnier."),
                    QuizQuestion(id: "dendera_zodiac.q2", topic: .artifact,
                                 prompt: "Where is the original Dendera Zodiac today?",
                                 choices: ["Egyptian Museum, Cairo", "British Museum, London", "Neues Museum, Berlin", "Musée du Louvre, Paris"],
                                 answer: 3,
                                 explanation: "The zodiac has been in the Louvre since 1922; a cast fills its place at Dendera."),
                    QuizQuestion(id: "dendera_zodiac.q3", topic: .artifact,
                                 prompt: "About when does the Louvre date the zodiac?",
                                 choices: ["c. 50 BC", "c. 1350 BC", "c. 2600 BC", "c. AD 400"],
                                 answer: 0,
                                 explanation: "The Louvre dates the zodiac to about 50 BC, in the late Ptolemaic period."),
                ],
                colorHex: 0xC4A57A, accentHex: 0x7A6045),
        ])
}
