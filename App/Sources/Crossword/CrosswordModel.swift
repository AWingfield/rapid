import Foundation
import Observation
import Engine
import Game

/// What a finished crossword hands to its summary.
struct CrosswordResult {
    let size: CrosswordSize
    /// El diari's day, if it was one.
    var daily: String? { puzzle.daily }
    let puzzle: CrosswordPuzzle
    /// Words solved without being shown.
    let solved: Int
    let total: Int
    /// Words that counted towards the tower: made stronger.
    let stronger: Int
    /// Words shown with "Show word": back in the next warm-up.
    let shown: [String]
    let hintsUsed: Int
    let coins: Int
    let doubled: Bool
    let minutes: Int
    var rewards: RoundRewards?
}

enum HomeSide: String { case torre, mots }

// MARK: - The app's side of the crossword

extension AppModel {
    var crosswordOpen: Bool { highestCleared >= CrosswordSize.opensAtLevel }
    var openCrosswordSizes: [CrosswordSize] { CrosswordSize.open(highestCleared: highestCleared) }
    static let expertLevel = 20
    var crosswordExpertOpen: Bool { highestCleared >= Self.expertLevel }
    /// New puzzles are Expert when the switch is on and it has opened.
    var expertNow: Bool { crosswordExpert && crosswordExpertOpen }

    /// The unfinished puzzle touched last, for "Carry on". Your own puzzles and El diari both count.
    var carryOnCrossword: CrosswordPlay? {
        (Array(crosswords.values) + Array(dailies.values)).filter { !$0.isFinished && $0.doneCount < $0.words.count }
            .max { $0.updatedAt < $1.updatedAt }
    }

    /// Open a puzzle from "Carry on", whichever kind it is.
    func carryOn(_ play: CrosswordPlay) {
        show(.crossword(CrosswordModel(app: self, play: play)))
    }

    // MARK: El diari

    var openDailyBands: [DailyBand] { DailyBand.open(highestCleared: highestCleared) }
    var diariOpen: Bool { !openDailyBands.isEmpty }
    /// Today, as the rack counts days. UI tests use a fixed day so screenshots stay the same.
    var today: String { launch.uiTesting ? "2026-12-11" : TowerSupport.day(Date(), calendar) }
    var diariDays: [String] { CrosswordDaily.days(through: today, calendar: calendar) }

    func daily(_ day: String, _ band: DailyBand) -> CrosswordPlay? { dailies[CrosswordDaily.key(day: day, band: band)] }

    func openDiari() {
        if !openDailyBands.contains(diariBand) { diariBand = openDailyBands.last ?? .one }
        show(.diari)
    }

    /// Open a day's puzzle: the saved one, or the shared grid with this player's clues.
    @discardableResult
    func openDaily(_ day: String, band: DailyBand) -> Bool {
        guard openDailyBands.contains(band), day <= today else { return false }
        if let play = daily(day, band) {
            show(.crossword(CrosswordModel(app: self, play: play)))
            return true
        }
        guard let shared = CrosswordDaily.puzzle(cards: deck.cards, day: day, band: band) else { return false }
        let now = Date()
        let strong = Set(shared.words.map(\.cardId).filter { id in
            items[id].map { $0.isMet && scheduler.retrievability($0, at: now) > CrosswordWords.strongFreshness } ?? false
        })
        let play = CrosswordPlay(puzzle: CrosswordDaily.personal(shared, strong: strong, expert: expertNow), now: now)
        saveCrossword(play)
        show(.crossword(CrosswordModel(app: self, play: play)))
        return true
    }

    func unfinishedCrossword(_ size: CrosswordSize) -> CrosswordPlay? {
        crosswords[size].flatMap { $0.isFinished ? nil : $0 }
    }

