import Foundation
import Engine

// El diari: one shared crossword a day for each band. Everyone on the same app version gets the same grid
// on the same day, because the grid only depends on the date, the band and the deck.

/// Which words a daily puzzle draws from. A band opens when its last level is cleared.
public enum DailyBand: Int, Codable, CaseIterable, Sendable, Identifiable {
    case one = 1, two, three

    public var id: Int { rawValue }
    /// Words come from levels 1 to this.
    public var lastLevel: Int {
        switch self { case .one: 10; case .two: 25; case .three: 57 }
    }
    public var opensAtLevel: Int { lastLevel }
    public var size: CrosswordSize {
        switch self { case .one: .mitja; case .two, .three: .gran }
    }
    public var name: String { "Levels 1–\(lastLevel)" }

    public static func open(highestCleared: Int) -> [DailyBand] {
        allCases.filter { highestCleared >= $0.opensAtLevel }
    }
}

public enum CrosswordDaily {
    /// The first day on the rack.
    public static let firstDay = "2026-12-01"

    public static func seed(day: String, band: DailyBand) -> String {
        "daily-v\(CrosswordGenerator.version)-\(day)-band\(band.rawValue)"
    }

    /// The day's words, in an order that depends only on the seed: never on the player.
    /// Every clue is in English here; `personal` adds Catalan clues per player.
    public static func candidates(cards: [Card], band: DailyBand, seed: String) -> [CrosswordCandidate] {
        cards
            .filter { !$0.hidden && $0.level <= band.lastLevel && CrosswordWords.fits($0, side: band.size.side) }
            .map { (key: CrosswordGenerator.number(from: seed + "|" + $0.id), card: $0) }
            .sorted { ($0.key, $0.card.id) < ($1.key, $1.card.id) }
            .map { CrosswordCandidate(cardId: $0.card.id, answer: $0.card.gridAnswer!, clue: CrosswordWords.englishClue($0.card),
                                      clueCa: CrosswordWords.catalanClue($0.card)) }
    }

    /// The shared puzzle for a day and band, before any player's own clues.
    public static func puzzle(cards: [Card], day: String, band: DailyBand) -> CrosswordPuzzle? {
        let seed = seed(day: day, band: band)
        guard var p = CrosswordGenerator.generate(candidates: candidates(cards: cards, band: band, seed: seed),
                                                  size: band.size, seed: seed) else { return nil }
        p.daily = day
        p.band = band.rawValue
        return p
    }

    /// The same grid with this player's clues: Catalan for words they know well, or for every word in Expert.
    public static func personal(_ shared: CrosswordPuzzle, strong: Set<String>, expert: Bool) -> CrosswordPuzzle {
        var p = shared
        p.expert = expert
        for i in p.words.indices where !(expert || strong.contains(p.words[i].cardId)) {
            p.words[i].clueCa = nil
        }
        return p
    }

    // MARK: Days

    /// Days on the rack, oldest first, from the first day to today.
    public static func days(through today: String, calendar: Calendar) -> [String] {
        guard let start = date(firstDay, calendar), let end = date(today, calendar), start <= end else { return [] }
        var out: [String] = []
        var d = start
        while d <= end {
            out.append(TowerSupport.day(d, calendar))
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        return out
    }

    /// "2026-12-11" as noon that day, so time zone shifts never move it to another day.
    public static func date(_ day: String, _ calendar: Calendar) -> Date? {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12))
    }

    /// The save id for a day's puzzle in a band.
    public static func key(day: String, band: DailyBand) -> String { "\(day)-band\(band.rawValue)" }
}
