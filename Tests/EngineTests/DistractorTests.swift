import Testing
import Foundation
@testable import Engine

@Suite struct DistractorTests {
    let deck = Fixture.deck

    func checkHardRules(_ set: OptionSet, file: String = #file) {
        let card = set.answer
        #expect(set.options.count == 4, "\(card.id) has \(set.options.count) options")
        #expect(Set(set.options).count == 4, "\(card.id) repeats an option: \(set.options)")
        #expect(set.options.filter { $0 == card.catalan }.count == 1)
        for o in set.options where o != card.catalan {
            #expect(!card.alternates.contains(o), "\(card.id): alternate \(o) shown as wrong")
            #expect(!card.doNotPair.contains(o), "\(card.id): do_not_pair \(o) shown")
            let other = deck.byCatalan[o]!
            #expect(other.english.lowercased() != card.english.lowercased(), "\(card.id): same prompt \(o)")
            #expect(OptionStyle.matches(answer: card, option: o), "\(card.id): style mismatch \(o)")
        }
    }

    @Test func tenThousandSeededDrawsKeepTheRules() {
        var picker = DistractorPicker(deck: deck)
        var rng = SeededRandom(seed: 42)
        var met: Set<String> = []
        let all = deck.cards
        for n in 0..<10_000 {
            let card = all[Int.random(in: 0..<all.count, using: &rng)]
            let fresh = Double.random(in: 0...1, using: &rng)
            let isNew = Bool.random(using: &rng) && fresh < 0.2
            // Grow the met set over time so every pool path is exercised.
            if n % 10 == 0 { met.insert(all[min(n / 10, all.count - 1)].id) }
            let set = picker.options(for: card, isNew: isNew, freshness: fresh, met: met, using: &rng)
            checkHardRules(set)
            #expect(set.tier == picker.tier(for: card, isNew: isNew, freshness: fresh))
        }
    }

    @Test func tiersFollowFreshness() {
        let picker = DistractorPicker(deck: deck)
        let early = deck.cards(level: 5)[0]
        let late = deck.cards(level: 20)[0]
        #expect(picker.tier(for: early, isNew: true, freshness: 0.99) == .a)
        #expect(picker.tier(for: early, isNew: false, freshness: 0.69) == .a)
        #expect(picker.tier(for: early, isNew: false, freshness: 0.70) == .b)
        #expect(picker.tier(for: early, isNew: false, freshness: 0.90) == .b)
        #expect(picker.tier(for: early, isNew: false, freshness: 0.95) == .b)  // tier C from level 11
        #expect(picker.tier(for: late, isNew: false, freshness: 0.95) == .c)
    }

    @Test func tierAUsesDefaultsWhenAllMet() {
        var picker = DistractorPicker(deck: deck)
        var rng = SeededRandom(seed: 1)
        let card = deck.byId["L01-01"]!  // Hola
        let met = Set(card.distractors.compactMap { deck.byCatalan[$0]?.id })
        let set = picker.options(for: card, isNew: true, freshness: 0, met: met, using: &rng)
        #expect(Set(set.options) == Set([card.catalan] + card.distractors))
    }

    @Test func tierCPrefersPastConfusions() {
        var picker = DistractorPicker(deck: deck)
        var rng = SeededRandom(seed: 7)
        let card = deck.cards.first { $0.level >= 11 && $0.pos == "noun" }!
        let other = deck.cards.first { $0.id != card.id && $0.pos == "noun" && DistractorPicker.isAllowed($0, for: card) }!
        let met = Set(deck.cards.filter { $0.level <= card.level }.map(\.id))
        let conf = Confusion(cardId: card.id, confusedWithCardId: other.id, count: 3, lastAt: Fixture.t0)
        let set = picker.options(for: card, isNew: false, freshness: 0.95, met: met, confusions: [conf], using: &rng)
        #expect(set.tier == .c)
        #expect(set.options.contains(other.catalan))
    }

    @Test func neverTheSameSetTwiceInARow() {
        var picker = DistractorPicker(deck: deck)
        var rng = SeededRandom(seed: 9)
        let met = Set(deck.cards.filter { $0.level <= 30 }.map(\.id))
        for card in deck.cards.filter({ $0.level <= 30 }).prefix(200) {
            let a = picker.options(for: card, isNew: false, freshness: 0.8, met: met, using: &rng)
            let b = picker.options(for: card, isNew: false, freshness: 0.8, met: met, using: &rng)
            #expect(Set(a.options) != Set(b.options), "\(card.id) repeated \(a.options)")
        }
    }

    @Test func positionsAreShuffled() {
        var picker = DistractorPicker(deck: deck)
        var rng = SeededRandom(seed: 3)
        let card = deck.byId["L01-01"]!
        var positions: Set<Int> = []
        for _ in 0..<40 { positions.insert(picker.options(for: card, isNew: false, freshness: 0.8, met: [], using: &rng).correctIndex) }
        #expect(positions.count == 4)
    }

    @Test func lookAlikes() {
        #expect(DistractorPicker.looksAlike("la casa", "la cosa"))
        #expect(DistractorPicker.looksAlike("menjar", "mentida"))  // same first 3 letters
        #expect(!DistractorPicker.looksAlike("gat", "llibre"))
    }

    @Test func styleRule() {
        let noun = Card(id: "L01-01", level: 1, order: 1, english: "the house", catalan: "la casa", pos: "noun",
                        theme: "t", deckDifficulty: 1, hint: "h", distractors: [])
        #expect(OptionStyle.matches(answer: noun, option: "el gos"))
        #expect(OptionStyle.matches(answer: noun, option: "l'home"))
        #expect(!OptionStyle.matches(answer: noun, option: "gos"))
        let phrase = Card(id: "L01-02", level: 1, order: 2, english: "Hi", catalan: "Bon dia", pos: "phrase",
                          theme: "t", type: .phrase, deckDifficulty: 1, hint: "h", distractors: [])
        #expect(OptionStyle.matches(answer: phrase, option: "El compte, si us plau"))
        #expect(!OptionStyle.matches(answer: phrase, option: "si us plau"))
        let proper = Card(id: "L01-03", level: 1, order: 3, english: "Catalonia", catalan: "Catalunya", pos: "noun",
                          theme: "t", deckDifficulty: 1, hint: "h", distractors: [])
        #expect(OptionStyle.matches(answer: proper, option: "català"))
        #expect(!OptionStyle.matches(answer: proper, option: "la revetlla"))
    }
}
