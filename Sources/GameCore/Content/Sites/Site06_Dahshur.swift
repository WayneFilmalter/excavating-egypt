import Foundation

// Researched content. Sources: docs/sources/sites-00-11.md
extension SiteContent {
    static let site06 = SiteBundle(
        site: SiteSpec(
            id: "dahshur", index: 6, name: "Dahshur", ancientName: nil,
            modernLocation: "Giza Governorate, south of Saqqara",
            latitude: 29.8190, longitude: 31.2260, terrain: .desertSand, hazard: .sandSlump,
            era: "Old Kingdom and Middle Kingdom, c. 2600-1800 BC",
            intro: "Dahshur is the royal cemetery where Sneferu built the Bent Pyramid and the Red Pyramid. Kings of the 12th Dynasty returned here centuries later, building their own pyramids with tombs for the women of their families close by.",
            journal: "You are learning to lift fragile things now. In 1894 and 1895 Jacques de Morgan dug the tombs of royal women beside the pyramids of Senusret III and Amenemhat II. Robbers had missed some of their jewellery, and he recovered pectorals, diadems, bracelets and beads. Inlays can fall out at a touch, so we photograph everything in place first and lift it on a board. Slow hands, steady breath.",
            facts: [
                "The Bent Pyramid changes angle partway up its sides.",
                "The Red Pyramid of Sneferu is regarded as Egypt's first true smooth-sided pyramid.",
                "Jacques de Morgan directed the Egyptian Antiquities Service from 1892 to 1897.",
                "Senusret III and Amenemhat III both built pyramids at Dahshur.",
            ],
            headlineArtifactID: "dahshur_mereret_pectoral"),
        artifacts: [
            ArtifactSpec(
                id: "dahshur_mereret_pectoral", name: "Pectoral of Mereret with the Name of Amenemhat III",
                siteID: "dahshur", isHeadline: true,
                shape: .pectoral, size: .small,
                material: "Gold, carnelian, lapis lazuli and turquoise",
                period: "Middle Kingdom", dynasty: "12th Dynasty",
                dateText: "19th century BC (reign of Amenemhat III)",
                discovery: "Found by Jacques de Morgan in 1894 in the gallery tomb of Princess Mereret, part of the pyramid complex of Senusret III at Dahshur.",
                currentLocation: "Egyptian Museum, Cairo (CG 52003)",
                summary: "A gold openwork pectoral showing King Amenemhat III twice, in mirror image, raising a mace to strike an Asiatic enemy. The vulture goddess Nekhbet spreads her wings above. It belonged to Princess Mereret, who was buried beside the pyramid of Senusret III.",
                facts: [
                    "The king's throne name in the cartouche is Nimaatre.",
                    "Nekhbet is labelled 'Lady of Heaven' and 'Mistress of the Two Lands'.",
                    "An ankh sign with arms holds a fan behind the king.",
                    "Mereret was probably a daughter of Senusret III.",
                ],
                inscription: InscriptionSpec(
                    signs: [
                        InscriptionSign(gardiner: "N5", char: "\u{131F3}", reading: "ra"),
                        InscriptionSign(gardiner: "N35", char: "\u{13216}", reading: "n"),
                        InscriptionSign(gardiner: "C10", char: "\u{13066}", reading: "mAat"),
                    ],
                    transliteration: "nj-mꜣꜥt-rꜥ",
                    translation: "Nimaatre, 'He who belongs to the Maat of Ra'",
                    isOnObject: true,
                    note: "Amenemhat III's throne name appears in the cartouche at the centre of the pectoral; shown here in its standard spelling."),
                catalogueQuestions: [
                    QuizQuestion(id: "dahshur_mereret_pectoral.q1", topic: .artifact,
                                 prompt: "Which goddess spreads her wings across the top of the pectoral?",
                                 choices: ["Isis", "Hathor", "Wadjet", "Nekhbet"], answer: 3,
                                 explanation: "The vulture goddess Nekhbet spreads her wings above the king."),
                    QuizQuestion(id: "dahshur_mereret_pectoral.q2", topic: .artifact,
                                 prompt: "Whose name is in the cartouche of Mereret's pectoral?",
                                 choices: ["Senusret II", "Amenemhat III", "Khufu", "Thutmose III"], answer: 1,
                                 explanation: "The cartouche holds Nimaatre, the throne name of Amenemhat III."),
                    QuizQuestion(id: "dahshur_mereret_pectoral.q3", topic: .artifact,
                                 prompt: "Who found the pectoral at Dahshur?",
                                 choices: ["Flinders Petrie", "George Reisner", "Jacques de Morgan", "Georges Legrain"], answer: 2,
                                 explanation: "Jacques de Morgan found it in 1894."),
                ],
                colorHex: 0xD4AF37, accentHex: 0xB5361E),
            ArtifactSpec(
                id: "dahshur_khnumet_diadem", name: "Wire Diadem of Khnumet",
                siteID: "dahshur", isHeadline: false,
                shape: .jewellery, size: .small,
                material: "Gold wire with carnelian, turquoise and lapis lazuli inlays",
                period: "Middle Kingdom", dynasty: "12th Dynasty",
                dateText: "c. 1900 BC (probably reign of Amenemhat II)",
                discovery: "Found by Jacques de Morgan during his Dahshur excavations of 1894-95, in the tomb of Princess Khnumet west of the pyramid of Amenemhat II.",
                currentLocation: "Egyptian Museum, Cairo",
                summary: "A light, delicate headdress of fine gold wires woven into a net that holds tiny flowers, each with a carnelian centre and turquoise petals. It was buried with Khnumet, a princess of the 12th Dynasty.",
                facts: [
                    "Nearly 200 tiny flowers are set into the gold-wire mesh.",
                    "Khnumet was buried near the pyramid of Amenemhat II.",
                    "A second, more solid diadem was found in the same tomb.",
                ],
                inscription: nil,
                catalogueQuestions: [
                    QuizQuestion(id: "dahshur_khnumet_diadem.q1", topic: .artifact,
                                 prompt: "What forms the base of Khnumet's diadem?",
                                 choices: ["A net of fine gold wires", "A copper band", "A leather strap", "A linen ribbon"], answer: 0,
                                 explanation: "The diadem is a net of fine gold wires holding tiny flowers."),
                    QuizQuestion(id: "dahshur_khnumet_diadem.q2", topic: .artifact,
                                 prompt: "Which stone forms the centre of each little flower?",
                                 choices: ["Lapis lazuli", "Carnelian", "Obsidian", "Amethyst"], answer: 1,
                                 explanation: "Each flower has a carnelian centre and turquoise petals."),
                    QuizQuestion(id: "dahshur_khnumet_diadem.q3", topic: .artifact,
                                 prompt: "Near which king's pyramid was Khnumet buried?",
                                 choices: ["Sneferu", "Senusret III", "Khufu", "Amenemhat II"], answer: 3,
                                 explanation: "Her tomb lay west of the pyramid of Amenemhat II at Dahshur."),
                ],
                colorHex: 0xD4AF37, accentHex: 0x40B0A0),
        ])
}
