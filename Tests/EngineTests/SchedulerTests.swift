import Testing
import Foundation
import FSRSBridge
@testable import Engine

@Suite struct SchedulerTests {
    let s = FSRSScheduler()
    let now = Fixture.t0

    @Test func firstDifficultyIsTheAverage() {
        for grade in Grade.allCases {
            for deckDifficulty in [1, 5, 10] {
                let item = s.review(MemoryItem(cardId: "x", now: now), grade: grade, at: now, deckDifficulty: deckDifficulty)
                // FSRS on its own, for comparison.
                let lib = try! FSRSEngine(parameters: FSRSParams()).next(
                    card: FSRSCard(due: now), now: now, grade: FSRSScheduler.rating(grade))
                #expect(abs(lib.card.difficulty - s.initialDifficulty(for: grade)) < 1e-6)
                #expect(abs(item.difficulty - (lib.card.difficulty + Double(deckDifficulty)) / 2) < 1e-9)
                #expect(item.state != .new)
                #expect(item.firstSeenAt == now)
            }
        }
    }

    @Test func laterReviewsLeaveDifficultyToFSRS() {
        var item = s.review(MemoryItem(cardId: "x", now: now), grade: .good, at: now, deckDifficulty: 10)
        let first = item.difficulty
        item = s.review(item, grade: .good, at: now.addingTimeInterval(Fixture.days(2)), deckDifficulty: 10)
        #expect(item.difficulty != (first + 10) / 2 || first == 10)
    }

    @Test func confusionAddsHalfAndClamps() {
        var a = Fixture.reviewed("a", stability: 5, daysAgo: 1)
        var b = Fixture.reviewed("b", stability: 5, daysAgo: 1)
        a.difficulty = 4; b.difficulty = 9.8
        Memory.applyConfusion(answer: &a, picked: &b)
        #expect(a.difficulty == 4.5)
        #expect(b.difficulty == 10)
    }

    @Test func confusionLeavesUnmetItemsAlone() {
        var a = Fixture.reviewed("a", stability: 5, daysAgo: 1)
        var b = MemoryItem(cardId: "b", now: now)
        Memory.applyConfusion(answer: &a, picked: &b)
        #expect(b.difficulty == 0)
    }

    @Test func freshnessMatchesTheLibrary() {
        let lib = FSRSEngine(parameters: FSRSParams())
        for (stability, ago) in [(2.3, 1.0), (10, 16), (30, 5), (1, 40)] {
            let item = Fixture.reviewed("x", stability: stability, daysAgo: ago)
            let card = FSRSScheduler.fsrsCard(item)
            #expect(abs(s.retrievability(item, at: now) - lib.getRetrievability(card: card, now: now).number) < 1e-12)
        }
    }

    @Test func unmetItemsHaveNoFreshness() {
        #expect(s.retrievability(MemoryItem(cardId: "x", now: now), at: now) == 0)
    }

    /// The table in "When words fade": decay 0.5, R = (1 + 19/81 × t/S)^−0.5.
    @Test(arguments: [(1.0, 0.90), (1.6, 0.85), (4.4, 0.70), (9.8, 0.55)])
    func fadeTimings(multiple: Double, expected: Double) {
        let stability = 10.0
        let item = Fixture.reviewed("x", stability: stability, daysAgo: multiple * stability)
        let r = s.retrievability(item, at: now)
        #expect(abs(r - expected) < 0.006, "R at \(multiple) × S was \(r)")
        #expect(abs(Memory.retrievability(days: multiple * stability, stability: stability) - r) < 1e-6)
    }

    @Test func bands() {
        #expect(FreshnessBand(0.95) == .fresh)
        #expect(FreshnessBand(0.9) == .fading)
        #expect(FreshnessBand(0.7) == .fading)
        #expect(FreshnessBand(0.69) == .stale)
        #expect(BlockState(0.9) == .crisp)
        #expect(BlockState(0.85) == .faded)
        #expect(BlockState(0.69) == .cracked)
        #expect(BlockState(0.54) == .loose)
    }

    @Test func libraryHealthAndForecast() {
        let items = [Fixture.reviewed("a", stability: 10, daysAgo: 0), Fixture.reviewed("b", stability: 10, daysAgo: 98),
                     MemoryItem(cardId: "c", now: now)]
        let h = Memory.libraryHealth(items, scheduler: s, at: now)!
        #expect(abs(h - (1 + 0.55) / 2) < 0.01)
        #expect(Memory.tomorrowForecast(items, at: now) == 1)
    }
}
