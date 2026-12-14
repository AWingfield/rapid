import Testing
import Foundation
import Engine
@testable import Game

@Suite struct FornadaTests {
    static var byCatalan: [String: Card] { Dictionary(XW.all.map { ($0.catalan, $0) }) { a, _ in a } }

    @Test func unitsDropTheArticleKeepAccentsAndJoinLL() {
        let c = Self.byCatalan
        #expect(Fornada.units(c["el cafè"]!) == ["c", "a", "f", "è"])
        #expect(Fornada.units(c["la pel·lícula"]!) == ["p", "e", "l·l", "í", "c", "u", "l", "a"])
        #expect(Fornada.units(c["gràcies"] ?? c["Gràcies"]!) == ["g", "r", "à", "c", "i", "e", "s"])
        // Phrases and very short words stay with the cards.
        #expect(XW.all.first { $0.catalan == "Em pots ajudar?" }.flatMap(Fornada.units) == nil)
        let spellable = XW.all.filter { Fornada.units($0) != nil }
        #expect(spellable.count > 800)
        #expect(spellable.filter { Fornada.hasAccent(Fornada.units($0)!) }.count > 100)
    }

    @Test func decoysBringAccentTwinsFirst() {
        var rng = SeededRandom(seed: 7)
        let cafe = Fornada.decoys(["c", "a", "f", "è"], highestCleared: 10, rng: &rng)
        #expect(cafe.contains("e") && cafe.contains("é"))
        #expect(!cafe.contains("è") && cafe.count == 2)
        let dona = Fornada.decoys(["d", "o", "n", "a"], highestCleared: 10, rng: &rng)
        #expect(dona.count == 2 && dona.contains { Fornada.accented.contains(Character($0)) })
        #expect(Fornada.decoys(["d", "o", "n", "a"], highestCleared: 30, rng: &rng).count == 3)
    }

    static func batch(seed: String = "t") -> FornadaBatch {
        let cards = XW.all.filter { $0.level <= 12 }
        var items: [String: MemoryItem] = [:]
        for c in cards { items[c.id] = FornadaTests.item(c.id, r: 0.85) }
        return Fornada.batch(cards: cards, items: items, scheduler: FSRSScheduler(), spelledOn: [:], highestCleared: 12,
                             at: G.t0, seed: seed)!
    }

    /// A reviewed item whose freshness is about `r` at G.t0.
    static func item(_ id: String, r: Double) -> MemoryItem {
        var i = MemoryItem(cardId: id, now: G.t0)
        let days = 10 * (pow(r, -2) - 1) * 81 / 19
        i.state = .review; i.stability = 10; i.difficulty = 5; i.reps = 3
        i.lastReview = G.t0.addingTimeInterval(-days * 86_400); i.firstSeenAt = i.lastReview
        i.due = i.lastReview!.addingTimeInterval(10 * 86_400)
        return i
    }

    @Test func aBatchHasEightWordsMostlyAccentsAndOneEspecial() {
        let b = Self.batch()
        #expect(b.words.count == 8)
        #expect(b.words.filter(\.hasAccent).count == 5)
        #expect(b.words.filter(\.especial).count == 1)
        #expect(Self.batch() == Self.batch(), "Same seed, same batch")
        for w in b.words {
            #expect(w.units.allSatisfy { w.tiles.contains($0) })
            #expect(w.tiles.count > w.units.count)
        }
    }

    @Test func spelledLongAgoComesFirst() {
        let cards = XW.all.filter { $0.level <= 12 }
        var items: [String: MemoryItem] = [:]
        for c in cards { items[c.id] = Self.item(c.id, r: 0.85) }
        let first = Self.batch()
        let spelled = Dictionary(uniqueKeysWithValues: first.words.map { ($0.cardId, "2026-12-13") })
        let next = Fornada.batch(cards: cards, items: items, scheduler: FSRSScheduler(), spelledOn: spelled,
                                 highestCleared: 12, at: G.t0, seed: "t")!
        #expect(Set(next.words.map(\.cardId)).isDisjoint(with: spelled.keys))
    }

