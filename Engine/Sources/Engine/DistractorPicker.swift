import Foundation

/// The four options for one card, in display order.
public struct OptionSet: Sendable, Equatable {
    public var answer: Card
    public var options: [String]
    public var tier: DistractorTier
    public var correctIndex: Int { options.firstIndex(of: answer.catalan)! }
}

/// Picks the three wrong answers for a card.
public struct DistractorPicker: Sendable {
    public let deck: Deck
    public let tuning: Tuning
    private var lastSets: [String: Set<String>] = [:]

    public init(deck: Deck, tuning: Tuning = .standard) {
        self.deck = deck; self.tuning = tuning
    }

    /// Which tier applies for an item at this freshness.
    public func tier(for card: Card, isNew: Bool, freshness: Double) -> DistractorTier {
        if isNew || freshness < tuning.fadingBand { return .a }
        if freshness <= tuning.freshBand { return .b }
        return card.level >= tuning.tierCFromLevel ? .c : .b
    }

    /// Hard rule: may `candidate` ever appear as a wrong option for `card`?
    public static func isAllowed(_ candidate: Card, for card: Card) -> Bool {
        if candidate.id == card.id || candidate.hidden { return false }
        if candidate.catalan == card.catalan { return false }
        if card.alternates.contains(candidate.catalan) || card.doNotPair.contains(candidate.catalan) { return false }
        if candidate.alternates.contains(card.catalan) || candidate.doNotPair.contains(card.catalan) { return false }
        if candidate.english.caseInsensitiveCompare(card.english) == .orderedSame { return false }
        if !sameFamily(candidate, card) { return false }
        return OptionStyle.matches(answer: card, option: candidate.catalan)
    }

    /// Situation pack cards only meet cards of their own pack, verb forms only forms of the same verb,
    /// and tower cards only tower cards. A pack phrase could otherwise be a near-synonym of a tower phrase.
    static func sameFamily(_ a: Card, _ b: Card) -> Bool {
        if let s = b.situation { return a.situation == s }
        if b.isExtra, let v = b.slot?.verb { return a.slot?.verb == v }
        return !a.isExtra
    }

    /// Pick options for `card`.
    /// - Parameters:
    ///   - met: ids of cards the player has met.
    ///   - confusions: past confusions for this card, any order.
    public mutating func options(
        for card: Card, isNew: Bool, freshness: Double, met: Set<String>,
        confusions: [Confusion] = [], using rng: inout some RandomNumberGenerator
    ) -> OptionSet {
        let tier = tier(for: card, isNew: isNew, freshness: freshness)
        var picked: [Card] = []
        let previous = lastSets[card.id]

        for attempt in 0..<6 {
            picked = pick(card: card, tier: tier, met: met, confusions: confusions, shuffleExtra: attempt > 0, rng: &rng)
            if Set(picked.map(\.catalan)) != previous || attempt == 5 { break }
        }
        let wrong = picked.map(\.catalan)
        lastSets[card.id] = Set(wrong)
        var options = wrong + [card.catalan]
        options.shuffle(using: &rng)
        return OptionSet(answer: card, options: options, tier: tier)
    }

    // MARK: Internals

    private func candidatePools(for card: Card, met: Set<String>) -> [[Card]] {
        let allowed = deck.cards.filter { Self.isAllowed($0, for: card) }
        let metCards = allowed.filter { met.contains($0.id) }
        let unseenEarlier = allowed.filter { !met.contains($0.id) && $0.level <= card.level }
        let rest = allowed.filter { !met.contains($0.id) && $0.level > card.level }
        if met.count >= tuning.metCardsBeforeMetOnly {
            return [metCards, unseenEarlier, rest]
        }
        return [metCards + unseenEarlier, rest]
    }

