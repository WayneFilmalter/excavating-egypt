import Foundation

// Hieroglyph curriculum: ten graded lessons of signs and words.
// Glyphs live in GlyphContent+Glyphs.swift, words in GlyphContent+Words.swift.
// Sources and conventions: docs/sources/hieroglyphs.md.

public enum GlyphContent {
    public static let glyphs: [GlyphSpec] = {
        var all: [GlyphSpec] = []
        all += lesson1Glyphs
        all += lesson2Glyphs
        all += lesson3Glyphs
        all += lesson4Glyphs
        all += lesson5Glyphs
        all += lesson6Glyphs
        all += lesson7Glyphs
        all += lesson8Glyphs
        all += lesson9Glyphs
        all += lesson10Glyphs
        return all
    }()

    public static let words: [WordSpec] = {
        var all: [WordSpec] = []
        all += lesson1Words
        all += lesson2Words
        all += lesson3Words
        all += lesson4Words
        all += lesson5Words
        all += lesson6Words
        all += lesson7Words
        all += lesson8Words
        all += lesson9Words
        all += lesson10Words
        return all
    }()

    public static let lessons: [LessonSpec] = [
        LessonSpec(id: 1, title: "The alphabet I",
                   intro: "Egyptian writing had about two dozen signs that each stand for one consonant, a kind of alphabet inside a much larger script. In this game sounds are written in plain letters, with capitals and pairs for sounds English lacks (A = ꜣ, a = ꜥ, H = ḥ, kh = ḫ, sh = š, tj = ṯ, dj = ḏ), while the scholarly symbol is shown alongside. Hieroglyphs wrote only consonants, so the real vowels are unknown; Egyptologists insert an \"e\" between consonants by convention, so nfr is said \"nefer\".",
                   unlockSiteIndex: 0),
        LessonSpec(id: 2, title: "The alphabet II",
                   intro: "Nine more one-consonant signs, including four kinds of h-like sound. Egyptian had sounds English lacks, so ḥ (twisted wick) and ḫ (the round sign) were separate letters from plain h. The coil is just a quick handwritten form of the quail chick, so both read w.",
                   unlockSiteIndex: 1),
        LessonSpec(id: 3, title: "The alphabet III",
                   intro: "The last one-consonant signs complete the \"alphabet\" used to spell names and short words. With these you can read pronouns such as ꞽnk, \"I\", and the name of the god Ptah. Many single signs also work as whole little words, such as -f, \"his\", and -k, \"your\".",
                   unlockSiteIndex: 2),
        LessonSpec(id: 4, title: "Two-consonant signs",
                   intro: "Many signs stand for two consonants at once, such as the game board mn or the basket nb. Scribes often added a one-consonant sign after them as a \"phonetic complement\" that repeats a sound to help the reader: mn followed by n is still read mn. A single stroke after a sign means the picture stands for the thing itself, as in pr, \"house\".",
                   unlockSiteIndex: 4),
        LessonSpec(id: 5, title: "Three-consonant signs and famous symbols",
                   intro: "Some signs carry three consonants, and many famous symbols are really words: the ankh is ꜥnḫ, \"life\", the scarab is ḫpr, \"come into being\". These signs appear on amulets, jewellery and temple walls as much as in texts.",
                   unlockSiteIndex: 5),
        LessonSpec(id: 6, title: "Determinatives",
                   intro: "A determinative is a silent sign put at the end of a word to show what kind of thing it is: a seated man for men, walking legs for movement, a town plan for places. Because Egyptian wrote no vowels, many words looked alike, and determinatives told them apart. Some signs you already know double as determinatives, such as the sun disc for time words and the house for buildings.",
                   unlockSiteIndex: 7),
        LessonSpec(id: 7, title: "Numbers",
                   intro: "Egyptian numbers are written by repeating signs for 1, 10, 100, 1,000, 10,000, 100,000 and 1,000,000, adding up their values. The larger units come first, and there is no sign for zero. The god Heh with raised arms, \"a million\", also meant \"countless\" or \"forever\".",
                   unlockSiteIndex: 8),
        LessonSpec(id: 8, title: "Direction, cartouches and royal names",
                   intro: "Hieroglyphs can run right to left, left to right or in columns; the people and animals face the start of the line, so you read towards their faces. Royal names are enclosed in an oval loop called a cartouche. In 1822 Jean-François Champollion announced his decipherment in his \"Lettre à M. Dacier\", having matched the signs in the names Ptolemy (from the Rosetta Stone) and Cleopatra (from the Philae obelisk). Gods' names are often written first out of respect, even when read later.",
                   unlockSiteIndex: 10),
        LessonSpec(id: 9, title: "Royal titles and stock phrases",
                   intro: "Kings had five official names; the last two, in cartouches, follow the titles nswt-bꞽty, \"King of Upper and Lower Egypt\", and sꜣ rꜥ, \"Son of Ra\". Short stock phrases recur on almost every monument: \"given life\", \"life, prosperity, health\" after the king, and \"true of voice\" after the justified dead. Learn these and you can read a good part of any royal inscription.",
                   unlockSiteIndex: 11),
        LessonSpec(id: 10, title: "The offering formula",
                   intro: "The most common text in Egypt begins ḥtp-dꞽ-nswt, \"an offering which the king gives\", carved on countless stelae, false doors and coffins. It names a god, usually Osiris or Anubis, who gives the dead person \"invocation offerings\" of bread, beer, oxen, fowl and \"every good and pure thing\", for the ka of the owner. Saying the formula aloud was believed to provide the food for ever.",
                   unlockSiteIndex: 13),
    ]
}
