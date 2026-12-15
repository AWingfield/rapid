import Foundation
import Engine

// The morning rush: the forn's game. Customers come in with an order ticket (the English, or a short
// Catalan clue for a word you know well). Spell the Catalan with paper scraps to shape the dough. It goes
// in the oven and browns on its own: a bell rings when it is ready, take it out before it burns, and it goes
// to the customer. Several things on the go at once: that's the fun. Two minutes a shift.

public enum MorningRush {
    public static let shiftSeconds: Double = 120
    /// The last stretch of the shift, when customers come in faster and wait less.
    public static let rushSeconds: Double = 30
    public static let ovenSlots = 2
    public static let maxCustomers = 3
    /// The first customers come one at a time, so a new player learns the flow.
    public static let calmCustomers = 3
    public static let failsToGiveUp = 3
    /// A clean spelling opens the oven door: everything else stops browning for this long.
    public static let steamPause: Double = 2
    /// Loaf browning, as a share of its bake time: pale, then golden (ready), then dark, then burnt.
    public static let readyAt = 0.38
    public static let darkAt = 0.78
    public static let burnsAt = 1.08

    /// How a loaf looks at a point in its bake.
    public static func loaf(at progress: Double) -> Loaf {
        progress < readyAt ? .pale : progress < darkAt ? .golden : progress < burnsAt ? .dark : .burnt
    }

    /// The words for a shift, in the order they'll be asked: well-known words you've spelled least recently,
    /// shuffled. A word you know very well carries its Catalan clue, so a regular can order it in Catalan.
    public static func words(cards: [Card], items: [String: MemoryItem], scheduler: Scheduler, spelledOn: [String: String],
                             highestCleared: Int, at now: Date, seed: String, count: Int = 40) -> [FornadaWord] {
        struct Cand { let card: Card; let units: [String]; let r: Double; let key: (String, UInt64) }
        var cands: [Cand] = []
        for card in cards where !card.hidden {
            guard let item = items[card.id], item.isMet, let u = Fornada.units(card) else { continue }
            cands.append(Cand(card: card, units: u, r: scheduler.retrievability(item, at: now),
                              key: (spelledOn[card.id] ?? "", CrosswordGenerator.number(from: seed + "|" + card.id))))
        }
        cands.sort { a, b in
            let ia = Fornada.freshBand.contains(a.r) || a.r > Fornada.freshBand.upperBound
            let ib = Fornada.freshBand.contains(b.r) || b.r > Fornada.freshBand.upperBound
            if ia != ib { return ia }
            return a.key < b.key
        }
        var picked = Array(cands.prefix(count))
        var rng = SeededRandom(seed: CrosswordGenerator.number(from: seed))
        for i in stride(from: picked.count - 1, to: 0, by: -1) { picked.swapAt(i, Int(rng.next() % UInt64(i + 1))) }
        return picked.map { c in
            var tiles = c.units + Fornada.decoys(c.units, highestCleared: highestCleared, rng: &rng)
            for k in stride(from: tiles.count - 1, to: 0, by: -1) { tiles.swapAt(k, Int(rng.next() % UInt64(k + 1))) }
            let clue = c.r >= 0.9 ? c.card.clueCa.flatMap { $0.isEmpty ? nil : $0 } : nil
            return FornadaWord(cardId: c.card.id, english: c.card.english, catalan: c.card.catalan, units: c.units,
                               hint: c.card.hint, tiles: tiles, especial: false, clue: clue)
        }
    }
}

/// How fast the shift runs.
public struct RushPace: Sendable, Equatable {
    /// Patience and bake time multiplier: 1 normal, 1.5 relaxed.
    public var slack: Double
    /// No timer: customers never leave and nothing burns.
    public var noClock: Bool
    /// UI tests: loaves bake in a moment, nobody leaves, nothing burns, and the shift waits to be closed.
    public var testing: Bool

    public init(slack: Double = 1, noClock: Bool = false, testing: Bool = false) {
        self.slack = slack; self.noClock = noClock; self.testing = testing
    }
}

public struct RushShift: Sendable {
    public enum Kind: String, Sendable { case one, regular, pair, delivery }

    public enum WordState: Sendable, Equatable { case todo, dough, baking, done }

