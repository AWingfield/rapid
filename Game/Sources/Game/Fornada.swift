import Foundation
import Engine

// Fornada: the bakery spelling game. See the English, tap torn paper scraps to spell the Catalan.
// Fill every slot, then bake: the word is only checked when it is full, so tapping every scrap
// until one fits doesn't work. Three failed bakes and the loaf burns. 8 words make one batch.

public enum Fornada {
    /// The tower level that opens the forn.
    public static let opensAtLevel = 4
    public static let batchSize = 8
    /// Accent words in a batch of 8, when there are enough.
    public static let accentWords = 5
    public static let failsToBurn = 3
    /// Words you recognise well enough to spell: not shaky, not already perfect.
    public static let freshBand = 0.6...0.95
    public static let lengths = 3...12

    /// Letters that carry an accent or cedilla.
    public static let accented: Set<Character> = ["à", "è", "é", "í", "ï", "ò", "ó", "ú", "ü", "ç"]

    /// Look-alikes for an accented letter: cafè brings e and é.
    static let twins: [Character: [String]] = [
        "à": ["a"], "è": ["e", "é"], "é": ["e", "è"], "í": ["i", "ï"], "ï": ["i", "í"],
        "ò": ["o", "ó"], "ó": ["o", "ò"], "ú": ["u", "ü"], "ü": ["u", "ú"], "ç": ["c"],
    ]
    /// The accent a plain vowel most often wrongly gets.
    static let tempt: [Character: String] = ["a": "à", "e": "è", "i": "í", "o": "ò", "u": "ú", "c": "ç"]
    /// Letters that commonly swap in Catalan spelling.
    static let swaps: [String: String] = [
        "b": "v", "v": "b", "s": "c", "c": "s", "g": "j", "j": "g", "x": "s", "t": "d", "d": "t",
        "m": "n", "n": "m", "p": "b", "r": "l", "l": "r", "z": "s", "i": "e", "u": "o", "o": "u", "e": "a", "a": "e",
    ]

    /// How a card is spelled in the forn: one scrap per letter, l·l as one scrap, article dropped
    /// (the crossword grid answer decides where the word starts). Nil for phrases and odd lengths.
    public static func units(_ card: Card) -> [String]? {
        guard let grid = card.gridAnswer?.lowercased().precomposedStringWithCanonicalMapping,
              lengths.contains(grid.count), CrosswordWords.phraseParts(card).count <= 1 else { return nil }
        let text = Array(card.catalan.precomposedStringWithCanonicalMapping.lowercased())
        var all: [String] = []
        var i = 0
        while i < text.count {
            if text[i] == "l", i + 2 < text.count, text[i + 1] == "·", text[i + 2] == "l" {
                all.append("l·l"); i += 3
            } else {
                if text[i].isLetter { all.append(String(text[i])) }
                i += 1
            }
        }
        // Take scraps from the end until they spell the grid answer.
        var out: [String] = []
        var letters = 0
        for u in all.reversed() where letters < grid.count {
            out.insert(u, at: 0)
            letters += u == "l·l" ? 2 : 1
        }
        guard out.joined().replacingOccurrences(of: "l·l", with: "ll") == grid else { return nil }
        return out
    }

    public static func hasAccent(_ units: [String]) -> Bool { units.contains { $0.count == 1 && accented.contains(Character($0)) } }

    /// The decoy scraps: accent twins first, then a tempting accent on a plain vowel, then common swaps.
    /// 2 decoys up to level 20, 3 after; an accented word always gets all its twins (at most 4).
    public static func decoys(_ units: [String], highestCleared: Int, rng: inout SeededRandom) -> [String] {
        let base = highestCleared > 20 ? 3 : 2
        var have = Set(units)
        var out: [String] = []
        func add(_ s: String) { if !have.contains(s) { out.append(s); have.insert(s) } }
        for u in units where u.count == 1 { for t in twins[Character(u)] ?? [] { add(t) } }
        let cap = max(base, min(out.count, 4))
        if out.isEmpty {
            let vowels = units.filter { tempt[Character($0)] != nil && $0.count == 1 }
            if !vowels.isEmpty, let t = tempt[Character(vowels[Int(rng.next() % UInt64(vowels.count))])] { add(t) }
        }
        var swappable = units.filter { swaps[$0] != nil }
        while out.count < cap && !swappable.isEmpty {
            let u = swappable.remove(at: Int(rng.next() % UInt64(swappable.count)))
            add(swaps[u]!)
        }
        return Array(out.prefix(cap))
    }

