import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site02 = SiteBundle(
        site: SiteSpec(
            id: "meidum", index: 2, name: "Meidum", ancientName: nil,
            modernLocation: "Beni Suef Governorate, desert edge west of the Nile",
            latitude: 29.3883, longitude: 31.1572, terrain: .desertSand, hazard: .fallenBlocks,
            era: "Old Kingdom, early 4th Dynasty, c. 2600 BC",
            intro: "Meidum is dominated by a pyramid that has lost its outer casing and now rises like a tower from a mound of its own debris. Around it lie large mastaba tombs of the early 4th Dynasty, including those of Prince Rahotep and his wife Nofret and of Nefermaat and Itet.",
            journal: "You're on the sieve team now. The mastabas here are big rectangular tombs with offering chapels for the dead. In 1871 excavators working for Auguste Mariette's Antiquities Service opened the chapel of Prince Rahotep and found two painted statues, him and his wife Nofret, their colours barely faded after more than 4,000 years. Watch for fallen casing blocks around the pyramid, and never stand under a loose one.",
            facts: [
                "The Meidum pyramid is usually credited to Sneferu, perhaps begun by his predecessor Huni.",
                "Its collapsed outer layers left the steep, tower-like core visible today.",
                "The painting known as the Meidum Geese comes from the tomb of Nefermaat and Itet here.",
            ],
            headlineArtifactID: "meidum_rahotep_and_nofret"),
        artifacts: [
            ArtifactSpec(
                id: "meidum_rahotep_and_nofret", name: "Statues of Rahotep and Nofret",
                siteID: "meidum", isHeadline: true,
                shape: .pairStatue, size: .medium,
                material: "Painted limestone; eyes inlaid with rock crystal",
                period: "Old Kingdom", dynasty: "4th Dynasty",
                dateText: "c. 2600 BC (reign of Sneferu)",
                discovery: "Found in 1871 in the chapel of Rahotep's mastaba, north of the Meidum pyramid, during excavations for Auguste Mariette's Antiquities Service.",
                currentLocation: "Egyptian Museum, Cairo (CG 3 and CG 4)",
                summary: "Two seated statues of a prince and his wife, made as a pair. Rahotep's skin is painted reddish-brown and Nofret's pale yellow, following Egyptian convention for men and women. Their inlaid eyes make them among the most lifelike portraits of the Old Kingdom.",
                facts: [
                    "Rahotep's statue is 121 cm tall and Nofret's 122 cm.",
                    "Rahotep is called 'king's son, of his body', probably a son of Sneferu.",
                    "Nofret bears the title 'royal acquaintance'.",
                    "Their names and titles are painted in black on the backs of their seats.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "R4", char: "\u{132B5}", reading: "Htp"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "Q3", char: "\u{132AA}", reading: "p"),
                    ],
                    transliteration: "rꜥ-ḥtp",
                    translation: "Rahotep, 'Ra is satisfied'",
                    isOnObject: true,
                    note: "Rahotep's name is painted in black on the back of his seat; it is shown here in its standard spelling rather than as an exact copy."),
                catalogueQuestions: [
                    QuizQuestion(id: "meidum_rahotep_and_nofret.q1", topic: .artifact,
                                 prompt: "What colour is Rahotep's skin painted?",
                                 choices: ["Pale yellow", "Reddish-brown", "Green", "Blue"], answer: 1,
                                 explanation: "Following convention, Rahotep's skin is reddish-brown and Nofret's pale yellow."),
                    QuizQuestion(id: "meidum_rahotep_and_nofret.q2", topic: .artifact,
                                 prompt: "Which title does Nofret bear?",
                                 choices: ["King's mother", "Singer of Amun", "Overseer of the treasury", "Royal acquaintance"], answer: 3,
                                 explanation: "Nofret is called a 'royal acquaintance', showing her closeness to the king."),
                    QuizQuestion(id: "meidum_rahotep_and_nofret.q3", topic: .artifact,
                                 prompt: "Where are the couple's names and titles written?",
                                 choices: ["On the backs of their seats", "On the soles of their feet", "On a separate stela", "On their headbands"], answer: 0,
                                 explanation: "Their names and titles are painted in black on the backs of their seats."),
                ],
                colorHex: 0xA0522D, accentHex: 0xF0E6D2),
        ])
}
