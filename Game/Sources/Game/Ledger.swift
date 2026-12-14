import Foundation
import Engine

/// Running totals that feed the punch cards. Stored once, never reset.
public struct Lifetime: Codable, Sendable, Equatable {
    public var sessions = 0
    public var days: [String] = []
    public var fast = 0
    public var correct = 0
    public var rescued = 0
    public var perfectRuns = 0
    public var secrets: [String] = []
    public var lastPlayedAt: Date?
    public var newWordsDay: String?
    public var newWordsThatDay = 0
    public var dailyBonusDay: String?
    /// Festivals and seasons played, as "festival|year". Optional so saves from before it still load.
    public var festivals: [String]?
    public init() {}
}

/// What the world looked like when the round ended.
public struct RewardContext: Sendable {
    public var now: Date
    public var calendar: Calendar
    public var topStrengthCount: Int
    public var levelsClearedCount: Int
    public var carregat: Bool
    public var descarregat: Bool
    /// The crossword is open, so its daily goal can come up.
    public var crosswordOpen: Bool
    /// Words below the cracked line right now: the fading-words goal needs enough of them.
    public var fadingCount: Int
    /// The forn is open, so its daily goal can come up.
    public var fornOpen: Bool = false

    public init(now: Date, calendar: Calendar, topStrengthCount: Int, levelsClearedCount: Int,
                carregat: Bool = false, descarregat: Bool = false, crosswordOpen: Bool = false, fadingCount: Int = .max) {
        self.fadingCount = fadingCount
        self.now = now; self.calendar = calendar; self.topStrengthCount = topStrengthCount
        self.levelsClearedCount = levelsClearedCount; self.carregat = carregat; self.descarregat = descarregat
        self.crosswordOpen = crosswordOpen
    }

    var day: String { TowerSupport.day(now, calendar) }
}

/// Everything one round earned.
public struct RoundRewards: Sendable, Equatable {
    public var roundCoins = 0
    public var goalCoins = 0
    public var bonusCoins = 0
    public var punches: [Punch] = []
    public var unlocked: [Cosmetic] = []
    public var goalsDone: [GoalKind] = []
    public var dailyBonus: Cosmetic?
    public var secretsFound: [SecretTask] = []
    public var totalCoins: Int { roundCoins + goalCoins + bonusCoins }
    public init() {}

    /// The one punch the summary shows: the biggest one (a gold seal beats a stamp beats a plain hole).
    public var headlinePunch: Punch? {
        punches.max { a, b in (a.stamp.map(rank) ?? 0, a.hole) < (b.stamp.map(rank) ?? 0, b.hole) }
    }
    private func rank(_ s: Stamp) -> Int { switch s { case .ink: 1; case .colour: 2; case .gold: 3 } }

    /// Everything two rounds earned, for a summary of a whole session.
    public func adding(_ other: RoundRewards) -> RoundRewards {
        var r = self
        r.roundCoins += other.roundCoins
        r.goalCoins += other.goalCoins
        r.bonusCoins += other.bonusCoins
        r.punches += other.punches
        r.unlocked += other.unlocked.filter { u in !r.unlocked.contains { $0.id == u.id } }
        r.goalsDone += other.goalsDone.filter { !r.goalsDone.contains($0) }
        r.dailyBonus = r.dailyBonus ?? other.dailyBonus
        r.secretsFound += other.secretsFound.filter { !r.secretsFound.contains($0) }
        return r
    }
}

