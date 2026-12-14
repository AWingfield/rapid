import Foundation

/// One card as the round will show it.
public struct PlannedCard: Sendable, Equatable {
    public var card: Card
    public var options: OptionSet
    /// First sight: the answer glows with its hint and hook. Logged, not graded.
    public var isFirstSight: Bool
    /// A card missed earlier in this round, coming back.
    public var isRetry: Bool
    /// Show the hint and hook with the question (leech, or an extra sighting).
    public var showHintAndHook: Bool
    /// Freshness when the round planned this card, 0 to 1.
    public var freshness: Double
    /// Position in the round, from 0.
    public var position: Int
}

/// What one answer changed. The app saves all of it.
public struct AnswerOutcome: Sendable {
    public var correct: Bool
    public var grade: Grade?
    public var item: MemoryItem
    /// The card that was picked by mistake, with its difficulty raised.
    public var confusedItem: MemoryItem?
    public var confusion: Confusion?
    public var log: ReviewLogEntry
}

/// Where a level or review round starts from.
public struct RoundSetup: Sendable {
    public var kind: RoundKind
    /// The level being played. For review rounds, the highest cleared level.
    public var level: Int
    /// Review only this level's cards (tapping a faded tower block).
    public var onlyLevel: Int?
    public var pace: Pace
    public var recentAnswers: [Bool]
    public var gate: NewCardGate
    /// Levels the player has cleared: the tower's blocks.
    public var clearedLevels: Set<Int>
    /// The very first round after install: opens with a run of glowing new cards and
    /// teaches a handful of words. See `Tuning.firstRound...`.
    public var firstRound: Bool
    public var seed: UInt64
    /// Warm-ups: situation pack cards and verb forms that are open and not yet seen, in the order to meet them.
    /// A few join each warm-up on top of the level's own new words.
    public var extraNew: [String]
    /// A topic, situation or verb practice round: only these cards. Unseen ones are met first.
    public var focus: [String]?

    public init(kind: RoundKind, level: Int, onlyLevel: Int? = nil, pace: Pace = .normal,
                recentAnswers: [Bool] = [], gate: NewCardGate? = nil, clearedLevels: Set<Int> = [],
                firstRound: Bool = false, seed: UInt64, extraNew: [String] = [], focus: [String]? = nil) {
        self.kind = kind; self.level = level; self.onlyLevel = onlyLevel; self.pace = pace
        self.recentAnswers = recentAnswers; self.gate = gate ?? NewCardGate(pace: pace)
        self.clearedLevels = clearedLevels; self.firstRound = firstRound; self.seed = seed
        self.extraNew = extraNew; self.focus = focus
    }
}

/// Picks cards one at a time for a round and applies each answer.
///
/// Priority, highest first (kept here so the order is easy to change):
/// 1. a missed card or a first sight's follow-up whose slot has come up;
/// 2. in warm-ups, a new card when the share, pool and accuracy gate allow;
/// 3. learning-pool practice;
/// 4. review slots in Foundations-first order (see `Foundations`);
/// 5. in warm-ups, a quick refresher of this level's cards as filler;
/// 6. anything still scheduled.
public struct RoundSession: Sendable {
    public let id = UUID()
    public let setup: RoundSetup
    public let deck: Deck
    public let tuning: Tuning
    public private(set) var items: [String: MemoryItem]
    public private(set) var recentAnswers: [Bool]
    public private(set) var gate: NewCardGate
    public private(set) var position = 0
    public private(set) var confusions: [String: Confusion] = [:]

    private let scheduler: Scheduler
    private let calendar: Calendar
    private let startedAt: Date
    private var rng: SeededRandom
    private var picker: DistractorPicker
    private var scheduled: [(id: String, at: Int, retry: Bool)] = []
    private var missedInRound: Set<String> = []
    private var served: [String] = []
    private var lastWasNew = false
    private var newServed = 0
    private var reviewsServed = 0
    private var longOverdueServed = 0
    private var newQueue: [Card] = []
    /// Extras added to this warm-up's new cards.
    private var extrasQueued = 0
    private var fixedQueue: [String] = []
    private let newShare: Double
    private let extraHookLevels: Set<Int>
    private let foundations: Foundations
    public let foundationPlan: Foundations.Plan
    public var anyBlockCracked: Bool { foundationPlan.anyCracked }

