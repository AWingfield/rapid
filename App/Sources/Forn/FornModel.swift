import Foundation
import Observation
import Engine
import Game

/// What a finished shift hands to its summary.
struct FornadaResult {
    let served: Int
    let golden: Int
    let coins: Int
    let stars: Int
    let walkedOut: Int
    let burnt: Int
    /// Every loaf served, in order.
    let loaves: [Loaf]
    let seconds: Int
    /// Words made stronger.
    let stronger: Int
    /// Words given up on or left unserved: back next time.
    let again: [String]
    var rewards: RoundRewards?
}

// MARK: - The app's side of the forn

extension AppModel {
    var fornOpen: Bool { highestCleared >= Fornada.opensAtLevel }

    func isOpen(_ side: HomeSide) -> Bool {
        switch side {
        case .torre: true
        case .forn: fornOpen
        case .mots: crosswordOpen
        }
    }

    /// A shop that has opened but hasn't been visited yet: it gets a "Nou" tab on the tower.
    func isNew(_ side: HomeSide) -> Bool { side != .torre && isOpen(side) && !seenShops.contains(side.rawValue) }

    func markSeen(_ side: HomeSide) {
        if isNew(side) { seenShops.insert(side.rawValue) }
    }

    /// Open the forn for a morning shift, made from the player's words.
    /// Returns false when there aren't enough words to spell yet.
    @discardableResult
    func openFornada(fresh: Bool = true) -> Bool {
        guard fornOpen else { return false }
        let now = Date()
        let seed = launch.uiTesting ? "test" : String(UInt64(now.timeIntervalSince1970 * 1000), radix: 36)
        let words = MorningRush.words(cards: deck.cards, items: items, scheduler: scheduler, spelledOn: spelledOn,
                                      highestCleared: highestCleared, at: now, seed: seed)
        guard words.count >= 4 else { return false }
        let pace = RushPace(slack: profile.timerMode == .relaxed ? 1.5 : 1, noClock: profile.timerMode == .off,
                            testing: launch.uiTesting)
        if launch.rushShowcase {
            let m = FornadaModel(app: self, shift: .showcase(words: words, seed: 7))
            m.frozen = true
            show(.fornada(m))
            return true
        }
        let shift = RushShift(words: words, pace: pace, seed: CrosswordGenerator.number(from: seed))
        show(.fornada(FornadaModel(app: self, shift: shift)))
        return true
    }

    /// A word came out of the oven: note when it was spelled, and tell the tower once a day per word.
    @discardableResult
    func fornadaWordDone(cardId: String, review: CrosswordReview) -> Bool {
        let now = Date()
        let day = TowerSupport.day(now, calendar)
        let already = spelledOn[cardId] == day
        spelledOn[cardId] = day
        save(spelledOn, id: "spelledOn")
        guard !already, let card = deck.byId[cardId], let item = items[cardId], item.isMet else { return false }
        let before = scheduler.retrievability(item, at: now)
        let next = scheduler.review(item, grade: review.grade, at: now, deckDifficulty: card.deckDifficulty)
        items[cardId] = next
        let log = ReviewLogEntry(itemId: cardId, at: now, roundId: UUID(), roundKind: .review, chosenAnswer: card.catalan,
                                 correct: review != .miss, responseMs: 0, timerMs: nil, distractorTier: nil,
                                 grade: review.grade, freshnessBefore: before)
        try? store?.upsert(next)
        try? store?.append(log)
        try? store?.context.save()
        return review != .miss
    }

    /// The shift is over: pay out and show the summary. A shift with nobody served just closes.
    func finishFornada(_ m: FornadaModel) {
        let sh = m.shift
        guard sh.served > 0 || sh.coins > 0 || !sh.reviews.isEmpty else {
            homeSide = .forn
            show(.home)
            return
        }
        var stats = RoundStats()
        stats.fornadaFinished = sh.served > 0
        stats.fornadaWords = sh.reviews.filter { $0.review != .miss }.count
        stats.fornadaCoins = sh.coins
        let rewards = settle(stats)
        let result = FornadaResult(served: sh.served, golden: sh.golden, coins: sh.coins, stars: sh.stars,
                                   walkedOut: sh.walkedOut, burnt: sh.burnt, loaves: sh.loaves,
                                   seconds: max(1, Int(sh.t)), stronger: m.stronger,
                                   again: sh.missed.map { deck.byId[$0.cardId]?.catalan ?? $0.catalan }, rewards: rewards)
        lastLoaves = Array(sh.loaves.suffix(5))
        save(lastLoaves, id: "lastLoaves")
        reminders.played()
        show(.fornadaDone(result))
    }

    func fornadaSummaryDone(again: Bool) {
        if again, openFornada(fresh: true) { return }
        homeSide = .forn
        show(.home)
    }
}

// MARK: - One shift on screen

