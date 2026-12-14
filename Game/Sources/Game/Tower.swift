import Foundation
import Engine

/// How one level shows on the home tower.
public enum BlockLook: Equatable, Sendable {
    case locked
    /// The next level to play.
    case next
    case cleared(BlockState)
    /// Fell into the pinya. Comes back when the block below is rebuilt.
    case fallen(BlockState)
}

/// Tower support, the snakes and ladders rule.
/// Stored between launches; all checks are pure so they can be tested.
public struct TowerSupport: Codable, Sendable, Equatable {
    /// The lowest loose level. Every cleared level above it has fallen. Nil when the tower stands.
    public var fallenFrom: Int?
    /// Local day (yyyy-MM-dd) of the last fall check. Falls are checked at most once a day.
    public var lastCheckDay: String?
    /// Last time the app was opened.
    public var lastOpenAt: Date?
    /// Set on a first open after 7+ days away: nothing falls today.
    public var breakDay: String?

    public init() {}

    public static let breakDays: Double = 7
    public static let newBlockGraceDays: Double = 3

    public var isDown: Bool { fallenFrom != nil }

    public enum CheckResult: Equatable, Sendable {
        case nothing
        /// Back after a break: loose blocks show as cracked, nothing falls today.
        case welcomeBack
        /// The tower came down above this level.
        case fell(level: Int)
    }

    /// Run on app open. Never mid-round.
    public mutating func checkOnOpen(at now: Date, calendar: Calendar, foundations: Foundations,
                                     items: [String: MemoryItem], clearedAt: [Int: Date]) -> CheckResult {
        let today = Self.day(now, calendar)
        defer { lastOpenAt = now }
        if let last = lastOpenAt, now.timeIntervalSince(last) >= Self.breakDays * 86_400 {
            breakDay = today
            lastCheckDay = today
            return .welcomeBack
        }
        guard lastCheckDay != today else { return .nothing }
        lastCheckDay = today
        guard let loose = lowestLoose(at: now, foundations: foundations, items: items, clearedAt: clearedAt) else {
            return .nothing
        }
        if let current = fallenFrom, current <= loose { return .nothing }
        fallenFrom = loose
        return .fell(level: loose)
    }

    /// The lowest cleared level under 55%, ignoring blocks cleared in the last 3 days.
    public func lowestLoose(at now: Date, foundations: Foundations, items: [String: MemoryItem],
                            clearedAt: [Int: Date]) -> Int? {
        foundations.clearedLevels.sorted().first { level in
            if let at = clearedAt[level], now.timeIntervalSince(at) < Self.newBlockGraceDays * 86_400 { return false }
            return foundations.blockState(level: level, items: items, at: now) == .loose
        }
    }

    /// After a Rebuild round on the loose block. If it is back above 70% it locks in, and every
    /// fallen block above it at 70% or more drops back on. The next weak fallen block, if any,
    /// becomes the new rebuild target. Returns the levels that came back.
    @discardableResult
    public mutating func afterRebuild(at now: Date, foundations: Foundations, items: [String: MemoryItem]) -> [Int] {
        guard let base = fallenFrom else { return [] }
        let tuning = foundations.tuning
        guard foundations.blockFreshness(level: base, items: items, at: now) >= tuning.blockCracked else { return [] }
        var back = [base]
        for level in foundations.clearedLevels.sorted() where level > base {
            if foundations.blockFreshness(level: level, items: items, at: now) >= tuning.blockCracked {
                back.append(level)
            } else {
                fallenFrom = level
                return back
            }
        }
        fallenFrom = nil
        return back
    }

    /// What each level looks like on the home tower.
    public func look(level: Int, nextLevel: Int, cleared: Bool, at now: Date, calendar: Calendar,
                     foundations: Foundations, items: [String: MemoryItem]) -> BlockLook {
        guard cleared else { return level == nextLevel ? .next : .locked }
        var state = foundations.blockState(level: level, items: items, at: now)
        if state == .loose && breakDay == Self.day(now, calendar) { state = .cracked }
        if let base = fallenFrom, level > base { return .fallen(state) }
        return .cleared(state)
    }

    public static func day(_ date: Date, _ calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}

/// The five stages of the tower.
public enum TowerStage: Int, CaseIterable, Sendable {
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
}

/// How the home-screen castell narrows: a row of castellers per level, widest at the base.
public enum CastellShape {
    /// People in the level 1 row.
    public static let baseWidth = 14
    /// The top level, where one enxaneta stands.
    public static let topLevel = 57

    /// People in a level's row: 14 at level 1, narrowing evenly to 1 at level 57.
    public static func rowCount(level: Int) -> Int {
        let t = Double(min(max(level, 1), topLevel) - 1) / Double(topLevel - 1)
        return max(1, Int((Double(baseWidth) - Double(baseWidth - 1) * t).rounded()))
    }
}
