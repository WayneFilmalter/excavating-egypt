# Sources: sites 0-11 and minor finds

Holding-museum pages were used first where they could be reached. The Met's web pages returned HTTP 429 (rate limit) throughout, so Met object data came from the Met Open Access API (same records) plus search-result extracts of the Met pages. The British Museum site returned 403, so EA 5634 was checked against Google Arts & Culture (British Museum's own text) and the Hamburg CSMC entry.

Hieroglyph code points were all generated with Python `unicodedata`. Sign lists were checked against Wikipedia's List of Egyptian hieroglyphs (K8 = catfish nꜥr) and the infobox spellings for Amenemhat III and Nefertiti.

## 0. Deir el-Medina
- Site: https://en.wikipedia.org/wiki/Deir_el-Medina (coordinates, Thutmose I, 68 houses, Bruyère 1922-51, about 5,000 ostraca from one pit, abandonment under Ramesses XI)
- Headline, door of Sennedjem (Cairo JE 27303):
  - https://en.wikipedia.org/wiki/TT1
  - https://egypt-museum.com/sennedjem/
  - https://www.metmuseum.org/en/essays/an-artisans-tomb-in-new-kingdom-egypt (seen only as a search extract)
- Extra, absence ostracon (BM EA 5634):
  - https://artsandculture.google.com/asset/limestone-ostrakon-with-a-register-of-workmen-s-absences/NQH9qIBqeBg6Pg
  - https://www.csmc.uni-hamburg.de/publications/aom/mom/54-en.html
