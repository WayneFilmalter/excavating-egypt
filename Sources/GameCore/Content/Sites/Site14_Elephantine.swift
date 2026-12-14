import Foundation

extension SiteContent {
    static let site14 = SiteBundle(
        site: SiteSpec(
            id: "elephantine", index: 14, name: "Elephantine Island", ancientName: "Abu, 'Elephant'; Yeb in the Aramaic papyri",
            modernLocation: "Aswan, Aswan Governorate",
            latitude: 24.0860, longitude: 32.8860, terrain: .riverbank, hazard: .collapsedMudbrick,
            era: "Early Dynastic to Roman; Persian-period papyri, 5th century BC",
            intro: "An island in the Nile at the First Cataract, Elephantine was Egypt's southern frontier town for thousands of years. In the 5th century BC, under Persian rule, it housed a garrison that included a Jewish community, whose Aramaic letters and contracts survived in the ruins of their mudbrick houses.",
            journal: "The papyri here were not found in a tomb but in the rubble of ordinary houses, which is why I asked you to brush, not shovel. In 1907 Otto Rubensohn's German team pulled Aramaic letters from this mound, among them a plea to rebuild a temple that had been torn down. These people argued, married, borrowed money and prayed, and their words survived in the dry earth. Handle every scrap as if it were a voice.",
            facts: [
                "The Egyptian name Abu means 'elephant'; ivory from the south was traded through the island.",
                "A Jewish garrison community served here under Persian rule in the 5th century BC.",
                "The island's main temples honoured the goddess Satet and the ram-headed god Khnum.",
                "German excavations at Elephantine in 1906-1908 recovered many Aramaic papyri.",
            ],
            headlineArtifactID: "elephantine_petition_to_bagohi"),
        artifacts: [
            ArtifactSpec(
                id: "elephantine_petition_to_bagohi", name: "Petition to Bagohi (Elephantine Temple Papyrus)",
                siteID: "elephantine", isHeadline: true,
                shape: .papyrus, size: .small, material: "Papyrus, ink (Aramaic)",
                period: "Late Period (First Persian Period)", dynasty: "27th Dynasty (Persian)", dateText: "407 BC (year 17 of Darius II)",
                discovery: "Excavated on Elephantine by the German expedition of Otto Rubensohn and Friedrich Zucker in 1906-1907; Eduard Sachau published it in 1907.",
                currentLocation: "Ägyptisches Museum und Papyrussammlung, Berlin (P. 13495)",
                summary: "A draft letter in Aramaic from Yedaniah and the priests of the Jewish community to Bagohi, Persian governor of Judah. They report that their temple of YHW at Elephantine was destroyed in 410 BC and ask for permission to rebuild it.",
                facts: [
                    "The letter says the temple was wrecked by priests of the god Khnum with a local Persian commander.",
                    "It is dated to the 20th of Marheshvan, year 17 of King Darius II: 407 BC.",
                    "Scholars catalogue it as TAD A4.7; a second draft of the same letter also survives.",
                    "A short memorandum, also in Berlin, records that permission to rebuild was given.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "W9", char: "\u{133B8}", reading: "chnm"),
                        InscriptionSign(gardiner: "E10", char: "\u{130DD}", reading: "(det.)"),
                    ],
                    transliteration: "chnmw",
                    translation: "Khnum, ram-headed god of Elephantine",
                    isOnObject: false,
                    note: "The papyrus is written in Aramaic; this is the Egyptian name of Khnum, whose priests the letter blames for destroying the temple."),
                catalogueQuestions: [
                    QuizQuestion(id: "elephantine_petition_to_bagohi.q1", topic: .artifact,
                                 prompt: "In what language is the Petition to Bagohi written?",
                                 choices: ["Greek", "Hieroglyphic Egyptian", "Aramaic", "Latin"],
                                 answer: 2,
                                 explanation: "The petition is written in Aramaic, the official language of the Persian empire."),
                    QuizQuestion(id: "elephantine_petition_to_bagohi.q2", topic: .artifact,
                                 prompt: "What did the writers of the petition ask for?",
                                 choices: ["Permission to rebuild their temple", "Lower taxes on grain", "Release of prisoners", "Ships for the garrison"],
                                 answer: 0,
                                 explanation: "Yedaniah and the priests asked Bagohi for permission to rebuild their destroyed temple of YHW."),
                    QuizQuestion(id: "elephantine_petition_to_bagohi.q3", topic: .artifact,
                                 prompt: "Where is the papyrus kept today?",
                                 choices: ["Egyptian Museum, Cairo", "British Museum, London", "Louvre, Paris", "Ägyptisches Museum und Papyrussammlung, Berlin"],
                                 answer: 3,
                                 explanation: "It is held in Berlin as P. 13495."),
                ],
                colorHex: 0xC8A97A, accentHex: 0x3B2C20),
        ])
}