    private func pick(card: Card, tier: DistractorTier, met: Set<String>, confusions: [Confusion],
                      shuffleExtra: Bool, rng: inout some RandomNumberGenerator) -> [Card] {
        let need = tuning.optionCount - 1
        var chosen: [Card] = []
        var seenText: Set<String> = [card.catalan]

        func take(_ c: Card) -> Bool {
            guard chosen.count < need, !seenText.contains(c.catalan) else { return false }
            chosen.append(c); seenText.insert(c.catalan); return true
        }
        func takeRandom(from list: [Card], count: Int) {
            var added = 0
            for c in list.shuffled(using: &rng) where added < count { if take(c) { added += 1 } }
        }

        // Tier A: the card's own defaults, if the player has met all three.
        if tier == .a || card.slot != nil {
            let defaults = card.distractors.compactMap { deck.byCatalan[$0] }
            // Verb forms always start from their own other forms, met or not: telling them apart is the point.
            if defaults.count == need, defaults.allSatisfy({ (card.slot != nil || met.contains($0.id)) && Self.isAllowed($0, for: card) }) {
                var d = defaults
                if shuffleExtra { d.removeLast() }  // vary the set if it repeats
                d.forEach { _ = take($0) }
            }
        }

        // Tier C: past confusions, then look-alikes.
        if tier == .c {
            let confused = confusions.filter { $0.cardId == card.id }
                .sorted { $0.count > $1.count }
                .compactMap { deck.byId[$0.confusedWithCardId] }
                .filter { Self.isAllowed($0, for: card) }
            for c in confused { _ = take(c) }
            let alikes = deck.cards.filter {
                met.contains($0.id) && Self.isAllowed($0, for: card) && $0.pos == card.pos
                    && Self.looksAlike($0.catalan, card.catalan, tuning: tuning)
            }
            takeRandom(from: alikes, count: need)
        }

        // Fill from the pools, best first.
        for pool in candidatePools(for: card, met: met) {
            if chosen.count >= need { break }
            let samePos = pool.filter { $0.pos == card.pos }
            let sameTheme = samePos.filter { $0.theme == card.theme }
            switch tier {
            case .a:
                // At least one from the same theme, the rest the same part of speech.
                if !chosen.contains(where: { $0.theme == card.theme }) { takeRandom(from: sameTheme, count: 1) }
                takeRandom(from: samePos, count: need)
            case .b, .c:
                let themeCount = max(0, 2 - chosen.filter { $0.theme == card.theme }.count)
                takeRandom(from: sameTheme, count: themeCount)
                takeRandom(from: samePos, count: need)
            }
            takeRandom(from: pool, count: need)  // style still matches; part of speech relaxed
        }
        return chosen
    }

    /// Edit distance up to 2, or the same first 3 letters, ignoring case, accents and the article.
    public static func looksAlike(_ a: String, _ b: String, tuning: Tuning = .standard) -> Bool {
        let x = fold(a), y = fold(b)
        if x == y { return false }
        if x.count >= tuning.lookAlikePrefix && y.count >= tuning.lookAlikePrefix
            && x.prefix(tuning.lookAlikePrefix) == y.prefix(tuning.lookAlikePrefix) { return true }
        return editDistance(x, y, limit: tuning.lookAlikeDistance) <= tuning.lookAlikeDistance
    }

    static func fold(_ s: String) -> String {
        var t = s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        for a in ["el ", "la ", "els ", "les ", "l'", "l’"] where t.hasPrefix(a) { t.removeFirst(a.count); break }
        return t
    }

    static func editDistance(_ a: String, _ b: String, limit: Int) -> Int {
        let a = Array(a), b = Array(b)
        if abs(a.count - b.count) > limit { return limit + 1 }
        var prev = Array(0...b.count)
        for i in 1...max(a.count, 1) where !a.isEmpty {
            var cur = [i] + Array(repeating: 0, count: b.count)
            for j in stride(from: 1, through: b.count, by: 1) {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return a.isEmpty ? b.count : prev[b.count]
    }
}
