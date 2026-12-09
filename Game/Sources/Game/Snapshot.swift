import Foundation
import Engine

/// Everything the player has done, except the cards themselves.
/// Export writes one of these as JSON; import replaces current progress with it.
public struct ProgressSnapshot: Codable, Sendable, Equatable {
    public static let currentFormat = 1

    public var format: Int
    public var exportedAt: Date
    public var deckVersion: Int
    public var items: [MemoryItem]
    public var reviewLog: [ReviewLogEntry]
    public var confusions: [Confusion]
    public var levels: [LevelProgress]
    public var profile: Profile
    public var milestones: [Milestone]
    public var unlocks: [Unlock]
    public var dailyGoals: [DailyGoal]

    public init(exportedAt: Date, deckVersion: Int, items: [MemoryItem], reviewLog: [ReviewLogEntry],
                confusions: [Confusion], levels: [LevelProgress], profile: Profile, milestones: [Milestone],
                unlocks: [Unlock], dailyGoals: [DailyGoal]) {
        format = Self.currentFormat
        self.exportedAt = exportedAt; self.deckVersion = deckVersion; self.items = items; self.reviewLog = reviewLog
        self.confusions = confusions; self.levels = levels; self.profile = profile; self.milestones = milestones
        self.unlocks = unlocks; self.dailyGoals = dailyGoals
    }

    public enum ImportError: Error, Equatable {
        case newerFormat(Int)
    }

    /// Dates are written as exact numbers so a round trip is identical.
    public func exportData() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .deferredToDate
        return try e.encode(self)
    }

    public static func importData(_ data: Data) throws -> ProgressSnapshot {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .deferredToDate
        let snap = try d.decode(ProgressSnapshot.self, from: data)
        if snap.format > currentFormat { throw ImportError.newerFormat(snap.format) }
        return snap
    }

    public var suggestedFileName: String { "rapid-progress.json" }
}
