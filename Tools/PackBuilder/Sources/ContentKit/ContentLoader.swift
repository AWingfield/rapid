import Foundation
import Engine

/// Where cards live on the device. SwiftData implements it in the app; tests use `InMemoryDeckStore`.
public protocol DeckStore: AnyObject {
    var deckVersion: Int { get }
    func allCards() throws -> [Card]
    func save(cards: [Card], deckVersion: Int) throws
}

public struct LoadReport: Equatable, Sendable {
    public var added = 0
    public var updated = 0
    public var hidden = 0
    public var restored = 0
    public var skipped = false
}

public enum ContentLoader {
    /// Merge incoming cards with stored ones by id.
    /// A changed card keeps its id (and so its memory state). A card missing from
    /// the new deck is hidden, never deleted, so its review history survives.
    public static func merge(existing: [Card], incoming: [Card]) -> (cards: [Card], report: LoadReport) {
        var report = LoadReport()
        let old = Dictionary(existing.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let newIds = Set(incoming.map(\.id))
        var out: [Card] = []
        for card in incoming {
            if let prev = old[card.id] {
                if prev.hidden { report.restored += 1 }
                else if !prev.sameContent(as: card) { report.updated += 1 }
            } else {
                report.added += 1
            }
            var c = card; c.hidden = false
            out.append(c)
        }
        for card in existing where !newIds.contains(card.id) {
            var c = card
            if !c.hidden { report.hidden += 1 }
            c.hidden = true
            out.append(c)
        }
        return (out.sorted { ($0.level, $0.order, $0.id) < ($1.level, $1.order, $1.id) }, report)
    }

    /// On first launch, or when the bundled deck is newer, upsert by id.
    @discardableResult
    public static func load(manifest: PackManifest, packs: [Pack], into store: DeckStore) throws -> LoadReport {
        guard manifest.deckVersion > store.deckVersion else {
            var r = LoadReport(); r.skipped = true; return r
        }
        let incoming = packs.flatMap(\.cards)
        let (cards, report) = merge(existing: try store.allCards(), incoming: incoming)
        try store.save(cards: cards, deckVersion: manifest.deckVersion)
        return report
    }

    /// Read the manifest and packs from a folder (the app bundle's packs folder).
    public static func readPacks(from folder: URL) throws -> (PackManifest, [Pack]) {
        let dec = JSONDecoder()
        let manifest = try dec.decode(PackManifest.self, from: Data(contentsOf: folder.appendingPathComponent("manifest.json")))
        let packs = try manifest.packs.map { try dec.decode(Pack.self, from: Data(contentsOf: folder.appendingPathComponent($0.file))) }
        return (manifest, packs)
    }
}

public final class InMemoryDeckStore: DeckStore {
    public private(set) var deckVersion: Int
    public private(set) var cards: [Card]
    public init(deckVersion: Int = 0, cards: [Card] = []) { self.deckVersion = deckVersion; self.cards = cards }
    public func allCards() throws -> [Card] { cards }
    public func save(cards: [Card], deckVersion: Int) throws { self.cards = cards; self.deckVersion = deckVersion }
}
