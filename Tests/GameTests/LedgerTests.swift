import Testing
import Foundation
@testable import Game
import Engine

@Suite struct LedgerTests {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    func at(_ s: String) -> Date { ISO8601DateFormatter().date(from: s)! }

    func settle(_ s: RoundStats, _ now: Date, _ l: inout Lifetime, _ m: inout [Track: Milestone], _ g: inout [DailyGoal],
                owned: Set<String> = Set(Catalogue.starters.map(\.id)), top: Int = 0, cleared: Int = 0) -> RoundRewards {
        Ledger.settle(s, context: RewardContext(now: now, calendar: cal, topStrengthCount: top, levelsClearedCount: cleared),
                      lifetime: &l, milestones: &m, goals: &g, owned: owned)
    }

    @Test func firstRoundPunchesSessionsAndDaysAndGivesTheDailyBonus() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        var s = RoundStats(); s.right = 8; s.newWords = 8; s.points = 120
        let r = settle(s, at("2026-12-09T12:00:00Z"), &l, &m, &g)
        #expect(r.punches.contains(Punch(track: .sessions, hole: 1)))
        #expect(r.punches.contains(Punch(track: .daysPlayed, hole: 1)))
        #expect(r.dailyBonus?.id == Catalogue.dailyBonus(owned: Set(Catalogue.starters.map(\.id)))?.id)
        #expect(r.roundCoins == 6)
        #expect(g.count == 3)
    }

    @Test func sessionRewardsAddUpAcrossRounds() {
        var a = RoundRewards(); a.roundCoins = 10; a.goalCoins = 5
        a.punches = [Punch(track: .sessions, hole: 3)]
        a.unlocked = [Catalogue.all[0]]
        var b = RoundRewards(); b.roundCoins = 7; b.bonusCoins = 2
        b.punches = [Punch(track: .sessions, hole: 4)]
        b.unlocked = [Catalogue.all[0], Catalogue.all[1]]
        b.dailyBonus = Catalogue.all[2]
        let r = a.adding(b)
        #expect(r.totalCoins == 24)
        #expect(r.punches.count == 2)
        #expect(r.headlinePunch == Punch(track: .sessions, hole: 3))
        #expect(r.unlocked.map(\.id) == [Catalogue.all[0].id, Catalogue.all[1].id])
        #expect(r.dailyBonus?.id == Catalogue.all[2].id)
    }

    @Test func dailyBonusOnlyOnceADay() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        _ = settle(RoundStats(), at("2026-12-09T09:00:00Z"), &l, &m, &g)
        let second = settle(RoundStats(), at("2026-12-09T18:00:00Z"), &l, &m, &g)
        #expect(second.dailyBonus == nil)
        let next = settle(RoundStats(), at("2026-12-10T09:00:00Z"), &l, &m, &g)
        #expect(next.dailyBonus == nil, "Day 2 pays coins, not a gift")
        #expect(next.bonusCoins == DailyGoals.dayCoins)
        #expect(l.days.count == 2)
        for d in 11...14 { _ = settle(RoundStats(), at("2026-12-\(d)T09:00:00Z"), &l, &m, &g) }
        #expect(l.days.count == 6)
        let sixth = settle(RoundStats(), at("2026-12-14T19:00:00Z"), &l, &m, &g)
        #expect(sixth.dailyBonus == nil, "Already had today's bonus")
    }

    @Test func daysPlayedNeverNeedsConsecutiveDays() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        for d in ["2026-01-01", "2026-02-10", "2026-05-05"] { _ = settle(RoundStats(), at("\(d)T10:00:00Z"), &l, &m, &g) }
        #expect(m[.daysPlayed]?.count == 3)
        #expect(m[.daysPlayed]?.holesPunched == 2)
    }

    @Test func rebuiltBlockCountsAsFiveRescued() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        var s = RoundStats(); s.revived = 6; s.rebuiltBlocks = 1
        let r = settle(s, at("2026-12-09T12:00:00Z"), &l, &m, &g)
        #expect(l.rescued == 11)
        #expect(r.punches.contains(Punch(track: .rescued, hole: 1)))
        #expect(r.secretsFound.contains(.rebuildTower))
    }

    @Test func secretsAreFoundOnce() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        let a = settle(RoundStats(), at("2027-04-23T12:00:00Z"), &l, &m, &g)
        #expect(a.secretsFound == [.santJordi])
        let b = settle(RoundStats(), at("2027-04-23T13:00:00Z"), &l, &m, &g)
        #expect(b.secretsFound.isEmpty)
        #expect(m[.secret]?.holesPunched == 1)
    }

    @Test func milestoneUnlocksArrive() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        l.days = (1...29).map { String(format: "2026-01-%02d", $0) }
        let r = settle(RoundStats(), at("2026-12-09T12:00:00Z"), &l, &m, &g)
        #expect(r.unlocked.map(\.id).contains("finish.risograf"))
    }

    @Test func goalsPayTwentyCoinsAndResetEachDay() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        var s = RoundStats()
        s.right = 60; s.newWords = 12; s.revived = 6; s.fast = 12; s.reviewed = 25; s.bestInARow = 20; s.clearedLevel = 3
        _ = settle(RoundStats(), at("2026-12-09T08:00:00Z"), &l, &m, &g)
        _ = settle(RoundStats(), at("2026-12-09T08:10:00Z"), &l, &m, &g)
        let r = settle(s, at("2026-12-09T09:00:00Z"), &l, &m, &g)
        #expect(r.goalsDone.count == 3)
        #expect(r.goalCoins == 60)
        let again = settle(s, at("2026-12-09T10:00:00Z"), &l, &m, &g)
        #expect(again.goalCoins == 0)
        _ = settle(RoundStats(), at("2026-12-10T10:00:00Z"), &l, &m, &g)
        #expect(g.allSatisfy { $0.date == "2026-12-10" })
    }

    @Test func summitTrophies() {
        var l = Lifetime(), m: [Track: Milestone] = [:], g: [DailyGoal] = []
        let r = Ledger.settle(RoundStats(), context: RewardContext(now: at("2026-12-09T12:00:00Z"), calendar: cal,
                              topStrengthCount: 0, levelsClearedCount: 57, carregat: true, descarregat: true),
                              lifetime: &l, milestones: &m, goals: &g, owned: [])
        #expect(r.unlocked.map(\.id).contains("trophy.carregat"))
        #expect(r.unlocked.map(\.id).contains("finish.trencadis"))
        #expect(r.headlinePunch?.stamp == .gold)
    }
}
