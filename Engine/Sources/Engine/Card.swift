import Foundation

public enum CardType: String, Codable, Sendable, CaseIterable {
    case word, phrase
    case verbForm = "verb_form"
}

public enum Gender: String, Codable, Sendable {
    case m, f
}

/// One card from the deck. Read-only to the engine.
public struct Card: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var level: Int
    public var order: Int
    public var english: String
    public var catalan: String
    public var alternates: [String]
    public var doNotPair: [String]
    public var pos: String
    public var gender: Gender?
    public var theme: String
    public var type: CardType
    public var deckDifficulty: Int
    public var freqRank: Int?
    public var tier: Int
    public var hint: String
    public var hook: String?
    public var distractors: [String]
    public var note: String?
    public var hidden: Bool
    /// The answer as it goes in a crossword: no article, no spaces or punctuation, l·l as LL, accents kept,
    /// upper case. Nil when the card doesn't fit a grid (1 or 2 letters, or over 13).
    public var gridAnswer: String?
    /// Spelled the same in English (EURO, TAXI), so it never gets an English crossword clue.
    public var sameAsEnglish: Bool?
    /// A short checked Catalan crossword clue, using only words from this level or earlier. Nil when there is none.
    public var clueCa: String?
    /// The situation pack this card belongs to (cafe, hotel...). Pack cards sit outside the tower's levels.
    public var situation: String?
    /// The Verbs book slot this card fills, as verb|tense|person (parlar|present|1).
    public var verbSlot: String?

    /// Part of a tower level. Situation pack cards and verb forms written for the Verbs book are extras:
    /// they open at `level` but don't count toward it.
    public var isExtra: Bool { situation != nil || (verbSlot != nil && order > 20) }

    public init(
        id: String, level: Int, order: Int, english: String, catalan: String,
        alternates: [String] = [], doNotPair: [String] = [], pos: String, gender: Gender? = nil,
        theme: String, type: CardType = .word, deckDifficulty: Int, freqRank: Int? = nil, tier: Int = 1,
        hint: String, hook: String? = nil, distractors: [String], note: String? = nil, hidden: Bool = false,
        gridAnswer: String? = nil, sameAsEnglish: Bool? = nil, clueCa: String? = nil,
        situation: String? = nil, verbSlot: String? = nil
    ) {
        self.id = id; self.level = level; self.order = order; self.english = english; self.catalan = catalan
        self.alternates = alternates; self.doNotPair = doNotPair; self.pos = pos; self.gender = gender
        self.theme = theme; self.type = type; self.deckDifficulty = deckDifficulty; self.freqRank = freqRank
        self.tier = tier; self.hint = hint; self.hook = hook; self.distractors = distractors
        self.note = note; self.hidden = hidden
        self.gridAnswer = gridAnswer; self.sameAsEnglish = sameAsEnglish; self.clueCa = clueCa
        self.situation = situation; self.verbSlot = verbSlot
    }

    /// Content equality, ignoring `hidden`.
    public func sameContent(as other: Card) -> Bool {
        var a = self, b = other
        a.hidden = false; b.hidden = false
        return a == b
    }
}

/// The look of an answer option. All four options on a card must share it,
/// so the right answer can't be spotted by its shape.
public enum OptionStyle {
    /// Definite article at the start: el, la, els, les, l'.
    public static func hasArticle(_ text: String) -> Bool {
        let lower = text.lowercased()
        for a in ["el ", "la ", "els ", "les "] where lower.hasPrefix(a) && lower.count > a.count { return true }
        if lower.hasPrefix("l'") || lower.hasPrefix("l’") { return lower.count > 2 }
        return false
    }

    public static func isCapitalised(_ text: String) -> Bool {
        guard let first = text.first else { return false }
        return first.isUppercase
    }

    /// A proper noun such as Catalunya or Sant Jordi. Its capital is part of the word,
    /// so the capital rule does not apply when it is the answer.
    public static func isProperNoun(_ card: Card) -> Bool {
        card.pos == "noun" && isCapitalised(card.catalan)
    }

    /// Whether `option` may sit next to `answer` on the same card.
    /// - Article: checked when the answer is a noun (nouns carry their article).
    /// - Capital: all capitalised or none, except when the answer is a proper noun.
    public static func matches(answer: Card, option: String) -> Bool {
        if answer.pos == "noun" && answer.type == .word {
            if hasArticle(answer.catalan) != hasArticle(option) { return false }
        }
        if !isProperNoun(answer) {
            if isCapitalised(answer.catalan) != isCapitalised(option) { return false }
        }
        return true
    }
}

/// A place in the Verbs book: one verb, one tense, one person.
public struct VerbSlot: Hashable, Sendable, Comparable {
    public enum Tense: String, CaseIterable, Sendable, Comparable {
        case present, past, future
        public static func < (a: Tense, b: Tense) -> Bool { allCases.firstIndex(of: a)! < allCases.firstIndex(of: b)! }
    }
    public var verb: String
    public var tense: Tense
    /// 1 to 6: jo, tu, ell/ella, nosaltres, vosaltres, ells/elles.
    public var person: Int

    public init(verb: String, tense: Tense, person: Int) { self.verb = verb; self.tense = tense; self.person = person }

    /// Parses verb|tense|person, such as parlar|present|1.
    public init?(_ text: String) {
        let parts = text.split(separator: "|").map(String.init)
        guard parts.count == 3, !parts[0].isEmpty, let t = Tense(rawValue: parts[1]), let p = Int(parts[2]), (1...6).contains(p)
        else { return nil }
        verb = parts[0]; tense = t; person = p
    }

    public static func < (a: VerbSlot, b: VerbSlot) -> Bool { (a.tense, a.person) < (b.tense, b.person) }

    public static let pronouns = ["jo", "tu", "ell, ella", "nosaltres", "vosaltres", "ells, elles"]
}

extension Card {
    public var slot: VerbSlot? { verbSlot.flatMap(VerbSlot.init) }
}
