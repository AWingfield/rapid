import Testing
import Foundation
import Engine
import ContentKit
@testable import Game

enum XW {
    static let all: [Card] = {
        let text = try! String(contentsOf: G.root.appendingPathComponent("Content/items.csv"), encoding: .utf8)
        return try! DeckValidator.build(csv: text).get()
    }()

    /// Every card up to a level, ranked the way the app does it with everything met and fresh.
    static func candidates(upTo level: Int, size: CrosswordSize) -> [CrosswordCandidate] {
        let cards = all.filter { $0.level <= level }
        let now = G.t0
        var items: [String: MemoryItem] = [:]
        for c in cards {
            var i = MemoryItem(cardId: c.id, now: now)
            i.state = .review; i.stability = 30; i.difficulty = 5; i.reps = 3
            i.lastReview = now.addingTimeInterval(-86_400); i.due = now.addingTimeInterval(20 * 86_400)
            i.firstSeenAt = now.addingTimeInterval(-10 * 86_400)
            items[c.id] = i
        }
        return CrosswordWords.ranked(cards: cards, items: items, scheduler: FSRSScheduler(), size: size, at: now)
    }

    /// Checks every free-form rule on a finished grid.
    static func checkRules(_ p: CrosswordPuzzle) {
        let side = p.side
        var grid: [GridCell: Character] = [:]
        var dirs: [GridCell: Set<Bool>] = [:]
        for w in p.words {
            #expect(w.cells.allSatisfy { $0.row >= 0 && $0.col >= 0 && $0.row < side && $0.col < side }, "\(w.answer) is off the grid")
            for (c, l) in zip(w.cells, w.letters) {
                if let old = grid[c] { #expect(old == l, "\(w.answer) clashes at \(c)") }
                grid[c] = l
                let fresh = dirs[c, default: []].insert(w.across).inserted
                #expect(fresh, "\(w.answer) runs along another word at \(c)")
            }
        }
        // Every run of 2+ letters in a line is exactly one word: nothing touches side by side or end to end.
        for across in [true, false] {
            for line in 0..<side {
                var run: [GridCell] = []
                func flush() {
                    if run.count >= 2 {
                        let match = p.words.contains { $0.across == across && $0.cells == run }
                        #expect(match, "stray run of \(run.count) letters at \(run[0]) \(across ? "across" : "down")")
                    }
                    run = []
                }
                for i in 0..<side {
                    let c = across ? GridCell(line, i) : GridCell(i, line)
                    if grid[c] != nil { run.append(c) } else { flush() }
                }
                flush()
            }
        }
        // Answers are never repeated, and every word crosses another.
        #expect(Set(p.words.map(\.answer)).count == p.words.count)
        for w in p.words {
            #expect(w.cells.contains { c in p.words.contains { $0.across != w.across && $0.contains(c) } }, "\(w.answer) crosses nothing")
        }
    }
}

@Suite struct CrosswordDeckTests {
    @Test func gridAnswersFollowTheRules() {
        let withAnswer = XW.all.filter { $0.gridAnswer != nil }
        #expect(withAnswer.count == 1_080)
        for c in withAnswer {
            #expect(GridAnswer.problem(c.gridAnswer!, catalan: c.catalan) == nil, "\(c.id)")
        }
        let byId = Dictionary(uniqueKeysWithValues: XW.all.map { ($0.id, $0) })
        #expect(byId["L03-18"]?.gridAnswer == "EURO")                  // l'euro: the article goes
        #expect(byId["L15-11"]?.gridAnswer == "SOU")
        #expect(XW.all.first { $0.catalan == "la pel·lícula" }?.gridAnswer == "PELLÍCULA")  // l·l is two Ls, accent kept
        #expect(XW.all.first { $0.catalan == "elles" }?.gridAnswer == "ELLES")    // not chopped to LES
        #expect(XW.all.first { $0.catalan == "Sí" }?.gridAnswer == nil)           // too short
    }

    @Test func sameAsEnglishNeverGetsAnEnglishClue() {
        let same = XW.all.filter { $0.sameAsEnglish == true }
        #expect(same.count == 26)
        #expect(same.contains { $0.gridAnswer == "TAXI" })
        #expect(same.allSatisfy { !CrosswordWords.fits($0) })
    }

