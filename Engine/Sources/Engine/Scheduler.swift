import Foundation
import FSRSBridge

/// The memory model behind every card. Wrapped so FSRS can be swapped.
public protocol Scheduler: Sendable {
    /// Apply a graded answer. `deckDifficulty` seeds the first difficulty.
    func review(_ item: MemoryItem, grade: Grade, at: Date, deckDifficulty: Int) -> MemoryItem
    /// Chance of recall right now, 0 to 1. Unmet items return 0.
    func retrievability(_ item: MemoryItem, at: Date) -> Double
    /// FSRS's own starting difficulty for a first grade.
    func initialDifficulty(for grade: Grade) -> Double
}

public enum FreshnessBand: String, Sendable, Codable {
    case fresh, fading, stale

    public init(_ freshness: Double, tuning: Tuning = .standard) {
        if freshness > tuning.freshBand { self = .fresh }
        else if freshness >= tuning.fadingBand { self = .fading }
        else { self = .stale }
    }
}

/// FSRS through swift-fsrs, default FSRS-5 weights, whose forgetting curve has
/// decay 0.5: R = (1 + 19/81 × t/S)^−0.5. See "When words fade" in the build spec.
public struct FSRSScheduler: Scheduler {
    private let fsrs: FSRSEngine
    private let weights: [Double]
    public let tuning: Tuning

    public init(tuning: Tuning = .standard) {
        self.tuning = tuning
        precondition(tuning.decay == 0.5, "v1 uses the FSRS-5 curve, decay 0.5")
        let params = FSRSParams(requestRetention: tuning.desiredRetention)  // 19 weights = FSRS-5
        weights = params.w
        fsrs = FSRSEngine(parameters: params)
    }

    public func initialDifficulty(for grade: Grade) -> Double {
        let raw = weights[4] - exp(Double(grade.rawValue - 1) * weights[5]) + 1
        return min(max(raw, 1), 10)
    }

    public func review(_ item: MemoryItem, grade: Grade, at now: Date, deckDifficulty: Int) -> MemoryItem {
        let wasNew = item.state == .new
        let card = Self.fsrsCard(item)
        guard let result = try? fsrs.next(card: card, now: now, grade: Self.rating(grade)) else { return item }
        var out = item
        Self.copy(result.card, into: &out)
        if wasNew {
            // First difficulty = average of FSRS's own start and the deck's rating.
            out.difficulty = Self.clamp((result.card.difficulty + Double(deckDifficulty)) / 2)
        }
        if out.firstSeenAt == nil { out.firstSeenAt = now }
        return out
    }

    public func retrievability(_ item: MemoryItem, at now: Date) -> Double {
        guard item.isMet else { return 0 }
        return fsrs.getRetrievability(card: Self.fsrsCard(item), now: now).number
    }

    // MARK: Mapping

    static func clamp(_ d: Double) -> Double { min(max(d, 1), 10) }

    static func rating(_ g: Grade) -> FSRSRating {
        switch g { case .again: .again; case .hard: .hard; case .good: .good; case .easy: .easy }
    }

    static func fsrsCard(_ i: MemoryItem) -> FSRSCard {
        FSRSCard(due: i.due, stability: i.stability, difficulty: i.difficulty, elapsedDays: i.elapsedDays,
                  scheduledDays: i.scheduledDays, learningSteps: i.learningSteps, reps: i.reps, lapses: i.lapses,
                  state: cardState(i.state), lastReview: i.lastReview)
    }

    static func cardState(_ s: MemoryState) -> FSRSCardState {
        switch s { case .new: .new; case .learning: .learning; case .review: .review; case .relearning: .relearning }
    }

    static func memoryState(_ s: FSRSCardState) -> MemoryState {
        switch s { case .new: .new; case .learning: .learning; case .review: .review; case .relearning: .relearning }
    }

    static func copy(_ c: FSRSCard, into i: inout MemoryItem) {
        i.due = c.due; i.stability = c.stability; i.difficulty = c.difficulty; i.elapsedDays = c.elapsedDays
        i.scheduledDays = c.scheduledDays; i.learningSteps = c.learningSteps; i.reps = c.reps; i.lapses = c.lapses
        i.state = memoryState(c.state); i.lastReview = c.lastReview
    }
}

public enum Memory {
    /// Picking a wrong option makes both cards a little harder for this player.
    /// Only met items carry a difficulty; an unmet one is left alone.
    public static func applyConfusion(answer: inout MemoryItem, picked: inout MemoryItem, tuning: Tuning = .standard) {
        if answer.isMet { answer.difficulty = FSRSScheduler.clamp(answer.difficulty + tuning.confusionPenalty) }
        if picked.isMet { picked.difficulty = FSRSScheduler.clamp(picked.difficulty + tuning.confusionPenalty) }
    }

    /// The curve itself, for forecasts: R after `days` at stability `s`.
    public static func retrievability(days: Double, stability s: Double, decay: Double = 0.5) -> Double {
        guard s > 0 else { return 0 }
        let factor = pow(0.9, -1 / decay) - 1   // 19/81 when decay is 0.5
        return pow(1 + factor * max(days, 0) / s, -decay)
    }

    /// Mean freshness of every met item, 0 to 1. Nil when nothing is met yet.
    public static func libraryHealth(_ items: some Collection<MemoryItem>, scheduler: Scheduler, at now: Date) -> Double? {
        let met = items.filter(\.isMet)
        guard !met.isEmpty else { return nil }
        return met.map { scheduler.retrievability($0, at: now) }.reduce(0, +) / Double(met.count)
    }

    /// Items due in the next 24 hours, for the summary's "Tomorrow: about N reviews".
    public static func tomorrowForecast(_ items: some Collection<MemoryItem>, at now: Date) -> Int {
        let horizon = now.addingTimeInterval(24 * 3600)
        return items.filter { $0.isMet && $0.due <= horizon }.count
    }
}
