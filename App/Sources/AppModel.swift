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
        case summary(RoundResult)
        case levelUp(RoundResult)
        /// After a warm-up: the colla gathering, or everyone here and ready to build.
        case gather(RoundResult)
        case summit(descarregat: Bool)
        case home
        /// A crossword, full screen. Closing it saves it.
        case crossword(CrosswordModel)
        /// A finished crossword.
        case crosswordDone(CrosswordResult)
        /// El diari: the rack of daily puzzles.
        case diari
        /// A morning shift in the forn, full screen. Closing it ends the shift.
        case fornada(FornadaModel)
        /// A finished shift.
        case fornadaDone(FornadaResult)
    }

    enum Sheet: String, Identifiable {
        case library, settings, trophies, goals
        var id: String { rawValue }
    }

    private(set) var screen: Screen = .loading
    /// Changes whenever the screen does, for animation.
    private(set) var screenKey = 0
    var sheet: Sheet?
    /// The library's tab and grouping, kept so the library opens where the player left it.
    var libraryTab: LibraryView.Tab = .words
    var libraryByLevel = false
    /// Set when a round starts from the library, so leaving it goes back to the library.
    @ObservationIgnored var backToLibrary = false
    /// A shop's "meet a few more words" note: set by its button in the bar, shown in the shop.
    var shopMessage: [HomeSide: String] = [:]
    /// A goal whose button was tapped: it starts once the goals board has slid away.
    @ObservationIgnored var pendingGoal: GoalKind?
    /// A library practice that starts once the library has slid away.
    @ObservationIgnored var pendingPractice: (ids: [String], title: String)?
    /// The next round opens with a 3, 2, 1 (set while starting one from a goal or the library).
    @ObservationIgnored var countInNextRound = false

    private(set) var deck = Deck([])
    // Set by rounds and by finished crossword words.
    var items: [String: MemoryItem] = [:]
    private(set) var confusions: [Confusion] = []
    private(set) var levels: [Int: LevelProgress] = [:]
    private(set) var recentAnswers: [Bool] = []
    private(set) var gate = NewCardGate(pace: .normal)
    var profile = Profile(createdAt: Date())
    private(set) var firstRoundDone = false
    private(set) var tower = TowerSupport()
    /// A calm line under the tower after a fall or a long break.
    private(set) var towerMessage: String?
    var notifications = NotificationSettings()
    private(set) var sinceLastTime: String?
    /// Show the paper card asking about reminders.
    private(set) var askAboutReminders = false

    // Rewards
    private(set) var lifetime = Lifetime()
    private(set) var milestones: [Track: Milestone] = [:]
    private(set) var goals: [DailyGoal] = []
    private(set) var owned: Set<String> = Set(Catalogue.starters.map(\.id))
    /// Unlocks not yet seen in the trophy room.
    private(set) var inbox: [String] = []
    @ObservationIgnored private var carried: (stats: RoundStats, newWords: [String], missed: [RoundResult.Missed])?

    // Crossword
    /// The puzzle for each size, finished or not. One per size at a time.
    var crosswords: [CrosswordSize: CrosswordPlay] = [:]
    /// El diari puzzles opened so far, by day and band ("2026-12-11-band1").
    var dailies: [String: CrosswordPlay] = [:]
    /// The band the rack shows.
    var diariBand: DailyBand = .one
    /// The local day each word last counted as a crossword review: at most one a day.
    var crosswordReviewed: [String: String] = [:]
    /// Best crossword time in seconds, by size ("petit", "petit-expert").
    var crosswordBest: [String: Int] = [:]
    /// Expert crosswords: every clue in Catalan, accents typed. Opens at level 20.
    var crosswordExpert: Bool = LaunchOptions.current.uiTesting ? false : UserDefaults.standard.bool(forKey: "crosswordExpert") {
        didSet { UserDefaults.standard.set(crosswordExpert, forKey: "crosswordExpert") }
    }
    /// Which place on the plaça the home screen shows: the forn, the tower or the kiosk. Always opens on the tower.
    var homeSide: HomeSide = .torre {
        didSet { markSeen(homeSide) }
    }
    /// Shops the player has visited since they opened, so the "Nou" tab can go.
    var seenShops: Set<String> = LaunchOptions.current.uiTesting ? []
        : Set(UserDefaults.standard.stringArray(forKey: "seenShops") ?? []) {
        didSet { if !launch.uiTesting { UserDefaults.standard.set(Array(seenShops), forKey: "seenShops") } }
    }

    // Fornada
    /// The loaves from the last shift, for the shop window.
    var lastLoaves: [Loaf] = []
    /// The local day each word was last spelled in the forn, for picking and the once-a-day review.
    var spelledOn: [String: String] = [:]

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private(set) var store: SwiftDataStore?
    @ObservationIgnored let scheduler = FSRSScheduler()
    @ObservationIgnored let calendar = Calendar.current
    @ObservationIgnored private var seed = UInt64(Date().timeIntervalSince1970 * 1000)
    @ObservationIgnored let launch = LaunchOptions.current
    @ObservationIgnored lazy var reminders = Reminders(app: self)

    // MARK: Start-up

    func bootstrap() {
        guard store == nil else { return }
        do {
            let container = try StoreSchema.container(inMemory: launch.inMemory)
            let store = SwiftDataStore(context: container.mainContext)
            self.container = container
            self.store = store
            if let seed = launch.seed { self.seed = seed }

            if let url = Bundle.main.url(forResource: "packs", withExtension: nil) {
                let (manifest, packs) = try ContentLoader.readPacks(from: url)
                try ContentLoader.load(manifest: manifest, packs: packs, into: store)
            }
            deck = Deck(try store.allCards())
            if let demo = launch.demo { try Demo.seed(demo, app: self, store: store) }
            try reload()
            if launch.demo == .home || launch.demo == .diari || launch.demo == .expert { profile.coins = max(profile.coins, 1_340) }
            // Speed-run screenshots show the power-ups, and one fall already counted so the Relaxed offer shows.
            if launch.demo == .speedRun { profile.coins = max(profile.coins, 200); profile.fallsInARow = 1 }
            for id in launch.equip {
                guard let c = Catalogue.byId[id] else { continue }
                owned.insert(id)
                profile.equippedCosmetics[c.slot.rawValue] = id
            }
        } catch {
            show(.failed(String(localized: "Ràpid couldn't open its words. Try closing and opening it again.")))
            return
        }
        appOpened()
        if launch.demo == .summit { show(.summit(descarregat: false)); return }
        if firstRoundDone { show(.home) } else { startFirstRound() }
    }

    /// Read everything back from the store.
    func reload() throws {
        guard let store else { return }
        items = try store.memoryItems()
        confusions = try store.confusions()
        levels = Dictionary(uniqueKeysWithValues: try store.games(kind: "level", as: LevelProgress.self).map { ($0.level, $0) })
        if let p = try store.game(kind: "profile", id: "me", as: Profile.self) { profile = p }
        else { try store.setGame(kind: "profile", id: "me", value: profile) }
        recentAnswers = try store.game(kind: "state", id: "recent", as: [Bool].self) ?? []
        gate = try store.game(kind: "state", id: "gate", as: NewCardGate.self) ?? NewCardGate(pace: profile.pace)
        firstRoundDone = try store.game(kind: "state", id: "firstRoundDone", as: Bool.self) ?? false
        tower = try store.game(kind: "state", id: "tower", as: TowerSupport.self) ?? TowerSupport()
        notifications = try store.game(kind: "state", id: "notifications", as: NotificationSettings.self) ?? NotificationSettings()
        lifetime = try store.game(kind: "state", id: "lifetime", as: Lifetime.self) ?? Lifetime()
        inbox = try store.game(kind: "state", id: "inbox", as: [String].self) ?? []
        milestones = Dictionary(uniqueKeysWithValues: try store.games(kind: "milestone", as: Milestone.self)
            .compactMap { m in m.trackKind.map { ($0, m) } })
        goals = try store.games(kind: "dailyGoal", as: DailyGoal.self)
        owned = Set(Catalogue.starters.map(\.id)).union(try store.games(kind: "unlock", as: Unlock.self).map(\.cosmeticId))
        crosswords = Dictionary(try store.games(kind: "crossword", as: CrosswordPlay.self).map { ($0.puzzle.size, $0) }) { a, _ in a }
        dailies = Dictionary(try store.games(kind: "daily", as: CrosswordPlay.self).compactMap { p in
            p.puzzle.daily.map { (CrosswordDaily.key(day: $0, band: DailyBand(rawValue: p.puzzle.band ?? 1) ?? .one), p) }
        }) { a, _ in a }
        crosswordReviewed = try store.game(kind: "state", id: "crosswordReviewed", as: [String: String].self) ?? [:]
        lastLoaves = try store.game(kind: "state", id: "lastLoaves", as: [Loaf].self) ?? []
        spelledOn = try store.game(kind: "state", id: "spelledOn", as: [String: String].self) ?? [:]
        crosswordBest = try store.game(kind: "state", id: "crosswordBest", as: [String: Int].self) ?? [:]
        if lifetime.sessions == 0 {
            // After an import, rebuild the running totals from the punch cards.
            lifetime.sessions = milestones[.sessions]?.count ?? 0
            lifetime.fast = milestones[.fastAnswers]?.count ?? 0
            lifetime.correct = milestones[.correctAnswers]?.count ?? 0
            lifetime.rescued = milestones[.rescued]?.count ?? 0
            lifetime.perfectRuns = milestones[.perfectRuns]?.count ?? 0
        }
        try store.context.save()
        // First run with the three-place plaça: a kiosk that was already open isn't news.
        if !launch.uiTesting, UserDefaults.standard.stringArray(forKey: "seenShops") == nil {
            seenShops = crosswordOpen ? [HomeSide.mots.rawValue] : []
        }
    }

    /// The app came to the front: check the tower and tidy reminders.
    func appOpened() {
        let now = Date()
        let clearedAt = levels.values.reduce(into: [Int: Date]()) { acc, p in if let d = p.clearedAt { acc[p.level] = d } }
        switch tower.checkOnOpen(at: now, calendar: calendar, foundations: foundations, items: items, clearedAt: clearedAt) {
        case .fell(let level):
            towerMessage = String(localized: "Your tower came down. Rebuild level \(level) to put it back.")
        case .welcomeBack:
            towerMessage = String(localized: "Welcome back. A few levels need a refresh.")
        case .nothing:
            break
        }
        save(tower, id: "tower")
        reminders.appOpened()
        updateSinceLastTime()
    }

    func show(_ s: Screen) {
        if case .home = s {
            sessionSoFar = []
            powerUses = [:]
            if backToLibrary { backToLibrary = false; sheet = .library }
        }
        screen = s
        screenKey += 1
    }

    // MARK: Where the player is

    var foundations: Foundations { Foundations(deck: deck, clearedLevels: clearedLevels, scheduler: scheduler) }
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
    var metCount: Int { items.values.filter(\.isMet).count }
    func unseenCount(level: Int) -> Int {
        deck.cards(level: level).filter { !(items[$0.id]?.isSeen ?? false) }.count
    }
    func progress(level: Int) -> LevelProgress { levels[level] ?? LevelProgress(level: level) }

    func look(level: Int, at now: Date = Date()) -> BlockLook {
        // While the tower is down the only way on is the rebuild, so no block is marked next.
        tower.look(level: level, nextLevel: tower.isDown ? -1 : currentLevel, cleared: levels[level]?.cleared ?? false,
                   at: now, calendar: calendar, foundations: foundations, items: items)
    }

    /// The lowest cracked block, for the warning line.
    var crackingLevel: Int? {
        let now = Date()
        return clearedLevels.sorted().first { foundations.blockState(level: $0, items: items, at: now) == .cracked }
    }

    var libraryHealth: Double? { Memory.libraryHealth(items.values, scheduler: scheduler, at: Date()) }

    // MARK: Starting rounds

    private func nextSeed() -> UInt64 { seed &+= 0x9E37_79B9; return seed }

    func makeSession(_ kind: RoundKind, level: Int, onlyLevel: Int? = nil, firstRound: Bool = false,
                     focus: [String]? = nil) -> RoundSession {
        gate.pace = profile.pace
        let setup = RoundSetup(kind: kind, level: level, onlyLevel: onlyLevel, pace: profile.pace,
                               recentAnswers: recentAnswers, gate: gate, clearedLevels: clearedLevels,
                               firstRound: firstRound, seed: nextSeed(),
                               extraNew: kind == .warmUp ? extrasToMeet(upTo: level) : [], focus: focus)
        return RoundSession(setup: setup, deck: deck, items: items, confusions: confusions, scheduler: scheduler)
    }

    /// Situation pack cards and verb forms open at or below `level` and not seen yet, in the order they open.
    func extrasToMeet(upTo level: Int) -> [String] {
        deck.extras.filter { $0.level <= level && !(items[$0.id]?.isSeen ?? false) }
            .sorted { ($0.level, $0.order, $0.id) < ($1.level, $1.order, $1.id) }
            .map(\.id)
    }

    /// The latest situation pack that is open and still has cards to meet, for the tauler.
    var newSituation: Topics.Situation? {
        Topics.situations.last { s in
            s.opensAt <= currentLevel && deck.extras.contains { $0.situation == s.id && !(items[$0.id]?.isSeen ?? false) }
        }
    }

    /// The cards in `ids` the player has already met. Practise never brings in new cards.
    func met(_ ids: [String]) -> [String] { ids.filter { items[$0]?.isMet ?? false } }

    /// Practise one group from the library: a topic, a situation or a verb. Only cards already met.
    func practise(_ ids: [String], title: String) {
        let ids = met(ids)
        guard !ids.isEmpty else { return }
        pendingPractice = (ids, title)
        if sheet == nil { startPendingPractice() } else { sheet = nil }
    }

    /// Called when the library has finished sliding away. Opens with a 3, 2, 1.
    func startPendingPractice() {
        guard let p = pendingPractice else { return }
        pendingPractice = nil
        backToLibrary = true
        countInNextRound = true
        show(.round(RoundModel(app: self, kind: .review, level: max(highestCleared, 1), focus: p.ids, focusTitle: p.title)))
        countInNextRound = false
    }

    func startFirstRound() {
        show(.round(RoundModel(app: self, kind: .warmUp, level: 1, firstRound: true)))
    }

    /// The main button: rebuild while the tower is down, otherwise play the next level.
    func playMain() {
        if let base = tower.fallenFrom { startRebuild(level: base) } else { play() }
    }

    /// Play a level: warm-up if it has new cards, otherwise straight to the speed run.
    func play(level: Int? = nil) {
        if let base = tower.fallenFrom { startRebuild(level: base); return }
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

    /// A Rebuild round: only the loose block's cards, stalest first, with the gentler review timer.
    func startRebuild(level: Int) {
        show(.round(RoundModel(app: self, kind: .review, level: max(highestCleared, 1), onlyLevel: level, rebuild: true)))
    }

    /// Tapping a block on the tower.
    func tap(level: Int) {
        switch look(level: level) {
        case .next: play(level: level)
        case .cleared(let state):
            if tower.fallenFrom == level || state == .loose { startRebuild(level: level) }
            else { startReview(onlyLevel: level) }
        case .fallen: startReview(onlyLevel: level)
        case .locked: break
        }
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

    func save<T: Encodable>(_ value: T, id: String) {
        try? store?.setGame(kind: "state", id: id, value: value)
        try? store?.context.save()
    }

    func record(speedRun run: SpeedRun, level: Int) {
        var p = progress(level: level)
        p.apply(run, at: Date())
        levels[level] = p
        try? store?.setGame(kind: "level", id: String(level), value: p)
        profile.noteSpeedRun(fell: run.fallen)
        saveProfile()
    }

    /// Power-ups used since the player was last home. Each use doubles the next price.
    private(set) var powerUses: [PowerUp: Int] = [:]
    func price(_ power: PowerUp) -> Int { power.price(uses: powerUses[power] ?? 0) }
    func canAfford(_ power: PowerUp) -> Bool { profile.coins >= price(power) }

    /// Pay for a power-up. False when there aren't enough coins.
    func spend(_ power: PowerUp) -> Bool {
        let cost = price(power)
        guard profile.coins >= cost else { return false }
        profile.coins -= cost
        powerUses[power, default: 0] += 1
        saveProfile()
        return true
    }

    /// The summary's one-tap offer after two falls in a row. Asked once.
    func answerRelaxedOffer(yes: Bool) {
        profile.relaxedOfferAnswered = true
        if yes { profile.timerMode = .relaxed }
        saveProfile()
    }

    func saveProfile() {
        try? store?.setGame(kind: "profile", id: "me", value: profile)
        try? store?.context.save()
    }

    func saveNotifications() {
        save(notifications, id: "notifications")
        reminders.reschedule()
    }

    /// A warm-up hands its words to the speed run that follows, so the summary shows both.
    func carryOver(stats: RoundStats, newWords: [String], missed: [RoundResult.Missed]) {
        guard let c = carried else { carried = (stats, newWords, missed); return }
        var s = c.stats
        s.newWords += stats.newWords; s.right += stats.right; s.revived += stats.revived
        s.fast += stats.fast; s.points += stats.points; s.bestInARow = max(s.bestInARow, stats.bestInARow)
        carried = (s, c.newWords + newWords, c.missed + missed)
    }

    /// A warm-up finished: show how much of the colla is here, or the "Som-hi" moment once everyone is.
    func warmUpDone(_ result: RoundResult) { show(.gather(result)) }

    /// Words of a level met so far, out of all of them: the crowd in the plaça.
    func gathered(level: Int) -> (here: Int, total: Int) {
        let total = deck.cards(level: level).count
        return (total - unseenCount(level: level), total)
    }

    /// Gather screen, Build the tower / Keep going: on to the speed run or the next warm-up.
    func gatherContinue(_ result: RoundResult) {
        guard case .gather = screen else { return }
        carryOver(stats: result.stats, newWords: result.newWords, missed: result.missed)
        carry(result)
        if unseenCount(level: result.level) == 0 { startSpeedRun(level: result.level) } else { play(level: result.level) }
    }

    /// Gather screen, cross: end the session with a summary of the warm-ups so far.
    func gatherClose(_ result: RoundResult) {
        if case .gather = screen { finish(result) }
    }

    /// Words above 90% freshness right now.
    var topStrengthCount: Int {
        let now = Date()
        return items.values.filter { $0.isMet && scheduler.retrievability($0, at: now) > 0.9 }.count
    }

    var wasCarregat: Bool { owned.contains("trophy.carregat") }

    /// The round is over: work out what changed and show the summary.
    func finish(_ result: RoundResult) {
        var result = result
        if let c = carried {
            result.newWords = c.newWords + result.newWords
            result.missed = c.missed + result.missed
            result.stats.newWords += c.stats.newWords
            result.stats.right += c.stats.right
            result.stats.revived += c.stats.revived
            result.stats.fast += c.stats.fast
            result.stats.points += c.stats.points
            result.stats.bestInARow = max(result.stats.bestInARow, c.stats.bestInARow)
        }
        carried = nil
        if result.firstRound {
            firstRoundDone = true
            save(true, id: "firstRoundDone")
        }
        if let run = result.speedRun { record(speedRun: run, level: result.level) }
        if result.rebuild {
            result.backUp = tower.afterRebuild(at: Date(), foundations: foundations, items: items)
            if !tower.isDown { towerMessage = nil }
            save(tower, id: "tower")
        }
        result.tomorrow = Memory.tomorrowForecast(items.values, at: Date())
        if !result.stoppedEarly || result.answered > 0 { settleRewards(&result) }
        reminders.played()
        if result.speedRun?.cleared == true { show(.levelUp(result)) } else { showSummary(result) }
    }

    /// Levels cleared earlier in this session. Continue on the level-up screen chains levels,
    /// and the summary at the end covers all of them, not just the last round.
    @ObservationIgnored private var sessionSoFar: [RoundResult] = []

    /// The summary for the whole session.
    private func showSummary(_ result: RoundResult) {
        let whole = result.session(after: sessionSoFar)
        sessionSoFar = []
        show(.summary(whole))
    }

    /// Keep the session's speed for the next round (a few steps easier), opened with a countdown.
    @ObservationIgnored private var carriedSpeed: Int?
    func carry(_ result: RoundResult) { carriedSpeed = result.carriedSpeed }
    func takeCarriedSpeed() -> Int? { defer { carriedSpeed = nil }; return carriedSpeed }

    /// Level-up screen, cross: end the session with this round's summary.
    func levelUpClose(_ result: RoundResult) {
        if case .levelUp = screen { showSummary(result) }
    }

    /// Level-up screen, Continue: straight into the next level, unless this was the top
    /// (or a big unlock is waiting), which goes through the summary first.
    func levelUpContinue(_ result: RoundResult) {
        guard case .levelUp = screen else { return }
        let bigUnlock = result.rewards?.unlocked.contains { $0.id == "trophy.carregat" || $0.id == "finish.trencadis" } ?? false
        if result.level < deck.maxLevel && !tower.isDown && !bigUnlock {
            carry(result)
            sessionSoFar.append(result)
            play(level: result.level + 1)
        } else {
            showSummary(result)
        }
    }

    private func settleRewards(_ result: inout RoundResult) {
        var stats = result.stats
        if let run = result.speedRun, run.cleared {
            stats.clearedLevel = result.level
            stats.perfect = run.perfect && !result.steady
            stats.firstAttempt = progress(level: result.level).attempts == 1
        }
        stats.rebuiltBlocks = result.rebuild ? max(result.backUp.count, 0) : 0
        let rewards = settle(stats)
        result.stats = stats
        result.rewards = rewards
        result.almost = AlmostYours.closest(milestones: milestones, owned: owned, coins: profile.coins)
    }

    /// Coins, punch cards, goals and unlocks for anything played: a round or a crossword.
    func settle(_ stats: RoundStats) -> RoundRewards {
        let carregat = !wasCarregat && clearedLevels.contains(deck.maxLevel) && deck.maxLevel >= 57
        let descarregat = !owned.contains("finish.trencadis") && clearedLevels.contains(deck.maxLevel)
            && deck.main.allSatisfy { c in items[c.id].map { $0.isMet && scheduler.retrievability($0, at: Date()) > 0.9 } ?? false }
        let ctx = RewardContext(now: Date(), calendar: calendar, topStrengthCount: topStrengthCount,
                                levelsClearedCount: clearedLevels.count, carregat: carregat, descarregat: descarregat,
                                crosswordOpen: crosswordOpen, fadingCount: fadingCount)
        var ctxF = ctx
        ctxF.fornOpen = fornOpen
        let rewards = Ledger.settle(stats, context: ctxF, lifetime: &lifetime, milestones: &milestones, goals: &goals, owned: owned)
        profile.coins += rewards.totalCoins
        let now = Date()
        for c in rewards.unlocked + [rewards.dailyBonus].compactMap({ $0 }) {
            owned.insert(c.id)
            inbox.append(c.id)
            try? store?.setGame(kind: "unlock", id: c.id, value: Unlock(cosmeticId: c.id, unlockedAt: now,
                                                                        source: c.id == rewards.dailyBonus?.id ? "daily" : "milestone"))
        }
        for m in milestones.values { try? store?.setGame(kind: "milestone", id: m.track, value: m) }
        for g in goals { try? store?.setGame(kind: "dailyGoal", id: g.date + "|" + g.goalId, value: g) }
        save(lifetime, id: "lifetime")
        save(inbox, id: "inbox")
        saveProfile()
        return rewards
    }

    // MARK: Cosmetics

    func buy(_ id: String) -> Bool {
        guard let price = Catalogue.price(id), profile.coins >= price, !owned.contains(id) else { return false }
        profile.coins -= price
        owned.insert(id)
        try? store?.setGame(kind: "unlock", id: id, value: Unlock(cosmeticId: id, unlockedAt: Date(), source: "coins"))
        saveProfile()
        return true
    }

    func equip(_ id: String) {
        guard owned.contains(id), let c = Catalogue.byId[id] else { return }
        profile.equippedCosmetics[c.slot.rawValue] = id
        saveProfile()
        if c.slot == .icon { AppIcon.set(id) }
    }

    func equipped(_ slot: Slot) -> String {
        profile.equippedCosmetics[slot.rawValue] ?? Catalogue.starters.first { $0.slot == slot }!.id
    }

    func clearInbox() {
        inbox = []
        save(inbox, id: "inbox")
    }

    var todaysGoals: [DailyGoal] {
        let day = TowerSupport.day(Date(), calendar)
        let g = goals.filter { $0.date == day }
        return g.isEmpty ? DailyGoals.goals(for: day, crosswordOpen: crosswordOpen, fornOpen: fornOpen, fadingCount: fadingCount)
                         : DailyGoals.fit(g, fadingCount: fadingCount, crosswordOpen: crosswordOpen)
    }

    /// Met words below the cracked line: what "Bring back 5 fading words" can count.
    var fadingCount: Int {
        let now = Date()
        return items.values.filter { $0.isMet && scheduler.retrievability($0, at: now) < Tuning.standard.blockCracked }.count
    }

    /// After the summary.
    func summaryDone(_ result: RoundResult) {
        if notifications.shouldAsk(afterFirstSummary: firstRoundDone, highestCleared: highestCleared) {
            askAboutReminders = true
        }
        if let u = result.rewards?.unlocked.map(\.id) {
            if u.contains("finish.trencadis") { show(.summit(descarregat: true)); return }
            if u.contains("trophy.carregat") { show(.summit(descarregat: false)); return }
        }
        show(.home)
    }

    func summitDone() { show(.home) }

    func answerReminderQuestion(yes: Bool) {
        askAboutReminders = false
        if yes {
            Task { await reminders.requestPermission() }
        } else {
            notifications.consent = notifications.consent == .notAsked ? .notNow : .notNowTwice
            saveNotifications()
        }
    }

    // MARK: Since last time

    private struct Visit: Codable { var at: Date; var cleared: Int; var met: Int }

    private func updateSinceLastTime() {
        let now = Visit(at: Date(), cleared: clearedLevels.count, met: metCount)
        if let last = try? store?.game(kind: "state", id: "visit", as: Visit.self) {
            let levelsUp = now.cleared - last.cleared
            let words = now.met - last.met
            var parts: [String] = []
            if levelsUp > 0 { parts.append(levelsUp == 1 ? String(localized: "1 level") : String(localized: "\(levelsUp) levels")) }
            if words > 0 { parts.append(words == 1 ? String(localized: "1 new word") : String(localized: "\(words) new words")) }
            sinceLastTime = parts.isEmpty ? nil : String(localized: "Since last time: \(parts.joined(separator: ", "))")
        }
        save(now, id: "visit")
    }

    // MARK: Export and import

    func exportData() -> Data? {
        try? store?.snapshot(now: Date()).exportData()
    }

    func importData(_ data: Data) throws {
        let snapshot = try ProgressSnapshot.importData(data)
        try store?.replace(with: snapshot)
        save(true, id: "firstRoundDone")
        try reload()
        show(.home)
    }
}

/// What a finished round hands to the summary.
struct RoundResult {
    struct Missed: Identifiable {
        let id = UUID()
        let english: String
        let catalan: String
        let picked: String?
    }

    let kind: RoundKind
    let level: Int
    let onlyLevel: Int?
    let firstRound: Bool
    let steady: Bool
    let rebuild: Bool
    let speedRun: SpeedRun?
    var right: Int
    var answered: Int
    var bestRun: Int
    var fastestMs: Int?
    var newWords: [String]
    var missed: [Missed]
    let stoppedEarly: Bool
    /// Filled in by the app: levels that came back after a rebuild.
    var backUp: [Int] = []
    /// Filled in by the app: reviews due in the next 24 hours.
    var tomorrow = 0
    var stats = RoundStats()
    /// Where the next round in this session starts on the speed scale.
    var carriedSpeed = 0
    /// Right answers in under a second.
    var lightning = 0
    var rewards: RoundRewards?
    var almost: [AlmostYours] = []
    /// Rounds in the session this summary covers: more than one when levels were chained.
    var roundsInSession = 1
    /// Levels cleared in the session, oldest first, with their speed-run scores.
    var clearedRuns: [(level: Int, score: Int, total: Int)] = []
}

extension RoundResult {
    /// This round with the rounds before it in the same session folded in:
    /// words, misses, coins, stamps and unlocks from every level played.
    func session(after earlier: [RoundResult]) -> RoundResult {
        let all = earlier + [self]
        var r = self
        r.roundsInSession = all.count
        r.clearedRuns = all.compactMap { x in
            guard let run = x.speedRun, run.cleared else { return nil }
            return (level: x.level, score: run.score, total: run.total)
        }
        guard !earlier.isEmpty else { return r }
        r.right = all.reduce(0) { $0 + $1.right }
        r.answered = all.reduce(0) { $0 + $1.answered }
        r.bestRun = all.map(\.bestRun).max() ?? bestRun
        r.fastestMs = all.compactMap(\.fastestMs).min()
        r.lightning = all.reduce(0) { $0 + $1.lightning }
        var words = Set<String>()
        r.newWords = all.flatMap(\.newWords).filter { words.insert($0).inserted }
        var misses = Set<String>()
        r.missed = all.flatMap(\.missed).filter { misses.insert($0.english + "|" + $0.catalan).inserted }
        r.rewards = all.compactMap(\.rewards).reduce(nil) { (sum: RoundRewards?, x: RoundRewards) -> RoundRewards? in
            sum.map { $0.adding(x) } ?? x
        }
        r.almost = all.last { !$0.almost.isEmpty }?.almost ?? []
        return r
    }
}