    @Test func cluesShowGenderAndPhraseLengths() {
        let water = XW.all.first { $0.catalan == "l'aigua" }!
        #expect(CrosswordWords.englishClue(water) == "Water (f)")
        let morning = XW.all.first { $0.catalan == "Bon dia" }!
        #expect(CrosswordWords.englishClue(morning) == "Good morning (3,3)")
    }

    @Test func plainLettersMatchAccentedOnes() {
        #expect(CrosswordLetters.matches("E", "É"))
        #expect(CrosswordLetters.matches("C", "Ç"))
        #expect(CrosswordLetters.matches("Ç", "C"))
        #expect(!CrosswordLetters.matches("E", "A"))
    }
}

@Suite struct CrosswordGeneratorTests {
    @Test func sameSeedSameGrid() {
        let cands = XW.candidates(upTo: 8, size: .petit)
        let a = CrosswordGenerator.generate(candidates: cands, size: .petit, seed: "test-v1-a")
        let b = CrosswordGenerator.generate(candidates: cands, size: .petit, seed: "test-v1-a")
        let c = CrosswordGenerator.generate(candidates: cands, size: .petit, seed: "test-v1-b")
        #expect(a != nil)
        #expect(a == b)
        #expect(a != c)
    }

    @Test(arguments: [(3, CrosswordSize.mini, 7), (5, .petit, 10), (10, .mitja, 13), (25, .gran, 18), (57, .gran, 18)])
    func fillsEachSize(level: Int, size: CrosswordSize, atLeast: Int) {
        let cands = XW.candidates(upTo: level, size: size)
        var counts: [Int] = []
        for i in 0..<6 {
            guard let p = CrosswordGenerator.generate(candidates: cands, size: size, seed: "fill-\(level)-\(i)") else {
                Issue.record("no puzzle"); return
            }
            XW.checkRules(p)
            #expect(p.generatorVersion == CrosswordGenerator.version)
            counts.append(p.words.count)
        }
        #expect(counts.min()! >= atLeast, "\(size) at level \(level): \(counts)")
    }

    @Test func numbersGoInReadingOrder() {
        let p = CrosswordGenerator.generate(candidates: XW.candidates(upTo: 5, size: .petit), size: .petit, seed: "n")!
        let starts = p.words.map { ($0.number, $0.row, $0.col) }
        for (a, b) in zip(starts, starts.dropFirst()) where a.0 != b.0 {
            #expect((a.1, a.2) < (b.1, b.2))
        }
        #expect(p.words.first?.number == 1)
    }

    @Test func fadingWordsComeFirst() {
        let cards = XW.all.filter { $0.level <= 3 }
        let now = G.t0
        var items: [String: MemoryItem] = [:]
        for c in cards {
            var i = MemoryItem(cardId: c.id, now: now)
            i.state = .review; i.stability = 30; i.difficulty = 5; i.reps = 3
            i.lastReview = now.addingTimeInterval(-86_400); i.firstSeenAt = now.addingTimeInterval(-30 * 86_400)
            items[c.id] = i
        }
        let fading = cards.first { CrosswordWords.fits($0) && $0.level == 3 }!
        items[fading.id]!.lastReview = now.addingTimeInterval(-200 * 86_400)
        items[fading.id]!.stability = 2
        let ranked = CrosswordWords.ranked(cards: cards, items: items, scheduler: FSRSScheduler(), size: .mini, at: now)
        #expect(ranked.first?.cardId == fading.id)
        // Unmet cards never appear.
        items.removeValue(forKey: cards.first { CrosswordWords.fits($0) && $0.id != fading.id }!.id)
        let again = CrosswordWords.ranked(cards: cards, items: items, scheduler: FSRSScheduler(), size: .mini, at: now)
        #expect(again.count == ranked.count - 1)
    }
}

@Suite struct CrosswordPlayTests {
    static let now = G.t0
    /// A tiny hand-made puzzle: MÉS across, SET down from the S.
    static let puzzle = CrosswordPuzzle(generatorVersion: 1, seed: "hand", size: .mini, words: [
        CrosswordWord(cardId: "a", answer: "MÉS", clue: "More", row: 0, col: 0, across: true, number: 1),
        CrosswordWord(cardId: "b", answer: "SET", clue: "Seven", row: 0, col: 2, across: false, number: 2),
    ])

