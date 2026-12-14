# Fact-check: hieroglyphs and knowledge content

Independent check of `Sources/GameCore/Content/Hieroglyphs/*.swift` (96 signs, 60 words, 10 lessons) and `Sources/GameCore/Content/Knowledge/*.swift` (147 quiz questions, 47 journal entries).

## Mechanical checks

- All 96 glyph `char` values and all 204 word-sign `char` values were checked with Python `unicodedata.name` (Unicode 16.0) against their Gardiner ids: no mismatches.
- Each glyph's `depicts`, value and function were compared with the Unicode Unikemet database (kEH_Desc / kEH_FVal / kEH_Func), https://www.unicode.org/Public/UCD/latest/ucd/Unikemet.txt . All agree. (Unikemet calls G40 a flying goose; Gardiner's "pintail flying" is kept.) U5 is the sickle and platform without the arm, so the spelling U5 + D36 + P8 for mꜣꜥ-ḫrw is correct.

## Changes

| Item | Was | Now | Source |
|---|---|---|---|
| word `nebkheperure` (signs) | Order N5, V30, L1, Z2 (basket second) | N5, L1, Z2, V30: the order in the cartouche, with the basket at the bottom | https://en.wikipedia.org/wiki/Tutankhamun (prenomen ra-xpr-Z2-nb); Allen, *Middle Egyptian*, royal titulary |
| word `nebkheperure` (note) | Did not say where nb is written | Says Ra is read last and the basket at the bottom is nb | as above |
| `j.religion.osiris` | "murdered by his brother Seth, whose wife Isis gathered his body": this makes Isis Seth's wife | "...by his brother Seth; Osiris's wife Isis gathered his body" | Standard myth (Isis was Osiris's wife; Seth's was Nephthys); the game's own q.religion.002 says the same. Cross-check https://en.wikipedia.org/wiki/Osiris_myth |
| `j.history.unification` | "a carved slate palette" | "a carved palette of dark siltstone (often wrongly called slate)" | https://en.wikipedia.org/wiki/Narmer_Palette (Cairo catalogue: siltstone) |
| `j.dailylife.kahun` | "a jewel box of the princess Sithathoriunet ... was discovered in a tomb nearby" | "the jewellery of the princess Sithathoriunet ... was discovered in her tomb beside the pyramid" | https://en.wikipedia.org/wiki/Treasure_of_El_Lahun ; https://egyptartefacts.griffith.ox.ac.uk/node/2654 (tomb 8 beside the pyramid of Senusret II; jewellery in boxes in a niche, 1914) |
| `j.history.late_period` | Psamtik I "established the 26th Dynasty and reunited Egypt" in 664 BC | Founded the dynasty in 664 BC and "by 656 BC had brought all of Egypt, including Thebes, under his rule" | https://en.wikipedia.org/wiki/Psamtik_I ; https://www.livius.org/articles/person/psammetichus-i (Nitocris adoption stela, 656 BC) |
| `q.history.031` (prompt) | "The Late Period began in 664 BC when which king reunited Egypt..." | "The Late Period is dated from 664 BC, when which king of the Delta city of Sais came to the throne and went on to reunite Egypt?" | as above |
| `q.writing.006` (answer text and explanation) | Credited Young with showing that cartouches held royal names | Answer: "He identified Ptolemy's name in a cartouche and worked out some of its sounds"; explanation notes that Zoëga (1797) and others had already suggested cartouches held royal names | https://en.wikipedia.org/wiki/Decipherment_of_ancient_Egyptian_scripts (Barthélemy, Zoëga) |
| `j.writing.decipherment` | Young "recognising that cartouches contained royal names" | "confirming earlier suggestions that cartouches contained royal names" | as above |
| `j.law.tomb_robbery` | Abbott commission "found most of the tombs inspected intact" | "found nine of the ten royal tombs inspected intact ... as had many private tombs" (two of the four chantresses' tombs and the private tombs had been robbed) | https://thebanmappingproject.com/glossary/papyrus-abbott ; https://en.wikipedia.org/wiki/Abbott_Papyrus |
| `j.law.ptolemaic_courts` | "Many thousands of Greek and Demotic papyri, including finds from Oxyrhynchus and the Fayum, show these courts at work" | "Greek and Demotic papyri, many of them from the Fayum, show these courts at work" (Oxyrhynchus papyri are mostly Roman, after the laokritai; the 118 BC decree itself is P.Tebt. 5 from the Fayum) | https://www.attalus.org/docs/select2/p210.html ; https://columbia.edu/itc/classics/bagnall/3995/readings/b-d2-7.htm |
| `j.law.law117` | "Modern protection of Egypt's heritage began in 1858" | Adds Muhammad Ali's decree of 15 August 1835 banning the export of antiquities (poorly enforced); "Lasting protection began in 1858" | https://egymonuments.gov.eg/en/about-mota (Ministry of Tourism and Antiquities history) |

## Checked and confirmed (selection of the claims most at risk)

- Thonis-Heracleion stela found in 2000 (q.archaeology.021, j.arch.underwater): https://www.franckgoddio.org/projects/sunken-civilizations/heracleion/interactive-map/thonis-heracleion/stele-of-thonis-heracleion/ ; https://en.wikipedia.org/wiki/Decree_of_Nectanebo_I
- Law 3 of 2010 replaced Article 35 of Law 117 and abolished the 10% share of finds for foreign missions (q.law.030, j.law.law117): https://webarchive.unesco.org/web/20230620152923/https://en.unesco.org/sites/default/files/egypt_law3_2010_entof.pdf
- Naunakhte: eight children, year 3 of Ramesses V, found 1928, Ashmolean: https://en.wikipedia.org/wiki/Will_of_Naunakhte
- Libby's samples from Djoser (Saqqara) and Sneferu (Meidum), Science 110 (1949): https://www.cambridge.org/core/journals/radiocarbon/article/radiocarbon-dating-and-intercomparison-of-some-early-historical-radiocarbon-samples/2618B6B1D9E30C2E99BC70BFF7102BEA
- Strike: crew sat behind the temple of Thutmose III, written by Amennakht: https://collezionepapiri.museoegizio.it/en-GB/section/Papyrus-Collection/History-and-content/Highlights-Turin-Strike-Papyrus/

## Not verified either way, left in place

- Strike date "around 1157 BC": depends on the Ramesses III chronology used (Shaw c. 1184-1153 BC). Kept because it is marked "around".
- Number of Fayum portraits Petrie found at Hawara in 1888 ("dozens"): sources give between about 60 and over 80 for the first season. "Dozens" is consistent with all of them.
- Date of the Abydos U-j labels ("around 3200 BC"): Dreyer's dating is c. 3320-3150 BC. Kept as an approximation.
