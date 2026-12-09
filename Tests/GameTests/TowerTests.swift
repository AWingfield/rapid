import Testing
import Foundation
import Engine
import ContentKit
@testable import Game

enum G {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let deck: Deck = {
        let text = try! String(contentsOf: root.appendingPathComponent("Content/items.csv"), encoding: .utf8)
        return Deck(try! DeckValidator.build(csv: text).get().filter { $0.level <= 10 })
    }()
    static let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
    static let t0 = Date(timeIntervalSince1970: 1_796_817_600)  // 2026-12-09 12:00 UTC

    /// Items for a level at a given freshness: stability 10 days, reviewed so R hits the target now.
    static func level(_ n: Int, freshness r: Double, now: Date = t0) -> [String: MemoryItem] {
        let days = 10 * (pow(r, -2) - 1) * 81 / 19
        var out: [String: MemoryItem] = [:]
        for c in deck.cards(level: n) {
            var i = MemoryItem(cardId: c.id, now: now)
            i.state = .review; i.stability = 10; i.difficulty = 5; i.reps = 3
            i.lastReview = now.addingTimeInterval(-days * 86_400); i.due = i.lastReview!.addingTimeInterval(10 * 86_400)
            i.firstSeenAt = i.lastReview; i.rightCount = 3
            out[c.id] = i
        }
        return out
    }

    static func items(_ levels: [Int: Double], now: Date = t0) -> [String: MemoryItem] {
        levels.reduce(into: [:]) { acc, kv in acc.merge(level(kv.key, freshness: kv.value, now: now)) { a, _ in a } }
    }

    static func foundations(_ cleared: Set<Int>) -> Foundations {
        Foundations(deck: deck, clearedLevels: cleared, scheduler: FSRSScheduler())
    }
}

@Suite struct TowerTests {
    let now = G.t0
    let old: [Int: Date] = Dictionary(uniqueKeysWithValues: (1...10).map { ($0, G.t0.addingTimeInterval(-30 * 86_400)) })

    @Test func blockStatesFollowFreshness() {
        let f = G.foundations([1, 2, 3, 4])
        let items = G.items([1: 0.95, 2: 0.80, 3: 0.65, 4: 0.50])
        #expect(f.blockState(level: 1, items: items, at: now) == .crisp)
        #expect(f.blockState(level: 2, items: items, at: now) == .faded)
        #expect(f.blockState(level: 3, items: items, at: now) == .cracked)
        #expect(f.blockState(level: 4, items: items, at: now) == .loose)
    }

    @Test func looseBlockBringsDownEverythingAbove() {
        let f = G.foundations(Set(1...6))
        let items = G.items([1: 0.95, 2: 0.95, 3: 0.50, 4: 0.95, 5: 0.40, 6: 0.95])
        var t = TowerSupport()
        t.lastOpenAt = now.addingTimeInterval(-86_400)
        #expect(t.checkOnOpen(at: now, calendar: G.utc, foundations: f, items: items, clearedAt: old) == .fell(level: 3))
        #expect(t.isDown)
        #expect(t.look(level: 2, nextLevel: 7, cleared: true, at: now, calendar: G.utc, foundations: f, items: items) == .cleared(.crisp))
        #expect(t.look(level: 3, nextLevel: 7, cleared: true, at: now, calendar: G.utc, foundations: f, items: items) == .cleared(.loose))
        #expect(t.look(level: 4, nextLevel: 7, cleared: true, at: now, calendar: G.utc, foundations: f, items: items) == .fallen(.crisp))
        #expect(t.look(level: 7, nextLevel: 7, cleared: false, at: now, calendar: G.utc, foundations: f, items: items) == .next)
        #expect(t.look(level: 8, nextLevel: 7, cleared: false, at: now, calendar: G.utc, foundations: f, items: items) == .locked)
    }

    @Test func checkedAtMostOnceADay() {
        let f = G.foundations([1, 2])
        var t = TowerSupport()
        t.lastOpenAt = now.addingTimeInterval(-3600)
        _ = t.checkOnOpen(at: now, calendar: G.utc, foundations: f, items: G.items([1: 0.95, 2: 0.95]), clearedAt: old)
        let later = now.addingTimeInterval(3600)
        #expect(t.checkOnOpen(at: later, calendar: G.utc, foundations: f, items: G.items([1: 0.4, 2: 0.95]), clearedAt: old) == .nothing)
        #expect(!t.isDown)
    }

    @Test func newBlocksCantBeLoose() {
        let f = G.foundations([1, 2])
        var t = TowerSupport()
        t.lastOpenAt = now.addingTimeInterval(-3600)
        let recent: [Int: Date] = [1: now.addingTimeInterval(-86_400), 2: now.addingTimeInterval(-86_400)]
        #expect(t.checkOnOpen(at: now, calendar: G.utc, foundations: f, items: G.items([1: 0.4, 2: 0.95]), clearedAt: recent) == .nothing)
    }

    @Test func backFromABreakNothingFalls() {
        let f = G.foundations([1, 2])
        let items = G.items([1: 0.4, 2: 0.95])
        var t = TowerSupport()
        t.lastOpenAt = now.addingTimeInterval(-8 * 86_400)
        #expect(t.checkOnOpen(at: now, calendar: G.utc, foundations: f, items: items, clearedAt: old) == .welcomeBack)
        #expect(!t.isDown)
        #expect(t.look(level: 1, nextLevel: 3, cleared: true, at: now, calendar: G.utc, foundations: f, items: items) == .cleared(.cracked))
        // Falls start again the next day.
        let tomorrow = now.addingTimeInterval(86_400)
        #expect(t.checkOnOpen(at: tomorrow, calendar: G.utc, foundations: f, items: G.items([1: 0.4, 2: 0.95], now: tomorrow), clearedAt: old) == .fell(level: 1))
    }