    /// The batch's 8 words: well-known words you've spelled least recently, about 5 with accents.
    /// The hardest accent word is the Especial. Nil when fewer than 4 words can be spelled yet.
    public static func batch(cards: [Card], items: [String: MemoryItem], scheduler: Scheduler, spelledOn: [String: String],
                             highestCleared: Int, at now: Date, seed: String) -> FornadaBatch? {
        struct Cand { let card: Card; let units: [String]; let inBand: Bool; let key: (String, UInt64) }
        var cands: [Cand] = []
        for card in cards where !card.hidden {
            guard let item = items[card.id], item.isMet, let u = units(card) else { continue }
            let r = scheduler.retrievability(item, at: now)
            cands.append(Cand(card: card, units: u, inBand: freshBand.contains(r),
                              key: (spelledOn[card.id] ?? "", CrosswordGenerator.number(from: seed + "|" + card.id))))
        }
        // In the fresh band first, then least recently spelled, then a seeded shuffle.
        cands.sort { a, b in
            if a.inBand != b.inBand { return a.inBand }
            return a.key < b.key
        }
        let accentFirst = cands.filter { hasAccent($0.units) }
        let plainFirst = cands.filter { !hasAccent($0.units) }
        var picked = Array(accentFirst.prefix(accentWords)) + Array(plainFirst.prefix(batchSize - min(accentWords, accentFirst.count)))
        if picked.count < batchSize {
            let ids = Set(picked.map(\.card.id))
            picked += cands.filter { !ids.contains($0.card.id) }.prefix(batchSize - picked.count)
        }
        guard picked.count >= 4 else { return nil }
        var rng = SeededRandom(seed: CrosswordGenerator.number(from: seed))
        // Mix accent and plain words through the batch.
        for i in stride(from: picked.count - 1, to: 0, by: -1) { picked.swapAt(i, Int(rng.next() % UInt64(i + 1))) }
        let score: (Cand) -> Int = { c in c.units.filter { $0.count == 1 && accented.contains(Character($0)) }.count * 10 + c.units.count }
        let especial = picked.indices.max { (score(picked[$0]), -$0) < (score(picked[$1]), -$1) } ?? 0
        let words = picked.enumerated().map { i, c in
            var tiles = c.units + decoys(c.units, highestCleared: highestCleared, rng: &rng)
            for k in stride(from: tiles.count - 1, to: 0, by: -1) { tiles.swapAt(k, Int(rng.next() % UInt64(k + 1))) }
            return FornadaWord(cardId: c.card.id, english: c.card.english, catalan: c.card.catalan, units: c.units,
                               hint: c.card.hint, tiles: tiles, especial: i == especial)
        }
        return FornadaBatch(words: words, now: now)
    }
}

public struct FornadaWord: Codable, Hashable, Sendable {
    public var cardId: String
    public var english: String
    /// The card's Catalan, with its article, for the summary.
    public var catalan: String
    /// The scraps that spell it, in order.
    public var units: [String]
    /// The pronunciation hint, shown by Pista.
    public var hint: String
    /// Every scrap on the counter: the word's own and the decoys, shuffled.
    public var tiles: [String]
    /// The batch's hardest accent word. Spelled clean, it bakes an ensaïmada.
    public var especial: Bool
    /// A short Catalan clue, for a word known well enough to be ordered in Catalan.
    public var clue: String? = nil

    public var spelled: String { units.joined() }
    public var hasAccent: Bool { Fornada.hasAccent(units) }
}

/// How a word came out of the oven.
public enum Loaf: String, Codable, Sendable, CaseIterable {
    /// Right first time, no Pista.
    case golden
    /// Right on the second bake, or first time with Pista.
    case pale
    /// Right on the third bake.
    case dark
    /// Three failed bakes: the answer shows, no coins.
    case burnt
    /// The Especial, spelled clean.
    case ensaimada

    public var clean: Bool { self == .golden || self == .ensaimada }
}

/// One batch being baked. Saved as it goes, so closing keeps it.
public struct FornadaBatch: Codable, Hashable, Sendable {
    public enum Bake: Equatable, Sendable {
        /// Right: the loaf, the coins it paid, and what it says about the word.
        case baked(Loaf, coins: Int, review: CrosswordReview, fast: Bool)
        /// Wrong: these slots were wrong and their scraps went back.
        case wrong(slots: [Int])
        /// The third failed bake: the answer shows.
        case burnt(review: CrosswordReview)
    }

