import Foundation
import Observation
import Engine
import Game

/// Runs one round on screen: the current card, the timer, feedback and the tower.
@MainActor
@Observable
final class RoundModel {
    enum Phase: Equatable {
        /// Speed runs open on a short intro card.
        case intro
        /// Carrying on from the last level: 3, 2, 1, go.
        case countdown
        case asking
        case feedback(picked: String?, correct: Bool)
    }

    let kind: RoundKind
    let level: Int
    let onlyLevel: Int?
    let firstRound: Bool
    let steady: Bool
    let rebuild: Bool
    /// A practice round from the library: its group's name.
    let focusTitle: String?

    private(set) var card: PlannedCard?
    private(set) var phase: Phase = .asking
    private(set) var cardStartedAt = Date()
    /// Seconds on the bar, or nil for no bar.
    private(set) var timeLimit: Double?
    /// False while the bar is only there to set the pace (warm-ups, the first round).
    private(set) var timerCanRunOut = false
    /// When feedback started, so the bar can freeze.
    private(set) var frozenAt: Date?

    private(set) var speedRun: SpeedRun?
    private(set) var lastEvent: SpeedRun.Event?
    private(set) var rightCount = 0
    private(set) var wrongCount = 0
    /// Castellers in the pinya: a miss knocks one off the tower, a right answer climbs one back.
    private(set) var caught = 0
    private(set) var answered = 0
    private(set) var newWords: [String] = []
    /// Right answers in under a second.
    private(set) var lightning = 0
    /// How far up the speed scale: one step per right answer, a miss drops four. No top.
    private(set) var speedLevel = 0
    /// Warm-ups: the level's words not met yet when the round began.
    let newToMeet: Int
    /// The level's words, for the crowd in the warm-up plaça.
    let levelTotal: Int
    /// About how many cards this warm-up or review holds, for the header. Nil for speed runs and round one.
    let plannedCards: Int?
    /// Cards shown so far.
    private(set) var shownCount = 0
    private(set) var missed: [RoundResult.Missed] = []
    private(set) var streak = 0
    private(set) var bestRun = 0
    private(set) var fastestMs: Int?
    private(set) var combo = Combo()
    /// Points from the last right answer, for the little "+30".
    private(set) var lastPoints = 0
    private(set) var stats = RoundStats()
    /// Power-ups used this speed run.
    private(set) var congelaUsed = 0
    private(set) var rebobinaUsed = 0
    /// Congela is on: the clock on this card has stopped.
    private(set) var clockStopped = false
    /// Rebobina is on offer: for two seconds after a miss in a speed run.
    private(set) var rewindOffered = false

    @ObservationIgnored private weak var app: AppModel?
    @ObservationIgnored private var session: RoundSession
    @ObservationIgnored private var timer: RoundTimer
    @ObservationIgnored private var pending: Task<Void, Never>?
    @ObservationIgnored private var missedIds: Set<String> = []
    /// The speed scale just before the last miss, for Rebobina.
    @ObservationIgnored private var beforeMiss: (speed: Int, inARow: Int)?
    @ObservationIgnored private let tuning = Tuning.standard
    @ObservationIgnored private let lucky = LuckyCards(seed: UInt64(Date().timeIntervalSince1970 * 1000))

    /// The current card is golden: triple points.
    var isLucky: Bool {
        guard let card, !firstRound else { return false }
        return lucky.isLucky(position: card.position, firstSight: card.isFirstSight)
    }

    init(app: AppModel, kind: RoundKind, level: Int, onlyLevel: Int? = nil, firstRound: Bool = false,
         steady: Bool = false, rebuild: Bool = false, focus: [String]? = nil, focusTitle: String? = nil) {
        self.app = app
        self.kind = kind; self.level = level; self.onlyLevel = onlyLevel
        self.firstRound = firstRound; self.steady = steady; self.rebuild = rebuild; self.focusTitle = focusTitle
        session = app.makeSession(kind, level: level, onlyLevel: onlyLevel, firstRound: firstRound, focus: focus)
        newToMeet = kind == .warmUp ? app.unseenCount(level: level) : 0
        levelTotal = app.gathered(level: level).total
        switch kind {
        case .warmUp: plannedCards = firstRound ? nil : Tuning.standard.warmUpMaxCards
        case .review, .blitz:
            let pool = focus?.count ?? onlyLevel.map { app.deck.cards(level: $0).count } ?? app.dueCount
            plannedCards = max(1, min(Tuning.standard.reviewRoundSize, pool))
        case .speedRun: plannedCards = nil
        }
        let carried = app.takeCarriedSpeed()
        timer = RoundTimer(kind: kind, level: kind == .review ? max(app.highestCleared, 1) : level,
                           timerScale: app.profile.timerScale, relaxed: app.profile.relaxedMode, steady: steady,
                           speedLevel: carried ?? 0)
        speedLevel = carried ?? 0
        if kind == .speedRun {
            speedRun = SpeedRun(total: tuning.speedRunLevelCards + tuning.speedRunRecentCards, steady: steady)
        }
        if carried != nil || (app.countInNextRound && kind != .speedRun) {
            phase = .countdown
        } else if kind == .speedRun {
            phase = .intro
        } else {
            advance()
        }
    }

