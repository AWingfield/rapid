import Foundation
import Engine

// Mots encreuats: a free-form crossword built from the player's own unlocked words.
// Everything here is pure and seeded, so the same seed always gives the same puzzle on every phone.

// MARK: - Sizes

public enum CrosswordSize: String, Codable, CaseIterable, Sendable, Identifiable {
    case mini, petit, mitja, gran

    public var id: String { rawValue }
    public var side: Int {
        switch self { case .mini: 7; case .petit: 9; case .mitja: 11; case .gran: 13 }
    }
    /// The tower level that opens this size.
    public var unlockLevel: Int {
        switch self { case .mini: 3; case .petit: 5; case .mitja: 10; case .gran: 25 }
    }
    public var name: String {
        switch self { case .mini: "Mini"; case .petit: "Petit"; case .mitja: "Mitjà"; case .gran: "Gran" }
    }
    /// How many of the best-ranked words the generator looks at.
    var pool: Int {
        switch self { case .mini: 50; case .petit: 70; case .mitja: 100; case .gran: 140 }
    }
    /// A fixed number of attempts, never "as many as fit in 50 ms", which would differ between phones.
    var tries: Int {
        switch self { case .mini: 24; case .petit: 20; case .mitja: 16; case .gran: 12 }
    }

    public static func open(highestCleared: Int) -> [CrosswordSize] {
        allCases.filter { highestCleared >= $0.unlockLevel }
    }
    /// The crossword itself opens with the smallest size.
    public static var opensAtLevel: Int { CrosswordSize.mini.unlockLevel }
}

// MARK: - Puzzle

public struct GridCell: Codable, Hashable, Sendable {
    public var row: Int
    public var col: Int
    public init(_ row: Int, _ col: Int) { self.row = row; self.col = col }
}

public struct CrosswordCandidate: Sendable, Equatable {
    public var cardId: String
    /// Upper case, accents kept, composed Unicode form.
    public var answer: String
    /// The English clue. Empty for words spelled the same in English, which never show it.
    public var clue: String
    /// The Catalan clue, when this word shows one.
    public var clueCa: String?
    public init(cardId: String, answer: String, clue: String, clueCa: String? = nil) {
        self.cardId = cardId; self.answer = answer.precomposedStringWithCanonicalMapping; self.clue = clue
        self.clueCa = clueCa
    }
}

public struct CrosswordWord: Codable, Hashable, Sendable, Identifiable {
    public var cardId: String
    public var answer: String
    /// The English clue ("" when it would give the answer away).
    public var clue: String
    /// The Catalan clue, when this word shows one. Then the English is a paid hint.
    public var clueCa: String?
    public var row: Int
    public var col: Int
    public var across: Bool
    public var number: Int

    public var id: String { cardId }
    /// The clue on the clue bar.
    public var shownClue: String { clueCa ?? clue }
    public var inCatalan: Bool { clueCa != nil }
    public var letters: [Character] { Array(answer) }
    public var length: Int { answer.count }
    public var cells: [GridCell] {
        (0..<length).map { across ? GridCell(row, col + $0) : GridCell(row + $0, col) }
    }
    public func contains(_ c: GridCell) -> Bool { cells.contains(c) }
    public func index(of c: GridCell) -> Int? { cells.firstIndex(of: c) }
}

public struct CrosswordPuzzle: Codable, Hashable, Sendable {
    public var generatorVersion: Int
    public var seed: String
    public var size: CrosswordSize
    /// Numbered in reading order; across before down at the same number.
    public var words: [CrosswordWord]
    /// Expert: every clue in Catalan where there is one, and accents must be typed.
    public var expert = false
    /// El diari: the day this puzzle belongs to ("2026-12-11") and its band. Nil for the player's own puzzles.
    public var daily: String? = nil
    public var band: Int? = nil

    public var side: Int { size.side }

    /// The right letter in each used square.
    public var solution: [GridCell: Character] {
        var out: [GridCell: Character] = [:]
        for w in words { for (c, l) in zip(w.cells, w.letters) { out[c] = l } }
        return out
    }

    /// Word indexes through a square: across first.
    public func words(at cell: GridCell) -> [Int] {
        words.indices.filter { words[$0].contains(cell) }.sorted { words[$0].across && !words[$1].across }
    }