    public private(set) var words: [FornadaWord]
    public private(set) var index = 0
    /// The tile in each slot of the current word, or nil.
    public private(set) var slots: [Int?]
    /// Failed bakes on the current word.
    public private(set) var fails = 0
    public private(set) var hinted = false
    public private(set) var results: [Loaf] = []
    /// Clean words in a row heat the oven, up to 3. A slip cools it a step.
    public private(set) var heat = 0
    public private(set) var coins = 0
    /// Clean words under the target time.
    public private(set) var fast = 0
    /// Gets 5% quicker with each clean word.
    public private(set) var pace = 1.0
    public var startedAt: Date
    public var wordStartedAt: Date
    public var updatedAt: Date

    public init(words: [FornadaWord], now: Date) {
        self.words = words
        slots = Array(repeating: nil, count: words.first?.units.count ?? 0)
        startedAt = now; wordStartedAt = now; updatedAt = now
    }

    public var isFinished: Bool { index >= words.count }
    public var word: FornadaWord? { isFinished ? nil : words[index] }
    public var isFull: Bool { !slots.isEmpty && slots.allSatisfy { $0 != nil } }
    public var cleanCount: Int { results.filter(\.clean).count }
    /// Accent words spelled clean.
    public var accentsClean: Int { zip(words, results).filter { $0.0.hasAccent && $0.1.clean }.count }
    public var perfect: Bool { results.count == words.count && results.allSatisfy(\.clean) }

    /// The soft clock for the current word: longer words get longer, clean words speed it up.
    public var target: TimeInterval {
        (3.5 + 0.7 * Double(word?.units.count ?? 0)) * pace
    }

    public func isUsed(_ tile: Int) -> Bool { slots.contains(tile) }

    /// Put a scrap in the next empty slot. Returns the slot, or nil.
    @discardableResult
    public mutating func place(_ tile: Int, now: Date) -> Int? {
        guard let w = word, w.tiles.indices.contains(tile), !isUsed(tile),
              let i = slots.firstIndex(where: { $0 == nil }) else { return nil }
        slots[i] = tile
        updatedAt = now
        return i
    }

    /// Take a scrap back out of a slot.
    public mutating func remove(slot: Int, now: Date) {
        guard slots.indices.contains(slot) else { return }
        slots[slot] = nil
        updatedAt = now
    }

    public mutating func useHint(now: Date) {
        hinted = true
        updatedAt = now
    }

    /// Check the full word.
    public mutating func bake(now: Date) -> Bake? {
        guard let w = word, isFull else { return nil }
        let wrong = slots.indices.filter { w.tiles[slots[$0]!] != w.units[$0] }
        updatedAt = now
        if wrong.isEmpty {
            let loaf: Loaf = fails == 0 && !hinted ? (w.especial ? .ensaimada : .golden) : fails <= 1 ? .pale : .dark
            let review: CrosswordReview = fails == 0 && !hinted ? .good : fails <= 1 ? .hard : .miss
            let quick = loaf.clean && now.timeIntervalSince(wordStartedAt) < target
            heat = loaf.clean ? min(heat + 1, 3) : max(heat - 1, 0)
            var earned = loaf.clean ? 2 + max(0, heat - 1) : 1
            if loaf == .ensaimada { earned += 3 }
            if quick { earned += 1; fast += 1 }
            if loaf.clean { pace *= 0.95 }
            coins += earned
            finishWord(loaf, now: now)
            return .baked(loaf, coins: earned, review: review, fast: quick)
        }
        fails += 1
        if fails >= Fornada.failsToBurn {
            heat = max(heat - 1, 0)
            finishWord(.burnt, now: now)
            return .burnt(review: .miss)
        }
        for i in wrong { slots[i] = nil }
        return .wrong(slots: wrong)
    }

    private mutating func finishWord(_ loaf: Loaf, now: Date) {
        results.append(loaf)
        index += 1
        fails = 0
        hinted = false
        slots = Array(repeating: nil, count: word?.units.count ?? 0)
        wordStartedAt = now
    }

    /// Start the clock again after a pause, so time away isn't counted.
    public mutating func resume(now: Date) {
        wordStartedAt = now
        updatedAt = now
    }
}