    /// Open the puzzle in progress for this size, or build a new one from the player's words.
    /// Returns false when there aren't enough words for a grid yet.
    @discardableResult
    func openCrossword(_ size: CrosswordSize, fresh: Bool = false) -> Bool {
        guard openCrosswordSizes.contains(size) else { return false }
        if !fresh, let play = unfinishedCrossword(size) {
            show(.crossword(CrosswordModel(app: self, play: play)))
            return true
        }
        let now = Date()
        let expert = expertNow
        let candidates = CrosswordWords.ranked(cards: deck.cards, items: items, scheduler: scheduler, size: size, at: now,
                                               expert: expert)
        let seed = "mine-v\(CrosswordGenerator.version)-\(size.rawValue)\(expert ? "-expert" : "")-\(crosswordSeed())"
        guard let puzzle = CrosswordGenerator.generate(candidates: candidates, size: size, seed: seed, expert: expert),
              puzzle.words.count >= 4 else { return false }
        let play = CrosswordPlay(puzzle: puzzle, now: now)
        saveCrossword(play)
        show(.crossword(CrosswordModel(app: self, play: play)))
        return true
    }

    private func crosswordSeed() -> String {
        if launch.uiTesting { return "test" }
        return String(UInt64(Date().timeIntervalSince1970 * 1000), radix: 36)
    }

    func saveCrossword(_ play: CrosswordPlay) {
        if let day = play.puzzle.daily {
            let key = CrosswordDaily.key(day: day, band: DailyBand(rawValue: play.puzzle.band ?? 1) ?? .one)
            dailies[key] = play
            try? store?.setGame(kind: "daily", id: key, value: play)
            try? store?.context.save()
            return
        }
        crosswords[play.puzzle.size] = play
        try? store?.setGame(kind: "crossword", id: play.puzzle.size.rawValue, value: play)
        try? store?.context.save()
    }

    /// A word was finished: tell the tower, at most once a day per word.
    /// Returns true when the word got stronger.
    @discardableResult
    func crosswordWordDone(cardId: String, review: CrosswordReview?) -> Bool {
        guard let review, let card = deck.byId[cardId], let item = items[cardId], item.isMet else { return false }
        let now = Date()
        let day = TowerSupport.day(now, calendar)
        guard crosswordReviewed[cardId] != day else { return false }
        crosswordReviewed[cardId] = day
        save(crosswordReviewed, id: "crosswordReviewed")
        let before = scheduler.retrievability(item, at: now)
        let next = scheduler.review(item, grade: review.grade, at: now, deckDifficulty: card.deckDifficulty)
        items[cardId] = next
        let log = ReviewLogEntry(itemId: cardId, at: now, roundId: UUID(), roundKind: .review, chosenAnswer: card.catalan,
                                 correct: review != .miss, responseMs: 0, timerMs: nil, distractorTier: nil,
                                 grade: review.grade, freshnessBefore: before)
        try? store?.upsert(next)
        try? store?.append(log)
        try? store?.context.save()
        return review != .miss
    }

    func crosswordSummaryDone(toTower: Bool, daily: Bool = false) {
        homeSide = toTower ? .torre : .mots
        show(daily && !toTower ? .diari : .home)
    }

    /// Closing a puzzle keeps it for later. A daily goes back to the rack.
    func closeCrossword(_ play: CrosswordPlay) {
        saveCrossword(play)
        show(play.puzzle.daily == nil ? .home : .diari)
    }

    func closeDiari() {
        homeSide = .mots
        show(.home)
    }

    /// Every word is in: pay out and show the summary.
    func finishCrossword(_ play: CrosswordPlay, stronger: Int) {
        saveCrossword(play)
        var stats = RoundStats()
        stats.crosswordFinished = true
        stats.dailyFinished = play.puzzle.daily != nil
        stats.crosswordWords = play.wordsEarned
        stats.crosswordCoins = play.finishCoins
        let rewards = settle(stats)
        let shown = play.words.indices.filter { play.state[$0].shown }.map { deck.byId[play.words[$0].cardId]?.catalan ?? play.words[$0].answer }
        let minutes = max(1, Int(play.updatedAt.timeIntervalSince(play.startedAt) / 60))
        let result = CrosswordResult(size: play.puzzle.size, puzzle: play.puzzle, solved: play.wordsEarned,
                                     total: play.words.count, stronger: stronger, shown: shown,
                                     hintsUsed: play.hintsUsed, coins: rewards.totalCoins,
                                     doubled: play.hintsUsed == 0, minutes: minutes, rewards: rewards)
        reminders.played()
        show(.crosswordDone(result))
    }
}