    public init(setup: RoundSetup, deck: Deck, items: [String: MemoryItem], confusions: [Confusion] = [],
                scheduler: Scheduler = FSRSScheduler(), clock: EngineClock = SystemClock(),
                calendar: Calendar = .current, tuning: Tuning = .standard) {
        self.setup = setup; self.deck = deck; self.items = items; self.tuning = tuning
        self.scheduler = scheduler; self.calendar = calendar; self.startedAt = clock.now
        self.recentAnswers = setup.recentAnswers; self.gate = setup.gate
        self.rng = SeededRandom(seed: setup.seed)
        self.picker = DistractorPicker(deck: deck, tuning: tuning)
        for c in confusions { self.confusions[Self.key(c.cardId, c.confusedWithCardId)] = c }

        let now = clock.now
        let stale = items.values.filter { $0.isMet && scheduler.retrievability($0, at: now) < tuning.fadingBand }.count
        foundations = Foundations(deck: deck, clearedLevels: setup.clearedLevels, scheduler: scheduler, tuning: tuning)
        foundationPlan = foundations.plan(items: items, at: now)
        let share = NewCardGate.newShare(staleCount: stale, tuning: tuning)
        // While any block is cracked, new cards are capped at 20%.
        newShare = foundationPlan.anyCracked ? min(share, tuning.crackedNewShare) : share
        extraHookLevels = Self.levelsNeedingExtraHooks(deck: deck, items: items, tuning: tuning)

        switch setup.kind {
        case .warmUp:
            newQueue = deck.cards(level: setup.level).filter { !(items[$0.id]?.isSeen ?? false) }
            if setup.firstRound {
                newQueue = Array(newQueue.prefix(tuning.firstRoundNewCards))
            } else {
                let extras = setup.extraNew.compactMap { deck.byId[$0] }
                    .filter { !(items[$0.id]?.isSeen ?? false) }.prefix(tuning.warmUpExtraNew)
                // Spread them in: the level's first word comes first, then an extra every other new card.
                for (i, c) in extras.enumerated() { newQueue.insert(c, at: min(newQueue.count, 1 + i * 2)) }
                extrasQueued = extras.count
            }
        case .speedRun, .blitz:
            fixedQueue = buildSpeedRun(now: now)
        case .review:
            if let focus = setup.focus {
                newQueue = Array(focus.compactMap { deck.byId[$0] }.filter { !(items[$0.id]?.isSeen ?? false) }
                    .prefix(tuning.warmUpNewCards))
            }
        }
        gate.update(recent: recentAnswers, tuning: tuning)
    }

    // MARK: Freshness helpers

    public func freshness(_ id: String, at now: Date) -> Double {
        guard let item = items[id] else { return 0 }
        return scheduler.retrievability(item, at: now)
    }

    public var learningPoolCount: Int { items.values.filter(\.inLearningPool).count }

    // MARK: Speed run

    private mutating func buildSpeedRun(now: Date) -> [String] {
        let target = tuning.speedRunLevelCards + tuning.speedRunRecentCards
        // New words are met in warm-ups only: a speed run never shows a word for the first time.
        let levelIds = deck.cards(level: setup.level).map(\.id).filter { id in
            guard let item = items[id], item.isMet else { return false }
            return scheduler.retrievability(item, at: now) >= tuning.speedRunMinFreshness
        }
        let levelSet = Set(levelIds)
        let others = items.values.filter { $0.isMet && !levelSet.contains($0.cardId) && deck.byId[$0.cardId] != nil }
            .map { (item: $0, r: scheduler.retrievability($0, at: now)) }
            .filter { $0.r >= tuning.speedRunMinFreshness }
            .sorted { ($0.item.lastReview ?? .distantPast) > ($1.item.lastReview ?? .distantPast) }
        var recent = others.filter { tuning.speedRunRecentFreshness.contains($0.r) }.map(\.item.cardId)
        recent += others.filter { $0.r > tuning.speedRunRecentFreshness.upperBound }.map(\.item.cardId)
        var list = levelIds + recent.prefix(target - levelIds.count)
        // Early levels have too few other cards: repeat the level's own, weakest first.
        let repeats = levelIds.sorted { freshness($0, at: now) < freshness($1, at: now) }
        var i = 0
        while list.count < target && !repeats.isEmpty {
            list.append(repeats[i % repeats.count]); i += 1
        }
        list.shuffle(using: &rng)
        return Self.spread(list, gap: 3)
    }

    /// Reorder so the same card never shows twice within `gap` cards, where possible.
    static func spread(_ list: [String], gap: Int) -> [String] {
        var pending = list
        var out: [String] = []
        while !pending.isEmpty {
            let recent = Set(out.suffix(gap))
            let idx = pending.firstIndex { !recent.contains($0) } ?? 0
            out.append(pending.remove(at: idx))
        }
        return out
    }