- **Swap:** I replaced the suggested ostracon headline with the door of Sennedjem. The famous ostraca (BM EA 5634, Turin's dancer Cat. 7052) were bought on the market in the 1820s, and their findspots were never recorded. The door comes from a documented 1886 find. EA 5634 is kept as the extra, with the wording "very probably from the village". A popular article says the ostracon mentions brewing beer as an excuse; the BM and Hamburg texts do not, so that was left out. The tomb's discovery is dated January 1886 (Wikipedia) or February 1886 (Met), so the game text says "early 1886".
- Inscription: the word mꜣꜥt in Wiktionary's spelling (U2, Aa11, D36, X1, Y1). It is not on the object (isOnObject false).

## 1. Saqqara
- Headline, Seated Scribe (Louvre E 3023):
  - https://www.louvre.fr/decouvrir/vie-du-musee/le-scribe-accroupi-se-rend-au-louvre-lens
  - https://en.wikipedia.org/wiki/The_Seated_Scribe (cross-check: 53.7 cm, magnesite and rock-crystal eyes, copper clips, lost base)
  - https://www.photo.rmn.fr/archive/archive/16-536079-2C6NU0A496RZU.html (4th-5th Dynasty, 2600-2350 BC)
- Softened: Wikipedia gives an exact date of 19 November 1850, which I could not find in a Louvre source, so the text says "1850". The date is given as a range (c. 2600-2350 BC) because the statue could be 4th or 5th Dynasty. The identification with Pehernefer is left out.
- Inscription: the word sš "scribe" (Y3 + A1). It is not on the object.

## 2. Meidum
- Headline, Rahotep and Nofret (Cairo CG 3, CG 4):
  - https://arce.org/?p=3574 (1871, Mariette, titles painted in black on the seat backs, rock-crystal eyes, 121 and 122 cm)
  - https://www.globalegyptianmuseum.org/record.aspx?id=14847
  - https://en.wikipedia.org/wiki/Nofret (says Daninos found them)
- Softened: the finder is given as "excavators working for Mariette's Antiquities Service" because sources split between Mariette and Daninos. The popular story that the workmen fled in fright is left out. The description of the eyes varies between sources, so only rock crystal is named. I could not confirm whether the pair has moved to the GEM; Cairo is the location in all sources found.
- Inscription: Rahotep's name (N5, R4, X1, Q3). It is on the object, but I give the standard spelling, not a copy of the signs as painted.

## 3. Hierakonpolis
- Headline, Narmer Palette (Cairo JE 32169):
  - https://en.wikipedia.org/wiki/Narmer_Palette (Quibell and Green 1897-98, Main Deposit, Green's different layer, siltstone, serekh between cow heads, catfish and chisel)
  - https://en.wikipedia.org/wiki/List_of_Egyptian_hieroglyphs (K8 catfish; U23 chisel)
- Softened: the date is given as c. 3100 BC. The dynasty is "Dynasty 0 / early 1st Dynasty". No claim is made about how old the Main Deposit is.

## 4. Abydos
- Headline, ivory statuette of Khufu (Cairo JE 36143):
  - https://en.wikipedia.org/wiki/Khufu_Statuette (Kom el-Sultan 1903, head found about 3 weeks later after sieving, Medjedu beside right knee, cartouche traces, Hawass's dating argument)
  - https://egypt-museum.com/statuette-of-king-khufu/
  - https://the-past.com/ancient-egypt/143/objects/statuette-of-khufu/
- Softened: the date is conditional ("if made in Khufu's lifetime"), and the dynasty field gives the 26th Dynasty as a possibility. Sources disagree on which hand holds the flail, so no hand is named.
- Inscription: Khufu (Aa1, G43, I9, G43). isOnObject is false, because only traces of the cartouche survive.

## 5. Giza
- Headline, Menkaure triad with Hathor and the Bat (Diospolis Parva) nome (Cairo JE 46499):
  - https://giza.fas.harvard.edu/objects/25652/full/ (1908, findspot, 95.5 cm, allotted to MFA 1909 and returned 1910, Hathor on the king's right)
  - Search extracts of Harvard Giza photo and manifest records (four greywacke triads in the storerooms)
- Extra, Hemiunu (Hildesheim):
  - https://giza.fas.harvard.edu/objects/54706/full/
  - https://giza.fas.harvard.edu/objects/54603/full/ (titles)
  - https://giza.fas.harvard.edu/objects/54591/full/ (probable son of Nefermaat)
  - https://egypt-museum.com/hemiunu/ (robbers' hole)
- Softened: Hemiunu's find is dated to the year only (1912), because the exact day is unconfirmed. Calling the statue life-size was avoided.
- Inscription: Menkaure (N5, Y5, D28 x3). I could not check the triad's base text sign by sign, so isOnObject is false.

## 6. Dahshur
- Headline, pectoral of Mereret with Amenemhat III's name (Cairo CG 52003 / JE 30876):
  - https://egypt-museum.com/pectoral-of-amenemhat-iii/
  - https://en.wikipedia.org/wiki/Mereret_(12th_Dynasty)
  - https://en.wikipedia.org/wiki/Amenemhat_III (prenomen Nimaatre: N5, N35, C10)
- Extra, Khnumet's wire diadem (Cairo):
  - https://egypt-museum.com/diadem-of-princess-khenmet/ (nearly 200 flowers, carnelian centres, turquoise petals)
  - https://egypt-museum.com/diadem-of-princess-khnumit/ (second diadem in the same tomb; reign of Amenemhat II)
- Softened: the year Khnumet's tomb was found is given as 1894 or 1895 depending on the source, so the text says "1894-95". No catalogue number is given for the diadem because the sources conflict. Mereret is called "probably" a daughter of Senusret III. The pectoral is dated to the "19th century BC" because reign dates differ between chronologies.

## 7. Lahun
- Headline, pectoral of Sithathoriunet (Met 16.1.3):
  - Met Open Access API: https://collectionapi.metmuseum.org/public/collection/v1/objects/544232 (date, materials, size, BSAE 1914, purchased 1916)
  - https://www.metmuseum.org/art/collection/search/544232 (seen only as a search extract: 372 stones, Heh, ankh-bearing cobras)
  - https://egypt-museum.com/pectoral-and-necklace-of-sithathoriunet/
- Extra, diadem of Sithathoriunet (Cairo JE 44919):
  - https://egypt-museum.com/diadem-of-princess-sithathoriunet
- Site: https://en.wikipedia.org/wiki/Pyramid_of_Senusret_II (rock outcrop core with mud-brick fill; Petrie's Illahun, Kahun and Gurob 1889-90); https://en.wikipedia.org/wiki/Sithathoriunet
- Softened: a Met audio guide says 374 stones, but the main object page says 372, so I used 372. The diadem's reign is disputed (Senusret II or Amenemhat III), so it is dated only to the "19th century BC". The journal does not say the niche was mud-filled or how long Brunton worked on it.

## 8. Karnak
- Headline, Thutmose III striding statue (Luxor Museum J.2 = Cairo CG 42054):
  - https://www.ifao.egnet.net/bases/cachette/ck271 (Karnak Cachette database: lifted 8 May 1904, K 304, material identifications, 90.5 cm)
  - https://www.ancient-egypt.co.uk/luxor_museum/pages/Thutmose%20III%20(Menkheperra)%201.htm (cartouche on the belt, nemes, uraeus, beard)
  - https://egypt-museum.com/statue-of-thutmose-iii/
- Site and cachette: https://www.ifao.egnet.net/bifao/109/13/ (Jambon 2010, BIFAO 109: 26 December 1903 to 1907, four campaigns, water flooding the pit from May 1904); https://en.wikipedia.org/wiki/Georges_Legrain
- Softened: the published counts of statues vary (about 700 to nearly 800 stone statues, about 17,000 bronzes), so the text says "hundreds" and "thousands". The stone is greywacke in the headline, but the facts note the basalt and schist identifications.

## 9. Deir el-Bahari
- Headline, seated statue of Hatshepsut (Met 29.3.2):
  - Met Open Access API: https://collectionapi.metmuseum.org/public/collection/v1/objects/544450 (date, medium, 197 cm, 1,247 kg, "MMA excavations 1926-28 / Lepsius 1843-45", Rogers Fund 1929)
  - https://www.metmuseum.org/art/collection/search/544450 and https://www.metmuseum.org/en/essays/queen-hatshepsut-restored (seen only as search extracts: Maatkare in the throne texts, feminine titles, Berlin's lower part since 1845, blue and yellow paint on the nemes, Senenmut Quarry)
- Softened: Met records give 1473-1458 BCE and 1479-1458 BC, so I used the object page's 1473-1458. The sign forms of Maatkare on the throne were not checked, so the standard spelling is given and the note says so.

## 10. Amarna
- Headline, bust of Nefertiti (Neues Museum, Berlin):
  - https://www.smb.museum/en/museums-institutions/aegyptisches-museum-und-papyrussammlung/collection-research/bust-of-nefertiti/the-bust/ (date 1351-1334 BC, materials, P47.2, 6 December 1912, the left-eye question, donated by James Simon)
  - https://en.wikipedia.org/wiki/Nefertiti_Bust (division of finds 1913, Egypt's requests for return, donated 1920)
  - https://en.wikipedia.org/wiki/Nefertiti (name spelling F35, M18, X1, Z4, B1)
- Extra, unfinished quartzite head (Cairo JE 59286):
  - https://arce.org/?p=3546
  - https://the-past.com/ancient-egypt/149/the-picture-desk/another-nefertiti/
- Horse blinker: https://www.biblicalarchaeology.org/daily/news/who-made-the-bust-of-queen-nefertiti/ and https://en.wikipedia.org/wiki/Thutmose_(sculptor)
- Softened: the height is 47, 48 or 49 cm depending on the source, so the text says "just under 50 cm". The museum inventory number is left out because search snippets gave both 21300 and 23100. The unfinished head's find date is given as the "1932-33 season" (December 1932 / January 1933 sources). The text says that whether the left eye was ever inlaid is debated, following the SMB page.

## 11. Valley of the Kings
- Headline, gold mask of Tutankhamun (JE 60672, Carter 256a):
  - https://tutankhamun.griffith.ox.ac.uk/object-records/256a (Griffith Institute: Carter no., JE no., 54 cm)
  - https://en.wikipedia.org/wiki/Mask_of_Tutankhamun (28 Oct 1925, 10.23 kg, materials, Book of the Dead spell, Nebkheperure in the text, beard 2014-15, now in the GEM)
  - https://english.ahram.org.eg/NewsContent/9/44/552900/Antiquities/Museums/Egyptian-Museum-in-Tahrir-to-shut-Tutankhamun-gall.aspx and https://www.smithsonianmag.com/smart-news/tutankhamuns-iconic-gold-death-mask-is-getting-a-new-home-180986801/ (move to the GEM in 2025)
- Softened: the journal says "thousands of objects" rather than an exact count. The theory that the cartouches were altered (Reeves) is left out as contested. No extra artifact; the iron dagger was considered but its current gallery could not be confirmed.

## Minor finds
The blurbs are general, textbook-level statements (pottery dating, mud brick, flint, linen, bread moulds, faience, carnelian, ostraca, sealings, spindle whorls, querns, copper tools, kohl, wedjat, shabtis, scarabs, lamps, coins). Each was worded cautiously so it does not depend on one disputed source.
