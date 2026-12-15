import Foundation
import Engine

// Rewards are earned only by playing. Never bought, never random, and they never change scheduling.

// MARK: - Combo and points

/// The combo meter inside one round.
public struct Combo: Sendable, Equatable {
    public static let maxMultiplier = 5
    public static let pointsPerRight = 10
    public static let luckyFactor = 3
    /// Points per coin. See docs/economy.md before changing: every price is set against it.
    public static let pointsPerCoin = 20

    public private(set) var multiplier = 1
    public private(set) var points = 0
    public private(set) var inARow = 0
    public private(set) var bestInARow = 0

    public init() {}

    /// A quick answer is in the fastest two thirds of the timer (or under 4 s with no timer).
    public static func isQuick(responseMs: Int, timerMs: Int?) -> Bool {
        if let t = timerMs, t > 0 { return Double(responseMs) <= Double(t) * 2 / 3 }
        return responseMs <= 4000
    }

    /// Returns the points this answer earned.
    @discardableResult
    public mutating func record(correct: Bool, quick: Bool, lucky: Bool) -> Int {
        guard correct else { multiplier = 1; inARow = 0; return 0 }
        inARow += 1
        bestInARow = max(bestInARow, inARow)
        let earned = Self.pointsPerRight * multiplier * (lucky ? Self.luckyFactor : 1)
        points += earned
        if quick { multiplier = min(Self.maxMultiplier, multiplier + 1) }
        return earned
    }

    /// Points convert to coins at the summary.
    public var coins: Int { points / Self.pointsPerCoin }
}

/// About 1 card in 30 is golden. Positions are fixed at round start from the round's seed.
public struct LuckyCards: Sendable, Equatable {
    public static let every = 30
    public let offset: Int

    public init(seed: UInt64) {
        var r = SeededRandom(seed: seed ^ 0x6C75_636B_7921)
        offset = Int(r.next() % UInt64(Self.every - 4)) + 4  // never in the first few cards
    }

    /// Whether the card at this position (0-based, first sights excluded by the caller) is golden.
    public func isLucky(position: Int, firstSight: Bool) -> Bool {
        !firstSight && position % Self.every == offset
    }
}

// MARK: - Punch cards

public enum Track: String, CaseIterable, Codable, Sendable {
    case sessions, daysPlayed, topStrength, perfectRuns, fastAnswers, levelsCleared, correctAnswers, festivals, rescued, crosswords, dailies, jocs, secret

    public var name: String {
        switch self {
        case .sessions: "Sessions"
        case .daysPlayed: "Days played"
        case .topStrength: "Words at top strength"
        case .perfectRuns: "Perfect speed runs"
        case .fastAnswers: "Answers under 2 seconds"
        case .levelsCleared: "Tower levels cleared"
        case .correctAnswers: "Correct answers"
        case .festivals: "Seasons and festivals"
        case .rescued: "Words rescued"
        case .crosswords: "Crosswords solved"
        case .dailies: "Daily crosswords"
        case .jocs: "Shifts in the forn"
        case .secret: "Secret card"
        }
    }

    /// The count needed for each of the 10 holes. Early holes come quickly, then the gaps widen.
    public var holes: [Int] {
        switch self {
        case .sessions: [1, 5, 10, 25, 50, 100, 250, 500, 750, 1000]
        case .daysPlayed: [1, 3, 7, 14, 30, 60, 100, 180, 270, 365]
        case .topStrength: [10, 25, 50, 100, 200, 300, 500, 750, 1000, 1140]
        case .perfectRuns: [1, 3, 5, 10, 15, 20, 30, 40, 50, 75]
        case .fastAnswers: [10, 50, 100, 250, 500, 1000, 2000, 3500, 5000, 7500]
        case .levelsCleared: [1, 3, 5, 10, 15, 20, 30, 40, 50, 57]
        case .correctAnswers: [100, 500, 1000, 2500, 5000, 10000, 20000, 30000, 40000, 50000]
        case .festivals: [1, 2, 3, 4, 6, 8, 10, 12, 16, 24]
        case .rescued: [10, 25, 50, 100, 200, 300, 400, 500, 750, 1000]
        case .crosswords: [1, 3, 5, 10, 25, 50, 100, 150, 200, 250]
        case .dailies: [1, 3, 7, 14, 30, 60, 100, 150, 250, 365]
        case .jocs: [1, 3, 5, 10, 25, 50, 100, 200, 350, 500]
        case .secret: Array(1...10)
        }
    }

