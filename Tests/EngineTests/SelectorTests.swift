import Testing
import Foundation
@testable import Engine

@Suite struct SelectorTests {
    let now = Fixture.t0
    let scheduler = FSRSScheduler()

    func session(_ kind: RoundKind, level: Int, items: [String: MemoryItem], deck: Deck = Fixture.deck,
                 cleared: Set<Int> = [], recent: [Bool] = [], pace: Pace = .normal, onlyLevel: Int? = nil,
                 tuning: Tuning = .standard, seed: UInt64 = 1) -> RoundSession {
        RoundSession(setup: RoundSetup(kind: kind, level: level, onlyLevel: onlyLevel, pace: pace, recentAnswers: recent,
                                       clearedLevels: cleared, seed: seed),
                     deck: deck, items: items, clock: FixedClock(now), calendar: Fixture.utc, tuning: tuning)
    }

    /// Play a round to the end. `answer` decides right or wrong per card.
    @discardableResult
    func play(_ s: inout RoundSession, limit: Int = 500, answer: (PlannedCard) -> Bool = { _ in true }) -> [PlannedCard] {
        var out: [PlannedCard] = []
        var t = now
        while out.count < limit, let p = s.next(at: t) {
            out.append(p)
            let right = answer(p)
            let wrongPick = p.options.options.first { $0 != p.card.catalan }!
            _ = s.record(p, chosen: right ? p.card.catalan : wrongPick, responseMs: 1500, timerMs: 3000, at: t)
            t = t.addingTimeInterval(5)
        }
        return out
    }

    func items(_ ids: [String], stability: Double, daysAgo: Double) -> [String: MemoryItem] {
        Dictionary(uniqueKeysWithValues: ids.map { ($0, Fixture.reviewed($0, stability: stability, daysAgo: daysAgo)) })
    }

    func ids(level: Int) -> [String] { Fixture.deck.cards(level: level).map(\.id) }

    // MARK: Situation packs and verb forms

    @Test func extrasJoinAWarmUpWithoutMakingItLonger() {
        var its: [String: MemoryItem] = [:]
        for l in 1...5 { for c in Fixture.deck.cards(level: l) { its[c.id] = Fixture.reviewed(c.id, stability: 30, daysAgo: 1) } }
        let cafe = Fixture.deck.extras.filter { $0.situation == "cafe" }.map(\.id)
        var s = RoundSession(setup: RoundSetup(kind: .warmUp, level: 6, clearedLevels: Set(1...5), seed: 1, extraNew: cafe),
                             deck: Fixture.deck, items: its, clock: FixedClock(now), calendar: Fixture.utc)
        let cards = play(&s)
        let firsts = cards.filter(\.isFirstSight)
        #expect(firsts.filter { $0.card.situation == "cafe" }.count == 2)
        #expect(firsts.filter { !$0.card.isExtra }.count == 6, "the level still meets its six words")
        #expect(cards.count <= 20)
        #expect(firsts.first?.card.isExtra == false)
    }

    @Test func practiceRoundStaysInItsGroup() {
        var its: [String: MemoryItem] = [:]
        let food = Fixture.deck.cards.filter { $0.theme == "food" }
        for c in food.prefix(10) { its[c.id] = Fixture.reviewed(c.id, stability: 3, daysAgo: 2) }
        for c in Fixture.deck.cards(level: 1) { its[c.id] = Fixture.reviewed(c.id, stability: 1, daysAgo: 5) }
        let focus = food.map(\.id)
        var s = RoundSession(setup: RoundSetup(kind: .review, level: 5, seed: 1, focus: focus),
                             deck: Fixture.deck, items: its, clock: FixedClock(now), calendar: Fixture.utc)
        let cards = play(&s)
        #expect(!cards.isEmpty)
        #expect(cards.allSatisfy { focus.contains($0.card.id) })
        #expect(cards.contains { $0.isFirstSight }, "unmet words in the group are met")
    }

    // MARK: First round

    @Test func firstRoundStartsOnHolaAndNeverShowsTwoNewInARow() {
        var s = session(.warmUp, level: 1, items: [:], deck: Fixture.sample)
        let cards = play(&s)
        #expect(cards.first?.card.catalan == "Hola")
        #expect(cards.first?.isFirstSight == true)
        for (a, b) in zip(cards, cards.dropFirst()) {
            #expect(!(a.isFirstSight && b.isFirstSight), "two new in a row at \(b.position)")
        }
        // A warm-up is short (at most 18 cards, 6 new words); the rest of the level's words come next time.
        #expect(cards.count <= 20)  // 18, plus a retry still owed at the end
        let firstSights = cards.filter(\.isFirstSight).map(\.card.order)
        #expect(firstSights.count == 6)
        // New cards enter in level order.
        #expect(firstSights == Array(1...firstSights.count))
    }

