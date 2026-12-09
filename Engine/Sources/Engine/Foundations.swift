import Foundation

public enum BlockState: String, Sendable, Codable {
    case crisp, faded, cracked, loose

    public init(_ freshness: Double, tuning: Tuning = .standard) {
        if freshness < tuning.blockLoose { self = .loose }
        else if freshness < tuning.blockCracked { self = .cracked }
        else if freshness <= tuning.blockFaded { self = .faded }
        else { self = .crisp }
    }
}

/// Foundations first: weak low levels are pulled into rounds before anything else.
/// The order lives here so it can be changed in one place.
public struct Foundations: Sendable {
    public let deck: Deck
    public let clearedLevels: Set<Int>
    public let scheduler: Scheduler
    public let tuning: Tuning

    public init(deck: Deck, clearedLevels: Set<Int>, scheduler: Scheduler, tuning: Tuning = .standard) {
        self.deck = deck; self.clearedLevels = clearedLevels; self.scheduler = scheduler; self.tuning = tuning
    }

    /// Block freshness: mean retrievability of a cleared level's cards (unmet cards count as 0).
    public func blockFreshness(level: Int, items: [String: MemoryItem], at now: Date) -> Double {
        let cards = deck.cards(level: level)
        guard !cards.isEmpty else { return 0 }
        let sum = cards.reduce(0.0) { acc, c in
            acc + (items[c.id].map { scheduler.retrievability($0, at: now) } ?? 0)
        }
        return sum / Double(cards.count)
    }

    public func blockState(level: Int, items: [String: MemoryItem], at now: Date) -> BlockState {
        BlockState(blockFreshness(level: level, items: items, at: now), tuning: tuning)
    }

    public func crackedLevels(items: [String: MemoryItem], at now: Date) -> [Int] {
        clearedLevels.sorted().filter { blockFreshness(level: $0, items: items, at: now) < tuning.blockCracked }
    }

    /// Levels not cracked yet that will be within the next 24 hours.
    public func crackingSoonLevels(items: [String: MemoryItem], at now: Date) -> [Int] {
        let later = now.addingTimeInterval(tuning.crackingSoonHours * 3600)
        return clearedLevels.sorted().filter {
            blockFreshness(level: $0, items: items, at: now) >= tuning.blockCracked
                && blockFreshness(level: $0, items: items, at: later) < tuning.blockCracked
        }
    }

    /// Which blocks need help. Worked out once at the start of a round, so a round
    /// that starts on a cracked block keeps pulling its cards until the round ends.
    public struct Plan: Sendable, Equatable {
        public var cracked: [Int]
        public var crackingSoon: [Int]
        public var anyCracked: Bool { !cracked.isEmpty }
    }

    public func plan(items: [String: MemoryItem], at now: Date) -> Plan {
        Plan(cracked: crackedLevels(items: items, at: now), crackingSoon: crackingSoonLevels(items: items, at: now))
    }

    /// Review slots in order:
    /// 1. cards from cracked blocks, lowest level first, stalest card first;
    /// 2. up to 3 cards from blocks that will crack within 24 hours, lowest level first;
    /// 3. all other due cards, lowest freshness first.
    /// `eligible` filters out cards already used, resting leeches and so on.
    public func reviewOrder(items: [String: MemoryItem], at now: Date, plan: Plan? = nil,
                            eligible: (MemoryItem) -> Bool) -> [String] {
        let plan = plan ?? self.plan(items: items, at: now)
        var out: [String] = []
        var taken: Set<String> = []
        func stalestFirst(_ level: Int) -> [MemoryItem] {
            deck.cards(level: level).compactMap { items[$0.id] }
                .filter { $0.isMet && eligible($0) }
                .sorted { (scheduler.retrievability($0, at: now), $0.cardId) < (scheduler.retrievability($1, at: now), $1.cardId) }
        }
        for level in plan.cracked {
            for item in stalestFirst(level) where taken.insert(item.cardId).inserted { out.append(item.cardId) }
        }
        var soon = 0
        for level in plan.crackingSoon {
            for item in stalestFirst(level) where soon < tuning.crackingSoonCards && taken.insert(item.cardId).inserted {
                out.append(item.cardId); soon += 1
            }
        }
        let due = items.values
            .filter { $0.isMet && $0.due <= now && !taken.contains($0.cardId) && deck.byId[$0.cardId] != nil && eligible($0) }
            .map { ($0.cardId, scheduler.retrievability($0, at: now)) }
            .sorted { ($0.1, $0.0) < ($1.1, $1.0) }
        out += due.map(\.0)
        return out
    }
}