    /// Every card can be punched now that festivals and seasons pay out.
    public var inV1: Bool { true }
}

public enum Stamp: String, Codable, Sendable { case ink, colour, gold }

/// One hole punched this round.
public struct Punch: Sendable, Equatable, Hashable {
    public let track: Track
    /// 1 to 10.
    public let hole: Int
    public var stamp: Stamp? {
        switch hole { case 3: .ink; case 6: .colour; case 10: .gold; default: nil }
    }
    public var completesCard: Bool { hole == 10 }
    public init(track: Track, hole: Int) { self.track = track; self.hole = hole }
}

public extension Milestone {
    var trackKind: Track? { Track(rawValue: track) }

    /// Raise the count (never lowers it) and return any holes punched.
    mutating func update(count newCount: Int) -> [Punch] {
        guard let t = trackKind, newCount > count else { return [] }
        count = newCount
        let reached = t.holes.prefix { $0 <= count }.count
        guard reached > holesPunched else { return [] }
        let punches = ((holesPunched + 1)...reached).map { Punch(track: t, hole: $0) }
        holesPunched = reached
        stampsEarned = [3, 6, 10].filter { $0 <= reached }.count
        return punches
    }

    /// The next hole: its target and how far along the count is.
    var next: (target: Int, progress: Double)? {
        guard let t = trackKind, holesPunched < 10 else { return nil }
        let target = t.holes[holesPunched]
        let from = holesPunched == 0 ? 0 : t.holes[holesPunched - 1]
        return (target, Double(count - from) / Double(max(target - from, 1)))
    }
}

/// The ten hidden tasks on the secret card. Kept simple and checkable at the end of a round.
public enum SecretTask: String, CaseIterable, Codable, Sendable {
    case santJordi       // play on 23 April
    case combo30         // 30 right answers in a row
    case earlyBird       // finish a round before 07:00
    case nightOwl        // finish a round after 23:00
    case perfectFirstTry // perfect speed run on the first attempt at a level
    case pomDeDalt       // clear a level in the Pom de dalt stage
    case santJoan        // play on 23 June
    case fiftyWordsDay   // meet 50 new words in one day
    case comeBack        // play again after 30 days away
    case rebuildTower    // rebuild a fallen tower
}

// MARK: - Cosmetics

public enum Rarity: String, Codable, Sendable, Comparable {
    /// `mythic`: one item, bought with a near-impossible number of coins.
    case common, rare, legendary, mythic
    public static func < (a: Rarity, b: Rarity) -> Bool {
        let order: [Rarity] = [.common, .rare, .legendary, .mythic]
        return order.firstIndex(of: a)! < order.firstIndex(of: b)!
    }
}

public enum Slot: String, Codable, Sendable, CaseIterable {
    case shirt, finish, timer, banner
    /// The whole scene behind the tower: sky, square and what's beyond the roofs.
    case placa
    /// The app's icon on the home screen.
    case icon
}

/// A festival or season. Play one round while it's on to earn its cosmetic and punch the festivals card.
/// Each one counts once a year. Nothing political.
public enum Festival: String, CaseIterable, Codable, Sendable {
    case nadal, santJordi, santJoan, gracia, merce, castanyada, spring, summer, autumn, winter

    public var name: String {
        switch self {
        case .nadal: "Nadal"
        case .santJordi: "Sant Jordi"
        case .santJoan: "Sant Joan"
        case .gracia: "Festa de Gràcia"
        case .merce: "La Mercè"
        case .castanyada: "Castanyada"
        case .spring: "Spring"
        case .summer: "Summer"
        case .autumn: "Autumn"
        case .winter: "Winter"
        }
    }

    /// First and last day, as (month, day). A window can run over New Year.
    public var window: (from: (Int, Int), to: (Int, Int)) {
        switch self {
        case .nadal: ((12, 15), (1, 6))
        case .santJordi: ((4, 20), (4, 26))
        case .santJoan: ((6, 20), (6, 26))
        case .gracia: ((8, 14), (8, 22))
        case .merce: ((9, 20), (9, 26))
        case .castanyada: ((10, 28), (11, 3))
        case .spring: ((3, 1), (5, 31))
        case .summer: ((6, 1), (8, 31))
        case .autumn: ((9, 1), (11, 30))
        case .winter: ((12, 1), (2, 29))
        }
    }

