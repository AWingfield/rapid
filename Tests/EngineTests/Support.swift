import Foundation
import Engine
import ContentKit

enum Fixture {
    static let repoRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    /// The full deck, through the same validator PackBuilder uses.
    static let cards: [Card] = {
        let text = try! String(contentsOf: repoRoot.appendingPathComponent("Content/items.csv"), encoding: .utf8)
        switch DeckValidator.build(csv: text) {
        case .success(let c): return c
        case .failure(let e): fatalError("Deck failed: \(e)")
        }
    }()

    static let deck = Deck(cards)

    /// The levels 1 to 3 sample.
    static let sample = Deck(cards.filter { $0.level <= 3 })

    static let t0: Date = {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 1; c.hour = 12
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        return cal.date(from: c)!
    }()

    static let utc: Calendar = {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    static func days(_ d: Double) -> TimeInterval { d * 86_400 }

    /// A met item in review with stability `s`, last reviewed `ago` days before `now`.
    static func reviewed(_ id: String, stability s: Double, daysAgo ago: Double, now: Date = t0,
                         due: Date? = nil, rightCount: Int = 3) -> MemoryItem {
        var i = MemoryItem(cardId: id, now: now)
        i.state = .review; i.stability = s; i.difficulty = 5; i.reps = 3
        i.lastReview = now.addingTimeInterval(-days(ago))
        i.firstSeenAt = i.lastReview
        i.due = due ?? i.lastReview!.addingTimeInterval(days(s))
        i.rightCount = rightCount
        return i
    }
}
