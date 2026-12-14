// SwiftData storage for the app. Linux builds (CI) compile this module empty.
#if canImport(SwiftData)
import Foundation
import SwiftData
import Engine
import Game

@Model public final class CardRecord {
    @Attribute(.unique) public var id: String
    public var level: Int
    public var order: Int
    public var english: String
    public var catalan: String
    public var alternates: [String]
    public var doNotPair: [String]
    public var pos: String
    public var gender: String?
    public var theme: String
    public var type: String
    public var deckDifficulty: Int
    public var freqRank: Int?
    public var tier: Int
    public var hint: String
    public var hook: String?
    public var distractors: [String]
    public var note: String?
    public var hidden: Bool
    // Added with the crossword (deck version 4). Optional, so older stores migrate on their own.
    public var gridAnswer: String?
    public var sameAsEnglish: Bool?
    public var clueCa: String?
    // Added with the situation packs and Verbs book (deck version 6). Optional for the same reason.
    public var situation: String?
    public var verbSlot: String?

    public init(_ c: Card) {
        id = c.id; level = c.level; order = c.order; english = c.english; catalan = c.catalan
        alternates = c.alternates; doNotPair = c.doNotPair; pos = c.pos; gender = c.gender?.rawValue
        theme = c.theme; type = c.type.rawValue; deckDifficulty = c.deckDifficulty; freqRank = c.freqRank
        tier = c.tier; hint = c.hint; hook = c.hook; distractors = c.distractors; note = c.note; hidden = c.hidden
        gridAnswer = c.gridAnswer; sameAsEnglish = c.sameAsEnglish; clueCa = c.clueCa
        situation = c.situation; verbSlot = c.verbSlot
    }

    public func update(from c: Card) {
        level = c.level; order = c.order; english = c.english; catalan = c.catalan
        alternates = c.alternates; doNotPair = c.doNotPair; pos = c.pos; gender = c.gender?.rawValue
        theme = c.theme; type = c.type.rawValue; deckDifficulty = c.deckDifficulty; freqRank = c.freqRank
        tier = c.tier; hint = c.hint; hook = c.hook; distractors = c.distractors; note = c.note; hidden = c.hidden
        gridAnswer = c.gridAnswer; sameAsEnglish = c.sameAsEnglish; clueCa = c.clueCa
        situation = c.situation; verbSlot = c.verbSlot
    }

    public var value: Card {
        Card(id: id, level: level, order: order, english: english, catalan: catalan, alternates: alternates,
             doNotPair: doNotPair, pos: pos, gender: gender.flatMap(Gender.init(rawValue:)), theme: theme,
             type: CardType(rawValue: type) ?? .word, deckDifficulty: deckDifficulty, freqRank: freqRank, tier: tier,
             hint: hint, hook: hook, distractors: distractors, note: note, hidden: hidden,
             gridAnswer: gridAnswer, sameAsEnglish: sameAsEnglish, clueCa: clueCa,
             situation: situation, verbSlot: verbSlot)
    }
}

/// Memory state, review log, confusions and game progress are stored as their
/// Codable value types, one record each, keyed for upserts.
@Model public final class MemoryItemRecord {
    @Attribute(.unique) public var key: String   // cardId|direction
    public var cardId: String
    public var due: Date
    public var data: Data

    public init(_ item: MemoryItem) throws {
        key = item.cardId + "|" + item.direction.rawValue
        cardId = item.cardId; due = item.due
        data = try JSONEncoder().encode(item)
    }

    public func update(_ item: MemoryItem) throws { due = item.due; data = try JSONEncoder().encode(item) }
    public func value() throws -> MemoryItem { try JSONDecoder().decode(MemoryItem.self, from: data) }
}

@Model public final class ReviewLogRecord {
    public var itemId: String
    public var at: Date
    public var data: Data

    public init(_ entry: ReviewLogEntry) throws {
        itemId = entry.itemId; at = entry.at; data = try JSONEncoder().encode(entry)
    }
    public func value() throws -> ReviewLogEntry { try JSONDecoder().decode(ReviewLogEntry.self, from: data) }
}

@Model public final class ConfusionRecord {
    @Attribute(.unique) public var key: String
    public var cardId: String
    public var confusedWithCardId: String
    public var count: Int
    public var lastAt: Date

    public init(_ c: Confusion) {
        key = c.cardId + "|" + c.confusedWithCardId
        cardId = c.cardId; confusedWithCardId = c.confusedWithCardId; count = c.count; lastAt = c.lastAt
    }
    public var value: Confusion { Confusion(cardId: cardId, confusedWithCardId: confusedWithCardId, count: count, lastAt: lastAt) }
}

/// Game rows (levels, profile, milestones, unlocks, daily goals) and deck state.
/// Stored as JSON blobs under a kind and key, since the game layer owns their shape.
@Model public final class GameRecord {
    @Attribute(.unique) public var key: String   // kind|id
    public var kind: String
    public var data: Data

    public init(kind: String, id: String, data: Data) { key = kind + "|" + id; self.kind = kind; self.data = data }
}

public enum StoreSchema {
    public static let models: [any PersistentModel.Type] = [
        CardRecord.self, MemoryItemRecord.self, ReviewLogRecord.self, ConfusionRecord.self, GameRecord.self,
    ]

    public static func container(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
#endif