    // MARK: Picking

    /// The next card, or nil when the round is over.
    public mutating func next(at now: Date) -> PlannedCard? {
        // First round: open with a short run of new cards, back to back, before any question.
        if setup.firstRound && setup.kind == .warmUp && newServed < tuning.firstRoundOpening, let id = popNew() {
            return plan(id, now: now, retry: false)
        }
        if let id = takeScheduled(force: false) { return plan(id, now: now, retry: missedInRound.contains(id)) }

        switch setup.kind {
        case .speedRun, .blitz:
            if !fixedQueue.isEmpty {
                let recent = Set(served.suffix(1))
                let idx = fixedQueue.firstIndex { !recent.contains($0) } ?? 0
                let id = fixedQueue.remove(at: idx)
                return plan(id, now: now, retry: false)
            }
        case .warmUp:
            if served.count >= tuning.warmUpMaxCards || firstRoundDone { return nil }
            let share = served.isEmpty ? 0 : Double(newServed) / Double(served.count)
            let newRoom = setup.firstRound || newServed < tuning.warmUpNewCards + extrasQueued
            if canIntroduceNew, newRoom, share < newShare, let id = popNew() { return plan(id, now: now, retry: false) }
            if let id = practiceCard() { return plan(id, now: now, retry: false) }
            // A warm-up mixes in a few reviews, or as many as it takes while a block is cracked.
            let reviewLimit = anyBlockCracked ? Int.max : tuning.warmUpReviewCount
            if reviewsServed < reviewLimit, let id = reviewCard(now: now) {
                reviewsServed += 1
                return plan(id, now: now, retry: false)
            }
            // Filler so a follow-up or a new card doesn't land too soon.
            if !scheduled.isEmpty || (!newQueue.isEmpty && lastWasNew), let id = refresherCard() {
                return plan(id, now: now, retry: false)
            }
            let shareAfter = Double(newServed + 1) / Double(served.count + 1)
            if canIntroduceNew, !anyBlockCracked || shareAfter <= newShare, let id = popNew() {
                return plan(id, now: now, retry: false)
            }
        case .review:
            if setup.focus != nil, !newQueue.isEmpty, !lastWasNew, served.count < tuning.reviewRoundSize, let id = popNew() {
                return plan(id, now: now, retry: false)
            }
            if served.count < tuning.reviewRoundSize, let id = reviewCard(now: now) {
                return plan(id, now: now, retry: false)
            }
        }
        if let id = takeScheduled(force: true) { return plan(id, now: now, retry: missedInRound.contains(id)) }
        return nil
    }

    /// The first round is over once its handful of words have each been answered right once.
    public var firstRoundDone: Bool {
        setup.firstRound && newQueue.isEmpty && scheduled.isEmpty
            && deck.cards(level: setup.level).allSatisfy { c in
                guard let i = items[c.id], i.isSeen else { return true }
                return i.rightCount >= 1
            }
    }

    private var canIntroduceNew: Bool {
        !newQueue.isEmpty && !lastWasNew && !gate.paused && gate.poolHasRoom(poolCount: learningPoolCount)
    }

    private mutating func popNew() -> String? {
        guard !newQueue.isEmpty else { return nil }
        return newQueue.removeFirst().id  // in level order
    }

    private mutating func takeScheduled(force: Bool) -> String? {
        let ready = scheduled.enumerated().filter { force || $0.element.at <= position }
        guard let first = ready.min(by: { $0.element.at < $1.element.at }) else { return nil }
        // Don't show the same card twice in a row unless it is the only thing left.
        if served.last == first.element.id && scheduled.count > 1 && !force { return nil }
        scheduled.remove(at: first.offset)
        return first.element.id
    }

    private func isScheduled(_ id: String) -> Bool { scheduled.contains { $0.id == id } }

    private func practiceCard() -> String? {
        let recent = Set(served.suffix(2))
        return items.values
            .filter { $0.inLearningPool && $0.isSeen && deck.byId[$0.cardId] != nil
                && !isScheduled($0.cardId) && !recent.contains($0.cardId) }
            .sorted { ($0.lastAskedAt ?? .distantPast, $0.cardId) < ($1.lastAskedAt ?? .distantPast, $1.cardId) }
            .first?.cardId
    }

