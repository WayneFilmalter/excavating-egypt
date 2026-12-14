# Sources: sites 12-23

Verified December 2026. Several museum sites (British Museum, Egyptian Museum Cairo, Berlin SMB) block automated fetching, so their records were checked through search-engine extracts of the museum's own page, cross-checked against Wikipedia wikitext and other sources. Hieroglyph spellings marked "Wikipedia hiero markup" were taken from the `<hiero>` code on the cited page, and every code point was produced with Python's `unicodedata`.

## 12 Temple of Merneptah: Merneptah Stele
- https://en.wikipedia.org/wiki/Merneptah_Stele (JE 31408, Petrie 1896, Spiegelberg, the Amenhotep III text on the back, "over 3 m", c. 1208 BC, Israel's "people" determinative)
- https://en.wikipedia.org/wiki/Merneptah (13th son, about 50 at accession, KV8, nomen hiero markup)
- https://archive.org/stream/sixtemplesattheb00petruoft (Petrie and Spiegelberg 1897, cited via Wikipedia)
- https://egypt-museum.com/victory-stele-of-merneptah/
- Softened or left out: the exact height (sources say "over 3 m"); the claim that the temple was built "largely" from Amenhotep III's stone became "much stone". No 2025-26 source reports a move to the GEM, so the location is given as the Egyptian Museum, Cairo. The cartouche spelling is standard, not copied sign by sign from the stele, and the note says so.

## 13 Abu Simbel: falcon-headed sphinx (hierakosphinx), BM EA 11
- https://www.britishmuseum.org/collection/object/Y_EA11 (sandstone, head lost, length 115.5 cm, findspot "Temple of Ramses II, Great Hall", excavated by Belzoni, acquired from Henry Salt, cites Belzoni 1820)
- https://www.britishmuseum.org/collection/object/Y_EA13 (companion sphinx, 19th Dynasty)
- https://en.wikipedia.org/wiki/Abu_Simbel (Burckhardt March 1813, relocation, Greek graffito, sun alignment)
- https://staffblogs.le.ac.uk/specialcollections/?p=1288 and https://aucpress.com/tag/discovering-abu-simbel/ (Belzoni entered on 1 August 1817)
- Swap and softening: there is no single famous find from the 1817 clearance, so I chose a well-documented British Museum sculpture from the temple. The date is given as "probably" the reign of Ramesses II, because I could only confirm "19th Dynasty" from the BM. The Ramesses name is marked isOnObject false.

## 14 Elephantine: Petition to Bagohi (P. Berlin 13495, TAD A4.7)
- https://elephantine.smb.museum/objects/object.php?o=100282 (Berlin record: TAD A4.7, petition of Yedaniah and the priests)
- https://deaps.osu.edu/text_objects/12278 (excavated by Rubensohn and Zucker 1906-1907; 20 Marheshvan, year 17 of Darius)
- https://library.biblicalarchaeology.org/sidebar/dear-jerusalem-priests-petition-to-rebuild-their-temple/ (25 November 407 BC)
- https://en.wikipedia.org/wiki/Elephantine_papyri_and_ostraca (the Aramaic finds of 1907, Sachau 1907, the Bagohi and Delaiah memorandum)
- https://en.wikipedia.org/wiki/Elephantine (Abu means "elephant", ivory trade, Satet and Khnum temples)
- https://en.wikipedia.org/wiki/Khnum (W9-E10)
- Softened: one source gives 408 BC; I used 407 BC, which three sources support. I did not claim the papyrus is on display in the Neues Museum, only that it is held by the Ägyptisches Museum und Papyrussammlung.

## 15 Tanis: gold mask (JE 85913) and silver coffin (JE 85912) of Psusennes I
- https://egyptianmuseumcairo.eg/artefacts/funerary-mask-of-king-psusennes-i (48 x 38 cm; gold, lapis lazuli and glass paste; Montet 1940; NRT III)
- https://egypt-museum.com/mask-of-psusennes-i/ and https://egypt-museum.com/silver-coffin-of-psusennes-i/
- https://en.wikipedia.org/wiki/Psusennes_I (opened February 1940; the reused Merneptah sarcophagus; inner silver coffin inlaid with gold; nomen hiero markup)
- https://en.wikipedia.org/wiki/Pierre_Montet (Tanis from 1929)
- https://the-past.com/feature/the-silver-pharaohs-the-treasures-of-tanis/
- Softened: tomb found 1939, burial chamber opened February 1940 (sources disagree on the year). Reign dates vary (to 1001, 998 or 996 BC); I used c. 1047-1001 BC. "Silver rarer than gold" is attributed to Hobson via Wikipedia and is widely stated. The name inscription is isOnObject false because I could not confirm that the mask itself is inscribed.

