import Foundation
import Engine

/// What solving one word says about how well the player knows it.
public enum CrosswordReview: String, Codable, Sendable {
    /// Typed at least half of it, no help: a good review.
    case good
    /// Needed a letter, or a check showed it wrong first: a hard review.
    case hard
    /// Shown with "Show word": a miss. It comes back in the next warm-up.
    case miss

    public var grade: Grade {
        switch self { case .good: .good; case .hard: .hard; case .miss: .again }
    }
}

/// One puzzle being solved. Saved as it goes, so closing the puzzle keeps it.
public struct CrosswordPlay: Codable, Hashable, Sendable {
    public struct WordState: Codable, Hashable, Sendable {
        public var solved = false
        public var shown = false
        public var letterHint = false
        public var checkedWrong = false
        /// Paid to see the English under a Catalan clue. Doesn't change the review.
        public var englishShown = false
        /// Letters the player typed into this word while it was the word they were on.
        public var typedOwn = 0
        /// The tower has heard about this word already.
        public var reported = false
        public var done: Bool { solved || shown }
    }

    public static let freeLettersPerPuzzle = 2
    public static let letterCost = 5
    public static let wordCost = 20
    public static let englishCost = 10

    public var puzzle: CrosswordPuzzle
    /// What's in each square, "" when empty. Row by row.
    public private(set) var typed: [[String]]
    /// Put there by a hint.
    public private(set) var given: [[Bool]]
    /// The word the player was on when they typed this letter, or -1.
    public private(set) var typedBy: [[Int]]
    /// Marked by a check, until the letter changes.
    public private(set) var wrong: [[Bool]]
    public private(set) var state: [WordState]
    public private(set) var freeLetters = CrosswordPlay.freeLettersPerPuzzle
    public private(set) var hintsUsed = 0
    public var startedAt: Date
    public var updatedAt: Date
    /// Seconds spent on this puzzle with it open on screen. The clock stops while it's closed.
    /// Nil for puzzles saved before the clock existed: they have no clock and no speed bonus.
    public private(set) var playedSeconds: Double?

    public init(puzzle: CrosswordPuzzle, now: Date) {
        self.puzzle = puzzle
        let n = puzzle.side
        typed = Array(repeating: Array(repeating: "", count: n), count: n)
        given = Array(repeating: Array(repeating: false, count: n), count: n)
        typedBy = Array(repeating: Array(repeating: -1, count: n), count: n)
        wrong = Array(repeating: Array(repeating: false, count: n), count: n)
        state = Array(repeating: WordState(), count: puzzle.words.count)
        startedAt = now
        updatedAt = now
        playedSeconds = 0
    }

    // MARK: Reading

    public var words: [CrosswordWord] { puzzle.words }
    public var expert: Bool { puzzle.expert }
    private func ok(_ typed: Character, _ answer: Character) -> Bool { CrosswordLetters.matches(typed, answer, expert: expert) }
    public func letter(at c: GridCell) -> String { typed[c.row][c.col] }
    public func isGiven(_ c: GridCell) -> Bool { given[c.row][c.col] }
    public func isWrong(_ c: GridCell) -> Bool { wrong[c.row][c.col] }
    public var solvedCount: Int { state.filter(\.solved).count }
    public var doneCount: Int { state.filter(\.done).count }
    public var isFinished: Bool { state.allSatisfy(\.done) }

    /// A square that can't change any more: a hint put it there, or a finished word runs through it.
    public func isLocked(_ c: GridCell) -> Bool {
        given[c.row][c.col] || puzzle.words(at: c).contains { state[$0].done }
    }

    // MARK: Typing

    /// Type a letter into a square while on word `active`. Returns the words this finished.
    @discardableResult
    public mutating func type(_ letter: Character, at c: GridCell, active: Int, now: Date) -> [Int] {
        guard !isLocked(c), puzzle.solution[c] != nil else { return [] }
        // Normal mode stores plain letters (accents drop in when the word is right). Expert keeps what was typed.
        typed[c.row][c.col] = expert ? String(letter).uppercased() : String(CrosswordLetters.plain(letter))
        typedBy[c.row][c.col] = active
        wrong[c.row][c.col] = false
        updatedAt = now
        return settle(around: [c])
    }

    /// Clear a square. Returns false if it was locked or already empty.
    @discardableResult
    public mutating func delete(at c: GridCell, now: Date) -> Bool {
        guard !isLocked(c), !typed[c.row][c.col].isEmpty else { return false }
        typed[c.row][c.col] = ""
        typedBy[c.row][c.col] = -1
        wrong[c.row][c.col] = false
        updatedAt = now
        return true
    }

