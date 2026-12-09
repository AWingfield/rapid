import Testing
import Foundation
import Engine
@testable import Game

@Suite struct SnapshotTests {
    @Test func exportImportRoundTripIsIdentical() throws {
        let now = Date(timeIntervalSinceReferenceDate: 818_000_123.456789)
        let s = FSRSScheduler()
        var item = s.review(MemoryItem(cardId: "L01-01", now: now), grade: .good, at: now, deckDifficulty: 2)
        item.rightCount = 1
        let log = ReviewLogEntry(itemId: "L01-01", at: now, roundId: UUID(), roundKind: .warmUp, chosenAnswer: "Hola",
                                 correct: true, responseMs: 812, timerMs: nil, distractorTier: .a, grade: .good,
                                 freshnessBefore: 0)
        let snap = ProgressSnapshot(
            exportedAt: now, deckVersion: 1, items: [item], reviewLog: [log],
            confusions: [Confusion(cardId: "L01-01", confusedWithCardId: "L01-05", count: 2, lastAt: now)],
            levels: [LevelProgress(level: 1, cleared: true, bestScore: 28, attempts: 2, falls: 1, clearedAt: now)],
            profile: Profile(pace: .intense, timerScale: 1.3, coins: 120, equippedCosmetics: ["shirt": "colla-blava"], createdAt: now),
            milestones: [Milestone(track: "sessions", count: 12, holesPunched: 1)],
            unlocks: [Unlock(cosmeticId: "risograf", unlockedAt: now, source: "milestone")],
            dailyGoals: [DailyGoal(date: "2026-12-09", goalId: "combo15", target: 15, progress: 9)])
        let data = try snap.exportData()
        let back = try ProgressSnapshot.importData(data)
        #expect(back == snap)
        #expect(try back.exportData() == data)
    }

    @Test func newerFormatIsRefused() throws {
        let now = Date(timeIntervalSinceReferenceDate: 0)
        var snap = ProgressSnapshot(exportedAt: now, deckVersion: 1, items: [], reviewLog: [], confusions: [], levels: [],
                                    profile: Profile(createdAt: now), milestones: [], unlocks: [], dailyGoals: [])
        snap.format = 99
        #expect(throws: ProgressSnapshot.ImportError.newerFormat(99)) {
            try ProgressSnapshot.importData(try snap.exportData())
        }
    }
}