    public struct OrderWord: Sendable {
        public var word: FornadaWord
        public var state: WordState = .todo
        public var fails = 0
        /// Spelled right first time.
        public var clean = false
        public var loaf: Loaf?
        /// Ordered with its Catalan clue.
        public var byClue: Bool { word.clue != nil }
    }

    public struct Order: Sendable, Identifiable {
        public let id: Int
        public let kind: Kind
        public var words: [OrderWord]
        public var patience: Double
        public let maxPatience: Double
        public let arrivedAt: Double
        public var tips = 0
        /// Served or gone: leaving the counter.
        public var leaving: Outcome?
        public var leftAt: Double?

        public enum Outcome: Sendable { case served, walkedOut }
        public var share: Double { maxPatience > 0 ? max(0, patience / maxPatience) : 1 }
    }

    public struct Baking: Sendable, Equatable {
        public let order: Int
        public let word: Int
        public var progress: Double = 0
        public let length: Double
        public var rang = false
        public var warned = false
        public var loaf: Loaf { MorningRush.loaf(at: progress) }
    }

    public enum Event: Sendable, Equatable {
        case arrived(order: Int)
        case placed
        /// Spelled right: the dough is shaped. Clean = right first time.
        case shaped(clean: Bool)
        case torn(slots: [Int])
        /// The third wrong try: the answer shows and the dough goes in anyway.
        case gaveUp(answer: [String])
        /// The done ping: a loaf is ready to come out.
        case ready(slot: Int)
        /// A loaf is about to burn.
        case smoking(slot: Int)
        case burnt
        case served(order: Int, golden: Bool)
        case walkedOut(order: Int)
        case mindChange(order: Int)
        case shiftOver
    }

    public let pace: RushPace
    public private(set) var t: Double = 0
    public private(set) var orders: [Order] = []
    public private(set) var oven: [Baking?] = Array(repeating: nil, count: MorningRush.ovenSlots)
    /// Shaped dough waiting for room in the oven.
    public private(set) var proving: [(order: Int, word: Int)] = []
    /// The ticket being spelled.
    public private(set) var selected: (order: Int, word: Int)?
    public private(set) var slots: [Int?] = []
    public private(set) var coins = 0
    public private(set) var served = 0
    public private(set) var walkedOut = 0
    public private(set) var burnt = 0
    /// Loaves served, in order, for the summary shelf.
    public private(set) var loaves: [Loaf] = []
    /// What each spelled word says about the word, once per word.
    public private(set) var reviews: [(cardId: String, review: CrosswordReview)] = []
    /// Words that walked out or were given up on: back next time.
    public private(set) var missed: [FornadaWord] = []
    public private(set) var isOver = false
    private var pool: [FornadaWord]
    private var nextWord = 0
    private var nextId = 0
    private var nextArrival: Double = 0.6
    private var calmLeft = MorningRush.calmCustomers
    private var steamLeft: Double = 0
    private var rng: SeededRandom
    private var hadDelivery = false
    private var hadMindChange = false

    public init(words: [FornadaWord], pace: RushPace = RushPace(), seed: UInt64 = 1) {
        pool = words
        self.pace = pace
        rng = SeededRandom(seed: seed)
    }

    public var timeLeft: Double { max(0, MorningRush.shiftSeconds - t) }
    public var inRush: Bool { t >= MorningRush.shiftSeconds - MorningRush.rushSeconds }
    public var golden: Int { loaves.filter { $0 == .golden }.count }
    /// 1 to 3 stars for the shift, by customers served.
    public var stars: Int { served >= 9 ? 3 : served >= 6 ? 2 : served >= 3 ? 1 : 0 }

    public func order(_ id: Int) -> Order? { orders.first { $0.id == id } }

    public var selectedWord: OrderWord? {
        guard let s = selected, let o = order(s.order), o.words.indices.contains(s.word) else { return nil }
        return o.words[s.word]
    }

    public func isUsed(_ tile: Int) -> Bool { slots.contains(tile) }

    // MARK: Time