    @Test func typingPlainLettersStampsTheAccent() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        p.type("M", at: GridCell(0, 0), active: 0, now: Self.now)
        p.type("E", at: GridCell(0, 1), active: 0, now: Self.now)
        let done = p.type("S", at: GridCell(0, 2), active: 0, now: Self.now)
        #expect(done == [0])
        #expect(p.letter(at: GridCell(0, 1)) == "É")
        #expect(p.review(word: 0) == .good)
        #expect(p.isLocked(GridCell(0, 1)))
        let deleted = p.delete(at: GridCell(0, 1), now: Self.now)
        #expect(!deleted)
    }

    @Test func mostlyFromCrossingsDoesntCount() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        for (i, l) in "MES".enumerated() { p.type(l, at: GridCell(0, i), active: 0, now: Self.now) }
        // SET: the S came from MÉS; type E only, then T.
        p.type("E", at: GridCell(1, 2), active: 0, now: Self.now)   // typed while on the across word
        let done = p.type("T", at: GridCell(2, 2), active: 1, now: Self.now)
        #expect(done == [1])
        #expect(p.review(word: 1) == nil)   // 1 of 3 typed while on it
    }

    @Test func hintsCostCoinsAndChangeTheReview() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        var coins = 30
        _ = p.showLetter(word: 0, coins: &coins, now: Self.now)
        _ = p.showLetter(word: 0, coins: &coins, now: Self.now)
        #expect(coins == 30)                       // 2 free letters
        #expect(p.nextLetterCost == CrosswordPlay.letterCost)
        p.type("S", at: GridCell(0, 2), active: 0, now: Self.now)
        #expect(p.review(word: 0) == .hard)
        let shown = p.showWord(word: 1, coins: &coins, now: Self.now)
        #expect(shown == [1])
        #expect(coins == 10)
        #expect(p.review(word: 1) == .miss)
        #expect(p.isFinished)
        #expect(p.wordsEarned == 1)
        #expect(p.finishCoins == 1)              // hints used, so not doubled
        let again = p.showWord(word: 1, coins: &coins, now: Self.now)
        #expect(again == nil)
    }

    @Test func checkMarksWrongLettersAndMakesItHard() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        p.type("M", at: GridCell(0, 0), active: 0, now: Self.now)
        p.type("A", at: GridCell(0, 1), active: 0, now: Self.now)
        let bad = p.check(word: 0, now: Self.now)
        #expect(bad == 1)
        #expect(p.isWrong(GridCell(0, 1)))
        p.type("E", at: GridCell(0, 1), active: 0, now: Self.now)
        #expect(!p.isWrong(GridCell(0, 1)))
        p.type("S", at: GridCell(0, 2), active: 0, now: Self.now)
        #expect(p.review(word: 0) == .hard)
    }

    @Test func noHintsDoublesTheCoins() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        for (i, l) in "MES".enumerated() { p.type(l, at: GridCell(0, i), active: 0, now: Self.now) }
        p.type("E", at: GridCell(1, 2), active: 1, now: Self.now)
        p.type("T", at: GridCell(2, 2), active: 1, now: Self.now)
        #expect(p.isFinished)
        #expect(p.finishCoins == 4)
    }

    @Test func theClockSetsAPaceAndAPaysForSpeed() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        #expect(p.timed)
        // Two words of 3 letters: 2 × (10 + 6) = 32 s, rounded up to 45.
        #expect(p.targetSeconds == 45)
        #expect(CrosswordPace.llampecSeconds(target: 45) == 27)
        p.addPlayed(20)
        for (i, l) in "MES".enumerated() { p.type(l, at: GridCell(0, i), active: 0, now: Self.now) }
        p.type("E", at: GridCell(1, 2), active: 1, now: Self.now)
        p.type("T", at: GridCell(2, 2), active: 1, now: Self.now)
        #expect(p.isFinished)
        #expect(p.pace == .llampec)
        #expect(p.speedCoins == 2 * CrosswordPace.llampecCoinsPerWord)
        p.addPlayed(20)                               // 40 s: under the target, over Llampec
        #expect(p.pace == .rapid)
        #expect(p.speedCoins == 2 * CrosswordPace.rapidCoinsPerWord)
        p.addPlayed(10)                               // 50 s: over
        #expect(p.pace == .steady)
        #expect(p.speedCoins == 0)
    }

    @Test func shownWordsEarnNoSpeedBonus() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        var coins = 100
        _ = p.showWord(word: 0, coins: &coins, now: Self.now)
        _ = p.showWord(word: 1, coins: &coins, now: Self.now)
        #expect(p.isFinished)
        #expect(p.pace == .llampec)
        #expect(p.speedCoins == 0)
    }

    @Test func catalanCluesAndExpertGetMoreTime() {
        let w = CrosswordWord(cardId: "a", answer: "CASA", clue: "House", row: 0, col: 0, across: true, number: 1)
        var ca = w
        ca.clueCa = "On vius"
        #expect(CrosswordPace.target(words: [w], expert: false) == 30)    // 18 s
        #expect(CrosswordPace.target(words: [ca], expert: false) == 30)   // 23.4 s
        #expect(CrosswordPace.target(words: Array(repeating: ca, count: 10), expert: true) == 285) // 280.8 s
        #expect(CrosswordPace.clock(125) == "2:05")
    }

    @Test func oldSavesHaveNoClock() throws {
        let p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(p)) as! [String: Any]
        json.removeValue(forKey: "playedSeconds")
        var old = try JSONDecoder().decode(CrosswordPlay.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(!old.timed)
        old.addPlayed(30)
        #expect(old.seconds == 0)
        #expect(old.pace == .steady)
    }

    @Test func roundTripsThroughJSON() throws {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        p.type("M", at: GridCell(0, 0), active: 0, now: Self.now)
        let back = try JSONDecoder().decode(CrosswordPlay.self, from: JSONEncoder().encode(p))
        #expect(back == p)
    }
}

