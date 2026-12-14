import Foundation

extension SiteContent {
    static let site13 = SiteBundle(
        site: SiteSpec(
            id: "abu_simbel", index: 13, name: "Abu Simbel", ancientName: nil,
            modernLocation: "Abu Simbel, Aswan Governorate",
            latitude: 22.3369, longitude: 31.6256, terrain: .cliffTomb, hazard: .sandSlump,
            era: "New Kingdom, 19th Dynasty, reign of Ramesses II (c. 1279-1213 BC)",
            intro: "Deep in Nubia, Ramesses II cut two temples into the sandstone cliff: the Great Temple, fronted by four seated colossi of the king, and the Small Temple of Hathor and Queen Nefertari. Drifting sand hid the Great Temple's entrance until 1817.",
            journal: "Feel that sand pouring back in? Belzoni fought the same battle in 1817, hiring local workmen to dig through the drift before he walked into the Great Temple on 1 August. Among the sculptures recorded from inside was a falcon-headed sphinx now in London. And remember: in the 1960s an international team cut these temples into blocks and rebuilt them higher up, out of reach of Lake Nasser. Archaeology is also about saving what we have.",
            facts: [
                "Johann Ludwig Burckhardt saw the top of the Great Temple's facade in March 1813.",
                "Giovanni Belzoni entered the sand-choked Great Temple on 1 August 1817.",
                "Greek-speaking mercenaries of Psamtik II carved graffiti on a colossus' leg in the 6th century BC.",
                "Both temples were cut up and moved to higher ground in 1964-1968 to escape Lake Nasser.",
                "Twice a year the rising sun reaches deep into the Great Temple's innermost sanctuary.",
            ],
            headlineArtifactID: "abu_simbel_hierakosphinx"),
        artifacts: [
            ArtifactSpec(
                id: "abu_simbel_hierakosphinx", name: "Falcon-headed Sphinx (Hierakosphinx)",
                siteID: "abu_simbel", isHeadline: true,
                shape: .statue, size: .medium, material: "Sandstone",
                period: "New Kingdom", dynasty: "19th Dynasty", dateText: "c. 1279-1213 BC (reign of Ramesses II, probably)",
                discovery: "Recorded as found in the great hall of Ramesses II's Great Temple, which Giovanni Belzoni cleared and entered in 1817.",
                currentLocation: "British Museum, London (EA 11), acquired from Henry Salt in 1821",
                summary: "A sandstone sphinx with a lion's body; its head, now lost, was that of a falcon. Such hierakosphinxes link the king with the falcon god Horus. It is one of two similar sphinxes from Ramesses II's Great Temple held in the British Museum.",
                facts: [
                    "A sphinx with a falcon's head is called a hierakosphinx, from the Greek word for hawk.",
                    "The statue is about 1.16 m long; its head has been lost.",
                    "The British Museum's record for it cites Belzoni's 1820 volume of plates.",
                    "A second sandstone hierakosphinx from the same temple is British Museum EA 13.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "F31", char: "\u{1311F}", reading: "ms"),
                        InscriptionSign(gardiner: "S29", char: "\u{132F4}", reading: "s"),
                        InscriptionSign(gardiner: "S29", char: "\u{132F4}", reading: "s"),
                    ],
                    transliteration: "ra-ms-s(w)",
                    translation: "Ramesses, \"Ra is the one who bore him\"",
                    isOnObject: false,
                    note: "The birth name of Ramesses II, builder of the temple where the sphinx was found; it is not recorded here as an inscription on this statue."),
                catalogueQuestions: [
                    QuizQuestion(id: "abu_simbel_hierakosphinx.q1", topic: .artifact,
                                 prompt: "What kind of head did this sphinx originally have?",
                                 choices: ["A ram's head", "A falcon's head", "A human head", "A jackal's head"],
                                 answer: 1,
                                 explanation: "It is a hierakosphinx, a lion-bodied sphinx with a falcon's head, which is now lost."),
                    QuizQuestion(id: "abu_simbel_hierakosphinx.q2", topic: .artifact,
                                 prompt: "Who cleared and entered the Great Temple at Abu Simbel in 1817?",
                                 choices: ["Howard Carter", "Flinders Petrie", "Auguste Mariette", "Giovanni Belzoni"],
                                 answer: 3,
                                 explanation: "Giovanni Belzoni dug through the sand and entered the Great Temple in 1817."),
                    QuizQuestion(id: "abu_simbel_hierakosphinx.q3", topic: .artifact,
                                 prompt: "What is the sphinx made of?",
                                 choices: ["Sandstone", "Red granite", "Limestone", "Basalt"],
                                 answer: 0,
                                 explanation: "The hierakosphinx is carved from sandstone, like the cliff of the temple itself."),
                ],
                colorHex: 0xC9A06A, accentHex: 0x8C6A3F),
        ])
}