    /// The number printed in a square, if a word starts there.
    public func number(at cell: GridCell) -> Int? {
        words.first { $0.row == cell.row && $0.col == cell.col }?.number
    }
}

// MARK: - Letters

public enum CrosswordLetters {
    /// The keys on the paper keyboard. Accents are added by the game when a word is right.
    public static let keyboardRows: [[Character]] = [
        Array("QWERTYUIOP"), Array("ASDFGHJKLÇ"), Array("ZXCVBNM"),
    ]

    /// A letter without its accent or cedilla, upper case: À → A, Ç → C.
    public static func plain(_ ch: Character) -> Character {
        switch ch {
        case "À", "Á", "à", "á": "A"
        case "É", "È", "é", "è": "E"
        case "Í", "Ï", "í", "ï": "I"
        case "Ò", "Ó", "ò", "ó": "O"
        case "Ú", "Ü", "ú", "ü": "U"
        case "Ç", "ç": "C"
        default: Character(String(ch).uppercased())
        }
    }

    /// Whether a typed letter is right for this square. Normal mode ignores accents; Expert doesn't.
    public static func matches(_ typed: Character, _ answer: Character, expert: Bool = false) -> Bool {
        expert ? Character(String(typed).uppercased()) == Character(String(answer).uppercased()) : plain(typed) == plain(answer)
    }

    /// The accent key's cycle for a letter: E → É → È → E. Nil for letters that never carry one.
    public static func accentCycle(_ ch: Character) -> [Character]? {
        let all: [[Character]] = [["A", "À"], ["E", "É", "È"], ["I", "Í", "Ï"], ["O", "Ó", "Ò"], ["U", "Ú", "Ü"], ["C", "Ç"]]
        return all.first { $0.contains(Character(String(ch).uppercased())) }
    }

    public static func isAccented(_ ch: Character) -> Bool { plain(ch) != Character(String(ch).uppercased()) }
}

// MARK: - Generator

public enum CrosswordGenerator {
    /// Goes in every seed. Bump it whenever a change could make a different puzzle from the same seed.
    public static let version = 1

    /// FNV-1a: a stable number from a seed text such as "mine-v1-mini-…".
    public static func number(from text: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in text.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return h
    }

    /// Builds the fullest grid it can from the ranked candidates (best first), or nil if not even two words fit.
    public static func generate(candidates: [CrosswordCandidate], size: CrosswordSize, seed: String,
                                expert: Bool = false) -> CrosswordPuzzle? {
        let side = size.side
        // One card per answer, and only answers that fit.
        var seen: Set<String> = []
        var pool: [CrosswordCandidate] = []
        for c in candidates where c.answer.count >= 2 && c.answer.count <= side && seen.insert(c.answer).inserted {
            pool.append(c)
            if pool.count == size.pool { break }
        }
        guard pool.count >= 2 else { return nil }

        let base = number(from: seed)
        var best: Board?
        for t in 0..<size.tries {
            var rng = SeededRandom(seed: base ^ (UInt64(t + 1) &* 0x9E37_79B9_7F4A_7C15))
            // Keep the ranking roughly, but shake it so each try starts differently.
            let window = max(4, pool.count / 2)
            let order = pool.enumerated()
                .map { (key: $0.offset + Int(rng.next() % UInt64(window)), c: $0.element) }
                .sorted { ($0.key, $0.c.cardId) < ($1.key, $1.c.cardId) }
                .map(\.c)
            let board = build(order, side: side)
            if let b = best {
                if (board.placed.count, board.filled) > (b.placed.count, b.filled) { best = board }
            } else {
                best = board
            }
        }
        guard let b = best, b.placed.count >= 2 else { return nil }
        return CrosswordPuzzle(generatorVersion: version, seed: seed, size: size, words: number(b.placed), expert: expert)
    }

    // MARK: Building one grid

    struct Placed { var c: CrosswordCandidate; var row: Int; var col: Int; var across: Bool }

