import Foundation

/// Fast lookups over the visible cards.
public struct Deck: Sendable {
    public let cards: [Card]
    public let byId: [String: Card]
    public let byCatalan: [String: Card]
    /// Tower levels only: situation packs and Verbs book extras are left out.
    public let byLevel: [Int: [Card]]
    public let maxLevel: Int
    /// The tower's cards, without extras.
    public let main: [Card]
    /// Situation pack cards and Verbs book forms, in the order they open.
    public let extras: [Card]

    public init(_ cards: [Card]) {
        let visible = cards.filter { !$0.hidden }.sorted { ($0.level, $0.order) < ($1.level, $1.order) }
        self.cards = visible
        byId = Dictionary(visible.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        byCatalan = Dictionary(visible.map { ($0.catalan, $0) }, uniquingKeysWith: { a, b in a.level <= b.level ? a : b })
        main = visible.filter { !$0.isExtra }
        extras = visible.filter(\.isExtra)
        byLevel = Dictionary(grouping: main, by: \.level)
        maxLevel = main.map(\.level).max() ?? 0
    }

    public func cards(level: Int) -> [Card] { byLevel[level] ?? [] }
}
