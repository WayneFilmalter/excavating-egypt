# Fact-check of site content (Site00-Site23, MinorFinds)

Checked 2026-12-14. Each entry: file, field, what was wrong, what it is now, source.

## Changes

| Site file | Field | Before | After | Source |
|---|---|---|---|---|
| Site00_DeirElMedina | absence ostracon `discovery` | "The British Museum acquired it in the 19th century" | "The British Museum bought it in 1823" (more precise) | https://www.csmc.uni-hamburg.de/publications/aom/mom/54-en.html |
| Site06_Dahshur | Khnumet diadem `material` | "Gold wire with carnelian and turquoise inlays" | "...carnelian, turquoise and lapis lazuli inlays" | https://egypt-museum.com/diadem-of-princess-khenmet/ |
| Site07_Lahun | pectoral `currentLocation` | Met (16.1.3) | Met (16.1.3a); the necklace is 16.1.3b | https://collectionapi.metmuseum.org/public/collection/v1/objects/544232 |
| Site08_Karnak | `journal` | "By May 1904 groundwater had flooded the pit..." | "As the work went deeper, groundwater flooded the pit..." (date not sourced) | https://www.ifao.egnet.net/bases/cachette/ |
| Site08_Karnak | statue `summary` | "His throne name, Menkheperre, is carved in a cartouche on his belt." | "His name is carved in a cartouche on his belt." (which name could not be confirmed) | https://www.ancient-egypt.co.uk/luxor_museum/pages/Thutmose%20III%20(Menkheperra)%201.htm |
| Site08_Karnak | q1 `explanation` | "The cartouche with Menkheperre..." | "A cartouche with the king's name is carved on his belt." | same |
| Site08_Karnak | inscription `isOnObject` / `note` | true; "carved in the cartouche on the statue's belt" | false; note says this is the standard spelling, not copied from the belt | same |
| Site10_Amarna | Nefertiti bust `summary` | "whether it ever had one is still debated" | "Berlin's museum says it was never inlaid." | https://www.smb.museum/en/museums-institutions/aegyptisches-museum-und-papyrussammlung/collection-research/bust-of-nefertiti/the-bust/ |
| Site10_Amarna | Nefertiti q3 `explanation` | "...whether it ever had one is debated." | "...no trace of adhesive; the museum concludes it was never inlaid." | same |
| Site12_MerneptahTemple | coordinates | 25.7280, 32.6070 | 25.7250, 32.6065 (old point about 330 m off) | https://pleiades.stoa.org/places/699487909 ; https://vici.org/vici/47100 |
| Site12_MerneptahTemple | `journal` | stele found "in the forecourt"; Spiegelberg "found a name no one expected: Israel" | found "in its ruins"; Spiegelberg was unsure of one name, Petrie suggested Israel and Spiegelberg agreed | https://en.wikipedia.org/wiki/Merneptah_Stele |
| Site12_MerneptahTemple | site fact 1 | Merneptah "was about fifty when he became king" | "probably in his fifties or sixties" | https://en.wikipedia.org/wiki/Merneptah |
| Site12_MerneptahTemple | stele `discovery`, q1 `explanation` | "in the forecourt of Merneptah's mortuary temple" | "in the ruins of" / "in Merneptah's mortuary temple at Thebes" | https://en.wikipedia.org/wiki/Merneptah_Stele |
| Site14_Elephantine | inscription sign W9 `reading` | "chnm" | "Xnm" (consistent with transliteration `Xnmw`) | Gardiner sign list, W9 = ḫnm |
| Site15_Tanis | Psusennes mask fact 3 | "The eyes and eyebrows are inlaid with black and white glass." | "The eyebrows and eyelids are inlaid with glass paste." (sources disagree on eye material) | https://egyptianmuseumcairo.eg/artefacts/funerary-mask-of-king-psusennes-i ; https://egypt-museum.com/mask-of-psusennes-i/ |
| Site15_Tanis | inscription `note` | "...as written in his cartouches..." | "...in a standard spelling (his cartouches often add Meryamun)..." | https://en.wikipedia.org/wiki/Psusennes_I |
| Site17_Edfu | `ancientName` | "Behdet (Greek Apollonopolis Magna)" | "Djeba, also called Behdet (Greek Apollonopolis Magna)" | https://en.wikipedia.org/wiki/Edfu |
| Site17_Edfu | inscription `translation` / `note` | "the Egyptian name of Edfu" / "The ancient name of Edfu" | "one of the Egyptian names of Edfu" / "An ancient name of Edfu" | same |
| Site17_Edfu | `journal` | "When Napoleon's scholars came here in 1798" | "When Napoleon's expedition came here in 1799" (Denon with Desaix, c. Jan 1799) | https://www.lindahall.org/experience/digital-exhibitions/napoleon-and-the-scientific-expedition-to-egypt/10-denon-discovers-ancient-egypt/ |
| Site18_Hawara | site fact 3 | "In 1888 Petrie found 146 Roman mummy portraits..." | "Petrie found about 146 Roman mummy portraits here in 1888-89 and 1910-11." (146 is the two-season total) | https://en.wikipedia.org/wiki/Fayum_mummy_portraits |
| Site18_Hawara | Artemidorus fact 1 | "...'Artemidorus, farewell', with the name misspelled." | "The short Greek inscription, which has a spelling mistake, reads 'Artemidorus, farewell'." | https://artsandculture.google.com/asset/mummy-case-and-portrait-of-artemidorus/PwEEPjtssh_4JA |
| Site19_Oxyrhynchus | P.Oxy. 1 fact | "the oldest surviving manuscript of the Gospel of Thomas" | "among the oldest surviving manuscripts..." (P.Oxy. 655 is of similar date) | https://en.wikipedia.org/wiki/Papyrus_Oxyrhynchus_1 |
| Site20_Rosetta | `era` | "reused in a fort finished in 1479" | "reused in a Mamluk fort of the 1470s" | https://en.wikipedia.org/wiki/Fort_Julien |
| Site21_ThonisHeracleion | stele `dateText`, q1 `explanation` | "380 BC" | "c. 380 BC" (accession 379/378 BC) | https://en.wikipedia.org/wiki/Nectanebo_I |
| Site21_ThonisHeracleion | stele `discovery` | "Goddio dates the find to 2000." | "in 2000 or 2001 (sources differ on the year)" | https://thesaurus-linguae-aegyptiae.de/object/IPBS5WAULVGYZPTQ6CPOOFWHVM |
| Site22_Alexandria | `intro` | "the Pharos, built under Ptolemy II" | "the Pharos, completed under Ptolemy II" | https://en.wikipedia.org/wiki/Lighthouse_of_Alexandria |
| Site22_Alexandria | fact | "built in the reign of Ptolemy II (280-247 BC)" | "built c. 280-247 BC, and finished in the reign of Ptolemy II." | same |
| Site23_GizaBoatPits | `journal` | "Kamal el-Mallakh cut a hole in the blocks" | "Kamal el-Mallakh had a hole cut in the blocks" | https://archive.aramcoworld.com/issue/198001/the.smell.of.time.htm |
| Site23_GizaBoatPits | `journal` | GEM "a short walk from where it was buried" | "about 2 km from where it was buried" | GEM location |
| Site23_GizaBoatPits | `dateText` (both boats) | "c. 2500 BC" | "c. 2560 BC" (Khufu c. 2589-2531 BC) | https://en.wikipedia.org/wiki/Khufu |