    struct Board {
        let side: Int
        var letters: [[Character?]]
        /// 1 = an across word uses this square, 2 = a down word does.
        var dirs: [[UInt8]]
        var placed: [Placed] = []
        var filled = 0
        /// Where each letter is on the grid, in the order it was put down.
        var byLetter: [Character: [(Int, Int)]] = [:]

        init(side: Int) {
            self.side = side
            letters = Array(repeating: Array(repeating: nil, count: side), count: side)
            dirs = Array(repeating: Array(repeating: 0, count: side), count: side)
        }

        func at(_ r: Int, _ c: Int) -> Character? {
            guard r >= 0, c >= 0, r < side, c < side else { return nil }
            return letters[r][c]
        }

        /// Crossings if the word fits here, or nil. Free-form rules: inside the grid, crossings match exactly
        /// (accents included), no running on into another word, and no new square touching a word side by side.
        func fit(_ word: [Character], _ r: Int, _ c: Int, across: Bool) -> Int? {
            let (dr, dc) = across ? (0, 1) : (1, 0)
            let n = word.count
            guard r >= 0, c >= 0, r + dr * (n - 1) < side, c + dc * (n - 1) < side else { return nil }
            if at(r - dr, c - dc) != nil || at(r + dr * n, c + dc * n) != nil { return nil }
            let bit: UInt8 = across ? 1 : 2
            var crossings = 0
            for i in 0..<n {
                let rr = r + dr * i, cc = c + dc * i
                if let l = letters[rr][cc] {
                    guard l == word[i], dirs[rr][cc] & bit == 0 else { return nil }
                    crossings += 1
                } else if at(rr + dc, cc + dr) != nil || at(rr - dc, cc - dr) != nil {
                    return nil
                }
            }
            return crossings
        }

        mutating func place(_ cand: CrosswordCandidate, _ r: Int, _ c: Int, across: Bool) {
            let (dr, dc) = across ? (0, 1) : (1, 0)
            for (i, l) in cand.answer.enumerated() {
                let rr = r + dr * i, cc = c + dc * i
                if letters[rr][cc] == nil { filled += 1; byLetter[l, default: []].append((rr, cc)) }
                letters[rr][cc] = l
                dirs[rr][cc] |= across ? 1 : 2
            }
            placed.append(Placed(c: cand, row: r, col: c, across: across))
        }
    }

    static func build(_ order: [CrosswordCandidate], side: Int) -> Board {
        var board = Board(side: side)
        guard let firstIndex = order.firstIndex(where: { $0.answer.count >= 3 }) else { return board }
        let first = order[firstIndex]
        board.place(first, side / 2, (side - first.answer.count) / 2, across: true)
        var used: Set<Int> = [firstIndex]
        let words = order.map { Array($0.answer) }

        while true {
            // The word that crosses the most letters already down; ties go to the better-ranked word.
            var best: (crossings: Int, index: Int, r: Int, c: Int, across: Bool)?
            for (i, w) in words.enumerated() where !used.contains(i) {
                for (k, ch) in w.enumerated() {
                    for (r, c) in board.byLetter[ch] ?? [] {
                        for across in [true, false] {
                            let (sr, sc) = across ? (r, c - k) : (r - k, c)
                            guard let x = board.fit(w, sr, sc, across: across), x > 0, x < w.count else { continue }
                            if best == nil || x > best!.crossings { best = (x, i, sr, sc, across) }
                        }
                    }
                }
            }
            guard let b = best else { break }
            board.place(order[b.index], b.r, b.c, across: b.across)
            used.insert(b.index)
        }
        return board
    }

    static func number(_ placed: [Placed]) -> [CrosswordWord] {
        let starts = Set(placed.map { GridCell($0.row, $0.col) }).sorted { ($0.row, $0.col) < ($1.row, $1.col) }
        let numbers = Dictionary(uniqueKeysWithValues: starts.enumerated().map { ($0.element, $0.offset + 1) })
        return placed
            .map { CrosswordWord(cardId: $0.c.cardId, answer: $0.c.answer, clue: $0.c.clue, clueCa: $0.c.clueCa,
                                 row: $0.row, col: $0.col,
                                 across: $0.across, number: numbers[GridCell($0.row, $0.col)]!) }
            .sorted { ($0.number, $0.across ? 0 : 1) < ($1.number, $1.across ? 0 : 1) }
    }
}

