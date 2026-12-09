import Foundation
import Observation
import SwiftData
import Engine
import Game
import ContentKit
import Store

/// Holds the player's progress and moves between screens.
@MainActor
@Observable
final class AppModel {
    enum Screen {
        case loading
        case failed(String)
        case round(RoundModel)
        case result(RoundResult)
        case home
    }

    private(set) var screen: Screen = .loading
    /// Changes whenever the screen does, for animation.
    private(set) var screenKey = 0

    private(set) var deck = Deck([])
    private(set) var items: [String: MemoryItem] = [:]
    private(set) var confusions: [Confusion] = []
    private(set) var levels: [Int: LevelProgress] = [:]
    private(set) var recentAnswers: [Bool] = []
    private(set) var gate = NewCardGate(pace: .normal)
    var profile = Profile(createdAt: Date())
    private(set) var firstRoundDone = false

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private var store: SwiftDataStore?
    @ObservationIgnored let scheduler = FSRSScheduler()
    @ObservationIgnored private var seed = UInt64(Date().timeIntervalSince1970 * 1000)

    // MARK: Start-up

    func bootstrap() {
        guard store == nil else { return }
        do {
            let container = try StoreSchema.container()
            let store = SwiftDataStore(context: container.mainContext)
            self.container = container
            self.store = store

            if let url = Bundle.main.url(forResource: "packs", withExtension: nil) {
                let (manifest, packs) = try ContentLoader.readPacks(from: url)
                try ContentLoader.load(manifest: manifest, packs: packs, into: store)
            }
            deck = Deck(try store.allCards())
            items = try store.memoryItems()
            confusions = try store.confusions()
            levels = Dictionary(uniqueKeysWithValues: try store.games(kind: "level", as: LevelProgress.self).map { ($0.level, $0) })
            if let p = try store.game(kind: "profile", id: "me", as: Profile.self) { profile = p }
            else { try store.setGame(kind: "profile", id: "me", value: profile) }
            recentAnswers = try store.game(kind: "state", id: "recent", as: [Bool].self) ?? []
            gate = try store.game(kind: "state", id: "gate", as: NewCardGate.self) ?? NewCardGate(pace: profile.pace)
            firstRoundDone = try store.game(kind: "state", id: "firstRoundDone", as: Bool.self) ?? false
            try store.context.save()
        } catch {
            show(.failed(String(localized: "Ràpid couldn't open its words. Try closing and opening it again.")))
            return
        }
        if firstRoundDone { show(.home) } else { startFirstRound() }
    }

    func show(_ s: Screen) {
        screen = s
        screenKey += 1
    }

    // MARK: Where the player is

    var clearedLevels: Set<Int> { Set(levels.values.filter(\.cleared).map(\.level)) }
    var highestCleared: Int { clearedLevels.max() ?? 0 }
    /// The lowest level not yet cleared.
    var currentLevel: Int {
        (1...max(deck.maxLevel, 1)).first { !(levels[$0]?.cleared ?? false) } ?? deck.maxLevel
    }
    var dueCount: Int {
        let now = Date()
        return items.values.filter { $0.isMet && $0.due <= now && deck.byId[$0.cardId] != nil }.count
    }
    func unseenCount(level: Int) -> Int {
        deck.cards(level: level).filter { !(items[$0.id]?.isSeen ?? false) }.count
    }
    func progress(level: Int) -> LevelProgress { levels[level] ?? LevelProgress(level: level) }

    // MARK: Starting rounds

    private func nextSeed() -> UInt64 { seed &+= 0x9E37_79B9; return seed }

    func makeSession(_ kind: RoundKind, level: Int, onlyLevel: Int? = nil, firstRound: Bool = false) -> RoundSession {
        gate.pace = profile.pace
        let setup = RoundSetup(kind: kind, level: level, onlyLevel: onlyLevel, pace: profile.pace,
                               recentAnswers: recentAnswers, gate: gate, clearedLevels: clearedLevels,
                               firstRound: firstRound, seed: nextSeed())
        return RoundSession(setup: setup, deck: deck, items: items, confusions: confusions, scheduler: scheduler)
    }

    func startFirstRound() {
        let round = RoundModel(app: self, kind: .warmUp, level: 1, firstRound: true)
        show(.round(round))
    }

    /// Play the current level: warm-up if it has new cards, otherwise straight to the speed run.
    func play(level: Int? = nil) {
        let level = level ?? currentLevel
        if unseenCount(level: level) > 0 {
            show(.round(RoundModel(app: self, kind: .warmUp, level: level)))
        } else {
            startSpeedRun(level: level)
        }
    }

    func startSpeedRun(level: Int, steady: Bool = false) {
        show(.round(RoundModel(app: self, kind: .speedRun, level: level, steady: steady)))
    }

    func startReview(onlyLevel: Int? = nil) {
        show(.round(RoundModel(app: self, kind: .review, level: max(highestCleared, 1), onlyLevel: onlyLevel)))
    }

    // MARK: Saving

    func apply(_ outcome: AnswerOutcome, session: RoundSession) {
        items[outcome.item.cardId] = outcome.item
        if let other = outcome.confusedItem { items[other.cardId] = other }
        if let c = outcome.confusion {
            confusions.removeAll { $0.cardId == c.cardId && $0.confusedWithCardId == c.confusedWithCardId }
            confusions.append(c)
        }
        recentAnswers = session.recentAnswers
        gate = session.gate
        do {
            try store?.setGame(kind: "state", id: "recent", value: recentAnswers)
            try store?.setGame(kind: "state", id: "gate", value: gate)
            try store?.apply(outcome)
        } catch {
            assertionFailure("Save failed: \(error)")
        }
    }

    func record(speedRun run: SpeedRun, level: Int) {
        var p = progress(level: level)
        p.apply(run, at: Date())
        levels[level] = p
        try? store?.setGame(kind: "level", id: String(level), value: p)
        try? store?.context.save()
    }

    func markFirstRoundDone() {
        firstRoundDone = true
        try? store?.setGame(kind: "state", id: "firstRoundDone", value: true)
        try? store?.context.save()
    }

    func saveProfile() {
        try? store?.setGame(kind: "profile", id: "me", value: profile)
        try? store?.context.save()
    }

    /// The round is over: show what happened.
    func finish(_ result: RoundResult) {
        if result.firstRound { markFirstRoundDone() }
        if let run = result.speedRun { record(speedRun: run, level: result.level) }
        show(.result(result))
    }
}

/// What a finished round hands to the result screen.
struct RoundResult {
    struct Missed: Identifiable {
        let id = UUID()
        let english: String
        let catalan: String
        let picked: String?
    }

    let kind: RoundKind
    let level: Int
    let firstRound: Bool
    let steady: Bool
    let speedRun: SpeedRun?
    let right: Int
    let answered: Int
    let newWords: [String]
    let missed: [Missed]
    let stoppedEarly: Bool
}
