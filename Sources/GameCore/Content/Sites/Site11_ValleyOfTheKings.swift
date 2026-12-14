import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site11 = SiteBundle(
        site: SiteSpec(
            id: "valley_of_the_kings", index: 11, name: "Valley of the Kings", ancientName: nil,
            modernLocation: "West bank of Luxor, Luxor Governorate",
            latitude: 25.7402, longitude: 32.6014, terrain: .cliffTomb, hazard: .sealedDoorway,
            era: "New Kingdom, c. 1500-1070 BC",
            intro: "The Valley of the Kings is a desert wadi on the west bank at Thebes where New Kingdom pharaohs were buried in rock-cut tombs for nearly 500 years. More than 60 tombs are known, most robbed in antiquity. Tutankhamun's tomb, KV62, was found largely intact in 1922.",
            journal: "Today you run the dig. On 4 November 1922 Howard Carter's workmen found a step cut in the rock that led down to Tutankhamun's tomb. Behind its sealed doorways lay thousands of objects, and on 28 October 1925 the team opened the innermost coffin and saw the gold mask. Clearing the tomb took Carter about ten years. Record each blocking stone before you move it. You have earned this trench.",
            facts: [
                "Tutankhamun's tomb is KV62, the 62nd tomb numbered in the valley.",
                "The workmen of Deir el-Medina cut and decorated the royal tombs here.",
                "Carter's excavation was funded by the Earl of Carnarvon.",
                "Thutmose I is probably the first king buried in the valley.",
            ],
            headlineArtifactID: "valley_of_the_kings_tutankhamun_mask"),
        artifacts: [
            ArtifactSpec(
                id: "valley_of_the_kings_tutankhamun_mask", name: "Gold Mask of Tutankhamun",
                siteID: "valley_of_the_kings", isHeadline: true,
                shape: .mask, size: .medium,
                material: "Gold inlaid with lapis lazuli, carnelian, quartz, obsidian, turquoise and coloured glass",
                period: "New Kingdom", dynasty: "18th Dynasty",
                dateText: "c. 1323 BC",
                discovery: "Found by Howard Carter's team on 28 October 1925, when they opened the innermost of Tutankhamun's three coffins in tomb KV62.",
                currentLocation: "Grand Egyptian Museum, Giza (JE 60672; moved from the Egyptian Museum, Cairo in 2025)",
                summary: "The gold mask that covered the head and shoulders of Tutankhamun's mummy. It shows the king in the striped nemes headcloth with the vulture and cobra on his brow. A protective spell from the Book of the Dead is engraved on its back and shoulders.",
                facts: [
                    "It weighs just over 10 kg and is 54 cm high.",
                    "The spell on the back names the king by his throne name, Nebkheperure.",
                    "Its braided beard came off in 2014 and was reattached with beeswax in 2015.",
                    "Carter's object number for the mask is 256a.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "L1", char: "\u{131A3}", reading: "kheper"),
                        InscriptionSign(gardiner: "Z2", char: "\u{133E5}", reading: "w"),
                        InscriptionSign(gardiner: "V30", char: "\u{1339F}", reading: "nb"),
                    ],
                    transliteration: "nb-ḫprw-rꜥ",
                    translation: "Nebkheperure, 'Lord of the forms of Ra'",
                    isOnObject: true,
                    note: "Tutankhamun's throne name, which appears in the spell engraved on the back of the mask; shown here in its standard spelling."),
                catalogueQuestions: [
                    QuizQuestion(id: "valley_of_the_kings_tutankhamun_mask.q1", topic: .artifact,
                                 prompt: "On what date did Carter's team uncover the gold mask?",
                                 choices: ["4 November 1922", "28 October 1925", "6 December 1912", "1 November 2025"], answer: 1,
                                 explanation: "The mask was revealed on 28 October 1925 when the innermost coffin was opened."),
                    QuizQuestion(id: "valley_of_the_kings_tutankhamun_mask.q2", topic: .artifact,
                                 prompt: "About how much does the mask weigh?",
                                 choices: ["About 1 kg", "About 50 kg", "Just over 10 kg", "About 110 kg"], answer: 2,
                                 explanation: "The mask weighs just over 10 kg."),
                    QuizQuestion(id: "valley_of_the_kings_tutankhamun_mask.q3", topic: .artifact,
                                 prompt: "What is engraved on the back and shoulders of the mask?",
                                 choices: ["A list of earlier kings", "A love poem", "A record of taxes", "A protective spell from the Book of the Dead"], answer: 3,
                                 explanation: "A protective spell from the Book of the Dead is engraved on its back and shoulders."),
                ],
                colorHex: 0xE1B33F, accentHex: 0x1F3A93),
        ])
}