    /// Move the shift on by `dt` seconds. Returns what happened, for sounds and haptics.
    public mutating func advance(by dt: Double) -> [Event] {
        guard !isOver, dt > 0 else { return [] }
        var events: [Event] = []
        t += dt
        // Customers who left a moment ago step out of the shop.
        orders.removeAll { o in o.leftAt.map { t - $0 > 0.8 } ?? false }

        // Arrivals.
        nextArrival -= dt
        let waiting = orders.filter { $0.leaving == nil }.count
        let open = pace.testing || t < MorningRush.shiftSeconds - 6
        if open, nextArrival <= 0, waiting < MorningRush.maxCustomers {
            if calmLeft > 0 {
                if waiting == 0 {
                    if let id = arrive(.one) { events.append(.arrived(order: id)) }
                    calmLeft -= 1
                    nextArrival = 1
                }
            } else {
                if let id = arrive(pickKind()) { events.append(.arrived(order: id)) }
                let gap = inRush ? 4.0 : 8.0 + Double(rng.next() % 5)
                nextArrival = gap * (pace.slack > 1 ? 1.3 : 1)
            }
        }
        if calmLeft <= 0, orders.allSatisfy({ $0.leaving != nil }), nextArrival > 1.2 { nextArrival = 1.2 }

        // One customer changes their mind, once a shift.
        if !hadMindChange, t > 40, !pace.testing, let i = orders.firstIndex(where: { o in
            o.leaving == nil && o.kind == .one && o.words[0].state == .todo && t - o.arrivedAt > 4 && selected?.order != o.id
        }), let w = takeWord() {
            hadMindChange = true
            orders[i].words[0] = OrderWord(word: w)
            events.append(.mindChange(order: orders[i].id))
        }

        // Patience.
        if !pace.noClock && !pace.testing {
            for i in orders.indices where orders[i].leaving == nil {
                orders[i].patience -= dt
                if orders[i].patience <= 0 {
                    orders[i].leaving = .walkedOut
                    orders[i].leftAt = t
                    walkedOut += 1
                    for w in orders[i].words where w.state != .done && !missed.contains(where: { $0.cardId == w.word.cardId }) {
                        missed.append(w.word)
                    }
                    if selected?.order == orders[i].id { clearSelection() }
                    proving.removeAll { $0.order == orders[i].id }
                    events.append(.walkedOut(order: orders[i].id))
                }
            }
        }

        // The oven.
        let bake = max(0, dt - steamLeft)
        steamLeft = max(0, steamLeft - dt)
        if bake > 0 {
            for s in oven.indices {
                guard var b = oven[s] else { continue }
                var p = b.progress + bake / b.length
                if pace.noClock || pace.testing { p = min(p, MorningRush.darkAt - 0.01) }
                b.progress = p
                if !b.rang, p >= MorningRush.readyAt { b.rang = true; events.append(.ready(slot: s)) }
                if !b.warned, p >= 0.92 { b.warned = true; events.append(.smoking(slot: s)) }
                oven[s] = b
                if p >= MorningRush.burnsAt {
                    oven[s] = nil
                    burnt += 1
                    // The dough goes back on the ticket, to be shaped again.
                    if let o = orders.firstIndex(where: { $0.id == b.order }) { orders[o].words[b.word].state = .todo }
                    events.append(.burnt)
                }
            }
        }
        fillOven()
        if selected == nil { autoSelect() }

        if !pace.testing, t >= MorningRush.shiftSeconds {
            isOver = true
            events.append(.shiftOver)
        }
        return events
    }

    // MARK: The player

    /// Pick a ticket (and which word on it) to spell.
    public mutating func select(order id: Int, word: Int? = nil) {
        guard let o = order(id), o.leaving == nil else { return }
        let w = word ?? o.words.firstIndex { $0.state == .todo }
        guard let w, o.words.indices.contains(w), o.words[w].state == .todo else { return }
        if let s = selected, s.order == id, s.word == w { return }
        selected = (id, w)
        slots = Array(repeating: nil, count: o.words[w].word.units.count)
    }

    /// Put a scrap in the next empty slot. When the word is full it is checked.
    @discardableResult
    public mutating func place(_ tile: Int) -> [Event] {
        guard let w = selectedWord, w.word.tiles.indices.contains(tile), !isUsed(tile),
              let i = slots.firstIndex(where: { $0 == nil }) else { return [] }
        slots[i] = tile
        guard slots.allSatisfy({ $0 != nil }) else { return [.placed] }
        return [.placed] + check()
    }

