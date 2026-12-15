import Foundation
import Engine
import Game
import Store

/// Launch arguments used by UI tests and screenshots.
///   -uiTesting       fresh in-memory data, fixed random seed, test identifiers on
///   -demo <name>     start from a prepared state (see `Demo`)
///   -realTimer       UI tests only: let cards run out on time (off by default, so a slow runner can't fail a test)
struct LaunchOptions {
    var uiTesting = false
    /// UI tests: cards run out on the real clock. Off by default under -uiTesting.
    var realTimer = true
    var inMemory = false
    var seed: UInt64?
    var demo: Demo.Scene?
    /// UI tests: show share picture N instead of the app.
    var shareGallery: Int?
    /// UI tests: own and wear these cosmetics, comma separated (the app icon itself isn't changed).
    var equip: [String] = []
    /// UI tests: the forn opens on a busy, frozen moment of the rush, for the site picture.
    var rushShowcase = false

    static let current: LaunchOptions = {
        let args = ProcessInfo.processInfo.arguments
        var o = LaunchOptions()
        if args.contains("-uiTesting") {
            o.uiTesting = true
            o.inMemory = true
            o.seed = 42
            o.realTimer = args.contains("-realTimer")
        }
        if let i = args.firstIndex(of: "-demo"), i + 1 < args.count {
            o.demo = Demo.Scene(rawValue: args[i + 1])
        }
        if o.uiTesting, let i = args.firstIndex(of: "-equip"), i + 1 < args.count {
            o.equip = args[i + 1].split(separator: ",").map(String.init)
        }
        if o.uiTesting, args.contains("-rushShowcase") { o.rushShowcase = true }
        if let i = args.firstIndex(of: "-shareGallery"), i + 1 < args.count { o.shareGallery = Int(args[i + 1]) }
        return o
    }()
}

/// Prepared states for UI tests and screenshots.
enum Demo {
    enum Scene: String {
        /// Levels 1 to 12 cleared, mostly crisp, a few faded, level 4 cracked.
        case home
        /// Levels 1 to 8 cleared, level 3 loose: the tower comes down on open.
        case towerDown
        /// Levels 1 to 4 cleared and level 5's cards seen: ready for a speed run.
        case speedRun
        /// Every level cleared and fresh: opens on the Carregat screen.
        case summit
        /// Levels 1 to 4 cleared, 12 of level 5's 20 words met: two short warm-ups from the tower.
        case warmUp
        /// Levels 1 to 22 cleared and fresh: Expert crosswords are open.
        case expert
        /// Levels 1 to 30 cleared and fresh: two bands of El diari.
        case diari
        /// Levels 1 and 2 cleared: both shops still shuttered.
        case newcomer
    }

    @MainActor
    static func seed(_ scene: Scene, app: AppModel, store: SwiftDataStore) throws {
        let now = Date()
        var fresh: [Int: Double] = [:]
        let cleared: ClosedRange<Int>
        switch scene {
        case .home:
            cleared = 1...12
            for l in cleared { fresh[l] = 0.95 }
            fresh[2] = 0.80; fresh[7] = 0.82; fresh[4] = 0.64
        case .towerDown:
            cleared = 1...8
            for l in cleared { fresh[l] = 0.93 }
            fresh[3] = 0.45
        case .speedRun:
            cleared = 1...4
            for l in 1...5 { fresh[l] = 0.93 }
        case .summit:
            cleared = 1...app.deck.maxLevel
            for l in cleared { fresh[l] = 0.95 }
        case .expert:
            cleared = 1...22
            for l in cleared { fresh[l] = 0.95 }
        case .diari:
            cleared = 1...30
            for l in cleared { fresh[l] = 0.95 }
        case .newcomer:
            cleared = 1...2
            for l in 1...3 { fresh[l] = 0.93 }
        case .warmUp:
            cleared = 1...4
            for l in 1...4 { fresh[l] = 0.93 }
            for card in app.deck.cards(level: 5).prefix(12) { try store.upsert(item(card.id, freshness: 0.9, now: now)) }
        }
        for (level, r) in fresh {
            for card in app.deck.cards(level: level) {
                try store.upsert(item(card.id, freshness: r, now: now))
            }
        }
        for level in cleared {
            let p = LevelProgress(level: level, cleared: true, bestScore: 28, attempts: 1,
                                  clearedAt: now.addingTimeInterval(-30 * 86_400))
            try store.setGame(kind: "level", id: String(level), value: p)
        }
        try store.setGame(kind: "state", id: "firstRoundDone", value: true)
        var tower = TowerSupport()
        tower.lastOpenAt = now.addingTimeInterval(-86_400)
        try store.setGame(kind: "state", id: "tower", value: tower)
        try store.context.save()
    }

    /// A reviewed item whose freshness is `r` right now (stability 10 days).
    static func item(_ id: String, freshness r: Double, now: Date) -> MemoryItem {
        let days = 10 * (pow(r, -2) - 1) * 81 / 19
        var i = MemoryItem(cardId: id, now: now)
        i.state = .review; i.stability = 10; i.difficulty = 5; i.reps = 3; i.rightCount = 3
        i.lastReview = now.addingTimeInterval(-days * 86_400)
        i.firstSeenAt = i.lastReview
        i.lastAskedAt = i.lastReview
        i.due = i.lastReview!.addingTimeInterval(10 * 86_400)
        return i
    }
}
