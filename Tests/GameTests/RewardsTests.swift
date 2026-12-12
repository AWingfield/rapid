import Testing
import Foundation
@testable import Game
import Engine

@Suite struct ComboTests {
    @Test func quickAnswersRaiseTheMultiplierUpToFive() {
        var c = Combo()
        for _ in 0..<8 { c.record(correct: true, quick: true, lucky: false) }
        #expect(c.multiplier == 5)
        // 10 + 20 + 30 + 40 + 50 + 50 + 50 + 50
        #expect(c.points == 300)
    }

    @Test func aMissResetsAndSlowAnswersHold() {
        var c = Combo()
        c.record(correct: true, quick: true, lucky: false)
        c.record(correct: true, quick: false, lucky: false)
        #expect(c.multiplier == 2)
        c.record(correct: false, quick: true, lucky: false)
        #expect(c.multiplier == 1)
        #expect(c.inARow == 0)
        #expect(c.bestInARow == 2)
    }

    @Test func luckyCardsAreWorthTriple() {
        var c = Combo()
        let earned = c.record(correct: true, quick: false, lucky: true)
        #expect(earned == 30)
    }

    @Test func quickMeansFastestTwoThirds() {
        #expect(Combo.isQuick(responseMs: 6000, timerMs: 9000))
        #expect(!Combo.isQuick(responseMs: 6001, timerMs: 9000))
    }

    @Test func coinsAreOnePerTwentyPoints() {
        var c = Combo()
        for _ in 0..<4 { c.record(correct: true, quick: false, lucky: false) }
        #expect(c.coins == 2)
    }

    @Test func luckyIsAboutOneInThirtyAndNeverAFirstSight() {
        for seed in UInt64(0)..<200 {
            let l = LuckyCards(seed: seed)
            let hits = (0..<300).filter { l.isLucky(position: $0, firstSight: false) }.count
            #expect(hits == 10)
            #expect(!l.isLucky(position: l.offset, firstSight: true))
            #expect(l.offset >= 4)
        }
    }
}

@Suite struct PunchCardTests {
    @Test func holesPunchInOrderWithStamps() {
        var m = Milestone(track: Track.sessions.rawValue)
        let one = m.update(count: 1)
        #expect(one.map(\.hole) == [1])
        let p = m.update(count: 12)
        #expect(p.map(\.hole) == [2, 3])
        #expect(p.last?.stamp == .ink)
        #expect(m.stampsEarned == 1)
        let again = m.update(count: 12), back = m.update(count: 5)
        #expect(again.isEmpty)
        #expect(back.isEmpty, "Cards never go back")
        #expect(m.count == 12)
    }

    @Test func fullCardEndsWithGold() {
        var m = Milestone(track: Track.levelsCleared.rawValue)
        let p = m.update(count: 57)
        #expect(p.count == 10)
        #expect(p.last?.stamp == .gold)
        #expect(p.last?.completesCard == true)
        #expect(m.stampsEarned == 3)
        #expect(m.next == nil)
    }

    @Test func everyTrackHasTenRisingHoles() {
        for t in Track.allCases {
            #expect(t.holes.count == 10)
            #expect(zip(t.holes, t.holes.dropFirst()).allSatisfy { $0 < $1 })
        }
    }

    @Test func nextHoleProgress() {
        var m = Milestone(track: Track.daysPlayed.rawValue)
        _ = m.update(count: 5)  // holes 1 (1) and 2 (3) punched; next is 7
        let n = m.next!
        #expect(n.target == 7)
        #expect(abs(n.progress - 0.5) < 1e-9)
    }
}