@Suite struct CrosswordRewardTests {
    @Test func aFinishedCrosswordPunchesItsCardAndPays() {
        var s = RoundStats()
        s.crosswordFinished = true; s.crosswordWords = 9; s.crosswordCoins = 18
        var life = Lifetime(), ms: [Track: Milestone] = [:], goals: [DailyGoal] = []
        let ctx = RewardContext(now: G.t0, calendar: G.utc, topStrengthCount: 0, levelsClearedCount: 3, crosswordOpen: true)
        let r = Ledger.settle(s, context: ctx, lifetime: &life, milestones: &ms, goals: &goals, owned: [])
        #expect(r.punches.contains(Punch(track: .crosswords, hole: 1)))
        #expect(r.roundCoins == 18)
        #expect(ms[.crosswords]?.count == 1)
    }

    @Test func crosswordGoalOnlyOnceOpen() {
        for d in 1...60 {
            let day = String(format: "2027-01-%02d", d % 28 + 1) + "-\(d)"
            #expect(!DailyGoals.goals(for: day).contains { $0.goalId == GoalKind.crossword10.rawValue })
        }
        let some = (1...60).contains { d in DailyGoals.goals(for: "x\(d)", crosswordOpen: true).contains { $0.goalId == "crossword10" } }
        #expect(some)
    }
}

@Suite struct CrosswordCatalanTests {
    static let now = G.t0

    /// Every card up to a level met, at the given freshness (by stability).
    static func items(upTo level: Int, stability: Double) -> [String: MemoryItem] {
        var out: [String: MemoryItem] = [:]
        for c in XW.all where c.level <= level {
            var i = MemoryItem(cardId: c.id, now: now)
            i.state = .review; i.stability = stability; i.difficulty = 5; i.reps = 3
            i.lastReview = now.addingTimeInterval(-2 * 86_400); i.firstSeenAt = now.addingTimeInterval(-30 * 86_400)
            out[c.id] = i
        }
        return out
    }

    @Test func deckHasCheckedCatalanClues() {
        let with = XW.all.filter { $0.clueCa != nil }
        #expect(with.count == 1_069)
        #expect(with.allSatisfy { $0.gridAnswer != nil })
        let water = XW.all.first { $0.catalan == "l'aigua" }!
        #expect(CrosswordWords.catalanClue(water) != nil)
    }

