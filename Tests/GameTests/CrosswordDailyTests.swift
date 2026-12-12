import Testing
import Foundation
import Engine
@testable import Game

@Suite struct CrosswordDailyTests {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return c
    }

    @Test func bandsOpenWithTheirLastLevel() {
        #expect(DailyBand.open(highestCleared: 9).isEmpty)
        #expect(DailyBand.open(highestCleared: 10) == [.one])
        #expect(DailyBand.open(highestCleared: 30) == [.one, .two])
        #expect(DailyBand.open(highestCleared: 57) == [.one, .two, .three])
        #expect(DailyBand.one.size == .mitja && DailyBand.three.size == .gran)
    }

    @Test func sameDayGivesTheSameGridAndOtherDaysDiffer() {
        let a = CrosswordDaily.puzzle(cards: XW.all, day: "2026-12-11", band: .one)
        let b = CrosswordDaily.puzzle(cards: XW.all, day: "2026-12-11", band: .one)
        let c = CrosswordDaily.puzzle(cards: XW.all, day: "2026-12-12", band: .one)
        #expect(a != nil && a == b)
        #expect(a?.words.map(\.answer) != c?.words.map(\.answer))
        #expect(a?.daily == "2026-12-11" && a?.band == 1)
    }

    @Test func wordsComeOnlyFromTheBandAndNeverGiveTheAnswerAway() {
        let byId = Dictionary(uniqueKeysWithValues: XW.all.map { ($0.id, $0) })
        for band in DailyBand.allCases {
            let cands = CrosswordDaily.candidates(cards: XW.all, band: band, seed: CrosswordDaily.seed(day: "2026-12-11", band: band))
            #expect(cands.allSatisfy { byId[$0.cardId]!.level <= band.lastLevel })
            #expect(cands.allSatisfy { byId[$0.cardId]!.sameAsEnglish != true && !$0.clue.isEmpty })
        }
    }

    /// Every day on the rack for the first few months makes a full, legal grid.
    @Test(arguments: DailyBand.allCases)
    func everyDayMakesAGoodGrid(band: DailyBand) {
        var cal = Self.calendar
        cal.timeZone = TimeZone(identifier: "UTC")!
        let start = CrosswordDaily.date(CrosswordDaily.firstDay, cal)!
        let days = (0..<45).map { TowerSupport.day(cal.date(byAdding: .day, value: $0 * 8, to: start)!, cal) }
        let minimum = band.size == .gran ? 18 : 13
        for day in days {
            guard let p = CrosswordDaily.puzzle(cards: XW.all, day: day, band: band) else {
                Issue.record("no grid on \(day) for band \(band.rawValue)"); continue
            }
            #expect(p.words.count >= minimum, "\(day) band \(band.rawValue): \(p.words.count) words")
            XW.checkRules(p)
        }
    }

    @Test func playerCluesTurnCatalanOnlyForStrongWordsOrExpert() {
        let shared = CrosswordDaily.puzzle(cards: XW.all, day: "2026-12-11", band: .two)!
        let withCa = shared.words.filter(\.inCatalan)
        #expect(!withCa.isEmpty)
        let strong: Set<String> = [withCa[0].cardId]
        let mine = CrosswordDaily.personal(shared, strong: strong, expert: false)
        #expect(mine.words.filter(\.inCatalan).map(\.cardId) == [withCa[0].cardId])
        #expect(!mine.expert)
        let expert = CrosswordDaily.personal(shared, strong: [], expert: true)
        #expect(expert.words.filter(\.inCatalan).count == withCa.count && expert.expert)
        // The grid itself never changes.
        #expect(mine.solution == shared.solution)
    }

    @Test func rackRunsFromTheFirstDayToToday() {
        let days = CrosswordDaily.days(through: "2027-01-02", calendar: Self.calendar)
        #expect(days.first == "2026-12-01" && days.last == "2027-01-02" && days.count == 33)
        #expect(CrosswordDaily.days(through: "2026-11-30", calendar: Self.calendar).isEmpty)
    }

    @Test func aFinishedDailyPunchesItsOwnCard() {
        var s = RoundStats()
        s.crosswordFinished = true
        s.dailyFinished = true
        var life = Lifetime(), ms: [Track: Milestone] = [:], goals: [DailyGoal] = []
        let ctx = RewardContext(now: G.t0, calendar: G.utc, topStrengthCount: 0, levelsClearedCount: 10, crosswordOpen: true)
        let r = Ledger.settle(s, context: ctx, lifetime: &life, milestones: &ms, goals: &goals, owned: [])
        #expect(r.punches.contains(Punch(track: .dailies, hole: 1)))
        #expect(r.punches.contains(Punch(track: .crosswords, hole: 1)))
    }
}

@Suite struct FadingGoalTests {
    @Test func fadingGoalOnlyWhenEnoughWordsFade() {
        let days = (1...200).map { "2027-02-\($0)" }
        #expect(days.contains { DailyGoals.goals(for: $0, fadingCount: 12).contains { $0.kind == .revive5 } })
        #expect(!days.contains { DailyGoals.goals(for: $0, fadingCount: 4).contains { $0.kind == .revive5 } })
    }

    @Test func anOutOfReachFadingGoalIsSwapped() {
        let goals = [DailyGoal(date: "d", goalId: "revive5", target: 5), DailyGoal(date: "d", goalId: "review20", target: 20),
                     DailyGoal(date: "d", goalId: "rounds3", target: 3)]
        let fixed = DailyGoals.fit(goals, fadingCount: 0)
        #expect(fixed.map(\.goalId) == ["correct50", "review20", "rounds3"])
        // Enough fading words: it stays. Partly done: it only needs what's left.
        #expect(DailyGoals.fit(goals, fadingCount: 5).map(\.goalId) == goals.map(\.goalId))
        var half = goals; half[0].progress = 3
        #expect(DailyGoals.fit(half, fadingCount: 2)[0].goalId == "revive5")
    }
}
