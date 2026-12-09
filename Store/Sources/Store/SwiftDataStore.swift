#if canImport(SwiftData)
import Foundation
import SwiftData
import Engine
import Game
import ContentKit

/// Reads and writes everything on the device. Use it from the actor that owns its ModelContext.
public final class SwiftDataStore: DeckStore {
    public let context: ModelContext

    public init(context: ModelContext) { self.context = context }

    // MARK: Deck

    public var deckVersion: Int {
        (try? game(kind: "deck", id: "version", as: Int.self)) ?? 0
    }

    public func allCards() throws -> [Card] {
        try context.fetch(FetchDescriptor<CardRecord>()).map(\.value)
    }

    public func save(cards: [Card], deckVersion: Int) throws {
        let existing = Dictionary(try context.fetch(FetchDescriptor<CardRecord>()).map { ($0.id, $0) },
                                  uniquingKeysWith: { a, _ in a })
        for card in cards {
            if let r = existing[card.id] { r.update(from: card) } else { context.insert(CardRecord(card)) }
        }
        try setGame(kind: "deck", id: "version", value: deckVersion)
        try context.save()
    }

    // MARK: Memory

    public func memoryItems() throws -> [String: MemoryItem] {
        let items = try context.fetch(FetchDescriptor<MemoryItemRecord>()).map { try $0.value() }
        return Dictionary(items.map { ($0.cardId, $0) }, uniquingKeysWith: { a, _ in a })
    }

    public func upsert(_ item: MemoryItem) throws {
        let key = item.cardId + "|" + item.direction.rawValue
        var d = FetchDescriptor<MemoryItemRecord>(predicate: #Predicate { $0.key == key })
        d.fetchLimit = 1
        if let r = try context.fetch(d).first { try r.update(item) } else { context.insert(try MemoryItemRecord(item)) }
    }

    public func append(_ entry: ReviewLogEntry) throws { context.insert(try ReviewLogRecord(entry)) }

    public func upsert(_ c: Confusion) throws {
        let key = c.cardId + "|" + c.confusedWithCardId
        var d = FetchDescriptor<ConfusionRecord>(predicate: #Predicate { $0.key == key })
        d.fetchLimit = 1
        if let r = try context.fetch(d).first { r.count = c.count; r.lastAt = c.lastAt } else { context.insert(ConfusionRecord(c)) }
    }

    public func confusions() throws -> [Confusion] { try context.fetch(FetchDescriptor<ConfusionRecord>()).map(\.value) }

    /// Save everything one answer changed.
    public func apply(_ outcome: AnswerOutcome) throws {
        try upsert(outcome.item)
        if let other = outcome.confusedItem { try upsert(other) }
        if let c = outcome.confusion { try upsert(c) }
        try append(outcome.log)
        try context.save()
    }

    // MARK: Game rows

    public func game<T: Decodable>(kind: String, id: String, as type: T.Type) throws -> T? {
        let key = kind + "|" + id
        var d = FetchDescriptor<GameRecord>(predicate: #Predicate { $0.key == key })
        d.fetchLimit = 1
        guard let r = try context.fetch(d).first else { return nil }
        return try JSONDecoder().decode(T.self, from: r.data)
    }

    public func games<T: Decodable>(kind: String, as type: T.Type) throws -> [T] {
        let k = kind
        return try context.fetch(FetchDescriptor<GameRecord>(predicate: #Predicate { $0.kind == k }))
            .map { try JSONDecoder().decode(T.self, from: $0.data) }
    }

    public func setGame<T: Encodable>(kind: String, id: String, value: T) throws {
        let data = try JSONEncoder().encode(value)
        let key = kind + "|" + id
        var d = FetchDescriptor<GameRecord>(predicate: #Predicate { $0.key == key })
        d.fetchLimit = 1
        if let r = try context.fetch(d).first { r.data = data } else { context.insert(GameRecord(kind: kind, id: id, data: data)) }
    }

    // MARK: Export and import

    public func snapshot(now: Date) throws -> ProgressSnapshot {
        ProgressSnapshot(
            exportedAt: now, deckVersion: deckVersion,
            items: try memoryItems().values.sorted { $0.cardId < $1.cardId },
            reviewLog: try context.fetch(FetchDescriptor<ReviewLogRecord>(sortBy: [SortDescriptor(\.at)])).map { try $0.value() },
            confusions: try confusions(),
            levels: try games(kind: "level", as: LevelProgress.self).sorted { $0.level < $1.level },
            profile: try game(kind: "profile", id: "me", as: Profile.self) ?? Profile(createdAt: now),
            milestones: try games(kind: "milestone", as: Milestone.self),
            unlocks: try games(kind: "unlock", as: Unlock.self),
            dailyGoals: try games(kind: "dailyGoal", as: DailyGoal.self))
    }

    /// Replace all progress with the snapshot. Cards are left alone.
    public func replace(with s: ProgressSnapshot) throws {
        try context.delete(model: MemoryItemRecord.self)
        try context.delete(model: ReviewLogRecord.self)
        try context.delete(model: ConfusionRecord.self)
        for kind in ["level", "profile", "milestone", "unlock", "dailyGoal"] {
            try context.delete(model: GameRecord.self, where: #Predicate { $0.kind == kind })
        }
        for i in s.items { context.insert(try MemoryItemRecord(i)) }
        for e in s.reviewLog { context.insert(try ReviewLogRecord(e)) }
        for c in s.confusions { context.insert(ConfusionRecord(c)) }
        for l in s.levels { try setGame(kind: "level", id: String(l.level), value: l) }
        try setGame(kind: "profile", id: "me", value: s.profile)
        for m in s.milestones { try setGame(kind: "milestone", id: m.track, value: m) }
        for u in s.unlocks { try setGame(kind: "unlock", id: u.cosmeticId, value: u) }
        for g in s.dailyGoals { try setGame(kind: "dailyGoal", id: g.date + "|" + g.goalId, value: g) }
        try context.save()
    }
}
#endif