// MARK: - Picking words and writing clues

public enum CrosswordWords {
    /// A word at this freshness or above counts as known well: its clue turns Catalan.
    public static let strongFreshness = 0.9

    /// Whether a card can go in a grid: a checked grid answer that fits, and a clue that doesn't give it away.
    /// Words spelled the same in English only appear with a Catalan clue.
    public static func fits(_ card: Card, side: Int = 13, catalan: Bool = false) -> Bool {
        guard let g = card.gridAnswer, g.count >= 3, g.count <= side else { return false }
        if catalan && card.clueCa != nil { return true }
        return card.sameAsEnglish != true
    }

    /// Word lengths for a multi-word answer, "(3,3)", or nil.
    static func lengths(_ card: Card) -> String? {
        let parts = phraseParts(card)
        return parts.count > 1 ? "(" + parts.map(String.init).joined(separator: ",") + ")" : nil
    }

    /// The English clue: the deck's meaning, with gender for nouns ("Water (f)") and word lengths
    /// for phrases ("Good morning (3,3)").
    public static func englishClue(_ card: Card) -> String {
        var text = card.english.trimmingCharacters(in: .whitespaces)
        if let f = text.first { text = f.uppercased() + text.dropFirst() }
        if let l = lengths(card) {
            text += " " + l
        } else if card.pos == "noun", let g = card.gender {
            text += " (\(g.rawValue))"
        }
        return text
    }

    /// The Catalan clue, with word lengths for phrases. Nil when the card has none.
    public static func catalanClue(_ card: Card) -> String? {
        guard let c = card.clueCa?.trimmingCharacters(in: .whitespaces), !c.isEmpty else { return nil }
        return lengths(card).map { c + " " + $0 } ?? c
    }

    /// Letter counts of each word in a multi-word answer.
    static func phraseParts(_ card: Card) -> [Int] {
        guard let g = card.gridAnswer else { return [] }
        let words = card.catalan.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "l·l", with: "ll")
            .split(whereSeparator: { $0 == " " })
            .map { $0.uppercased().filter { GridLetters.all.contains($0) }.count }
            .filter { $0 > 0 }
        // Drop leading words (an article) that aren't part of the grid answer.
        var parts = words
        while parts.reduce(0, +) > g.count, !parts.isEmpty { parts.removeFirst() }
        return parts.reduce(0, +) == g.count ? parts : []
    }

    /// Ranked for the generator: fading words first, then words met in the last few days, then strong ones.
    /// A strong word gets its Catalan clue; in Expert every word with one does. The same inputs always give
    /// the same order.
    public static func ranked(cards: [Card], items: [String: MemoryItem], scheduler: Scheduler, size: CrosswordSize,
                              at now: Date, expert: Bool = false, tuning: Tuning = .standard) -> [CrosswordCandidate] {
        var fading: [(Double, CrosswordCandidate)] = [], recent: [(Date, CrosswordCandidate)] = [], strong: [CrosswordCandidate] = []
        for card in cards {
            guard let item = items[card.id], item.isMet, let answer = card.gridAnswer else { continue }
            let r = scheduler.retrievability(item, at: now)
            let catalan = expert || r > strongFreshness
            guard fits(card, side: size.side, catalan: catalan) else { continue }
            let cand = CrosswordCandidate(cardId: card.id, answer: answer,
                                          clue: card.sameAsEnglish == true ? "" : englishClue(card),
                                          clueCa: catalan ? catalanClue(card) : nil)
            if r < tuning.freshBand { fading.append((r, cand)) }
            else if let first = item.firstSeenAt, now.timeIntervalSince(first) < 3 * 86_400 { recent.append((first, cand)) }
            else { strong.append(cand) }
        }
        return fading.sorted { ($0.0, $0.1.cardId) < ($1.0, $1.1.cardId) }.map(\.1)
            + recent.sorted { ($0.0, $0.1.cardId) > ($1.0, $1.1.cardId) }.map(\.1)
            + strong.sorted { $0.cardId < $1.cardId }
    }
}

enum GridLetters {
    static let all = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZÀÉÈÍÏÒÓÚÜÇ")
}
