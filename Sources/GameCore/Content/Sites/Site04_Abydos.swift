import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site04 = SiteBundle(
        site: SiteSpec(
            id: "abydos", index: 4, name: "Abydos", ancientName: "Abdju",
            modernLocation: "Sohag Governorate, near El Balyana",
            latitude: 26.1897, longitude: 31.9183, terrain: .temple, hazard: .collapsedMudbrick,
            era: "Early Dynastic Period to Roman times",
            intro: "Abydos was the burial ground of Egypt's earliest kings and later the chief cult centre of Osiris, god of the dead. Pilgrims came here for many centuries, and the temple of Seti I preserves a famous list of earlier kings carved in stone.",
            journal: "Abydos is where you learn to sieve. In 1903 Flinders Petrie found a tiny ivory king in a storeroom of the old temple at Kom el-Sultan, but the head was missing. When he read the name of Khufu on it, he stopped work and had the debris sieved until the head turned up about three weeks later. Small finds hide in loose soil. Every bucket goes through the sieve today, and I will check it.",
            facts: [
                "Kings of the 1st Dynasty were buried at Umm el-Qa'ab, in the desert behind Abydos.",
                "Egyptians believed Abydos was the burial place of the god Osiris.",
                "The Abydos King List in Seti I's temple names 76 earlier kings.",
                "The temple at Kom el-Sultan belonged to Khentyamentiu, a god later merged with Osiris.",
            ],
            headlineArtifactID: "abydos_khufu_statuette"),
        artifacts: [
            ArtifactSpec(
                id: "abydos_khufu_statuette", name: "Ivory Statuette of Khufu",
                siteID: "abydos", isHeadline: true,
                shape: .statuette, size: .small,
                material: "Ivory",
                period: "Old Kingdom (date debated)", dynasty: "4th Dynasty, or possibly 26th Dynasty",
                dateText: "c. 2550 BC if made in Khufu's lifetime",
                discovery: "Found by Flinders Petrie in 1903 in a temple storeroom at Kom el-Sultan, Abydos. The body was found first; the head was recovered about three weeks later after the debris was sieved.",
                currentLocation: "Egyptian Museum, Cairo (JE 36143)",
                summary: "A tiny seated figure of King Khufu wearing the Red Crown of Lower Egypt and holding a flail. Khufu built the Great Pyramid, yet this 7.5 cm statuette is often called his only complete three-dimensional portrait. Some scholars think it was made long after his reign.",
                facts: [
                    "It is only about 7.5 cm high.",
                    "Khufu's Horus name, Medjedu, is carved beside his right knee.",
                    "Faint traces of his cartouche survive on the left side.",
                    "Zahi Hawass has argued it is a much later votive figure, perhaps of the 26th Dynasty.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "Aa1", char: "\u{1340D}", reading: "kh"),
                        InscriptionSign(gardiner: "G43", char: "\u{13171}", reading: "w"),
                        InscriptionSign(gardiner: "I9", char: "\u{13191}", reading: "f"),
                        InscriptionSign(gardiner: "G43", char: "\u{13171}", reading: "w"),
                    ],
                    transliteration: "ḫwfw",
                    translation: "Khufu",
                    isOnObject: false,
                    note: "Khufu's name in its common short spelling; on the statuette only faint traces of his cartouche survive beside his Horus name Medjedu."),
                catalogueQuestions: [
                    QuizQuestion(id: "abydos_khufu_statuette.q1", topic: .artifact,
                                 prompt: "About how tall is the statuette of Khufu?",
                                 choices: ["About 75 cm", "About 2 m", "About 7.5 cm", "About 30 cm"], answer: 2,
                                 explanation: "The ivory figure is only about 7.5 cm high."),
                    QuizQuestion(id: "abydos_khufu_statuette.q2", topic: .artifact,
                                 prompt: "Which crown does Khufu wear on the statuette?",
                                 choices: ["White Crown", "Red Crown", "Atef crown", "Blue Crown"], answer: 1,
                                 explanation: "He wears the Red Crown of Lower Egypt."),
                    QuizQuestion(id: "abydos_khufu_statuette.q3", topic: .artifact,
                                 prompt: "How long after the body was found did the head turn up?",
                                 choices: ["The same afternoon", "Three years later", "It was never found", "About three weeks later"], answer: 3,
                                 explanation: "Petrie had the debris sieved, and the head was found about three weeks later."),
                ],
                colorHex: 0xE8DCC0, accentHex: 0xB89F78),
        ])
}
