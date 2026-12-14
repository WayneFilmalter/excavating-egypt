import Foundation

extension SiteContent {
    static let site12 = SiteBundle(
        site: SiteSpec(
            id: "merneptah_temple", index: 12, name: "Temple of Merneptah, Thebes", ancientName: nil,
            modernLocation: "West Bank, Luxor, Luxor Governorate",
            latitude: 25.7250, longitude: 32.6065, terrain: .desertSand, hazard: .fallenBlocks,
            era: "New Kingdom, 19th Dynasty, c. 1213-1203 BC",
            intro: "On the west bank at Thebes, Merneptah, son and successor of Ramesses II, built his mortuary temple with much stone taken from the nearby temple of Amenhotep III. Little stands today, but in 1896 its ruined forecourt gave up one of the most quoted inscriptions from ancient Egypt.",
            journal: "Welcome back. This is a humble-looking field of broken stone, but Flinders Petrie cleared it in 1896 and found a great granite stele in its ruins. The philologist Wilhelm Spiegelberg, reading it with him, was unsure of one name near the end; Petrie suggested Israel, and Spiegelberg agreed. Look at how Merneptah's builders reused older blocks here, and remember that a single word, carefully recorded, can matter as much as a hoard of gold. Slow and steady with the fallen masonry.",
            facts: [
                "Merneptah was the 13th son of Ramesses II and was probably in his fifties or sixties when he became king.",
                "His mortuary temple reused stone from the temple of Amenhotep III nearby.",
                "Flinders Petrie excavated the temple in 1896 and published it in Six Temples at Thebes (1897).",
                "Merneptah was buried in the Valley of the Kings, in tomb KV8.",
            ],
            headlineArtifactID: "merneptah_temple_israel_stele"),
        artifacts: [
            ArtifactSpec(
                id: "merneptah_temple_israel_stele", name: "Merneptah Stele (\"Israel Stele\")",
                siteID: "merneptah_temple", isHeadline: true,
                shape: .stele, size: .huge, material: "Black granite",
                period: "New Kingdom", dynasty: "19th Dynasty", dateText: "c. 1208 BC (Year 5 of Merneptah)",
                discovery: "Found by Flinders Petrie in 1896 in the ruins of Merneptah's mortuary temple at Thebes; Wilhelm Spiegelberg first translated it.",
                currentLocation: "Egyptian Museum, Cairo (JE 31408)",
                summary: "A granite slab over 3 m high celebrating Merneptah's victory over the Libyans and their allies in his fifth year. Its closing lines list defeated places in Canaan and include the name Israel, the earliest known mention of Israel outside the Bible.",
                facts: [
                    "The stele is over 3 metres (about 10 feet) high.",
                    "Merneptah's text was carved on the back of an older stele of Amenhotep III.",
                    "Most of the 28 lines describe the defeat of the Libyans and their allies.",
                    "Israel is written with the sign for a people, not a place, unlike the Canaanite towns.",
                    "It is often called the Israel Stele.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "Q3", char: "\u{132AA}", reading: "p"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "V28", char: "\u{1339B}", reading: "H"),
                        InscriptionSign(gardiner: "U6", char: "\u{13338}", reading: "mr"),
                        InscriptionSign(gardiner: "N35", char: "\u{13216}", reading: "n"),
                    ],
                    transliteration: "mr-n-ptH",
                    translation: "Merenptah, \"Beloved of Ptah\"",
                    isOnObject: true,
                    note: "The king's birth name, which appears in cartouches on the stele, shown here in a standard spelling with the god Ptah's name written first out of respect."),
                catalogueQuestions: [
                    QuizQuestion(id: "merneptah_temple_israel_stele.q1", topic: .artifact,
                                 prompt: "Who found the Merneptah Stele in 1896?",
                                 choices: ["Howard Carter", "Auguste Mariette", "Flinders Petrie", "Pierre Montet"],
                                 answer: 2,
                                 explanation: "Flinders Petrie found the stele in 1896 in Merneptah's mortuary temple at Thebes."),
                    QuizQuestion(id: "merneptah_temple_israel_stele.q2", topic: .artifact,
                                 prompt: "Whose older stele did Merneptah reuse for his inscription?",
                                 choices: ["Amenhotep III", "Thutmose III", "Hatshepsut", "Akhenaten"],
                                 answer: 0,
                                 explanation: "Merneptah's text was carved on the back of a stele of Amenhotep III."),
                    QuizQuestion(id: "merneptah_temple_israel_stele.q3", topic: .artifact,
                                 prompt: "Where is the Merneptah Stele today?",
                                 choices: ["British Museum, London", "Louvre, Paris", "Neues Museum, Berlin", "Egyptian Museum, Cairo"],
                                 answer: 3,
                                 explanation: "The stele is in the Egyptian Museum in Cairo, catalogued as JE 31408."),
                ],
                colorHex: 0x2E2B2A, accentHex: 0x8A7F72),
        ])
}