    public mutating func remove(slot: Int) {
        guard slots.indices.contains(slot) else { return }
        slots[slot] = nil
    }

    /// Take a loaf out of the oven. A pale loaf stays in: it isn't ready yet.
    @discardableResult
    public mutating func pull(slot: Int) -> [Event] {
        guard oven.indices.contains(slot), let b = oven[slot], b.progress >= MorningRush.readyAt else { return [] }
        oven[slot] = nil
        var events: [Event] = []
        let loaf = b.loaf
        if let i = orders.firstIndex(where: { $0.id == b.order }) {
            orders[i].words[b.word].state = .done
            orders[i].words[b.word].loaf = loaf
            orders[i].tips += loaf == .golden ? 3 : 1
            if orders[i].words.allSatisfy({ $0.state == .done }) {
                var bonus = orders[i].share > 0.5 ? 2 : 0
                if orders[i].words.count > 1 { bonus += orders[i].words.count * 2 }
                if orders[i].kind == .delivery { bonus += 4 }
                coins += orders[i].tips + bonus
                served += 1
                orders[i].leaving = .served
                orders[i].leftAt = t
                events.append(.served(order: orders[i].id, golden: loaf == .golden))
            } else {
                events.append(.served(order: -1, golden: loaf == .golden))
            }
        } else {
            // The customer has gone: it goes in the shop window for a coin.
            coins += 1
        }
        loaves.append(loaf)
        fillOven()
        return events
    }

    /// Pista: hear how it sounds. The word then can't count as clean.
    public mutating func useHint() {
        guard let sel = selected, let oi = orders.firstIndex(where: { $0.id == sel.order }) else { return }
        orders[oi].words[sel.word].fails = max(1, orders[oi].words[sel.word].fails)
    }

    /// End the shift now (the close button).
    public mutating func close() { isOver = true }

    // MARK: Inside

    private mutating func check() -> [Event] {
        guard let s = selected, let oi = orders.firstIndex(where: { $0.id == s.order }) else { return [] }
        let w = orders[oi].words[s.word]
        let wrong = slots.indices.filter { w.word.tiles[slots[$0]!] != w.word.units[$0] }
        if wrong.isEmpty {
            let clean = w.fails == 0
            orders[oi].words[s.word].clean = clean
            note(w.word.cardId, clean ? .good : .hard)
            shape(order: oi, word: s.word)
            if clean { steamLeft = MorningRush.steamPause }
            return [.shaped(clean: clean)]
        }
        orders[oi].words[s.word].fails += 1
        if orders[oi].words[s.word].fails >= MorningRush.failsToGiveUp {
            note(w.word.cardId, .miss)
            if !missed.contains(where: { $0.cardId == w.word.cardId }) { missed.append(w.word) }
            shape(order: oi, word: s.word)
            return [.gaveUp(answer: w.word.units)]
        }
        for i in wrong { slots[i] = nil }
        return [.torn(slots: wrong)]
    }

    private mutating func note(_ cardId: String, _ review: CrosswordReview) {
        if !reviews.contains(where: { $0.cardId == cardId }) { reviews.append((cardId, review)) }
    }

    private mutating func shape(order oi: Int, word wi: Int) {
        orders[oi].words[wi].state = .dough
        proving.append((orders[oi].id, wi))
        clearSelection()
        // Stay with this customer if they want more.
        if let next = orders[oi].words.firstIndex(where: { $0.state == .todo }) { select(order: orders[oi].id, word: next) }
        fillOven()
    }

    private mutating func clearSelection() {
        selected = nil
        slots = []
    }

    private mutating func fillOven() {
        for s in oven.indices where oven[s] == nil && !proving.isEmpty {
            let d = proving.removeFirst()
            guard let oi = orders.firstIndex(where: { $0.id == d.order }) else { continue }
            orders[oi].words[d.word].state = .baking
            let letters = Double(orders[oi].words[d.word].word.units.count)
            let length = pace.testing ? 1.2 : (8 + 0.5 * letters) * (pace.slack > 1 ? 1.4 : 1)
            oven[s] = Baking(order: d.order, word: d.word, length: length)
        }
    }

    private mutating func autoSelect() {
        if let o = orders.first(where: { $0.leaving == nil && $0.words.contains { $0.state == .todo } }) { select(order: o.id) }
    }