// MARK: - One puzzle on screen

@MainActor
@Observable
final class CrosswordModel {
    @ObservationIgnored unowned let app: AppModel
    private(set) var play: CrosswordPlay
    /// The word being typed into, and the square within it.
    private(set) var active = 0
    private(set) var pos = 0
    /// Squares whose accent just dropped in, for the stamp.
    private(set) var stamped: Set<GridCell> = []
    /// Bumps on each finished word, for sound and haptics.
    private(set) var solvedTick = 0
    private(set) var note: String?
    /// Words made stronger in this puzzle so far (this sitting and earlier ones).
    @ObservationIgnored private var stronger = 0

    init(app: AppModel, play: CrosswordPlay) {
        self.app = app
        self.play = play
        stronger = 0
        if let first = play.words.indices.first(where: { !play.state[$0].done }) {
            active = first
            pos = firstOpenSquare(in: first) ?? 0
        }
    }

    var size: CrosswordSize { play.puzzle.size }
    var word: CrosswordWord { play.words[active] }
    var cell: GridCell { word.cells[min(pos, word.length - 1)] }
    var coins: Int { app.profile.coins }

    func isInActiveWord(_ c: GridCell) -> Bool { word.contains(c) }
    func isWordDone(at c: GridCell) -> Bool { play.puzzle.words(at: c).contains { play.state[$0].done } }

    // MARK: Moving around

    /// Tap a square: pick it. Tap the same square again to switch between across and down.
    func select(_ c: GridCell) {
        let through = play.puzzle.words(at: c)
        guard !through.isEmpty else { return }
        note = nil
        if c == cell, through.count > 1, let other = through.first(where: { $0 != active }) {
            active = other
        } else if !through.contains(active) {
            active = through.first { play.words[$0].across == word.across } ?? through[0]
        }
        pos = word.index(of: c) ?? 0
    }

    func selectWord(_ w: Int) {
        guard play.words.indices.contains(w) else { return }
        note = nil
        active = w
        pos = firstOpenSquare(in: w) ?? 0
    }

    /// The next (or previous) clue in number order, skipping finished words where possible.
    func moveClue(by step: Int) {
        let n = play.words.count
        for k in 1...n {
            let w = ((active + step * k) % n + n) % n
            if !play.state[w].done || k == n { selectWord(w); return }
        }
    }

    private func firstOpenSquare(in w: Int) -> Int? {
        let ws = play.words[w]
        return ws.cells.indices.first { i in !play.isLocked(ws.cells[i]) && play.letter(at: ws.cells[i]).isEmpty }
            ?? ws.cells.indices.first { !play.isLocked(ws.cells[$0]) }
    }

    // MARK: Typing

    func type(_ letter: Character) {
        note = nil
        // Skip squares that can't change.
        if play.isLocked(cell), let next = nextUnlocked(after: pos) { pos = next }
        guard !play.isLocked(cell) else { advanceWord(); return }
        let finished = play.type(letter, at: cell, active: active, now: Date())
        handle(finished)
        if play.state[active].done {
            advanceWord()
        } else if let next = nextOpen(after: pos) {
            pos = next
        }
        save()
    }

    func delete() {
        note = nil
        if !play.isLocked(cell), !play.letter(at: cell).isEmpty {
            play.delete(at: cell, now: Date())
        } else if pos > 0 {
            pos -= 1
            if !play.isLocked(cell) { play.delete(at: cell, now: Date()) }
        }
        save()
    }

    private func nextUnlocked(after i: Int) -> Int? {
        (i..<word.length).first { !play.isLocked(word.cells[$0]) }
    }

    private func nextOpen(after i: Int) -> Int? {
        ((i + 1)..<max(i + 1, word.length)).first { !play.isLocked(word.cells[$0]) && play.letter(at: word.cells[$0]).isEmpty }
            ?? ((i + 1)..<max(i + 1, word.length)).first { !play.isLocked(word.cells[$0]) }
    }