## Unverified claims left in place

- Current location (Tahrir vs GEM) of: Sennedjem door JE 27303, Menkaure triad, Mereret pectoral, Khnumet diadem, Sithathoriunet diadem JE 44919, Amarna quartzite head JE 59286, Merneptah Stele JE 31408 (one 2025 press piece says GEM), Rahotep and Nofret, Khufu statuette.
- National Museum of Alexandria for the Thonis stele (SCA 277) and Antirhodos sphinx (SCA 450); source dates from 2006.
- Minor numbers: Lahun pectoral 372 stones (374/375 elsewhere); Khnumet diadem "nearly 200 flowers"; Toda's count of about 165 objects in TT1 (Wikipedia only); Edfu 41 Khyan sealings and 12 m depth; Louvre D 38 for the Dendera zodiac; Tanis silver coffin JE 85912.
- Karnak statue stone (greywacke vs basalt/schist; disagreement already noted in facts).
- Memphis as "Egypt's first capital" (traditional, debatable).

## Checked and confirmed (selection)

- All inscription signs match their Gardiner codes (Python `unicodedata`).
- Deir el-Medina ostracon EA 5634: 38.5 x 33 cm, 40 workmen, reasons in red, Seba's scorpion sting, two men never absent, bought 1823 (https://www.csmc.uni-hamburg.de/publications/aom/mom/54-en.html).
- Iyneferti's titles "lady of the house" and "singer of Hathor" (https://en.wikipedia.org/wiki/TT1).
- Tutankhamun mask in the GEM; Khufu ship moved to the GEM in 2021; second boat being reassembled at the GEM since Dec 2025.
- MinorFinds blurbs: general statements, no errors found.