    @Test func firstSightIsFollowedUpTwoOrThreeCardsLater() {
        var s = session(.warmUp, level: 1, items: [:], deck: Fixture.sample)
        let cards = play(&s, limit: 40)
        // From card 4 on there is enough in play to fill the gap. Before that, a brand new
        // player has nothing else to see, so the follow-up comes as soon as it can.
        for p in cards where p.isFirstSight && p.position >= 4 {
            let next = cards.first { $0.position > p.position && $0.card.id == p.card.id }
            #expect(next.map { $0.position - p.position }.map { (2...3).contains($0) } ?? true,
                    "\(p.card.id) came back after \(next.map { $0.position - p.position } ?? -1)")
        }
    }

    @Test func learningPoolCapsNewCards() {
        // Never answer right: the pool fills and stays full.
        var s = session(.warmUp, level: 1, items: [:], deck: Fixture.sample, pace: .chill)
        let cards = play(&s, limit: 60) { _ in false }
        #expect(cards.filter(\.isFirstSight).count <= Pace.chill.learningPool)
    }

    @Test func accuracyGatePausesNewCards() {
        var s = session(.warmUp, level: 1, items: [:], deck: Fixture.sample, recent: Array(repeating: false, count: 20))
        let cards = play(&s, limit: 30)
        #expect(cards.filter(\.isFirstSight).isEmpty)
    }

    // MARK: Review rounds

    @Test func lowestFreshnessFirst() {
        var its: [String: MemoryItem] = [:]
        for (n, id) in ids(level: 1).enumerated() {
            its[id] = Fixture.reviewed(id, stability: 5, daysAgo: Double(5 + n), due: now.addingTimeInterval(-60))
        }
        var s = session(.review, level: 1, items: its)
        let cards = play(&s, limit: 10)
        let fresh = cards.map { scheduler.retrievability(its[$0.card.id]!, at: now) }
        #expect(fresh == fresh.sorted())
    }

    @Test func atMostTenLongOverdueInOneRound() {
        var its = items(ids(level: 1) + ids(level: 2), stability: 3, daysAgo: 60)  // due about 57 days ago
        for id in ids(level: 3) { its[id] = Fixture.reviewed(id, stability: 30, daysAgo: 31) }
        var s = session(.review, level: 3, items: its)
        let cards = play(&s)
        let line = now.addingTimeInterval(-Fixture.days(30))
        #expect(cards.filter { its[$0.card.id]!.due < line }.count <= 10)
        #expect(cards.count >= 20)
    }

    @Test func missedCardReturnsThreeToFiveLater() {
        for seed in UInt64(1)...20 {
            let its = items(ids(level: 1) + ids(level: 2), stability: 3, daysAgo: 4)
            var s = session(.review, level: 2, items: its, seed: seed)
            var missed: PlannedCard?
            let cards = play(&s, limit: 15) { p in
                if missed == nil { missed = p; return false }
                return true
            }
            let back = cards.first { $0.position > missed!.position && $0.card.id == missed!.card.id }!
            #expect((3...5).contains(back.position - missed!.position))
            #expect(back.isRetry)
        }
    }

    @Test func leechAppearsAtMostOnceADay() {
        var its = items(ids(level: 1), stability: 3, daysAgo: 4)
        let leechId = ids(level: 1)[0]
        its[leechId]!.missCount = 6
        its[leechId]!.lastAskedAt = now.addingTimeInterval(-3600)  // earlier today
        var s = session(.review, level: 1, items: its)
        #expect(!play(&s).contains { $0.card.id == leechId })

        its[leechId]!.lastAskedAt = now.addingTimeInterval(-Fixture.days(1))
        var s2 = session(.review, level: 1, items: its)
        let leech = play(&s2).first { $0.card.id == leechId }
        #expect(leech?.showHintAndHook == true)
    }

    // MARK: Speed runs

    @Test func speedRunHoldsTwentyPlusTenAndNothingUnder60() {
        var its: [String: MemoryItem] = [:]
        // Levels 1 to 4 at mixed freshness; level 5 just learned.
        for level in 1...4 {
            for (n, id) in ids(level: level).enumerated() {
                its[id] = Fixture.reviewed(id, stability: 10, daysAgo: Double(n % 10) * 6)  // 100% down to ~45%
            }
        }
        for id in ids(level: 5) { its[id] = Fixture.reviewed(id, stability: 1, daysAgo: 0.01) }
        var s = session(.speedRun, level: 5, items: its, cleared: Set(1...4))
        let cards = play(&s)
        #expect(cards.count == 30)
        #expect(Set(cards.map(\.card.id)).isSuperset(of: ids(level: 5)))
        #expect(cards.filter { $0.card.level == 5 }.count == 20)
        for p in cards { #expect(scheduler.retrievability(its[p.card.id]!, at: now) >= 0.6) }
        let recent = cards.filter { $0.card.level != 5 }
        #expect(recent.count == 10)
    }

    @Test func levelOneSpeedRunStillHolds30() {
        let its = items(ids(level: 1), stability: 1, daysAgo: 0.01)
        var s = session(.speedRun, level: 1, items: its)
        let cards = play(&s)
        #expect(cards.count == 30)
        #expect(cards.allSatisfy { $0.card.level == 1 })
        for (a, b) in zip(cards, cards.dropFirst()) { #expect(a.card.id != b.card.id) }
    }

    @Test func speedRunMissesComeBackAsExtras() {
        let its = items(ids(level: 1), stability: 1, daysAgo: 0.01)
        var s = session(.speedRun, level: 1, items: its)
        var first = true
        let cards = play(&s) { _ in defer { first = false }; return !first }
        #expect(cards.count == 31)
        #expect(cards.filter(\.isRetry).count == 1)
    }

    @Test func speedRunNeverShowsANewWord() {
        // Half the level met, half never seen: only met words appear.
        let all = ids(level: 1), met = Array(all.prefix(all.count / 2))
        var s = session(.speedRun, level: 1, items: items(met, stability: 1, daysAgo: 0.01))
        let cards = play(&s)
        #expect(!cards.isEmpty)
        #expect(cards.allSatisfy { !$0.isFirstSight && met.contains($0.card.id) })
    }

    // MARK: Foundations first

    @Test func crackedBlocksComeFirstLowestLevelFirst() {
        var its: [String: MemoryItem] = [:]
        for level in 1...6 {
            for id in ids(level: level) {
                switch level {
                case 2, 4: its[id] = Fixture.reviewed(id, stability: 5, daysAgo: 30)    // ~64%: cracked
                case 3: its[id] = Fixture.reviewed(id, stability: 5, daysAgo: 21.8)     // ~70.3%: cracks within a day
                case 6: its[id] = Fixture.reviewed(id, stability: 30, daysAgo: 31)      // due, ~89%
                default: its[id] = Fixture.reviewed(id, stability: 100, daysAgo: 1)     // crisp
                }
            }
        }
        var tuning = Tuning.standard
        tuning.reviewRoundSize = 70
        var s = session(.review, level: 6, items: its, cleared: Set(1...6), tuning: tuning)
        let levels = play(&s).map(\.card.level)
        #expect(Array(levels.prefix(20)) == Array(repeating: 2, count: 20))
        #expect(Array(levels[20..<40]) == Array(repeating: 4, count: 20))
        #expect(Array(levels[40..<43]) == Array(repeating: 3, count: 3))
        // Then every other due card, weakest first: the rest of level 3, then level 6.
        #expect(Array(levels[43..<60]) == Array(repeating: 3, count: 17))
        #expect(levels[60...].allSatisfy { $0 == 6 })
    }

    @Test func crackedStalestCardFirst() {
        var its: [String: MemoryItem] = [:]
        for (n, id) in ids(level: 1).enumerated() { its[id] = Fixture.reviewed(id, stability: 10, daysAgo: 50 + Double(n)) }
        let foundations = Foundations(deck: Fixture.deck, clearedLevels: [1], scheduler: scheduler)
        let order = foundations.reviewOrder(items: its, at: now) { _ in true }
        #expect(order == ids(level: 1).reversed())
    }

    @Test func newCardsCappedAt20PercentWhileABlockIsCracked() {
        var its: [String: MemoryItem] = [:]
        for level in 1...5 {
            for id in ids(level: level) {
                its[id] = level == 2 ? Fixture.reviewed(id, stability: 10, daysAgo: 60)
                                     : Fixture.reviewed(id, stability: 100, daysAgo: 1)
            }
        }
        var cracked = session(.warmUp, level: 6, items: its, cleared: Set(1...5))
        #expect(cracked.anyBlockCracked)
        let a = play(&cracked, limit: 40)
        let share = Double(a.filter(\.isFirstSight).count) / Double(a.count)
        #expect(share <= 0.2 + 1.0 / 40)

        for id in ids(level: 2) { its[id] = Fixture.reviewed(id, stability: 100, daysAgo: 1) }
        var healthy = session(.warmUp, level: 6, items: its, cleared: Set(1...5))
        #expect(!healthy.anyBlockCracked)
        let b = play(&healthy, limit: 40)
        #expect(b.filter(\.isFirstSight).count > a.filter(\.isFirstSight).count)
    }

    @Test func towerBlockReviewUsesOnlyThatLevel() {
        let its = items(ids(level: 1) + ids(level: 2) + ids(level: 3), stability: 5, daysAgo: 10)
        var s = session(.review, level: 3, items: its, cleared: [1, 2, 3], onlyLevel: 2)
        let cards = play(&s)
        #expect(!cards.isEmpty)
        #expect(cards.allSatisfy { $0.card.level == 2 })
    }

    // MARK: Recording

    @Test func wrongPickRecordsConfusionAndHardensBoth() {
        let its = items(ids(level: 1), stability: 3, daysAgo: 4)
        var s = session(.review, level: 1, items: its)
        let p = s.next(at: now)!
        let wrong = p.options.options.first { $0 != p.card.catalan }!
        let otherId = Fixture.deck.byCatalan[wrong]!.id
        let before = its[otherId]!.difficulty
        let out = s.record(p, chosen: wrong, responseMs: 900, timerMs: 4500, at: now)
        #expect(out.grade == .again)
        #expect(out.confusion?.confusedWithCardId == otherId)
        #expect(out.confusedItem?.difficulty == before + 0.5)
        #expect(out.log.chosenAnswer == wrong && !out.log.correct)
    }

    @Test func alternateCountsAsRight() {
        let card = Fixture.deck.byId["L01-04"]!  // Gràcies, alternate Moltes gràcies
        let its = items([card.id], stability: 3, daysAgo: 4)
        var s = session(.review, level: 1, items: its)
        let p = s.next(at: now)!
        #expect(p.card.id == card.id)
        #expect(s.record(p, chosen: "Moltes gràcies", responseMs: 900, timerMs: 4500, at: now).correct)
    }

    @Test func timeoutIsWrong() {
        let its = items(ids(level: 1), stability: 3, daysAgo: 4)
        var s = session(.review, level: 1, items: its)
        let p = s.next(at: now)!
        let out = s.record(p, chosen: nil, responseMs: 4500, timerMs: 4500, at: now)
        #expect(!out.correct && out.grade == .again && out.confusion == nil)
    }
}

@Suite struct FirstRoundTests {
    let now = Fixture.t0

    func playFirstRound(seed: UInt64 = 1, answer: (PlannedCard) -> Bool = { _ in true }) -> [PlannedCard] {
        var s = RoundSession(setup: RoundSetup(kind: .warmUp, level: 1, firstRound: true, seed: seed),
                             deck: Fixture.sample, items: [:], clock: FixedClock(now), calendar: Fixture.utc)
        var out: [PlannedCard] = []
        var t = now
        while out.count < 200, let p = s.next(at: t) {
            out.append(p)
            let pick = answer(p) ? p.card.catalan : p.options.options.first { $0 != p.card.catalan }!
            _ = s.record(p, chosen: pick, responseMs: 1500, timerMs: nil, at: t)
            t = t.addingTimeInterval(5)
        }
        return out
    }

    @Test func opensWithFourGlowingCardsThenHelloReturns() {
        let cards = playFirstRound()
        #expect(cards.prefix(4).allSatisfy { $0.isFirstSight })
        #expect(cards[0].card.catalan == "Hola")
        #expect(cards[4].card.catalan == "Hola")
        #expect(!cards[4].isFirstSight)
    }

    @Test func teachesSixToEightWords() {
        for seed in UInt64(1)...10 {
            let cards = playFirstRound(seed: seed)
            let taught = Set(cards.filter(\.isFirstSight).map(\.card.id)).count
            #expect((6...8).contains(taught))
            #expect(cards.count < 60)
        }
    }

    @Test func afterTheOpeningNeverTwoNewInARow() {
        let cards = playFirstRound()
        for (a, b) in zip(cards.dropFirst(4), cards.dropFirst(5)) { #expect(!(a.isFirstSight && b.isFirstSight)) }
    }

    @Test func endsEvenWithMistakes() {
        var n = 0
        let cards = playFirstRound { _ in n += 1; return n % 3 != 0 }
        #expect(cards.count < 120)
    }
}