    var relaxed: Bool { app?.profile.relaxedMode ?? false }

    func begin() {
        guard phase == .intro || phase == .countdown else { return }
        advance()
    }

    // MARK: Moving through cards

    private func advance() {
        pending?.cancel()
        frozenAt = nil
        clockStopped = false
        rewindOffered = false
        beforeMiss = nil
        if let run = speedRun, run.finished { end(stopped: false); return }
        let now = Date()
        guard let next = session.next(at: now) else { end(stopped: false); return }
        card = next
        shownCount += 1
        phase = .asking
        cardStartedAt = now
        (timeLimit, timerCanRunOut) = limit(for: next)
        // UI tests tap slowly on CI simulators, so by default cards never run out there:
        // a test passes or fails on what it taps, never on how fast the runner is.
        // (The clock still shows and Congela still works; it just never ends the card.)
        let expires = timerCanRunOut && app?.launch.realTimer != false
        if expires, let limit = timeLimit {
            let shown = next
            pending = Task { [weak self] in
                try? await Task.sleep(for: .seconds(limit))
                guard !Task.isCancelled, let self, self.card == shown, self.phase == .asking else { return }
                self.answer(nil)
            }
        }
    }

    /// The bar for this card.
    private func limit(for p: PlannedCard) -> (Double?, Bool) {
        if p.isFirstSight { return (nil, false) }
        let levelSeconds = CardTimer.levelSeconds(level) * CardTimer.readingFactor(p.card.english)
        if firstRound {
            // The bar appears slow and can't run out, then goes live near the end.
            if p.position < 12 { return (levelSeconds * 2 * (app?.profile.timerScale ?? 1), false) }
            return relaxed ? (nil, false) : (levelSeconds * 1.5 * (app?.profile.timerScale ?? 1), true)
        }
        switch kind {
        case .warmUp:
            // First sight is untimed (above). Repeats are on the clock, so recall becomes a reflex.
            if relaxed { return (nil, false) }
            return (max(levelSeconds * timer.rollFactor * (app?.profile.timerScale ?? 1), tuning.absoluteMinSeconds), true)
        default:
            let s = timer.seconds(prompt: p.card.english, freshness: p.freshness)
            return (s, s != nil)
        }
    }

    // MARK: Answers

    /// The player tapped an option, or the timer ran out (`nil`).
    func answer(_ option: String?) {
        guard phase == .asking, let card else { return }
        if card.isFirstSight && option != card.card.catalan { return }  // only the glowing answer works
        pending?.cancel()
        let now = Date()
        let ms = Int(now.timeIntervalSince(cardStartedAt) * 1000)
        // With Congela on, the card was untimed from the moment it was used.
        let timerMs = clockStopped ? nil : timeLimit.map { Int($0 * 1000) }
        let outcome = session.record(card, chosen: option, responseMs: ms, timerMs: timerMs, at: now)
        app?.apply(outcome, session: session)
        if !clockStopped { frozenAt = now }

        if card.isFirstSight {
            newWords.append(card.card.catalan)
            stats.newWords += 1
            phase = .feedback(picked: option, correct: true)
            rightCount += 1
            after(0.35) { $0.advance() }
            return
        }

        answered += 1
        stats.answered += 1
        if kind == .review { stats.reviewed += 1 }
        let golden = isLucky
        lastPoints = combo.record(correct: outcome.correct,
                                  quick: option != nil && Combo.isQuick(responseMs: ms, timerMs: timerMs),
                                  lucky: golden)
        stats.points = combo.points
        stats.bestInARow = combo.bestInARow
        if outcome.correct {
            stats.right += 1
            if option != nil && ms < 2000 { stats.fast += 1 }
            if card.freshness < tuning.blockCracked && card.freshness > 0 { stats.revived += 1 }
            rightCount += 1
            caught = max(0, caught - 1)
            streak += 1
            bestRun = max(bestRun, streak)
            if option != nil { fastestMs = min(fastestMs ?? ms, ms) }
            if option != nil && ms < Self.lightningMs { lightning += 1 }
        } else {
            streak = 0
            wrongCount += 1
            caught += 1
            if missedIds.insert(card.card.id).inserted {
                missed.append(.init(english: card.card.english, catalan: card.card.catalan, picked: option))
            }
        }
        let before = (speed: timer.speedLevel, inARow: timer.rightInARow)
        timer.record(correct: outcome.correct)
        speedLevel = timer.speedLevel
        if var run = speedRun {
            lastEvent = run.record(correct: outcome.correct, isRetry: card.isRetry)
            speedRun = run
            if !outcome.correct && rebobinaUsed < PowerUp.rebobina.perRun && coins >= PowerUp.rebobina.price {
                beforeMiss = before
                rewindOffered = true
            }
        }
        phase = .feedback(picked: option, correct: outcome.correct)

        var wait: Double = speedRun?.fallen == true ? 2.0 : (outcome.correct ? 0.45 : 1.5)
        // UI tests tap slowly on CI, so the Rebobina window stays open longer there.
        if rewindOffered { wait = max(wait, app?.launch.realTimer == false ? 15 : PowerUp.rewindWindow) }
        after(wait) { $0.advance() }
    }