## 16 Dendera: Dendera Zodiac (Louvre D 38)
- https://collections.louvre.fr/en/ark:/53355/cl010028871 (Louvre record, c. 50 BC, cited via Wikipedia)
- https://en.wikipedia.org/wiki/Dendera_zodiac (Osiris chapel ceiling, Lelorrain and Saulnier 1821, Royal Library 1822, Louvre 1922, Denon, 12 constellations and 36 decans)
- https://en.wikipedia.org/wiki/Dendera_Temple_complex (Cleopatra VII and Caesarion relief, mudbrick enclosure, Iunet hiero markup)
- https://www.louvre.fr/en/l-egypte-augmentee-au-musee-du-louvre (removal authorised by the pasha in 1821)
- Softened: dimensions come from Wikidata/Commons (about 2.5 m), so I wrote "about 2.5 m across". The material "sandstone" comes from secondary sources, not the Louvre page. I did not give a year for Denon's drawing, only his 1802 publication.

## 17 Edfu: naos of Nectanebo II
- https://en.wikipedia.org/wiki/Temple_of_Edfu (237-57 BC, buried 12 m deep, Mariette 1860, naos in the sanctuary, Behdet hiero markup)
- https://egyptology.yale.edu/expeditions/current-expeditions/tell-edfu-project/overview-other-edfu-monuments (naos of Nectanebo II, about a century older than the temple)
- https://journals.ekb.eg/article_275173_e70ae69bce0cafb98aff9b2785840806.pdf (oldest element of the temple)
- https://egyptology.yale.edu/node/381 and https://austriaca.at/0xc1aa5576%200x002d999c.pdf (41 Khyan sealings, Tell Edfu 2010-2011)
- Swap: the Khyan sealings were my first choice from Tell Edfu, but I could not confirm where they are held today. I made them a site fact and used the naos, whose location is certain, as the headline. Sources disagree on the naos stone (black granite or syenite), so I wrote "dark granite". No source gave its height, so none is stated.

## 18 Hawara: mummy of Artemidorus (BM EA 21810); extra: Hermione Grammatike (Girton College)
- https://www.britishmuseum.org/collection/object/Y_EA21810 (Hawara, Petrie, Greek inscription, CT age 18-21)
- https://artsandculture.google.com/asset/mummy-case-and-portrait-of-artemidorus/PwEEPjtssh_4JA (AD 100/150, encaustic on limewood, gold leaf)
- https://www.digitalcollections.manchester.ac.uk/view/MM-00001-97825 (misspelled "Artemidorus, farewell")
- https://www.girton.cam.ac.uk/sites/default/files/2020-04/lawrence_room2.pdf (Hermione: Petrie, 4 January 1911, 1st century AD, the meanings of "grammatike", £20, aged 18-25, Ancient Faces 1997)
- https://artuk.org/discover/artworks/hermione-grammatike-195257 and https://en.wikipedia.org/wiki/Fayum_mummy_portraits (the debate over "grammatike" as a profession)
- https://en.wikipedia.org/wiki/Hawara (mudbrick pyramid of Amenemhat III, 146 portraits in 1888, Labyrinth)
- https://en.wikipedia.org/wiki/Osiris (Q1-D4-A40)
- Softened: Artemidorus's date is given as c. AD 100-150 (sources range from 100-120 to 110-160). Hermione's material is described generally, because Art UK says linen and I could not confirm a wooden panel. The Daily Telegraph's age figure (18-22) was replaced with Girton's (18-25).

## 19 Oxyrhynchus: P.Oxy. 1 (Bodleian); extra: P.Oxy. 29 Euclid (Penn Museum E2748)
- https://en.wikipedia.org/wiki/Papyrus_Oxyrhynchus_1 (12 January 1897, codex leaf with page number 11, early 3rd century, Bodleian MS. Gr. th. e. 7 (P), given in 1900)
- https://asia.si.edu/research/essays/the-sayings-of-jesus-logia-jesou
- https://en.wikipedia.org/wiki/Oxyrhynchus (Grenfell and Hunt 1896-1897, "rubbish mounds" quote, medjed fish, 80 volumes)
- https://collections.penn.museum/collections/object/63505 and https://openn.library.upenn.edu/Data/0016/html/e2748.html (E2748, AD 200-400)
- https://papyri-prod.lib.duke.edu/dclp/59766 (III-IV century)
- https://en.wikipedia.org/wiki/Papyrus_Oxyrhynchus_29 (Book 2, Proposition 5, unlabelled diagram, 75-125 CE redating)
- Softened: P.Oxy. 1 is dated "early 3rd century AD (probably)". P.Oxy. 29 is given as "probably AD 200-400 (date debated)", and a fact notes the earlier redating. The Per-Medjed hieroglyph spellings in the sources were irregular, so I used the common verb ḏd "to say" (isOnObject false) instead.

## 20 Rosetta: Rosetta Stone (BM EA 24)
- https://www.britishmuseum.org/collection/object/Y_EA24 (granodiorite, 196 BC, 112.3 x 75.7 x 28.4 cm, Fort St Julien, Bouchard)
- https://en.wikipedia.org/wiki/Rosetta_Stone (July 1799, d'Hautpoul, 760 kg, Capitulation of Alexandria 1801, on display since 1802, possibly from Sais, a fragment of a larger stele)
- https://en.wikipedia.org/wiki/Fort_Julien (coordinates) and https://mjas.journals.ekb.eg/article_301350_ea7f8d76f50bf8e813c3eb38950af675.pdf (fort finished in 1479, per Ibn Iyas)
- https://en.wikipedia.org/wiki/Decipherment_of_ancient_Egyptian_scripts and https://en.wikipedia.org/wiki/Ptolemy_V_Epiphanes (Ptolemy cartouche hiero markup p:t-wA-l:M-i-i-s = Q3 X1 V4 E23 Aa15 M17 M17 S29)
- Softened: the exact day of discovery is uncertain, so I wrote "July 1799". The original temple is given only as "probably somewhere inland".

