import Testing
import Foundation
import Engine
@testable import Game

@Suite struct RushTests {
    static func words() -> [FornadaWord] {
        let cards = XW.all.filter { $0.level <= 12 }
        var items: [String: MemoryItem] = [:]
        for c in cards { items[c.id] = FornadaTests.item(c.id, r: 0.85) }
        return MorningRush.words(cards: cards, items: items, scheduler: FSRSScheduler(), spelledOn: [:], highestCleared: 12,
                                 at: G.t0, seed: "rush")
    }

    /// Spells the selected word right, one scrap at a time.
    static func spell(_ s: inout RushShift) -> [RushShift.Event] {
        guard let w = s.selectedWord else { return [] }
        var events: [RushShift.Event] = []
        var used = Set<Int>()
        for u in w.word.units {
            let i = w.word.tiles.indices.first { w.word.tiles[$0] == u && !used.contains($0) }!
            used.insert(i)
            events += s.place(i)
        }
        return events
    }

    @Test func wordsComeFromKnownSpellableCardsAndAreStable() {
        let a = Self.words(), b = Self.words()
        #expect(a.count == 40)
        #expect(a.map(\.cardId) == b.map(\.cardId), "Same seed, same words")
        #expect(a.allSatisfy { w in w.units.allSatisfy { w.tiles.contains($0) } && w.tiles.count > w.units.count })
    }

    @Test func aPlayerWhoKeepsUpServesCustomersAndHearsTheReadyPing() {
        var s = RushShift(words: Self.words(), seed: 3)
        var readyPings = 0, served = 0
        while !s.isOver {
            for e in s.advance(by: 0.1) {
                if case .ready = e { readyPings += 1 }
            }
            _ = Self.spell(&s)
            for slot in s.oven.indices where s.oven[slot]?.loaf == .golden {
                for e in s.pull(slot: slot) { if case .served(let o, _) = e, o > 0 { served += 1 } }
            }
        }
        #expect(readyPings > 0)
        #expect(served == s.served && s.served >= 6)
        #expect(s.burnt == 0 && s.walkedOut == 0)
        #expect(s.loaves.allSatisfy { $0 == .golden })
        #expect(s.coins > s.served * 3)
        #expect(s.reviews.allSatisfy { $0.review == .good })
    }

    @Test func calmStartBringsOneCustomerAtATime() {
        var s = RushShift(words: Self.words(), seed: 3)
        for _ in 0..<50 { _ = s.advance(by: 0.1) }
        #expect(s.orders.count == 1)
        #expect(s.selected?.order == s.orders[0].id, "The first ticket is picked for you")
        #expect(s.orders[0].words[0].byClue == false || s.orders[0].kind == .regular)
    }

    @Test func aLoafLeftInTheOvenBurnsAndItsDoughGoesBack() {
        var s = RushShift(words: Self.words(), seed: 3)
        _ = s.advance(by: 1)
        _ = Self.spell(&s)
        #expect(s.oven.compactMap { $0 }.count == 1)
        #expect(s.pull(slot: 0).isEmpty, "Too early: still pale")
        var events: [RushShift.Event] = []
        for _ in 0..<200 { events += s.advance(by: 0.1) }
        #expect(events.contains(.burnt))
        #expect(events.contains(.ready(slot: 0)))
        #expect(s.burnt == 1)
    }

    @Test func aCleanSpellingPausesTheOven() {
        var s = RushShift(words: Self.words(), seed: 3)
        _ = s.advance(by: 1)
        _ = Self.spell(&s)
        _ = s.advance(by: 1.5)
        #expect(s.oven[0]?.progress == 0, "Still steaming")
        _ = s.advance(by: 1)
        #expect((s.oven[0]?.progress ?? 0) > 0)
    }

    @Test func threeWrongTriesShowTheAnswerAndTheWordComesBack() {
        var s = RushShift(words: Self.words(), seed: 3)
        _ = s.advance(by: 1)
        let w = s.selectedWord!.word
        var gaveUp = false
        for _ in 0..<3 {
            // Fill every slot with a decoy first, then the rest of the tiles.
            let decoys = w.tiles.indices.filter { !w.units.contains(w.tiles[$0]) }
            let order = decoys + w.tiles.indices.filter { !decoys.contains($0) }
            for i in order where s.selected != nil && !s.isUsed(i) {
                for e in s.place(i) { if case .gaveUp = e { gaveUp = true } }
                if s.slots.allSatisfy({ $0 == nil }) { break }
            }
        }
        #expect(gaveUp)
        #expect(s.missed.contains { $0.cardId == w.cardId })
        #expect(s.reviews.first { $0.cardId == w.cardId }?.review == .miss)
    }

    @Test func customersWalkOutWhenNobodyServesThem() {
        var s = RushShift(words: Self.words(), seed: 3)
        var events: [RushShift.Event] = []
        while !s.isOver { events += s.advance(by: 0.25) }
        #expect(s.walkedOut > 0)
        #expect(s.served == 0)
        #expect(!s.missed.isEmpty)
        #expect(events.contains(.shiftOver))
    }

    @Test func noTimerMeansNobodyLeavesAndNothingBurns() {
        var s = RushShift(words: Self.words(), pace: RushPace(noClock: true), seed: 3)
        _ = s.advance(by: 1)
        _ = Self.spell(&s)
        while !s.isOver { _ = s.advance(by: 0.25) }
        #expect(s.walkedOut == 0 && s.burnt == 0)
        #expect(s.oven[0]?.loaf == .golden)
    }
}

@Suite struct RushShowcaseTests {
    @Test func theShowcaseLooksBusy() {
        let words = RushTests.words()
        let s = RushShift.showcase(words: words, seed: 7)
        let waiting = s.orders.filter { $0.leaving == nil }
        #expect(waiting.count == 3)
        let oven = s.oven.compactMap { $0 }
        #expect(oven.count == 2)
        #expect(oven.contains { $0.progress >= MorningRush.readyAt && $0.progress < MorningRush.darkAt })
        #expect(s.slots.contains { $0 != nil } && s.slots.contains { $0 == nil })
        print("showcase t=\(s.t) oven=\(oven.map(\.progress)) shares=\(waiting.map(\.share)) slots=\(s.slots)")
    }
}
