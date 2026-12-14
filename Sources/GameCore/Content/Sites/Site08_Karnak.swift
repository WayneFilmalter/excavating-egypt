import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site08 = SiteBundle(
        site: SiteSpec(
            id: "karnak", index: 8, name: "Karnak",
            ancientName: "Ipet-isut, 'The Most Select of Places'",
            modernLocation: "East bank of Luxor, Luxor Governorate",
            latitude: 25.7188, longitude: 32.6573, terrain: .temple, hazard: .waterTable,
            era: "Middle Kingdom to Ptolemaic Period",
            intro: "Karnak is the vast temple complex of Amun-Ra at Thebes, enlarged by ruler after ruler for some 2,000 years. Its Great Hypostyle Hall has 134 columns, and its courts once held thousands of statues set up by kings and officials to stand forever before the god.",
            journal: "The hardest ground yet. In late 1903 Georges Legrain began clearing a pit in the court in front of the Seventh Pylon and found it packed with statues, buried there in Greco-Roman times. As the work went deeper, groundwater flooded the pit, and his men worked in water and mud to lift them. You run the pump today. Keep it going, and log every statue's depth before it moves.",
            facts: [
                "The Karnak Cachette held hundreds of stone statues and thousands of bronzes.",
                "Legrain excavated the cachette over four seasons, from 1903 to 1907.",
                "The Great Hypostyle Hall was decorated mainly under Seti I and Ramesses II.",
                "An avenue of sphinxes links Karnak with Luxor Temple, nearly 3 km to the south.",
            ],
            headlineArtifactID: "karnak_thutmose_iii_statue"),
        artifacts: [
            ArtifactSpec(
                id: "karnak_thutmose_iii_statue", name: "Striding Statue of Thutmose III",
                siteID: "karnak", isHeadline: true,
                shape: .statue, size: .medium,
                material: "Greywacke",
                period: "New Kingdom", dynasty: "18th Dynasty",
                dateText: "c. 1479-1425 BC (reign of Thutmose III)",
                discovery: "Lifted from the Karnak Cachette on 8 May 1904 during Georges Legrain's excavation, according to his published report.",
                currentLocation: "Luxor Museum (J.2; formerly Cairo CG 42054)",
                summary: "A finely polished statue of Thutmose III striding forward in the nemes headcloth, with a royal cobra on his brow and a false beard. His name is carved in a cartouche on his belt. The legs below the knees are lost.",
                facts: [
                    "As preserved it is about 90 cm high.",
                    "Scholars have described the stone as greywacke, basalt or schist.",
                    "Thutmose III reigned for about 54 years.",
                    "It once belonged to the Cairo museum and is now shown in Luxor, near where it was found.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "Y5", char: "\u{133E0}", reading: "mn"),
                        InscriptionSign(gardiner: "L1", char: "\u{131A3}", reading: "kheper"),
                    ],
                    transliteration: "mn-ḫpr-rꜥ",
                    translation: "Menkheperre, 'Lasting is the form of Ra'",
                    isOnObject: false,
                    note: "Thutmose III's throne name in its standard spelling; the statue's belt carries a cartouche with his name, but this spelling is not copied from it."),
                catalogueQuestions: [
                    QuizQuestion(id: "karnak_thutmose_iii_statue.q1", topic: .artifact,
                                 prompt: "Where on the statue is Thutmose III's throne name carved?",
                                 choices: ["On the base", "On his belt", "On the back pillar", "On his crown"], answer: 1,
                                 explanation: "A cartouche with the king's name is carved on his belt."),
                    QuizQuestion(id: "karnak_thutmose_iii_statue.q2", topic: .artifact,
                                 prompt: "Which headdress does the king wear?",
                                 choices: ["The Red Crown", "The Blue Crown", "The Atef crown", "The nemes headcloth"], answer: 3,
                                 explanation: "He wears the striped nemes headcloth with a royal cobra."),
                    QuizQuestion(id: "karnak_thutmose_iii_statue.q3", topic: .artifact,
                                 prompt: "Where is the statue displayed today?",
                                 choices: ["Luxor Museum", "Louvre, Paris", "British Museum, London", "Metropolitan Museum, New York"], answer: 0,
                                 explanation: "It is in the Luxor Museum, catalogued as J.2."),
                ],
                colorHex: 0x4A4D45, accentHex: 0x6B6B60),
        ])
}