    static func fill(_ b: inout FornadaBatch, right: Bool) {
        let w = b.word!
        var used: Set<Int> = []
        for (i, u) in w.units.enumerated() {
            let want = right || i > 0 ? u : "#"
            let t = w.tiles.indices.first { !used.contains($0) && w.tiles[$0] == want && !b.isUsed($0) }
                ?? w.tiles.indices.first { !used.contains($0) && !b.isUsed($0) && w.tiles[$0] != u }!
            used.insert(t)
            b.place(t, now: G.t0)
        }
    }

    @Test func cleanWordBakesGoldenAndHeatsTheOven() {
        var b = Self.batch()
        Self.fill(&b, right: true)
        let r = b.bake(now: G.t0.addingTimeInterval(1))
        if case .baked(let loaf, let coins, let review, let fast) = r {
            #expect(loaf.clean && review == .good && fast)
            #expect(coins >= 3)
        } else { Issue.record("expected a bake, got \(String(describing: r))") }
        #expect(b.heat == 1 && b.index == 1)
    }

    @Test func wrongLettersPopOutAndThreeFailsBurn() {
        var b = Self.batch()
        Self.fill(&b, right: false)
        guard case .wrong(let slots) = b.bake(now: G.t0) else { Issue.record("expected wrong"); return }
        #expect(slots == [0] && b.slots[0] == nil && b.slots[1] != nil)
        // Can't bake until it's full again.
        #expect(b.bake(now: G.t0) == nil)
        let w = b.word!
        let wrongTile = w.tiles.indices.first { !b.isUsed($0) && w.tiles[$0] != w.units[0] }!
        b.place(wrongTile, now: G.t0)
        #expect(b.bake(now: G.t0) == .wrong(slots: [0]))
        b.place(wrongTile, now: G.t0)
        #expect(b.bake(now: G.t0) == .burnt(review: .miss))
        #expect(b.results == [.burnt] && b.coins == 0)
    }

    @Test func secondBakeIsPaleAndHard() {
        var b = Self.batch()
        Self.fill(&b, right: false)
        _ = b.bake(now: G.t0)
        let w = b.word!
        let t = w.tiles.indices.first { !b.isUsed($0) && w.tiles[$0] == w.units[0] }!
        b.place(t, now: G.t0)
        guard case .baked(let loaf, let coins, let review, _) = b.bake(now: G.t0) else { Issue.record("expected bake"); return }
        #expect(loaf == .pale && coins == 1 && review == .hard)
    }

    @Test func aPerfectBatchBakesAnEnsaimada() {
        var b = Self.batch()
        while !b.isFinished { Self.fill(&b, right: true); _ = b.bake(now: G.t0) }
        #expect(b.perfect && b.results.contains(.ensaimada) && b.cleanCount == 8)
        #expect(b.heat == 3)
    }

    @Test func roundTripsThroughJSON() throws {
        var b = Self.batch()
        Self.fill(&b, right: true)
        let back = try JSONDecoder().decode(FornadaBatch.self, from: JSONEncoder().encode(b))
        #expect(back == b)
    }

    @Test func aFinishedBatchPunchesItsCardAndTheGoalCountsWords() {
        var s = RoundStats()
        s.fornadaFinished = true; s.fornadaWords = 8; s.fornadaCoins = 21
        var life = Lifetime(), ms: [Track: Milestone] = [:]
        var goals = [DailyGoal(date: TowerSupport.day(G.t0, G.utc), goalId: "spell8", target: 8)]
        var ctx = RewardContext(now: G.t0, calendar: G.utc, topStrengthCount: 0, levelsClearedCount: 4)
        ctx.fornOpen = true
        let r = Ledger.settle(s, context: ctx, lifetime: &life, milestones: &ms, goals: &goals, owned: [])
        #expect(r.punches.contains(Punch(track: .jocs, hole: 1)))
        #expect(r.goalsDone.contains(.spell8))
        #expect(r.roundCoins == 21)
    }

    @Test func shopGoalsOnlyOnceOpenAndOneAlwaysComesUp() {
        let days = (1...60).map { "2027-03-\($0)" }
        #expect(!days.contains { DailyGoals.goals(for: $0).contains { $0.kind == .spell8 || $0.kind == .crossword10 } })
        #expect(days.allSatisfy { DailyGoals.goals(for: $0, crosswordOpen: true, fornOpen: true)
            .contains { $0.kind == .spell8 || $0.kind == .crossword10 } })
        #expect(days.contains { DailyGoals.goals(for: $0, fornOpen: true).contains { $0.kind == .spell8 } })
    }
}