    /// A card from this level already answered in this round, least recently asked.
    private func refresherCard() -> String? {
        let recent = Set(served.suffix(2))
        return deck.cards(level: setup.level).compactMap { items[$0.id] }
            .filter { $0.isMet && !isScheduled($0.cardId) && !recent.contains($0.cardId) }
            .sorted { ($0.lastAskedAt ?? .distantPast, $0.cardId) < ($1.lastAskedAt ?? .distantPast, $1.cardId) }
            .first?.cardId
    }

    private mutating func reviewCard(now: Date) -> String? {
        let servedSet = Set(served)
        let longOverdueLine = now.addingTimeInterval(-tuning.overdueDaysCap * 86_400)
        let capReached = longOverdueServed >= tuning.maxLongOverduePerRound
        let scheduledIds = Set(scheduled.map(\.id))
        let leechMisses = tuning.leechMisses
        let calendar = calendar
        let eligible: (MemoryItem) -> Bool = { item in
            !servedSet.contains(item.cardId) && !scheduledIds.contains(item.cardId)
                && !Self.isLeechResting(item, now: now, leechMisses: leechMisses, calendar: calendar)
                && !(capReached && item.due < longOverdueLine)
        }
        var pickId: String?
        if let focus = setup.focus {
            // A practice round: this group's met cards, stalest first.
            pickId = focus.compactMap { items[$0] }
                .filter { $0.isMet && eligible($0) }
                .map { ($0.cardId, scheduler.retrievability($0, at: now)) }
                .sorted { ($0.1, $0.0) < ($1.1, $1.0) }.first?.0
        } else if let only = setup.onlyLevel {
            // A single block's cards (tower tap or rebuild), stalest first.
            pickId = deck.cards(level: only).compactMap { items[$0.id] }
                .filter { $0.isMet && eligible($0) }
                .map { ($0.cardId, scheduler.retrievability($0, at: now)) }
                .sorted { ($0.1, $0.0) < ($1.1, $1.0) }.first?.0
        } else {
            pickId = foundations.reviewOrder(items: items, at: now, plan: foundationPlan, eligible: eligible).first
            if pickId == nil && setup.kind == .review {
                // Few cards due: fill the review round with the weakest met cards.
                pickId = items.values.filter { $0.isMet && deck.byId[$0.cardId] != nil && eligible($0) }
                    .map { ($0.cardId, scheduler.retrievability($0, at: now)) }
                    .sorted { ($0.1, $0.0) < ($1.1, $1.0) }.first?.0
            }
        }
        if let id = pickId, let item = items[id], item.due < longOverdueLine { longOverdueServed += 1 }
        return pickId
    }

    private func isLeech(_ item: MemoryItem) -> Bool { item.missCount >= tuning.leechMisses }

    /// A leech appears at most once a day.
    static func isLeechResting(_ item: MemoryItem, now: Date, leechMisses: Int, calendar: Calendar) -> Bool {
        guard item.missCount >= leechMisses, let last = item.lastAskedAt else { return false }
        return calendar.isDate(last, inSameDayAs: now)
    }

    private mutating func plan(_ id: String, now: Date, retry: Bool) -> PlannedCard? {
        guard let card = deck.byId[id] else { return next(at: now) }
        let item = items[id] ?? MemoryItem(cardId: id, now: now)
        let firstSight = !item.isSeen
        let fresh = scheduler.retrievability(item, at: now)
        let met = Set(items.values.filter(\.isSeen).map(\.cardId))
        let confs = confusions.values.filter { $0.cardId == id }
        let options = picker.options(for: card, isNew: !item.isMet, freshness: fresh, met: met,
                                     confusions: Array(confs), using: &rng)
        let extraHook = extraHookLevels.contains(card.level) && !item.extraHookShown && item.isMet
        let planned = PlannedCard(card: card, options: options, isFirstSight: firstSight, isRetry: retry,
                                  showHintAndHook: isLeech(item) || extraHook, freshness: fresh, position: position)
        position += 1
        served.append(id)
        lastWasNew = firstSight
        if firstSight { newServed += 1 }
        return planned
    }

    // MARK: Recording

