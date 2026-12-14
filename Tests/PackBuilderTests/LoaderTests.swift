import Testing
import Foundation
@testable import ContentKit
import Engine

@Suite struct LoaderTests {
    func card(_ id: String, _ catalan: String, order: Int) -> Card {
        Card(id: id, level: 1, order: order, english: "e" + id, catalan: catalan, pos: "noun", theme: "t",
             deckDifficulty: 2, hint: "h", distractors: [])
    }

    func manifest(_ version: Int, _ cards: [Card]) -> (PackManifest, [Pack]) {
        PackWriter.makePacks(cards: cards, deckVersion: version)
    }

    @Test func firstLaunchLoadsEverything() throws {
        let store = InMemoryDeckStore()
        let (m, p) = manifest(1, [card("L01-01", "la casa", order: 1), card("L01-02", "el gos", order: 2)])
        let r = try ContentLoader.load(manifest: m, packs: p, into: store)
        #expect(r.added == 2 && store.cards.count == 2 && store.deckVersion == 1)
    }

    @Test func sameVersionIsSkipped() throws {
        let store = InMemoryDeckStore()
        let (m, p) = manifest(1, [card("L01-01", "la casa", order: 1)])
        try ContentLoader.load(manifest: m, packs: p, into: store)
        #expect(try ContentLoader.load(manifest: m, packs: p, into: store).skipped)
    }

    @Test func upgradeKeepsMemoryStateByIdAndHidesRemovedCards() throws {
        let store = InMemoryDeckStore()
        let (m1, p1) = manifest(1, [card("L01-01", "la casa", order: 1), card("L01-02", "el gos", order: 2),
                                    card("L01-03", "el gat", order: 3)])
        try ContentLoader.load(manifest: m1, packs: p1, into: store)

        // Progress lives elsewhere, keyed by card id.
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var memory: [String: MemoryItem] = [:]
        for id in ["L01-01", "L01-02", "L01-03"] {
            memory[id] = FSRSScheduler().review(MemoryItem(cardId: id, now: now), grade: .good, at: now, deckDifficulty: 2)
        }
        let before = memory

        // Version 2: L01-01 text fixed, L01-02 removed, L01-04 added.
        let (m2, p2) = manifest(2, [card("L01-01", "la caseta", order: 1), card("L01-03", "el gat", order: 2),
                                    card("L01-04", "la taula", order: 3)])
        let r = try ContentLoader.load(manifest: m2, packs: p2, into: store)
        #expect(r == LoadReport(added: 1, updated: 2, hidden: 1, restored: 0, skipped: false))
        #expect(store.deckVersion == 2)

        let byId = Dictionary(uniqueKeysWithValues: store.cards.map { ($0.id, $0) })
        #expect(byId["L01-01"]?.catalan == "la caseta")
        #expect(byId["L01-02"]?.hidden == true)          // hidden, not deleted
        #expect(byId["L01-04"]?.hidden == false)
        #expect(store.cards.count == 4)
        // Every id still resolves, so memory state is untouched.
        for id in before.keys { #expect(byId[id] != nil) }
        #expect(memory == before)
        // Hidden cards are left out of play.
        #expect(Deck(store.cards).byId["L01-02"] == nil)

        // Version 3 brings L01-02 back: same id, same memory.
        let (m3, p3) = manifest(3, [card("L01-01", "la caseta", order: 1), card("L01-02", "el gos", order: 2),
                                    card("L01-03", "el gat", order: 3), card("L01-04", "la taula", order: 4)])
        let r3 = try ContentLoader.load(manifest: m3, packs: p3, into: store)
        #expect(r3.restored == 1)
        #expect(store.cards.first { $0.id == "L01-02" }?.hidden == false)
    }

    @Test func readsBundledPacks() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let (m, packs) = try ContentLoader.readPacks(from: root.appendingPathComponent("Content/packs"))
        #expect(m.cardCount == 1675)
        #expect(packs.flatMap(\.cards).filter { !$0.isExtra }.count == 1140)
    }
}
