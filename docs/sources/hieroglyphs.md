# Hieroglyph curriculum: sources and conventions

Content lives in `Sources/GameCore/Content/Hieroglyphs/`:
`GlyphContent.swift` (lessons), `GlyphContent+Glyphs.swift` (96 signs), `GlyphContent+Words.swift` (60 words).

## References

- A. H. Gardiner, *Egyptian Grammar* (3rd ed., 1957), sign list: sign codes, what each sign depicts, sign values.
- J. P. Allen, *Middle Egyptian* (3rd ed., 2014): transliteration, pronouns, royal titulary, offering formula; Champollion's Cleopatra analysis (p. 10).
- M. Collier & B. Manley, *How to Read Egyptian Hieroglyphs* (rev. ed., 2003): lesson order (alphabet, biliterals, determinatives, titles, offering formula).
- Unicode Unikemet database (Unicode 18.0), kEH_Desc / kEH_Func / kEH_FVal / kEH_JSesh fields, used to confirm each code point, description and value:
  https://www.unicode.org/Public/UCD/latest/ucd/Unikemet.txt
- Unicode Egyptian Hieroglyphs block chart (U+13000-U+1342F): https://www.unicode.org/charts/PDF/U13000.pdf
- Wikipedia (sign sequences in its `<hiero>` markup were cross-checked against the books above):
  - Decipherment of ancient Egyptian scripts (Ptolemy and Cleopatra cartouches, Champollion's analysis after Robinson 2012 and Allen 2014; Ramesses cartouche from Abu Simbel; Lettre à M. Dacier, 1822): https://en.wikipedia.org/wiki/Decipherment_of_ancient_Egyptian_scripts
  - Ptolemy V Epiphanes (Rosetta Stone cartouche p-t-wA-l-M-i-i-s): https://en.wikipedia.org/wiki/Ptolemy_V_Epiphanes
  - Tutankhamun (nomen i-mn-n-t-w-t-anx + HqA-iwnw-Smaw; prenomen ra-xpr-Z2-nb): https://en.wikipedia.org/wiki/Tutankhamun
  - Ancient Egyptian royal titulary (nswt-bity M23-t-L2-t; sA ra G39-N5): https://en.wikipedia.org/wiki/Ancient_Egyptian_royal_titulary
  - Ancient Egyptian offering formula (Htp-di-nsw, Wsir, di.f prt-xrw, kA Apd, xt nbt nfrt wabt, n kA n imAxy): https://en.wikipedia.org/wiki/Ancient_Egyptian_offering_formula
  - Egyptian numerals: https://en.wikipedia.org/wiki/Egyptian_numerals
  - Maat and Maa Kheru (U5 for mAa, P8 for xrw): https://en.wikipedia.org/wiki/Maat , https://en.wikipedia.org/wiki/Maa_Kheru
  - Ptah, Amun, Osiris, Anubis, Ra (spellings of divine names): https://en.wikipedia.org/wiki/Ptah etc.

## Code points

Every `char` was produced by Python `unicodedata.lookup("EGYPTIAN HIEROGLYPH <code>")` (Gardiner G1 -> `G001`, Aa1 -> `AA001`, M17A -> `M017A`) by a generator script, never typed by hand, and then re-checked by a separate script that confirms each character's Unicode name matches its Gardiner id. Note: U+13146 is G7 (falcon on standard), not G1; G1 is U+1313F.

## Transliteration convention (field `sound`)

Plain Latin letters, shared with the other content authors:

| sound | scholarly | sign |
|---|---|---|
| A | ꜣ | G1 vulture |
| i | ꞽ | M17 reed leaf |
| y | y | M17A two reeds, Z4 two strokes |
| a | ꜥ | D36 forearm |
| w | w | G43 quail chick, Z7 coil |
| b p f m n r | same | D58, Q3, I9, G17 (Aa15), N35, D21 |
| h | h | O4 |
| H | ḥ | V28 |
| kh | ḫ | Aa1 |
| ch | ẖ | F32 |
| z | z | O34 |
| s | s | S29 |
| sh | š | N37 |
| q | ḳ | N29 |
| k g t | same | V31, W11, X1 |
| tj | ṯ | V13 |
| d | d | D46 |
| dj | ḏ | I10 |

Multi-consonant signs are spelled with the same letters (mn, nb, nfr, Htp, ntjr, djd, wAs, khpr), and `ankh` is a + n + kh. Determinatives carry the idea they mark in `sound` ("man", "motion", "town"); numerals carry their value ("1000"). `egyptological` holds the scholarly form (ꜣ ꞽ ꜥ ḥ ḫ ẖ š ḳ ṯ ḏ); for numerals it holds the Egyptian number word. `sayAs` is the classroom pronunciation (an "e" inserted between consonants, ꜣ and ꜥ said "a"); the real vowels are unknown. Word `transliteration` uses scholarly transliteration.

In word spellings, silent determinatives have reading `(det.)`, the ideogram stroke Z1 has `(stroke)`, and the second land sign in nb tꜣwy has `(dual)`.

## Deliberate choices and omissions

- `kheper` sign (L1) has `sound` "khpr", following the letter-by-letter rule rather than the vocalised example "kheper" (its `sayAs` is "kheper").
- Two-reed y appears both as M17A (taught) and, in Ptolemy's cartouche, as two separate M17 signs, as on the Rosetta Stone.
- The sun disc N5 and house O1 are taught once (lessons 5 and 4) and their use as determinatives is mentioned in the notes and lesson 6 intro, because ids must be unique.
- Z1 is taught as the numeral 1 (lesson 7) but appears earlier as the ideogram stroke; lesson 4 explains the stroke.
- mꜣꜥ-ḫrw is given in a short spelling U5 + D36 + P8; fuller spellings with more signs exist.
- Left out for uncertainty or complexity: the full nomen of Ramesses II (several attested arrangements), Thutmose (ibis G26 cartouche), the epithet ḥḳꜣ-ꞽwnw-šmꜥ in Tutankhamun's cartouche (mentioned in the note only), nb Ḏdw "lord of Busiris" and nb ꜣbḏw "lord of Abydos" in the offering formula, t ḥnḳt "bread and beer" (spelling varies; mentioned in prose only), mw "water" as a full word spelling, verbs of motion such as šm and ꞽꞽ (motion determinative taught without an example word), and ꞽt "father" (written with a silent f).