    /// Apply the player's answer. `chosen` is nil when the timer ran out.
    public mutating func record(_ planned: PlannedCard, chosen: String?, responseMs: Int, timerMs: Int?, at now: Date) -> AnswerOutcome {
        let card = planned.card
        let correct = chosen.map { $0 == card.catalan || card.alternates.contains($0) } ?? false
        var item = items[card.id] ?? MemoryItem(cardId: card.id, now: now)
        let before = scheduler.retrievability(item, at: now)
        item.lastAskedAt = now

        if planned.isFirstSight {
            if item.firstSeenAt == nil { item.firstSeenAt = now }
            items[card.id] = item
            schedule(card.id, gap: tuning.firstSightFollowUpGap, retry: false)
            let log = ReviewLogEntry(itemId: card.id, at: now, roundId: id, roundKind: setup.kind, chosenAnswer: chosen ?? "",
                                     correct: correct, responseMs: responseMs, timerMs: timerMs,
                                     distractorTier: planned.options.tier, grade: nil, freshnessBefore: nil)
            return AnswerOutcome(correct: correct, grade: nil, item: item, confusedItem: nil, confusion: nil, log: log)
        }

        let grade = Grader.grade(Answer(
            correct: correct, timedOut: chosen == nil, responseMs: responseMs, timerMs: timerMs, state: item.state,
            missedEarlierInRound: missedInRound.contains(card.id), freshnessBefore: before,
            tier: planned.options.tier, roundKind: setup.kind), tuning: tuning) ?? .again
        item = scheduler.review(item, grade: grade, at: now, deckDifficulty: card.deckDifficulty)
        item.lastAskedAt = now
        if planned.showHintAndHook && !isLeech(item) { item.extraHookShown = true }

        var confusedItem: MemoryItem?
        var confusion: Confusion?
        if correct {
            item.rightCount += 1
            missedInRound.remove(card.id)
        } else {
            item.missCount += 1
            missedInRound.insert(card.id)
            schedule(card.id, gap: tuning.missReturnGap, retry: true)
            if let chosen, let other = deck.byCatalan[chosen] {
                var o = items[other.id] ?? MemoryItem(cardId: other.id, now: now)
                Memory.applyConfusion(answer: &item, picked: &o, tuning: tuning)
                items[other.id] = o
                confusedItem = o
                let k = Self.key(card.id, other.id)
                var c = confusions[k] ?? Confusion(cardId: card.id, confusedWithCardId: other.id, count: 0, lastAt: now)
                c.count += 1; c.lastAt = now
                confusions[k] = c
                confusion = c
            }
        }
        items[card.id] = item
        recentAnswers.append(correct)
        if recentAnswers.count > tuning.accuracyWindow { recentAnswers.removeFirst(recentAnswers.count - tuning.accuracyWindow) }
        gate.update(recent: recentAnswers, tuning: tuning)

        let log = ReviewLogEntry(itemId: card.id, at: now, roundId: id, roundKind: setup.kind, chosenAnswer: chosen ?? "",
                                 correct: correct, responseMs: responseMs, timerMs: timerMs,
                                 distractorTier: planned.options.tier, grade: grade, freshnessBefore: before)
        return AnswerOutcome(correct: correct, grade: grade, item: item, confusedItem: confusedItem,
                             confusion: confusion, log: log)
    }

    private mutating func schedule(_ id: String, gap: ClosedRange<Int>, retry: Bool) {
        scheduled.removeAll { $0.id == id }
        // One scheduled card per slot, so each lands on time.
        let taken = Set(scheduled.map(\.at))
        var wanted = position + Int.random(in: gap, using: &rng) - 1
        var options = (position + gap.lowerBound - 1)...(position + gap.upperBound - 1)
        if setup.firstRound && setup.kind == .warmUp && position <= tuning.firstRoundOpening {
            // Opening cards come back in order right after the opening run: Hello is card 5.
            wanted = tuning.firstRoundOpening + position - 1
            options = wanted...wanted
        }
        var slot = taken.contains(wanted) ? (options.first { !taken.contains($0) } ?? wanted) : wanted
        while taken.contains(slot) { slot += 1 }
        scheduled.append((id, slot, retry))
    }

    // MARK: Statics

    static func key(_ a: String, _ b: String) -> String { a + "|" + b }

    /// Levels whose met cards average 2 or more points above their deck difficulty.
    static func levelsNeedingExtraHooks(deck: Deck, items: [String: MemoryItem], tuning: Tuning) -> Set<Int> {
        var sums: [Int: (Double, Int)] = [:]
        for item in items.values where item.isMet {
            guard let card = deck.byId[item.cardId] else { continue }
            let s = sums[card.level] ?? (0, 0)
            sums[card.level] = (s.0 + item.difficulty - Double(card.deckDifficulty), s.1 + 1)
        }
        return Set(sums.filter { $0.value.1 > 0 && $0.value.0 / Double($0.value.1) >= tuning.extraHookDifficultyGap }.keys)
    }
}