/// Settles a finished round into coins, punch cards, goals and unlocks. Pure, so it can be tested.
public enum Ledger {
    public static func settle(_ s: RoundStats, context c: RewardContext, lifetime l: inout Lifetime,
                              milestones: inout [Track: Milestone], goals: inout [DailyGoal],
                              owned: Set<String>) -> RoundRewards {
        var r = RoundRewards()
        let day = c.day
        let cal = c.calendar

        // Secrets first, since some look at the previous visit.
        var found: [SecretTask] = []
        let comps = cal.dateComponents([.month, .day, .hour], from: c.now)
        if comps.month == 4 && comps.day == 23 { found.append(.santJordi) }
        if comps.month == 6 && comps.day == 23 { found.append(.santJoan) }
        if s.bestInARow >= 30 { found.append(.combo30) }
        if let h = comps.hour, h < 7, h >= 4 { found.append(.earlyBird) }
        if let h = comps.hour, h >= 23 { found.append(.nightOwl) }
        if s.perfect && s.firstAttempt { found.append(.perfectFirstTry) }
        if let lv = s.clearedLevel, TowerStage.pomDeDalt.levels.contains(lv) { found.append(.pomDeDalt) }
        if l.newWordsDay == day { l.newWordsThatDay += s.newWords } else { l.newWordsDay = day; l.newWordsThatDay = s.newWords }
        if l.newWordsThatDay >= 50 { found.append(.fiftyWordsDay) }
        if let last = l.lastPlayedAt, c.now.timeIntervalSince(last) >= 30 * 86_400 { found.append(.comeBack) }
        if s.rebuiltBlocks > 0 { found.append(.rebuildTower) }
        r.secretsFound = found.filter { !l.secrets.contains($0.rawValue) }
        l.secrets += r.secretsFound.map(\.rawValue)

        // Totals.
        l.sessions += 1
        if !l.days.contains(day) { l.days.append(day) }
        l.fast += s.fast
        l.correct += s.right
        l.rescued += s.revived + 5 * s.rebuiltBlocks
        if s.perfect { l.perfectRuns += 1 }
        l.lastPlayedAt = c.now
        var seen = l.festivals ?? []
        for f in Festival.on(c.now, cal) {
            if let y = f.year(on: c.now, cal), !seen.contains("\(f.rawValue)|\(y)") { seen.append("\(f.rawValue)|\(y)") }
        }
        if !seen.isEmpty { l.festivals = seen }

        var counts: [Track: Int] = [
            .sessions: l.sessions, .daysPlayed: l.days.count, .topStrength: c.topStrengthCount,
            .perfectRuns: l.perfectRuns, .fastAnswers: l.fast, .levelsCleared: c.levelsClearedCount,
            .correctAnswers: l.correct, .rescued: l.rescued, .secret: l.secrets.count,
            .festivals: seen.count,
        ]
        if s.crosswordFinished { counts[.crosswords] = (milestones[.crosswords]?.count ?? 0) + 1 }
        if s.dailyFinished { counts[.dailies] = (milestones[.dailies]?.count ?? 0) + 1 }
        if s.fornadaFinished { counts[.jocs] = (milestones[.jocs]?.count ?? 0) + 1 }
        for (t, n) in counts {
            var m = milestones[t] ?? Milestone(track: t.rawValue)
            r.punches += m.update(count: n)
            milestones[t] = m
        }
        r.punches.sort { ($0.track.rawValue, $0.hole) < ($1.track.rawValue, $1.hole) }

        // Unlocks.
        var newlyOwned = owned
        for cos in Catalogue.unlocked(by: r.punches) + Catalogue.unlocked(on: c.now, cal) where !newlyOwned.contains(cos.id) {
            r.unlocked.append(cos); newlyOwned.insert(cos.id)
        }
        if c.carregat, let t = Catalogue.byId["trophy.carregat"], !newlyOwned.contains(t.id) { r.unlocked.append(t); newlyOwned.insert(t.id) }
        if c.descarregat, let t = Catalogue.byId["finish.trencadis"], !newlyOwned.contains(t.id) { r.unlocked.append(t); newlyOwned.insert(t.id) }

        // Daily bonus: the first round of each day. A gift on day 1 and every 5th day played after, coins otherwise.
        if l.dailyBonusDay != day {
            l.dailyBonusDay = day
            let giftDay = (l.days.count - 1) % DailyGoals.giftEvery == 0
            if giftDay, let b = Catalogue.dailyBonus(owned: newlyOwned) { r.dailyBonus = b; newlyOwned.insert(b.id) }
            else { r.bonusCoins = DailyGoals.dayCoins }
        }

        // Daily goals.
        if !goals.contains(where: { $0.date == day }) {
            goals = DailyGoals.goals(for: day, crosswordOpen: c.crosswordOpen, fornOpen: c.fornOpen, fadingCount: c.fadingCount)
        }
        goals.removeAll { $0.date != day }
        // A fading-words goal that was out of reach before this round is shown as its swap, so count that.
        goals = DailyGoals.fit(goals, fadingCount: c.fadingCount == .max ? .max : c.fadingCount + s.revived, crosswordOpen: c.crosswordOpen)
        for i in goals.indices where goals[i].add(s) {
            if let k = goals[i].kind { r.goalsDone.append(k) }
            goals[i].claimed = true
            r.goalCoins += DailyGoals.coinsEach
        }
        goals = DailyGoals.fit(goals, fadingCount: c.fadingCount, crosswordOpen: c.crosswordOpen)

        r.roundCoins = s.points / Combo.pointsPerCoin + s.crosswordCoins + s.fornadaCoins
        return r
    }
}