## 21 Thonis-Heracleion: Stele of Thonis-Heracleion (Decree of Saïs)
- https://www.franckgoddio.org/fileadmin/pics/3_5_finds/documents/Franck_Goddio_Stele_Heracleion.pdf (black granodiorite, 1.99 m, IEASM 2000, decree of 380 BC, found face down coated in clay, National Museum of Alexandria SCA 277)
- https://www.franckgoddio.org/projects/sunken-civilizations/heracleion/interactive-map/thonis-heracleion/stele-of-thonis-heracleion/ (1.90 m, Nectanebo I)
- https://en.wikipedia.org/wiki/Decree_of_Nectanebo_I (Naukratis twin 1899, column 13, lunette with Neith) and https://en.wikipedia.org/wiki/Nectanebo_I (nomen hiero markup)
- https://en.wikipedia.org/wiki/Heracleion (soil liquefaction c. 101 BC, submerged by the 8th century AD)
- https://hiltifoundation.org/stories/goddios-finds-on-display-gem (two colossi now in the GEM)
- Softened: the height is given as "nearly 2 m" (1.90 or 1.99 m). The find year is 2000 per Goddio (another source says 26 May 2001). The Wikipedia claim that the stele is in the "Graeco-Roman Museum" was not used. I dropped the colossal Hapy statue as an extra because its current location is unclear: Goddio lists the Maritime Museum, Alexandria, and later it was on loan.

## 22 Alexandria: colossal Ptolemaic king (Bibliotheca Alexandrina); extra: Antirhodos sphinx (SCA 450)
- https://antiquities.bibalex.org/Collection/Detail.aspx?collection=44&a=1356&lang=en (pink granite; trunk 4.55 m, head 1.4 m, crown 1.4 m; parts raised in 1962, 1995 and 1996; identity uncertain, Ptolemy I/II or IX/X; possibly 13 m tall; BAAM 1317)
- https://www.cealex.org/?p=8893 (36 pieces lifted in 1995-1996 and displayed in front of the Bibliotheca Alexandrina)
- https://en.wikipedia.org/wiki/Lighthouse_of_Alexandria and https://en.wikipedia.org/wiki/Jean-Yves_Empereur (Empereur from late 1994, built under Ptolemy II, earthquakes of 1303 and 1323)
- https://en.wikipedia.org/wiki/Citadel_of_Qaitbay (about 1480)
- https://www.franckgoddio.org/fileadmin/pics/3_5_finds/documents/Franck_Goddio_Sphinx.pdf (granodiorite, 70 x 150 cm, Antirhodos, a pair, Isis temple, Ptolemy XII, National Museum of Alexandria SCA 450)
- Softened: the brief's "statue raised in the 1990s" holds only in part, because one piece was raised in 1962, and I say so. The king is not named. I gave no discovery year for the sphinx (IEASM has worked on Antirhodos since 1996).

## 23 Giza boat pits: Khufu ship (GEM); extra: Khufu's second boat (GEM)
- https://en.wikipedia.org/wiki/Khufu_ship (1954, el-Mallakh, Lebanon cedar, 43.4 x 5.9 m, 1,224 pieces, halfa grass, Moustafa, museum from 1982, GEM August 2021)
- https://www.pbs.org/wgbh/nova/pharaoh/expl-02.html (exploratory hole cut in a block)
- https://archive.aramcoworld.com/issue/198001/the.smell.of.time.htm (el-Mallakh's own words: "incense", "history")
- https://gizamedia.rc.fas.harvard.edu/documents/hawass_treasures_164-171.pdf (Djedefre's cartouches on the roofing blocks)
- https://english.ahram.org.eg/NewsPrint/222404.aspx (two pits found in 1954 by el-Mallakh and Zaki Nour on the south side)
- https://www.jica.go.jp/english/overseas/egypt/information/press/2022/press210706.html (second boat lifted by 2021, Yoshimura, JICA support)
- https://english.ahram.org.eg/News/578071.aspx and https://www.thenationalnews.com/news/mena/2025/12/23/restoration-of-second-king-khufu-boat-under-way-at-grand-egyptian-museum (reassembly from December 2025 in public view, about 1,650 pieces, about four years)
- https://en.wikipedia.org/wiki/Khufu (cartouche hiero markup Aa1-G43-I9-G43)
- Softened: the "smelled cedar" story is reported second-hand, so the journal uses el-Mallakh's own words ("incense and history"). I gave no number for the cover blocks because sources disagree (18 displayed, 41 removed). The boat's purpose is described as debated.