    private mutating func takeWord() -> FornadaWord? {
        guard !pool.isEmpty else { return nil }
        let w = pool[nextWord % pool.count]
        nextWord += 1
        return w
    }

    private mutating func pickKind() -> Kind {
        if t > 55, !hadDelivery, t < MorningRush.shiftSeconds - 10, !pace.testing { hadDelivery = true; return .delivery }
        let r = Double(rng.next() % 100) / 100
        if t > 25, r < 0.22 { return .pair }
        if r < 0.45 { return .regular }
        return .one
    }

    private mutating func arrive(_ kind: Kind) -> Int? {
        let n = kind == .delivery ? 3 : kind == .pair ? 2 : 1
        var words: [OrderWord] = []
        for _ in 0..<n {
            guard var w = takeWord() else { break }
            // Only a regular orders by clue; everyone else orders in English.
            if kind != .regular { w.clue = nil }
            words.append(OrderWord(word: w))
        }
        guard !words.isEmpty else { return nil }
        let kind: Kind = kind == .regular && words[0].word.clue == nil ? .one : kind
        let letters = Double(words.reduce(0) { $0 + $1.word.units.count })
        var patience = kind == .delivery ? 34 : 24 + 3.2 * letters + (words.count > 1 ? 8 : 0)
        patience *= pace.slack * (inRush ? 0.85 : 1)
        nextId += 1
        orders.append(Order(id: nextId, kind: kind, words: words, patience: patience, maxPatience: patience, arrivedAt: t))
        return nextId
    }
}

// MARK: Showcase

extension RushShift {
    /// A busy moment for screenshots: three customers at the counter, one loaf ready in the oven,
    /// one baking, and the next word half spelled on the board. Played out with the normal rules.
    public static func showcase(words: [FornadaWord], seed: UInt64 = 1) -> RushShift {
        var s = RushShift(words: words, pace: RushPace(), seed: seed)
        func spell(_ id: Int, letters: Int? = nil) {
            s.select(order: id)
            guard let w = s.selectedWord else { return }
            for unit in w.word.units.prefix(letters ?? w.word.units.count) {
                if let t = w.word.tiles.indices.first(where: { w.word.tiles[$0] == unit && !s.isUsed($0) }) { s.place(t) }
            }
        }
        // Serve the calm first customers, taking loaves out as they turn golden.
        var n = 0
        func pullReady() {
            for slot in s.oven.indices where (s.oven[slot]?.progress ?? 0) >= MorningRush.readyAt + 0.05 { _ = s.pull(slot: slot) }
        }
        while s.calmLeft > 0, n < 3000 {
            n += 1
            pullReady()
            if s.selectedWord != nil, s.slots.allSatisfy({ $0 == nil }), let sel = s.selected { spell(sel.order) }
            _ = s.advance(by: 0.1)
        }
        // Then let the counter fill up.
        while s.orders.filter({ $0.leaving == nil }).count < 3, n < 4000 {
            n += 1
            pullReady()
            _ = s.advance(by: 0.1)
        }
        // Clear the oven so both loaves on show are this moment's.
        while s.oven.contains(where: { $0 != nil }), n < 4000 {
            n += 1
            for slot in s.oven.indices where (s.oven[slot]?.progress ?? 0) >= MorningRush.readyAt + 0.05 { _ = s.pull(slot: slot) }
            _ = s.advance(by: 0.1)
        }
        let ids = s.orders.filter { $0.leaving == nil }.map(\.id)
        if let a = ids.first { spell(a) }
        _ = s.advance(by: 4.5)
        if ids.count > 1 { spell(ids[1]) }
        // Let the first loaf turn golden, then leave the third word half spelled.
        var i = 0
        while (s.oven.compactMap { $0 }.map(\.progress).max() ?? 1) < MorningRush.readyAt + 0.06, i < 400 {
            _ = s.advance(by: 0.1); i += 1
        }
        if let c = s.orders.last(where: { $0.leaving == nil && $0.words.contains { $0.state == .todo } }) {
            spell(c.id, letters: max(1, (c.words.first { $0.state == .todo }?.word.units.count ?? 2) / 2))
        }
        return s
    }
}