    @Test func rebuildLocksInAndCascades() {
        let f = G.foundations(Set(1...5))
        var t = TowerSupport()
        t.fallenFrom = 2
        // Still loose: nothing changes.
        #expect(t.afterRebuild(at: now, foundations: f, items: G.items([1: 0.95, 2: 0.6, 3: 0.9, 4: 0.9, 5: 0.9])).isEmpty)
        #expect(t.fallenFrom == 2)
        // Level 2 fixed; 3 is fine, 4 is weak, so 4 becomes the next rebuild.
        let back = t.afterRebuild(at: now, foundations: f, items: G.items([1: 0.95, 2: 0.9, 3: 0.8, 4: 0.5, 5: 0.9]))
        #expect(back == [2, 3])
        #expect(t.fallenFrom == 4)
        #expect(t.afterRebuild(at: now, foundations: f, items: G.items([1: 0.95, 2: 0.9, 3: 0.8, 4: 0.9, 5: 0.75])) == [4, 5])
        #expect(!t.isDown)
    }
}

@Suite struct NotificationTests {
    let now = G.t0  // 12:00
    var on: NotificationSettings { var s = NotificationSettings(); s.consent = .yes; return s }

    func plan(_ p: NotificationPlanner, _ f: DayForecast) -> [PlannedNotification] {
        p.plan(from: now, calendar: G.utc) { _ in f }
    }

    @Test func nothingBeforeOptIn() {
        #expect(plan(NotificationPlanner(settings: NotificationSettings()), DayForecast(dueCount: 50)).isEmpty)
    }

    @Test func atMostOneADayAtSendTime() {
        let out = plan(NotificationPlanner(settings: on), DayForecast(dueCount: 18, crackingLevels: [], wobblingLevels: [2]))
        #expect(out.count == 7)
        let days = Set(out.map { G.utc.startOfDay(for: $0.at) })
        #expect(days.count == out.count)
        for n in out { #expect(G.utc.component(.hour, from: n.at) == 18) }
    }

    @Test func noneInQuietHours() {
        var s = on
        s.sendMinute = 22 * 60
        #expect(plan(NotificationPlanner(settings: s), DayForecast(dueCount: 18)).isEmpty)
        var p = NotificationPlanner(settings: on)
        p.preferredMinute = 23 * 60  // falls back to the send time
        for n in plan(p, DayForecast(dueCount: 18)) {
            let m = G.utc.component(.hour, from: n.at) * 60 + G.utc.component(.minute, from: n.at)
            #expect(!on.isQuiet(minute: m))
        }
    }

    @Test func priorityOrder() {
        let p = NotificationPlanner(settings: on)
        #expect(plan(p, DayForecast(dueCount: 40, crackingLevels: [3], wobblingLevels: [5], festival: "Sant Jordi")).first?.kind == .wobbling)
        #expect(plan(p, DayForecast(dueCount: 40, crackingLevels: [3], festival: "Sant Jordi")).first?.kind == .cracking)
        #expect(plan(p, DayForecast(dueCount: 40, festival: "Sant Jordi")).first?.kind == .fading)
        #expect(plan(p, DayForecast(dueCount: 4, festival: "Sant Jordi")).first?.kind == .festival)
        #expect(plan(p, DayForecast(dueCount: 9)).isEmpty)
        #expect(plan(p, DayForecast(dueCount: 40, playedThatDay: true)).isEmpty)
    }

    @Test func crackingAtMostEveryThreeDaysPerBlock() {
        let out = plan(NotificationPlanner(settings: on), DayForecast(dueCount: 0, crackingLevels: [3]))
        #expect(out.count == 3)  // days 0, 3, 6
    }

    @Test func copy() {
        let p = NotificationPlanner(settings: on)
        #expect(plan(p, DayForecast(dueCount: 18)).first?.body == "18 words are fading. A quick round brings them back.")
        #expect(plan(p, DayForecast(dueCount: 34)).first?.body == "About 30 words are fading. A quick round brings them back.")
        #expect(plan(p, DayForecast(dueCount: 0, crackingLevels: [3])).first?.body == "Level 3 is starting to crack. Two minutes fixes it.")
    }

    @Test func backoffAfterThreeIgnored() {
        let p = NotificationPlanner(settings: on, ignoredInARow: 3)
        #expect(plan(p, DayForecast(dueCount: 20)).count == 1)
    }

    @Test func askingRules() {
        var s = NotificationSettings()
        #expect(!s.shouldAsk(afterFirstSummary: false, highestCleared: 0))
        #expect(s.shouldAsk(afterFirstSummary: true, highestCleared: 0))
        s.consent = .notNow
        #expect(!s.shouldAsk(afterFirstSummary: true, highestCleared: 4))
        #expect(s.shouldAsk(afterFirstSummary: true, highestCleared: 5))
        s.consent = .notNowTwice
        #expect(!s.shouldAsk(afterFirstSummary: true, highestCleared: 30))
    }
}