@MainActor
@Observable
final class FornadaModel {
    @ObservationIgnored unowned let app: AppModel
    private(set) var shift: RushShift
    /// Slots that were just wrong: they flash red for a beat.
    private(set) var bad: Set<Int> = []
    /// The answer, shown for a moment after three wrong tries.
    private(set) var answer: String?
    /// What each customer just said, by order id.
    private(set) var said: [Int: String] = [:]
    private(set) var hintShown = false
    /// Bumped for haptics and little animations.
    private(set) var tapTick = 0
    private(set) var wrongTick = 0
    private(set) var readyTick = 0
    private(set) var servedTick = 0
    /// The slot whose loaf just rang ready, for its pop.
    private(set) var readySlot: Int?
    /// Bumped when a clean spelling opens the oven door.
    private(set) var steamTick = 0
    @ObservationIgnored var stronger = 0
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var last = Date()
    @ObservationIgnored private var finished = false
    /// Screenshots: the clock stands still on a staged moment.
    @ObservationIgnored var frozen = false

    init(app: AppModel, shift: RushShift) {
        self.app = app
        self.shift = shift
    }

    var coins: Int { app.profile.coins }

    /// The shift runs while the screen is up. Time away from the app (or the screen) isn't counted.
    func start() {
        guard loop == nil, !finished, !frozen else { return }
        last = Date()
        loop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                self?.step()
            }
        }
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    private func step() {
        let now = Date()
        let dt = min(0.25, now.timeIntervalSince(last))
        last = now
        handle(shift.advance(by: dt))
        if shift.isOver { finish() }
    }

    // MARK: Taps

    func select(order: Int, word: Int? = nil) {
        guard answer == nil else { return }
        let before = shift.selected.map { "\($0.order).\($0.word)" }
        shift.select(order: order, word: word)
        if shift.selected.map({ "\($0.order).\($0.word)" }) != before { hintShown = false; tapTick += 1 }
    }

    func tap(tile: Int) {
        guard answer == nil else { return }
        handle(shift.place(tile))
    }

    func untap(slot: Int) {
        guard answer == nil else { return }
        shift.remove(slot: slot)
    }

    func pull(slot: Int) {
        let events = shift.pull(slot: slot)
        if events.isEmpty, shift.oven.indices.contains(slot), shift.oven[slot] != nil {
            // Not ready yet.
            wrongTick += 1
            return
        }
        handle(events)
    }

    func pista() {
        guard !hintShown, shift.selectedWord != nil else { return }
        hintShown = true
        shift.useHint()
    }

    /// The close button ends the shift early.
    func close() {
        shift.close()
        finish()
    }

    // MARK: What happened

    private func handle(_ events: [RushShift.Event]) {
        let on = app.profile.soundOn
        for e in events {
            switch e {
            case .arrived(let id):
                let kind = shift.order(id)?.kind
                say(id, kind == .delivery ? "Tres, ràpid!" : kind == .regular ? "El de sempre!" : ["Bon dia!", "Hola!", "Si us plau!"][id % 3])
            case .placed:
                tapTick += 1
                Sound.shared.play(.tick, enabled: on)
            case .shaped(let clean):
                hintShown = false
                Sound.shared.play(.right(combo: clean ? 3 : 1), enabled: on)
                if clean { steamTick += 1 }
            case .torn(let slots):
                wrongTick += 1
                Sound.shared.play(.wrong, enabled: on)
                bad = Set(slots)
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(500))
                    self?.bad = []
                }
            case .gaveUp(let units):
                wrongTick += 1
                hintShown = false
                Sound.shared.play(.wrong, enabled: on)
                answer = units.joined()
                Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(1400))
                    self?.answer = nil
                }
            case .ready(let slot):
                // The done ping: a bell, a buzz, and the loaf pops.
                readySlot = slot
                readyTick += 1
                Sound.shared.play(.ding, enabled: on)
            case .smoking:
                break
            case .burnt:
                wrongTick += 1
                Sound.shared.play(.fall, enabled: on)
            case .served(let id, let golden):
                servedTick += 1
                Sound.shared.play(golden ? .right(combo: 5) : .right(combo: 2), enabled: on)
                if id > 0 {
                    say(id, golden ? "Perfecte!" : "Gràcies!")
                    Sound.shared.play(.punch, enabled: on)
                }
            case .walkedOut(let id):
                say(id, "Adéu…")
                Sound.shared.play(.wrong, enabled: on)
            case .mindChange(let id):
                say(id, "Ui, millor això!")
            case .shiftOver:
                Sound.shared.play(.cleared, enabled: on)
            }
        }
    }

    private func say(_ id: Int, _ text: String) {
        said[id] = text
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1600))
            if self?.said[id] == text { self?.said[id] = nil }
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        stop()
        for r in shift.reviews where app.fornadaWordDone(cardId: r.cardId, review: r.review) { stronger += 1 }
        app.finishFornada(self)
    }
}