    /// The year this festival's window started in, if it's on at this date.
    public func year(on date: Date, _ cal: Calendar) -> Int? {
        let c = cal.dateComponents([.year, .month, .day], from: date)
        guard let y = c.year, let m = c.month, let d = c.day else { return nil }
        let now = m * 100 + d
        let a = window.from.0 * 100 + window.from.1, b = window.to.0 * 100 + window.to.1
        if a <= b { return (a...b).contains(now) ? y : nil }
        if now >= a { return y }
        if now <= b { return y - 1 }
        return nil
    }

    /// Festivals and seasons on at this date.
    public static func on(_ date: Date, _ cal: Calendar) -> [Festival] {
        allCases.filter { $0.year(on: date, cal) != nil }
    }
}

/// How a cosmetic is earned.
public enum UnlockRule: Sendable, Equatable {
    /// The default, owned from the start.
    case starter
    /// Bought with earned coins.
    case coins(Int)
    /// Reaching a hole on a punch card track.
    case hole(Track, Int)
    case carregat
    case descarregat
    /// Playing a round while a festival or season is on.
    case festival(Festival)
}

public struct Cosmetic: Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let slot: Slot
    public let rarity: Rarity
    public let rule: UnlockRule
    /// Part of the daily bonus rotation.
    public let inDailyRotation: Bool
}