    /// Expert: the accent key. Turns the letter in this square to its next accented form (E → É → È → E).
    @discardableResult
    public mutating func cycleAccent(at c: GridCell, active: Int, now: Date) -> [Int] {
        guard expert, !isLocked(c), let ch = typed[c.row][c.col].first, let cycle = CrosswordLetters.accentCycle(ch),
              let i = cycle.firstIndex(of: ch) else { return [] }
        typed[c.row][c.col] = String(cycle[(i + 1) % cycle.count])
        typedBy[c.row][c.col] = active
        wrong[c.row][c.col] = false
        updatedAt = now
        return settle(around: [c])
    }

    // MARK: Hints

    /// Whether the English can be shown under this word's Catalan clue.
    public func canShowEnglish(word w: Int) -> Bool {
        words[w].inCatalan && !words[w].clue.isEmpty && !state[w].englishShown && !state[w].done
    }

    /// Show the English under a Catalan clue. Costs coins, doesn't change how the word counts.
    @discardableResult
    public mutating func showEnglish(word w: Int, coins: inout Int, now: Date) -> Bool {
        guard canShowEnglish(word: w), coins >= Self.englishCost else { return false }
        coins -= Self.englishCost
        state[w].englishShown = true
        hintsUsed += 1
        updatedAt = now
        return true
    }

    /// Free: marks the wrong letters in a word. Returns how many are wrong.
    @discardableResult
    public mutating func check(word w: Int, now: Date) -> Int {
        var bad = 0
        for (c, l) in zip(words[w].cells, words[w].letters) {
            let t = typed[c.row][c.col]
            if let ch = t.first, !ok(ch, l) { wrong[c.row][c.col] = true; bad += 1 }
        }
        if bad > 0 { state[w].checkedWrong = true }
        updatedAt = now
        return bad
    }

    /// The price of the next letter: 0 while free letters are left.
    public var nextLetterCost: Int { freeLetters > 0 ? 0 : Self.letterCost }

    /// Show the first missing or wrong letter of a word. Takes the cost from `coins`.
    /// Returns the square and any words it finished, or nil if it can't (no coins, nothing to show).
    public mutating func showLetter(word w: Int, coins: inout Int, now: Date) -> (cell: GridCell, finished: [Int])? {
        guard !state[w].done else { return nil }
        let word = words[w]
        guard let i = word.cells.indices.first(where: { i in
            let c = word.cells[i]
            guard !given[c.row][c.col], let t = typed[c.row][c.col].first else { return !given[c.row][c.col] }
            return !ok(t, word.letters[i])
        }) else { return nil }
        let cost = nextLetterCost
        guard coins >= cost else { return nil }
        coins -= cost
        if freeLetters > 0 { freeLetters -= 1 }
        let c = word.cells[i]
        typed[c.row][c.col] = String(word.letters[i])
        given[c.row][c.col] = true
        wrong[c.row][c.col] = false
        state[w].letterHint = true
        hintsUsed += 1
        updatedAt = now
        return (c, settle(around: [c]))
    }

    /// Show a whole word. Counts as a miss for that word.
    public mutating func showWord(word w: Int, coins: inout Int, now: Date) -> [Int]? {
        guard !state[w].done, coins >= Self.wordCost else { return nil }
        coins -= Self.wordCost
        for (c, l) in zip(words[w].cells, words[w].letters) {
            typed[c.row][c.col] = String(l)
            given[c.row][c.col] = true
            wrong[c.row][c.col] = false
        }
        state[w].shown = true
        hintsUsed += 1
        updatedAt = now
        return [w] + settle(around: words[w].cells)
    }

    // MARK: Finishing words

    /// Any word through these squares that is now all right gets its real spelling (accents drop in)
    /// and is marked solved. Stamping can finish crossing words too, so it keeps going.
    private mutating func settle(around cells: [GridCell]) -> [Int] {
        var finished: [Int] = []
        var queue = cells
        while let c = queue.popLast() {
            for w in puzzle.words(at: c) where !state[w].done && isRight(w) {
                let word = words[w]
                state[w].solved = true
                state[w].typedOwn = word.cells.filter { typedBy[$0.row][$0.col] == w && !given[$0.row][$0.col] }.count
                for (cell, l) in zip(word.cells, word.letters) where typed[cell.row][cell.col] != String(l) {
                    typed[cell.row][cell.col] = String(l)
                }
                finished.append(w)
                queue.append(contentsOf: word.cells)
            }
        }
        return finished
    }

