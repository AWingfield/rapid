import Foundation
import Observation
import Engine
import Game

/// What a finished batch hands to its summary.
struct FornadaResult {
    let batch: FornadaBatch
    let seconds: Int
    /// Words made stronger.
    let stronger: Int
    /// Burnt or dark loaves: back in the next warm-up.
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

    /// The batch in the oven, if there is one to carry on.
    var unfinishedFornada: FornadaBatch? { fornada.flatMap { $0.isFinished || $0.results.isEmpty && $0.slots.allSatisfy { $0 == nil } ? nil : $0 } }

    /// Open the batch in progress, or bake a new one from the player's words.
    /// Returns false when there aren't enough words to spell yet.
    @discardableResult
    func openFornada(fresh: Bool = false) -> Bool {
        guard fornOpen else { return false }
        if !fresh, var b = fornada, !b.isFinished {
            b.resume(now: Date())
            fornada = b
            show(.fornada(FornadaModel(app: self, batch: b)))
            return true
        }
        let now = Date()
        let seed = launch.uiTesting ? "test" : String(UInt64(now.timeIntervalSince1970 * 1000), radix: 36)
        guard let b = Fornada.batch(cards: deck.cards, items: items, scheduler: scheduler, spelledOn: spelledOn,
                                    highestCleared: highestCleared, at: now, seed: seed) else { return false }
        saveFornada(b)
        show(.fornada(FornadaModel(app: self, batch: b)))
        return true
    }

    func saveFornada(_ b: FornadaBatch) {
        fornada = b
        save(b, id: "fornada")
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

    /// Closing keeps the batch for later.
    func closeFornada(_ b: FornadaBatch) {
        saveFornada(b)
        homeSide = .forn
        show(.home)
    }

    /// All 8 baked: pay out and show the summary.
    func finishFornada(_ b: FornadaBatch, stronger: Int) {
        saveFornada(b)
        var stats = RoundStats()
        stats.fornadaFinished = true
        stats.fornadaWords = b.results.filter { $0 != .burnt }.count
        stats.fornadaCoins = b.coins
        let rewards = settle(stats)
        let again = zip(b.words, b.results).filter { $0.1 == .burnt || $0.1 == .dark }.map { deck.byId[$0.0.cardId]?.catalan ?? $0.0.catalan }
        let result = FornadaResult(batch: b, seconds: max(1, Int(b.updatedAt.timeIntervalSince(b.startedAt))),
                                   stronger: stronger, again: again, rewards: rewards)
        reminders.played()
        show(.fornadaDone(result))
    }

    func fornadaSummaryDone(again: Bool) {
        if again, openFornada(fresh: true) { return }
        homeSide = .forn
        show(.home)
    }
}

// MARK: - One batch on screen

@MainActor
@Observable
final class FornadaModel {
    @ObservationIgnored unowned let app: AppModel
    private(set) var batch: FornadaBatch
    /// Slots that just baked wrong: they glow red for a beat.
    private(set) var bad: Set<Int> = []
    /// The answer, shown in the slots after a burnt loaf.
    private(set) var burntAnswer: [String]?
    /// The loaf just out of the oven, for the animation.
    private(set) var lastLoaf: Loaf?
    private(set) var loafTick = 0
    /// Coins from the last word and whether it beat the clock.
    private(set) var lastCoins = 0
    private(set) var lastFast = false
    /// Busy while a word is being checked or a loaf is coming out.
    private(set) var baking = false
    private(set) var hintShown = false
    /// Bump on each scrap placed and each wrong bake, for haptics.
    private(set) var tapTick = 0
    private(set) var wrongTick = 0
    @ObservationIgnored private var stronger = 0

    init(app: AppModel, batch: FornadaBatch) {
        self.app = app
        self.batch = batch
        hintShown = batch.hinted
    }

    var word: FornadaWord? { batch.word }
    var coins: Int { app.profile.coins }

    /// What's in a slot: a placed scrap, the answer after burning, or nothing.
    func letter(slot: Int) -> String? {
        if let a = burntAnswer, a.indices.contains(slot) { return a[slot] }
        guard let w = word, batch.slots.indices.contains(slot), let t = batch.slots[slot] else { return nil }
        return w.tiles[t]
    }

    func tap(tile: Int) {
        guard !baking, batch.place(tile, now: Date()) != nil else { return }
        tapTick += 1
        Sound.shared.play(.tick, enabled: app.profile.soundOn)
        save()
        if batch.isFull { bake() }
    }

    func untap(slot: Int) {
        guard !baking else { return }
        batch.remove(slot: slot, now: Date())
        save()
    }

    func pista() {
        guard !baking, !hintShown else { return }
        hintShown = true
        batch.useHint(now: Date())
        save()
    }

    private func bake() {
        baking = true
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            let w = batch.word
            switch batch.bake(now: Date()) {
            case .baked(let loaf, let earned, let review, let fast)?:
                if let w, app.fornadaWordDone(cardId: w.cardId, review: review) { stronger += 1 }
                lastCoins = earned
                lastFast = fast
                out(loaf)
            case .wrong(let slots)?:
                Sound.shared.play(.wrong, enabled: app.profile.soundOn)
                wrongTick += 1
                bad = Set(slots)
                try? await Task.sleep(for: .milliseconds(650))
                bad = []
                baking = false
            case .burnt?:
                if let w { app.fornadaWordDone(cardId: w.cardId, review: .miss); burntAnswer = w.units }
                Sound.shared.play(.wrong, enabled: app.profile.soundOn)
                try? await Task.sleep(for: .milliseconds(1200))
                burntAnswer = nil
                lastCoins = 0
                lastFast = false
                out(.burnt)
            case nil:
                baking = false
            }
            save()
        }
    }

    private func out(_ loaf: Loaf) {
        lastLoaf = loaf
        loafTick += 1
        hintShown = false
        if loaf == .ensaimada { Sound.shared.play(.ding, enabled: app.profile.soundOn) }
        else if loaf.clean { Sound.shared.play(.right(combo: batch.heat), enabled: app.profile.soundOn) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            baking = false
            if batch.isFinished {
                Sound.shared.play(.cleared, enabled: app.profile.soundOn)
                app.finishFornada(batch, stronger: stronger)
            }
        }
    }

    private func save() { app.saveFornada(batch) }

    func close() { app.closeFornada(batch) }
}