/// The v1 catalogue. Data, not code: later seasons and festivals add rows here.
public enum Catalogue {
    public static let all: [Cosmetic] = [
        .init(id: "shirt.coral", name: "Coral", slot: .shirt, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "shirt.blau", name: "Blau", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.verd", name: "Verd", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.granat", name: "Granat", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.groc", name: "Groc", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.lila", name: "Lila", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.taronja", name: "Taronja", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "timer.paper", name: "Paper strip", slot: .timer, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "timer.rope", name: "Rope", slot: .timer, rarity: .common, rule: .coins(300), inDailyRotation: true),
        .init(id: "timer.ribbon", name: "Ribbon", slot: .timer, rarity: .common, rule: .coins(300), inDailyRotation: true),
        .init(id: "banner.none", name: "No banner", slot: .banner, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "banner.bunting", name: "Bunting", slot: .banner, rarity: .common, rule: .coins(500), inDailyRotation: true),
        .init(id: "banner.flags", name: "Paper pennants", slot: .banner, rarity: .common, rule: .coins(500), inDailyRotation: true),
        .init(id: "finish.plain", name: "Plain paper", slot: .finish, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "finish.kraft", name: "Kraft", slot: .finish, rarity: .common, rule: .coins(600), inDailyRotation: true),
        .init(id: "finish.risograf", name: "Risograf", slot: .finish, rarity: .rare, rule: .hole(.daysPlayed, 5), inDailyRotation: false),
        .init(id: "finish.origami", name: "Origami", slot: .finish, rarity: .rare, rule: .hole(.sessions, 6), inDailyRotation: false),
        .init(id: "finish.linograbat", name: "Linograbat", slot: .finish, rarity: .rare, rule: .hole(.perfectRuns, 4), inDailyRotation: false),
        .init(id: "finish.cianotip", name: "Cianotip", slot: .finish, rarity: .rare, rule: .hole(.correctAnswers, 5), inDailyRotation: false),
        .init(id: "shirt.mar", name: "Colla de la Mar", slot: .shirt, rarity: .rare, rule: .hole(.levelsCleared, 6), inDailyRotation: false),
        .init(id: "finish.diccionari", name: "Diccionari", slot: .finish, rarity: .legendary, rule: .hole(.topStrength, 6), inDailyRotation: false),
        .init(id: "trophy.carregat", name: "Carregat", slot: .banner, rarity: .legendary, rule: .carregat, inDailyRotation: false),
        .init(id: "finish.trencadis", name: "Trencadís", slot: .finish, rarity: .legendary, rule: .descarregat, inDailyRotation: false),
        // More to save up for. Cheap ones join the daily rotation; dearer ones are coins only.
        .init(id: "shirt.negre", name: "Negre", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.rosa", name: "Rosa", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.turquesa", name: "Turquesa", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.ratlles", name: "Ratlles", slot: .shirt, rarity: .common, rule: .coins(2_000), inDailyRotation: false),
        .init(id: "shirt.quadres", name: "Quadres", slot: .shirt, rarity: .common, rule: .coins(3_500), inDailyRotation: false),
        .init(id: "timer.faixa", name: "Faixa", slot: .timer, rarity: .common, rule: .coins(1_000), inDailyRotation: false),
        .init(id: "timer.gold", name: "Gold thread", slot: .timer, rarity: .common, rule: .coins(6_000), inDailyRotation: false),
        .init(id: "banner.garlands", name: "Paper garlands", slot: .banner, rarity: .common, rule: .coins(1_200), inDailyRotation: false),
        .init(id: "banner.fanalets", name: "Fanalets", slot: .banner, rarity: .common, rule: .coins(2_000), inDailyRotation: false),
        .init(id: "finish.diari", name: "Newsprint", slot: .finish, rarity: .common, rule: .coins(1_500), inDailyRotation: false),
        .init(id: "finish.aquarella", name: "Aquarel·la", slot: .finish, rarity: .common, rule: .coins(3_000), inDailyRotation: false),
        .init(id: "finish.marbrejat", name: "Marbled paper", slot: .finish, rarity: .common, rule: .coins(6_000), inDailyRotation: false),
        .init(id: "finish.paor", name: "Gold leaf", slot: .finish, rarity: .common, rule: .coins(25_000), inDailyRotation: false),
        // The plaça behind the tower. The big ones: each repaints the whole scene.
        .init(id: "placa.tarda", name: "Tarda", slot: .placa, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "placa.nit", name: "Nit", slot: .placa, rarity: .common, rule: .coins(6_000), inDailyRotation: false),
        .init(id: "placa.alba", name: "Alba", slot: .placa, rarity: .common, rule: .coins(10_000), inDailyRotation: false),
        .init(id: "placa.mar", name: "Mar", slot: .placa, rarity: .rare, rule: .hole(.levelsCleared, 8), inDailyRotation: false),
        .init(id: "placa.muntanya", name: "Muntanya", slot: .placa, rarity: .rare, rule: .hole(.dailies, 5), inDailyRotation: false),
        .init(id: "placa.hivern", name: "Hivern", slot: .placa, rarity: .rare, rule: .festival(.winter), inDailyRotation: false),
        .init(id: "placa.revetlla", name: "Revetlla", slot: .placa, rarity: .rare, rule: .festival(.santJoan), inDailyRotation: false),
        .init(id: "placa.gegants", name: "Gegants", slot: .placa, rarity: .rare, rule: .festival(.merce), inDailyRotation: false),
        // Festivals and seasons.
        .init(id: "banner.estels", name: "Paper stars", slot: .banner, rarity: .rare, rule: .festival(.nadal), inDailyRotation: false),
        .init(id: "banner.roses", name: "Roses", slot: .banner, rarity: .rare, rule: .festival(.santJordi), inDailyRotation: false),
        .init(id: "banner.gracia", name: "Gràcia", slot: .banner, rarity: .rare, rule: .festival(.gracia), inDailyRotation: false),
        .init(id: "timer.castanyes", name: "Castanyes", slot: .timer, rarity: .rare, rule: .festival(.castanyada), inDailyRotation: false),
        .init(id: "finish.flors", name: "Blossom", slot: .finish, rarity: .rare, rule: .festival(.spring), inDailyRotation: false),
        .init(id: "shirt.estiu", name: "Estiu", slot: .shirt, rarity: .rare, rule: .festival(.summer), inDailyRotation: false),
        .init(id: "finish.fulles", name: "Fallen leaves", slot: .finish, rarity: .rare, rule: .festival(.autumn), inDailyRotation: false),
        // More milestones.
        .init(id: "timer.llamp", name: "Llamp", slot: .timer, rarity: .rare, rule: .hole(.fastAnswers, 5), inDailyRotation: false),
        .init(id: "finish.mots", name: "Mots", slot: .finish, rarity: .rare, rule: .hole(.crosswords, 5), inDailyRotation: false),
        .init(id: "finish.apedacat", name: "Patched paper", slot: .finish, rarity: .rare, rule: .hole(.rescued, 5), inDailyRotation: false),
        // More to save up for.
        .init(id: "shirt.blanc", name: "Blanc", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "shirt.cel", name: "Cel", slot: .shirt, rarity: .common, rule: .coins(400), inDailyRotation: true),
        .init(id: "banner.llums", name: "String lights", slot: .banner, rarity: .common, rule: .coins(3_000), inDailyRotation: false),
        // App icons.
        .init(id: "icon.dusk", name: "Dusk", slot: .icon, rarity: .common, rule: .starter, inDailyRotation: false),
        .init(id: "icon.night", name: "Night", slot: .icon, rarity: .common, rule: .coins(4_000), inDailyRotation: false),
        .init(id: "icon.poster", name: "Poster", slot: .icon, rarity: .common, rule: .coins(8_000), inDailyRotation: false),
        .init(id: "icon.stack", name: "À", slot: .icon, rarity: .rare, rule: .hole(.topStrength, 5), inDailyRotation: false),
        .init(id: "icon.card", name: "Castell card", slot: .icon, rarity: .rare, rule: .hole(.levelsCleared, 7), inDailyRotation: false),
        .init(id: "icon.speed", name: "Speed", slot: .icon, rarity: .rare, rule: .hole(.fastAnswers, 6), inDailyRotation: false),
        // The one nobody is meant to get.
        .init(id: "shirt.orpur", name: "Or Pur", slot: .shirt, rarity: .mythic, rule: .coins(250_000), inDailyRotation: false),
    ]

    public static let byId: [String: Cosmetic] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    public static var starters: [Cosmetic] { all.filter { $0.rule == .starter } }

    /// The next common cosmetic in the fixed daily rotation that isn't owned yet. Nil when all are owned.
    public static func dailyBonus(owned: Set<String>) -> Cosmetic? {
        all.first { $0.inDailyRotation && !owned.contains($0.id) }
    }

    /// Milestone unlocks reached by these punches.
    public static func unlocked(by punches: [Punch]) -> [Cosmetic] {
        all.filter { c in
            if case .hole(let t, let h) = c.rule { return punches.contains { $0.track == t && $0.hole == h } }
            return false
        }
    }

    /// Festival and season unlocks earned by playing at this date.
    public static func unlocked(on date: Date, _ cal: Calendar) -> [Cosmetic] {
        let on = Set(Festival.on(date, cal))
        return all.filter { c in
            if case .festival(let f) = c.rule { return on.contains(f) }
            return false
        }
    }

    /// Coins a common cosmetic costs, or nil if it can't be bought.
    public static func price(_ id: String) -> Int? {
        if case .coins(let p) = byId[id]?.rule { return p }
        return nil
    }
}

/// "Almost yours": the closest unlocks still to earn, by progress.
public struct AlmostYours: Sendable, Equatable {
    public let cosmetic: Cosmetic
    public let have: Int
    public let need: Int
    public var progress: Double { min(1, Double(have) / Double(max(need, 1))) }

    public static func closest(milestones: [Track: Milestone], owned: Set<String>, coins: Int, limit: Int = 2) -> [AlmostYours] {
        var out: [AlmostYours] = []
        for c in Catalogue.all where !owned.contains(c.id) {
            switch c.rule {
            case .hole(let t, let h):
                let count = milestones[t]?.count ?? 0
                out.append(.init(cosmetic: c, have: count, need: t.holes[h - 1]))
            case .coins(let p) where c.rarity == .common && coins < p:
                out.append(.init(cosmetic: c, have: coins, need: p))
            default: break
            }
        }
        return Array(out.filter { $0.progress < 1 }.sorted { ($0.progress, $0.cosmetic.id) > ($1.progress, $1.cosmetic.id) }.prefix(limit))
    }
}

// MARK: - Daily goals

public enum GoalKind: String, CaseIterable, Codable, Sendable {
    case inARow15, newWords10, revive5, rounds3, correct50, fast10, review20, clearLevel
    /// Only offered once the crossword is open.
    case crossword10
    /// Only offered once the forn is open.
    case spell8

    public var target: Int {
        switch self {
        case .inARow15: 15; case .newWords10: 10; case .revive5: 5; case .rounds3: 3
        case .correct50: 50; case .fast10: 10; case .review20: 20; case .clearLevel: 1
        case .crossword10: 10
        case .spell8: 8
        }
    }

    public var title: String {
        switch self {
        case .inARow15: "Get 15 right in a row"
        case .newWords10: "Learn 10 new words"
        case .revive5: "Bring back 5 fading words"
        case .rounds3: "Play 3 rounds"
        case .correct50: "Get 50 answers right"
        case .fast10: "Answer 10 in under 2 seconds"
        case .review20: "Review 20 words"
        case .clearLevel: "Build a level on the tower"
        case .crossword10: "Fill in 10 crossword words"
        case .spell8: "Bake 8 words in the forn"
        }
    }

    /// Whether progress is the best single-round value (true) or a running total (false).
    public var isBest: Bool { self == .inARow15 }
}

public enum DailyGoals {
    public static let coinsEach = 20
    /// Coins for the first round of a day, on days without a gift.
    public static let dayCoins = 25
    /// A free cosmetic from the rotation on the 1st day played, then every this many days played (not in a row).
    public static let giftEvery = 5

    /// Three goals for a local day, picked by the date, not at random: the same day always gives the same three.
    /// The crossword goal joins the pool only once the crossword is open.
    /// "Bring back 5 fading words" only comes up when at least 5 words are fading.
    /// Once a shop is open, one of the three is always a shop goal.
    public static func goals(for day: String, crosswordOpen: Bool = false, fornOpen: Bool = false,
                             fadingCount: Int = .max) -> [DailyGoal] {
        let all = GoalKind.allCases.filter {
            (crosswordOpen || $0 != .crossword10) && (fornOpen || $0 != .spell8)
                && (fadingCount >= GoalKind.revive5.target || $0 != .revive5)
        }
        var h: UInt64 = 1469598103934665603
        for b in day.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        var r = SeededRandom(seed: h)
        var pool = all
        var picked: [GoalKind] = []
        while picked.count < 3 && !pool.isEmpty {
            picked.append(pool.remove(at: Int(r.next() % UInt64(pool.count))))
        }
        let shop = all.filter { $0 == .crossword10 || $0 == .spell8 }
        if !shop.isEmpty, !picked.contains(where: shop.contains), picked.count == 3 {
            picked[2] = shop[Int(r.next() % UInt64(shop.count))]
        }
        return picked.map { DailyGoal(date: day, goalId: $0.rawValue, target: $0.target) }
    }
}

extension DailyGoals {
    /// Swaps out a fading-words goal that can't be done any more: fewer words are fading than it still needs.
    /// The swap is fixed for the day (the first unused of a short list), so it never changes back and forth.
    public static func fit(_ goals: [DailyGoal], fadingCount: Int, crosswordOpen: Bool = false) -> [DailyGoal] {
        var out = goals
        for i in out.indices where out[i].kind == .revive5 && !out[i].claimed
            && fadingCount < out[i].target - out[i].progress {
            let used = Set(out.compactMap(\.kind))
            let spare: [GoalKind] = [.review20, .correct50, .rounds3, .fast10, .inARow15, .newWords10]
            guard let k = spare.first(where: { !used.contains($0) }) else { continue }
            out[i] = DailyGoal(date: out[i].date, goalId: k.rawValue, target: k.target)
        }
        return out
    }
}

/// What one finished round adds up to, for rewards.
public struct RoundStats: Sendable, Equatable {
    public var right = 0
    public var answered = 0
    public var bestInARow = 0
    public var newWords = 0
    public var revived = 0
    public var fast = 0
    public var reviewed = 0
    public var clearedLevel: Int?
    public var perfect = false
    public var firstAttempt = false
    public var points = 0
    public var rebuiltBlocks = 0
    /// A finished crossword.
    public var crosswordFinished = false
    /// The finished crossword was a day of El diari.
    public var dailyFinished = false
    /// Words solved in a crossword, for the daily goal.
    public var crosswordWords = 0
    /// Coins a finished crossword pays.
    public var crosswordCoins = 0
    /// A morning shift in the forn with someone served.
    public var fornadaFinished = false
    /// Words spelled in the forn, for the daily goal.
    public var fornadaWords = 0
    /// Coins a shift pays.
    public var fornadaCoins = 0
    public init() {}
}

public extension DailyGoal {
    var kind: GoalKind? { GoalKind(rawValue: goalId) }
    var done: Bool { progress >= target }

    /// Add one round. Returns true when this round finished the goal.
    mutating func add(_ s: RoundStats) -> Bool {
        guard let k = kind, !done else { return false }
        switch k {
        case .inARow15: progress = max(progress, s.bestInARow)
        case .newWords10: progress += s.newWords
        case .revive5: progress += s.revived
        case .rounds3: progress += 1
        case .correct50: progress += s.right
        case .fast10: progress += s.fast
        case .review20: progress += s.reviewed
        case .clearLevel: progress += s.clearedLevel == nil ? 0 : 1
        case .crossword10: progress += s.crosswordWords
        case .spell8: progress += s.fornadaWords
        }
        return done
    }
}