@Suite struct CatalogueTests {
    @Test func idsAreUniqueAndEverySlotHasAStarter() {
        #expect(Set(Catalogue.all.map(\.id)).count == Catalogue.all.count)
        for slot in Slot.allCases { #expect(Catalogue.starters.contains { $0.slot == slot }) }
    }

    @Test func dailyBonusFollowsAFixedRotation() {
        var owned = Set(Catalogue.starters.map(\.id))
        var seen: [String] = []
        while let c = Catalogue.dailyBonus(owned: owned) {
            #expect(c.rarity == .common)
            seen.append(c.id); owned.insert(c.id)
        }
        #expect(seen == Catalogue.all.filter(\.inDailyRotation).map(\.id))
    }

    @Test func rareOnesComeOnlyFromMilestones() {
        for c in Catalogue.all where c.rarity == .rare || c.rarity == .legendary {
            if case .coins = c.rule { Issue.record("\(c.id) can be bought") }
        }
        // The one mythic is coins only, and a lot of them.
        let mythic = Catalogue.all.filter { $0.rarity == .mythic }
        #expect(mythic.map(\.id) == ["shirt.orpur"])
        #expect((Catalogue.price("shirt.orpur") ?? 0) >= 100_000)
        let p = [Punch(track: .daysPlayed, hole: 5)]
        #expect(Catalogue.unlocked(by: p).map(\.id) == ["finish.risograf"])
    }

    @Test func almostYoursPicksTheClosest() {
        var days = Milestone(track: Track.daysPlayed.rawValue); _ = days.update(count: 22)
        let a = AlmostYours.closest(milestones: [.daysPlayed: days], owned: Set(Catalogue.starters.map(\.id)), coins: 0)
        #expect(a.first?.cosmetic.id == "finish.risograf")
        #expect(a.first?.need == 30)
        #expect(a.count == 2)
    }
}

@Suite struct DailyGoalTests {
    @Test func threeDifferentGoalsAndTheSameEachTimeForADay() {
        let a = DailyGoals.goals(for: "2026-12-09")
        #expect(a.count == 3)
        #expect(Set(a.map(\.goalId)).count == 3)
        #expect(a == DailyGoals.goals(for: "2026-12-09"))
        let days = (1...28).map { String(format: "2026-02-%02d", $0) }
        #expect(Set(days.map { DailyGoals.goals(for: $0).map(\.goalId) }).count > 5, "Goals vary across days")
    }

    @Test func goalsAddUpAcrossRounds() {
        var g = DailyGoal(date: "d", goalId: GoalKind.correct50.rawValue, target: 50)
        var s = RoundStats(); s.right = 30
        let first = g.add(s), second = g.add(s), third = g.add(s)
        #expect(!first)
        #expect(second)
        #expect(g.progress == 60)
        #expect(!third, "Finishes once")
    }

    @Test func inARowIsTheBestSingleRound() {
        var g = DailyGoal(date: "d", goalId: GoalKind.inARow15.rawValue, target: 15)
        var s = RoundStats(); s.bestInARow = 9
        _ = g.add(s); _ = g.add(s)
        #expect(g.progress == 9)
    }
}

@Suite struct FestivalTests {
    var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; return c }
    func date(_ y: Int, _ m: Int, _ d: Int) -> Date { cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }

    @Test func windowsRunOverNewYear() {
        #expect(Festival.nadal.year(on: date(2026, 12, 20), cal) == 2026)
        #expect(Festival.nadal.year(on: date(2027, 1, 5), cal) == 2026)
        #expect(Festival.nadal.year(on: date(2027, 1, 7), cal) == nil)
        #expect(Festival.winter.year(on: date(2027, 2, 28), cal) == 2026)
        #expect(Festival.on(date(2026, 4, 23), cal) == [.santJordi, .spring])
        #expect(Festival.on(date(2026, 7, 10), cal) == [.summer])
    }

    @Test func playingInAFestivalEarnsItsCosmeticOncePerYearOnTheCard() {
        var l = Lifetime(), ms: [Track: Milestone] = [:], goals: [DailyGoal] = []
        var owned = Set(Catalogue.starters.map(\.id))
        func play(_ d: Date) -> RoundRewards {
            let r = Ledger.settle(RoundStats(), context: RewardContext(now: d, calendar: cal, topStrengthCount: 0, levelsClearedCount: 0),
                                  lifetime: &l, milestones: &ms, goals: &goals, owned: owned)
            owned.formUnion(r.unlocked.map(\.id)); if let b = r.dailyBonus { owned.insert(b.id) }
            return r
        }
        let first = play(date(2026, 12, 20))
        #expect(Set(first.unlocked.map(\.id)) == ["banner.estels", "placa.hivern"])
        #expect(ms[.festivals]?.count == 2)
        let again = play(date(2026, 12, 21))
        #expect(again.unlocked.isEmpty)
        #expect(ms[.festivals]?.count == 2)
        _ = play(date(2027, 12, 20))
        #expect(ms[.festivals]?.count == 4, "A new year counts again")
    }

    @Test func everyFestivalHasACosmeticAndIconsHaveAStarter() {
        let earned = Set(Catalogue.all.compactMap { c -> Festival? in if case .festival(let f) = c.rule { return f }; return nil })
        #expect(earned == Set(Festival.allCases))
        #expect(Catalogue.starters.contains { $0.id == "icon.dusk" })
        #expect(Catalogue.all.filter { $0.slot == .icon }.count == 6)
    }

    @Test func oldSavesWithoutFestivalsStillLoad() throws {
        var before = Lifetime(); before.sessions = 3
        let old = try JSONEncoder().encode(before)
        #expect(!String(decoding: old, as: UTF8.self).contains("festivals"), "Same shape as a save from before festivals")
        let l = try JSONDecoder().decode(Lifetime.self, from: old)
        #expect(l.sessions == 3 && l.festivals == nil)
    }
}