    private func isRight(_ w: Int) -> Bool {
        zip(words[w].cells, words[w].letters).allSatisfy { c, l in
            typed[c.row][c.col].first.map { ok($0, l) } ?? false
        }
    }

    // MARK: What it's worth

    /// How a finished word counts for the tower, or nil if it doesn't count (filled in mostly by crossings).
    public func review(word w: Int) -> CrosswordReview? {
        let s = state[w]
        if s.shown { return .miss }
        guard s.solved else { return nil }
        if s.letterHint || s.checkedWrong { return .hard }
        return s.typedOwn * 2 >= words[w].length ? .good : nil
    }

    /// Words solved without being shown.
    public var wordsEarned: Int { state.filter { $0.solved && !$0.shown }.count }

    /// Expert: accented letters the player typed right in solved words, 1 coin each.
    public var accentsEarned: Int {
        guard expert else { return 0 }
        var cells: Set<GridCell> = []
        for (w, s) in state.enumerated() where s.solved && !s.shown {
            for (c, l) in zip(words[w].cells, words[w].letters) where CrosswordLetters.isAccented(l) && !given[c.row][c.col] {
                cells.insert(c)
            }
        }
        return cells.count
    }

    /// 1 coin per word solved (not shown), doubled with no hints at all, plus Expert's accent coins.
    public var finishCoins: Int { wordsEarned * (hintsUsed == 0 ? 2 : 1) + accentsEarned }

    public mutating func markReported(_ w: Int) { state[w].reported = true }

    // MARK: The clock

    /// This puzzle has a clock (puzzles saved before the clock don't).
    public var timed: Bool { playedSeconds != nil }
    public var seconds: Double { playedSeconds ?? 0 }

    /// Add time spent with the puzzle open. The app stops adding once it's finished.
    public mutating func addPlayed(_ s: Double) {
        guard let p = playedSeconds, s > 0 else { return }
        playedSeconds = p + s
    }

    /// The time to beat, in seconds.
    public var targetSeconds: Int { CrosswordPace.target(words: words, expert: expert) }

    /// How fast it went. Only meaningful once it's finished.
    /// A puzzle filled in only with Show word has no pace to speak of.
    public var pace: CrosswordPace {
        timed && wordsEarned > 0 ? CrosswordPace.pace(seconds: seconds, target: targetSeconds) : .steady
    }

    /// The speed bonus: coins per word solved (not shown), by pace.
    public var speedCoins: Int { wordsEarned * pace.coinsPerWord }
}

/// How fast a crossword was solved, and what speed pays. Every number to tune is here.
public enum CrosswordPace: String, Codable, Sendable {
    /// Under `llampecShare` of the target.
    case llampec
    /// Under the target.
    case rapid
    /// Over the target, or no clock.
    case steady

    /// Time per word: a base plus a bit per letter.
    public static let secondsPerWord = 10.0
    public static let secondsPerLetter = 2.0
    /// A Catalan clue takes longer to read.
    public static let catalanClueFactor = 1.3
    /// Expert: accents typed by hand.
    public static let expertFactor = 1.2
    /// Llampec: finish in this share of the target.
    public static let llampecShare = 0.6
    /// Bonus coins per word solved without being shown.
    public static let rapidCoinsPerWord = 1
    public static let llampecCoinsPerWord = 2

    public var coinsPerWord: Int {
        switch self { case .llampec: Self.llampecCoinsPerWord; case .rapid: Self.rapidCoinsPerWord; case .steady: 0 }
    }

    public var name: String {
        switch self { case .llampec: "Llampec"; case .rapid: "Ràpid"; case .steady: "" }
    }

    /// The target for a set of words, rounded up to the next 15 seconds.
    public static func target(words: [CrosswordWord], expert: Bool) -> Int {
        let raw = words.reduce(0.0) { sum, w in
            sum + (secondsPerWord + secondsPerLetter * Double(w.length)) * (w.inCatalan ? catalanClueFactor : 1)
        } * (expert ? expertFactor : 1)
        return max(15, Int((raw / 15).rounded(.up)) * 15)
    }

    /// Llampec's line, in seconds.
    public static func llampecSeconds(target: Int) -> Int { Int((Double(target) * llampecShare).rounded()) }

    public static func pace(seconds: Double, target: Int) -> CrosswordPace {
        if seconds <= Double(llampecSeconds(target: target)) { return .llampec }
        if seconds <= Double(target) { return .rapid }
        return .steady
    }

    /// "2:05"
    public static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds))
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
}
