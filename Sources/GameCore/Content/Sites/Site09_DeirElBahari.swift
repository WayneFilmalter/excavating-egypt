import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site09 = SiteBundle(
        site: SiteSpec(
            id: "deir_el_bahari", index: 9, name: "Deir el-Bahari",
            ancientName: "Djeser-djeseru, 'Holiest of Holies' (Hatshepsut's temple)",
            modernLocation: "West bank of Luxor, Luxor Governorate",
            latitude: 25.7380, longitude: 32.6065, terrain: .cliffTomb, hazard: .rubbleFill,
            era: "Middle Kingdom and New Kingdom",
            intro: "Deir el-Bahari is a bay in the cliffs of western Thebes holding Hatshepsut's terraced temple, Djeser-djeseru, beside the older temple of Mentuhotep II. After her reign many of Hatshepsut's statues were smashed and dumped in nearby quarries and pits, where archaeologists later found them in pieces.",
            journal: "Puzzle time. In the 1920s Herbert Winlock's Metropolitan Museum team found broken statues of Hatshepsut dumped in quarries and pits near her temple, smashed when her images were removed after her reign. Fitting the fragments together took years, and some pieces had already gone to Berlin in the 1840s. Number every chip you sieve out of this rubble. One of them may complete a face.",
            facts: [
                "Hatshepsut ruled as king, taking the throne name Maatkare.",
                "Her monuments were attacked late in the reign of her successor Thutmose III.",
                "In 1881 a cache of royal mummies was cleared from tomb DB320 near Deir el-Bahari.",
                "Mentuhotep II, who reunified Egypt, built his temple here around 2000 BC.",
            ],
            headlineArtifactID: "deir_el_bahari_seated_hatshepsut"),
        artifacts: [
            ArtifactSpec(
                id: "deir_el_bahari_seated_hatshepsut", name: "Seated Statue of Hatshepsut",
                siteID: "deir_el_bahari", isHeadline: true,
                shape: .seatedStatue, size: .large,
                material: "Indurated limestone with traces of paint",
                period: "New Kingdom", dynasty: "18th Dynasty",
                dateText: "c. 1473-1458 BC",
                discovery: "Pieced together from fragments found by the Metropolitan Museum's excavations at Deir el-Bahari in 1926-28 and pieces found by Lepsius in the 1840s, which Berlin exchanged with the Met in 1929.",
                currentLocation: "Metropolitan Museum of Art, New York (29.3.2)",
                summary: "Hatshepsut sits on a throne in the nemes headcloth and kilt traditionally worn by a male king, yet her face and slender body are feminine. Her throne name Maatkare appears among her names, while her titles keep feminine forms such as 'Lady of the Two Lands'.",
                facts: [
                    "It is 197 cm high and weighs about 1,250 kg.",
                    "The fragments came from an area called the Senenmut Quarry.",
                    "Berlin had owned most of the lower part since 1845.",
                    "Traces of blue and yellow paint survive on the nemes headcloth.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "C10", char: "\u{13066}", reading: "mAat"),
                        InscriptionSign(gardiner: "D28", char: "\u{13093}", reading: "kA"),
                    ],
                    transliteration: "mꜣꜥt-kꜣ-rꜥ",
                    translation: "Maatkare, 'Truth is the ka of Ra'",
                    isOnObject: true,
                    note: "Hatshepsut's throne name, inscribed in her titulary on the throne; shown here in its standard spelling with the seated goddess Maat."),
                catalogueQuestions: [
                    QuizQuestion(id: "deir_el_bahari_seated_hatshepsut.q1", topic: .artifact,
                                 prompt: "Which feminine title is used for Hatshepsut on this statue?",
                                 choices: ["Lady of the Two Lands", "God's Wife of Amun", "King's Mother", "Mistress of the House"], answer: 0,
                                 explanation: "Her titles on the throne keep feminine forms such as 'Lady of the Two Lands'."),
                    QuizQuestion(id: "deir_el_bahari_seated_hatshepsut.q2", topic: .artifact,
                                 prompt: "Which museum held most of the statue's lower part before 1929?",
                                 choices: ["The Louvre", "The Egyptian Museum, Berlin", "The British Museum", "The Luxor Museum"], answer: 1,
                                 explanation: "Berlin had owned most of the lower part since 1845 and exchanged it with the Met in 1929."),
                    QuizQuestion(id: "deir_el_bahari_seated_hatshepsut.q3", topic: .artifact,
                                 prompt: "What colours of paint survive on the nemes headcloth?",
                                 choices: ["Red and green", "Black and white", "Blue and yellow", "Purple and gold"], answer: 2,
                                 explanation: "Traces of blue and yellow paint survive on the pleats of the nemes."),
                ],
                colorHex: 0xE8E0CC, accentHex: 0x4F6F9F),
        ])
}
