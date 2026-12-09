import Foundation

public enum Direction: String, Codable, Sendable {
    case enToCa
    // caToEn is planned; the field exists so it can be added without a migration.
}

public enum MemoryState: String, Codable, Sendable {
    case new, learning, review, relearning
}

public enum Grade: Int, Codable, Sendable, Comparable, CaseIterable {
    case again = 1, hard, good, easy
    public static func < (a: Grade, b: Grade) -> Bool { a.rawValue < b.rawValue }
}

public enum RoundKind: String, Codable, Sendable {
    case warmUp, speedRun, review, blitz
}

public enum DistractorTier: String, Codable, Sendable {
    case a, b, c
}

/// FSRS memory state for one card in one direction. Freshness is computed, never stored.
public struct MemoryItem: Codable, Sendable, Hashable {
    public var cardId: String
    public var direction: Direction
    public var state: MemoryState
    public var stability: Double
    public var difficulty: Double
    public var due: Date
    public var lastReview: Date?
    public var reps: Int
    public var lapses: Int
    public var firstSeenAt: Date?
    // Engine bookkeeping
    public var learningSteps: Int
    public var scheduledDays: Double
    public var elapsedDays: Double
    public var rightCount: Int
    public var missCount: Int
    public var lastAskedAt: Date?
    public var extraHookShown: Bool

    public init(cardId: String, direction: Direction = .enToCa, now: Date) {
        self.cardId = cardId; self.direction = direction; state = .new
        stability = 0; difficulty = 0; due = now; lastReview = nil; reps = 0; lapses = 0
        firstSeenAt = nil; learningSteps = 0; scheduledDays = 0; elapsedDays = 0
        rightCount = 0; missCount = 0; lastAskedAt = nil; extraHookShown = false
    }

    /// Met = answered at least once (graded). Unmet items have no freshness.
    public var isMet: Bool { state != .new }
    public var isSeen: Bool { firstSeenAt != nil }
    /// In the learning pool: seen but not yet answered right twice.
    public var inLearningPool: Bool { isSeen && rightCount < 2 }
}

/// One answer. Kept for future personal FSRS weights and for export.
public struct ReviewLogEntry: Codable, Sendable, Hashable {
    public var itemId: String
    public var at: Date
    public var roundId: UUID
    public var roundKind: RoundKind
    public var chosenAnswer: String
    public var correct: Bool
    public var responseMs: Int
    public var timerMs: Int?
    public var distractorTier: DistractorTier?
    /// Nil for a first sight, which is logged but not graded.
    public var grade: Grade?
    public var freshnessBefore: Double?

    public init(itemId: String, at: Date, roundId: UUID, roundKind: RoundKind, chosenAnswer: String,
                correct: Bool, responseMs: Int, timerMs: Int?, distractorTier: DistractorTier?,
                grade: Grade?, freshnessBefore: Double?) {
        self.itemId = itemId; self.at = at; self.roundId = roundId; self.roundKind = roundKind
        self.chosenAnswer = chosenAnswer; self.correct = correct; self.responseMs = responseMs
        self.timerMs = timerMs; self.distractorTier = distractorTier; self.grade = grade
        self.freshnessBefore = freshnessBefore
    }
}

/// Written when a wrong option is picked.
public struct Confusion: Codable, Sendable, Hashable {
    public var cardId: String
    public var confusedWithCardId: String
    public var count: Int
    public var lastAt: Date

    public init(cardId: String, confusedWithCardId: String, count: Int = 1, lastAt: Date) {
        self.cardId = cardId; self.confusedWithCardId = confusedWithCardId; self.count = count; self.lastAt = lastAt
    }
}

public enum Pace: String, Codable, Sendable, CaseIterable {
    case chill, normal, intense

    /// Cards seen but not yet answered right twice.
    public var learningPool: Int {
        switch self { case .chill: 5; case .normal: 8; case .intense: 12 }
    }

    /// New cards pause when recent accuracy falls below this.
    public var accuracyGate: Double {
        switch self { case .chill: 0.85; case .normal: 0.80; case .intense: 0.70 }
    }
}