    @Test func strongWordsGetCatalanCluesWeakOnesEnglish() {
        let cards = XW.all.filter { $0.level <= 6 }
        let strong = CrosswordWords.ranked(cards: cards, items: Self.items(upTo: 6, stability: 300), scheduler: FSRSScheduler(),
                                           size: .petit, at: Self.now)
        #expect(strong.allSatisfy { c in c.clueCa != nil || XW.all.first { $0.id == c.cardId }?.clueCa == nil })
        let weak = CrosswordWords.ranked(cards: cards, items: Self.items(upTo: 6, stability: 0.5), scheduler: FSRSScheduler(),
                                         size: .petit, at: Self.now)
        #expect(weak.allSatisfy { $0.clueCa == nil })
        // Same-as-English words only come with a Catalan clue.
        #expect(!weak.contains { $0.clue.isEmpty })
    }

    @Test func expertGivesCatalanCluesEvenToWeakWordsAndAllowsSameAsEnglish() {
        let cards = XW.all.filter { $0.level <= 12 }
        let ranked = CrosswordWords.ranked(cards: cards, items: Self.items(upTo: 12, stability: 0.5), scheduler: FSRSScheduler(),
                                           size: .mitja, at: Self.now, expert: true)
        let byId = Dictionary(uniqueKeysWithValues: XW.all.map { ($0.id, $0) })
        #expect(ranked.allSatisfy { $0.clueCa != nil || byId[$0.cardId]?.clueCa == nil })
        let euro = ranked.first { $0.answer == "EURO" }
        #expect(euro?.clueCa != nil)
        #expect(euro?.clue == "")
    }

    static let puzzle = CrosswordPuzzle(generatorVersion: 1, seed: "hand", size: .mini, words: [
        CrosswordWord(cardId: "a", answer: "MÉS", clue: "More", clueCa: "El contrari de menys", row: 0, col: 0, across: true, number: 1),
        CrosswordWord(cardId: "b", answer: "SET", clue: "Seven", row: 0, col: 2, across: false, number: 2),
    ], expert: true)

    @Test func expertNeedsTheAccentAndPaysForIt() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        p.type("M", at: GridCell(0, 0), active: 0, now: Self.now)
        p.type("E", at: GridCell(0, 1), active: 0, now: Self.now)
        let notYet = p.type("S", at: GridCell(0, 2), active: 0, now: Self.now)
        #expect(notYet.isEmpty)                            // MES without the accent is wrong in Expert
        let done = p.cycleAccent(at: GridCell(0, 1), active: 0, now: Self.now)   // E → É
        #expect(done == [0])
        #expect(p.review(word: 0) == .good)
        p.type("E", at: GridCell(1, 2), active: 1, now: Self.now)
        p.type("T", at: GridCell(2, 2), active: 1, now: Self.now)
        #expect(p.isFinished)
        #expect(p.accentsEarned == 1)
        #expect(p.finishCoins == 2 * 2 + 1)
    }

    @Test func accentKeyCycles() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        p.type("E", at: GridCell(0, 1), active: 0, now: Self.now)
        p.cycleAccent(at: GridCell(0, 1), active: 0, now: Self.now)
        #expect(p.letter(at: GridCell(0, 1)) == "É")
        p.cycleAccent(at: GridCell(0, 1), active: 0, now: Self.now)
        #expect(p.letter(at: GridCell(0, 1)) == "È")
        p.cycleAccent(at: GridCell(0, 1), active: 0, now: Self.now)
        #expect(p.letter(at: GridCell(0, 1)) == "E")
    }

    @Test func showEnglishCostsCoinsButNotTheReview() {
        var p = CrosswordPlay(puzzle: Self.puzzle, now: Self.now)
        var coins = 12
        #expect(p.canShowEnglish(word: 0))
        #expect(!p.canShowEnglish(word: 1))               // English clue already
        let ok = p.showEnglish(word: 0, coins: &coins, now: Self.now)
        #expect(ok)
        #expect(coins == 2)
        p.type("M", at: GridCell(0, 0), active: 0, now: Self.now)
        p.type("É", at: GridCell(0, 1), active: 0, now: Self.now)
        p.type("S", at: GridCell(0, 2), active: 0, now: Self.now)
        #expect(p.review(word: 0) == .good)
    }
}