    // MARK: Power-ups

    var coins: Int { app?.profile.coins ?? 0 }

    /// Congela: speed runs only, on a card whose clock is running, at most twice a run.
    var congelaShown: Bool { speedRun != nil && phase == .asking && timerCanRunOut && !clockStopped }
    var canCongela: Bool {
        congelaShown && congelaUsed < PowerUp.congela.perRun && coins >= PowerUp.congela.price
    }

    var canRebobina: Bool { rewindOffered && rebobinaUsed < PowerUp.rebobina.perRun && coins >= PowerUp.rebobina.price }

    /// Stop the clock on this card.
    func congela() {
        guard canCongela, app?.spend(.congela) == true else { return }
        congelaUsed += 1
        pending?.cancel()
        clockStopped = true
        frozenAt = Date()
    }

    /// Take the last miss back for the tower: the casteller climbs back and the speed stays.
    /// The word still counts as missed for learning.
    func rebobina() {
        guard canRebobina, let b = beforeMiss, var run = speedRun, app?.spend(.rebobina) == true else { return }
        pending?.cancel()
        rebobinaUsed += 1
        rewindOffered = false
        beforeMiss = nil
        run.rewindMiss()
        speedRun = run
        lastEvent = nil
        timer.rewind(speedLevel: b.speed, rightInARow: b.inARow)
        speedLevel = timer.speedLevel
        caught = max(0, caught - 1)
        after(0.6) { $0.advance() }
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (RoundModel) -> Void) {
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }

    // MARK: Ending

    /// Stop now. Everything answered so far is already saved.
    func stop() { end(stopped: true) }

    /// A lightning answer: right in under a second.
    static let lightningMs = 1000

    private func end(stopped: Bool) {
        pending?.cancel()
        guard let app else { return }
        let result = RoundResult(
            kind: kind, level: level, onlyLevel: onlyLevel, firstRound: firstRound, steady: steady,
            rebuild: rebuild && !stopped, speedRun: stopped ? nil : speedRun, right: rightCount - newWords.count,
            answered: answered, bestRun: bestRun, fastestMs: fastestMs, newWords: newWords, missed: missed,
            stoppedEarly: stopped, stats: stats, carriedSpeed: timer.carriedSpeed, lightning: lightning)
        // A finished warm-up shows the colla gathering, then the speed run once everyone is here.
        if kind == .warmUp && !firstRound && !stopped {
            app.warmUpDone(result)
            return
        }
        app.finish(result)
    }

    // MARK: For the view

    /// Castellers in the plaça: the level's words met so far, this round's included.
    var gatheredCount: Int { levelTotal - newToMeet + newWords.count }

    var title: String {
        if firstRound { return String(localized: "Level 1") }
        switch kind {
        case .warmUp: return String(localized: "Level \(level) · Warm-up")
        case .speedRun: return String(localized: "Level \(level) · Speed run")
        case .review, .blitz:
            if let focusTitle { return focusTitle }
            if rebuild, let only = onlyLevel { return String(localized: "Rebuild level \(only)") }
            if let only = onlyLevel { return String(localized: "Level \(only) · Review") }
            return String(localized: "Review")
        }
    }
}
