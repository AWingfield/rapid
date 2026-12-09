import Foundation
import Engine

/// The five tower stages. One JSON pack per stage.
public enum Stage: Int, CaseIterable, Codable, Sendable {
    case pinya = 1, folre, manilles, tronc, pomDeDalt

    public var name: String {
        switch self {
        case .pinya: "Pinya"; case .folre: "Folre"; case .manilles: "Manilles"
        case .tronc: "Tronc"; case .pomDeDalt: "Pom de dalt"
        }
    }

    public var levels: ClosedRange<Int> {
        switch self {
        case .pinya: 1...10; case .folre: 11...20; case .manilles: 21...30
        case .tronc: 31...40; case .pomDeDalt: 41...57
        }
    }

    public var fileName: String { "stage-\(rawValue).json" }

    public static func of(level: Int) -> Stage { allCases.first { $0.levels.contains(level) } ?? .pomDeDalt }
}

public struct Pack: Codable, Sendable, Equatable {
    public var format: Int
    public var deckVersion: Int
    public var stage: Stage
    public var cards: [Card]
}

public struct PackManifest: Codable, Sendable, Equatable {
    public struct Entry: Codable, Sendable, Equatable {
        public var stage: Stage
        public var file: String
        public var firstLevel: Int
        public var lastLevel: Int
        public var cardCount: Int
    }
    public var format: Int
    public var deckVersion: Int
    public var cardCount: Int
    public var packs: [Entry]
}

public enum PackWriter {
    public static let format = 1

    /// Split cards into stage packs plus a manifest.
    public static func makePacks(cards: [Card], deckVersion: Int) -> (PackManifest, [Pack]) {
        var packs: [Pack] = []
        var entries: [PackManifest.Entry] = []
        for stage in Stage.allCases {
            let stageCards = cards.filter { stage.levels.contains($0.level) }
            guard !stageCards.isEmpty else { continue }
            packs.append(Pack(format: format, deckVersion: deckVersion, stage: stage, cards: stageCards))
            entries.append(.init(stage: stage, file: stage.fileName, firstLevel: stage.levels.lowerBound,
                                 lastLevel: stage.levels.upperBound, cardCount: stageCards.count))
        }
        return (PackManifest(format: format, deckVersion: deckVersion, cardCount: cards.count, packs: entries), packs)
    }

    public static func encoder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return e
    }

    /// File name to bytes, ready to write or compare.
    public static func files(cards: [Card], deckVersion: Int) throws -> [String: Data] {
        let (manifest, packs) = makePacks(cards: cards, deckVersion: deckVersion)
        let enc = encoder()
        var out: [String: Data] = ["manifest.json": try enc.encode(manifest) + Data("\n".utf8)]
        for p in packs { out[p.stage.fileName] = try enc.encode(p) + Data("\n".utf8) }
        return out
    }
}
/// Lets the PackBuilder tool name the card type without importing Engine.
public typealias DeckCard = Card
