import Foundation

extension SiteContent {
    static let site17 = SiteBundle(
        site: SiteSpec(
            id: "edfu", index: 17, name: "Edfu: Temple of Horus and Tell Edfu", ancientName: "Djeba, also called Behdet (Greek Apollonopolis Magna)",
            modernLocation: "Edfu, Aswan Governorate",
            latitude: 24.9778, longitude: 32.8733, terrain: .temple, hazard: .sandSlump,
            era: "Ptolemaic Period, 237-57 BC; town mound from the Old Kingdom onward",
            intro: "The temple of the falcon god Horus at Edfu was built between 237 and 57 BC and is one of the best preserved temples in Egypt. Beside it rises Tell Edfu, the mound of the ancient town, where excavations are still uncovering thousands of years of history.",
            journal: "When Napoleon's expedition came here in 1799, only the tops of the pylons showed above the sand and the houses built over the temple. Auguste Mariette began clearing it in 1860. Walk with me to the sanctuary: the dark granite shrine standing there is older than the temple around it, a gift of Nectanebo II, the last native king of Egypt. The Ptolemies built their temple around it. Old things are often kept, not replaced.",
            facts: [
                "Building texts on the walls record that work began in 237 BC and ended in 57 BC.",
                "The temple's walls show the mythical struggle between Horus and Seth.",
                "Over the centuries it was buried up to 12 m deep by sand and river silt.",
                "At Tell Edfu, 41 clay sealings naming the Hyksos king Khyan were found in 2010-2011.",
            ],
            headlineArtifactID: "edfu_naos_of_nectanebo_ii"),
        artifacts: [
            ArtifactSpec(
                id: "edfu_naos_of_nectanebo_ii", name: "Naos of Nectanebo II",
                siteID: "edfu", isHeadline: true,
                shape: .block, size: .huge, material: "Dark granite",
                period: "Late Period", dynasty: "30th Dynasty", dateText: "c. 360-342 BC (reign of Nectanebo II)",
                discovery: "Still standing in the sanctuary of the Temple of Horus, which Auguste Mariette began clearing of sand and later houses in 1860.",
                currentLocation: "In place in the sanctuary of the Temple of Horus, Edfu",
                summary: "A tall shrine cut from a single block of granite that once held the cult image of Horus. It was made for Nectanebo II about a century before the Ptolemies began the present temple, and is considered its oldest element.",
                facts: [
                    "A naos is a stone shrine that held a god's statue.",
                    "Nectanebo II was the last native Egyptian pharaoh.",
                    "The Ptolemaic temple was built around this older shrine.",
                    "Its sanctuary stands alone, surrounded by a corridor and chapels.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "D58", char: "\u{130C0}", reading: "b"),
                        InscriptionSign(gardiner: "V28", char: "\u{1339B}", reading: "H"),
                        InscriptionSign(gardiner: "D46", char: "\u{130A7}", reading: "d"),
                        InscriptionSign(gardiner: "X1", char: "\u{133CF}", reading: "t"),
                        InscriptionSign(gardiner: "O49", char: "\u{13296}", reading: "(det.)"),
                    ],
                    transliteration: "bHdt",
                    translation: "Behdet, one of the Egyptian names of Edfu",
                    isOnObject: false,
                    note: "An ancient name of Edfu, home of Horus the Behdetite; chosen for teaching, not copied from the naos."),
                catalogueQuestions: [
                    QuizQuestion(id: "edfu_naos_of_nectanebo_ii.q1", topic: .artifact,
                                 prompt: "Which king had the granite naos at Edfu made?",
                                 choices: ["Ptolemy III", "Ramesses II", "Nectanebo II", "Cleopatra VII"],
                                 answer: 2,
                                 explanation: "The naos dates to the reign of Nectanebo II, the last native Egyptian pharaoh."),
                    QuizQuestion(id: "edfu_naos_of_nectanebo_ii.q2", topic: .artifact,
                                 prompt: "What did a naos like this one hold?",
                                 choices: ["The cult statue of the god", "The king's mummy", "Temple grain", "Papyrus records"],
                                 answer: 0,
                                 explanation: "A naos is a stone shrine that held a god's statue, here Horus."),
                    QuizQuestion(id: "edfu_naos_of_nectanebo_ii.q3", topic: .artifact,
                                 prompt: "Where is the naos today?",
                                 choices: ["Louvre, Paris", "Egyptian Museum, Cairo", "British Museum, London", "In the sanctuary of the Temple of Horus at Edfu"],
                                 answer: 3,
                                 explanation: "The naos still stands in the sanctuary of the Temple of Horus."),
                ],
                colorHex: 0x3A3836, accentHex: 0x8E8A84),
        ])
}