    private func advanceWord() {
        guard !play.isFinished else { return }
        let n = play.words.count
        for k in 1...n {
            let w = (active + k) % n
            if !play.state[w].done { selectWord(w); return }
        }
    }

    // MARK: Hints

    var canShowLetter: Bool { !play.state[active].done && coins >= play.nextLetterCost }
    var canShowWord: Bool { !play.state[active].done && coins >= CrosswordPlay.wordCost }
    var canShowEnglish: Bool { play.canShowEnglish(word: active) && coins >= CrosswordPlay.englishCost }
    /// The puzzle has Catalan clues, so the English hint has a place.
    var hasCatalanClues: Bool { play.words.contains(where: \.inCatalan) }

    func showEnglish() {
        var c = app.profile.coins
        guard play.showEnglish(word: active, coins: &c, now: Date()) else { return }
        app.profile.coins = c
        app.saveProfile()
        save()
    }

    /// Expert's accent key: works on the square being typed in, or the one just typed.
    func accent() {
        note = nil
        var target = cell
        if play.letter(at: target).isEmpty || play.isLocked(target), pos > 0 { target = word.cells[pos - 1] }
        let finished = play.cycleAccent(at: target, active: active, now: Date())
        handle(finished)
        if play.state[active].done { advanceWord() }
        save()
    }

    /// Free: marks wrong letters red.
    func check() -> Int {
        let bad = play.check(word: active, now: Date())
        note = bad == 0 ? String(localized: "No wrong letters so far.") : nil
        save()
        return bad
    }

    func showLetter() {
        var c = app.profile.coins
        guard let r = play.showLetter(word: active, coins: &c, now: Date()) else { return }
        app.profile.coins = c
        app.saveProfile()
        pos = word.index(of: r.cell) ?? pos
        handle(r.finished)
        if play.state[active].done { advanceWord() }
        save()
    }

    func showWord() {
        var c = app.profile.coins
        let w = active
        guard let finished = play.showWord(word: w, coins: &c, now: Date()) else { return }
        app.profile.coins = c
        app.saveProfile()
        handle(finished)
        advanceWord()
        note = String(localized: "\(app.deck.byId[play.words[w].cardId]?.catalan ?? play.words[w].answer) is back in your next warm-up.")
        save()
    }

    // MARK: Finished words

    private func handle(_ finished: [Int]) {
        guard !finished.isEmpty else { return }
        var stampedNow: Set<GridCell> = []
        for w in finished {
            let ws = play.words[w]
            if play.state[w].solved { stampedNow.formUnion(ws.cells) }
            if app.crosswordWordDone(cardId: ws.cardId, review: play.review(word: w)) { stronger += 1 }
        }
        stamped = stampedNow
        if finished.contains(where: { play.state[$0].solved }) {
            solvedTick += 1
            Sound.shared.play(.right(combo: 1), enabled: app.profile.soundOn)
        }
        if play.isFinished {
            Sound.shared.play(.cleared, enabled: app.profile.soundOn)
            let p = play, s = stronger
            Task { @MainActor [app] in
                try? await Task.sleep(for: .milliseconds(900))
                app.finishCrossword(p, stronger: s)
            }
        }
    }

    private func save() { app.saveCrossword(play) }

    func close() { app.closeCrossword(play) }

    // MARK: Reading out

    func clueTitle(_ w: CrosswordWord) -> String {
        w.across ? String(localized: "\(w.number) across") : String(localized: "\(w.number) down")
    }

    /// What VoiceOver says for a square: its clue, and the letters so far.
    func spoken(_ c: GridCell) -> String {
        let ws = play.puzzle.words(at: c).map { play.words[$0] }
        let clue = ws.map { "\(clueTitle($0)), \($0.shownClue), \($0.length) letters" }.joined(separator: "; ")
        let so = ws.first.map { w in w.cells.map { play.letter(at: $0).isEmpty ? "blank" : play.letter(at: $0) }.joined(separator: " ") } ?? ""
        return "\(clue). \(so)"
    }
}
