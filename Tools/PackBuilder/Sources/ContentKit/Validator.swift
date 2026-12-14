import Foundation
import Engine

/// One reason the deck can't be built. Every message names the row id.
public struct DeckIssue: Error, CustomStringConvertible, Equatable, Sendable {
    public enum Kind: String, Sendable {
        case missingField, badValue, duplicateId, orderGap
        case distractorIsAnswer, distractorForbidden, unknownDistractor, laterDistractor
        case mixedStyle, difficultyRange
    }
    public let kind: Kind
    public let id: String
    public let message: String
    public var description: String { "\(id): \(message)" }
}

public enum DeckValidator {
    public static let requiredColumns = [
        "id", "level", "order", "english", "catalan", "alternates", "do_not_pair", "pos", "gender", "theme",
        "type", "deck_difficulty", "freq_rank", "tier", "pronunciation_hint", "memory_hook",
        "distractor_1", "distractor_2", "distractor_3", "note", "example", "source", "review_status",
    ]
    static let requiredValues = [
        "id", "level", "order", "english", "catalan", "pos", "theme", "type", "deck_difficulty", "tier",
        "pronunciation_hint", "distractor_1", "distractor_2", "distractor_3",
    ]

    /// Parse and check the whole deck. Returns the cards, or every issue found.
    public static func build(csv text: String) -> Result<[Card], DeckErrors> {
        let parsed: (header: [String], rows: [CSV.Row])
        do { parsed = try CSV.parse(text) } catch {
            return .failure(DeckErrors(issues: [DeckIssue(kind: .badValue, id: "CSV", message: "\(error)")]))
        }
        var issues: [DeckIssue] = []
        let missingCols = requiredColumns.filter { !parsed.header.contains($0) }
        if !missingCols.isEmpty {
            return .failure(DeckErrors(issues: [DeckIssue(kind: .missingField, id: "header",
                message: "missing columns: \(missingCols.joined(separator: ", "))")]))
        }

        var cards: [Card] = []
        var seenIds: Set<String> = []
        for row in parsed.rows {
            let id = row["id"].trimmed.isEmpty ? "line \(row.line)" : row["id"].trimmed
            var rowOK = true
            for col in requiredValues where row[col].trimmed.isEmpty {
                issues.append(DeckIssue(kind: .missingField, id: id, message: "\(col) is empty")); rowOK = false
            }
            if !seenIds.insert(id).inserted {
                issues.append(DeckIssue(kind: .duplicateId, id: id, message: "id is used more than once")); rowOK = false
            }
            let isSituation = id.range(of: #"^S\d{2}-\d{2}$"#, options: .regularExpression) != nil
            let isVerbForm = id.range(of: #"^V-[^-]+-(present|past|future)-[1-6]$"#, options: .regularExpression) != nil
            if id.range(of: #"^L\d{2}-\d{2}$"#, options: .regularExpression) == nil && !isSituation && !isVerbForm {
                issues.append(DeckIssue(kind: .badValue, id: id, message: "id must look like L01-01, S05-01 or V-parlar-present-1"))
            }
            if isSituation && row["situation"].trimmed.isEmpty {
                issues.append(DeckIssue(kind: .missingField, id: id, message: "situation is empty"))
            }
            if isVerbForm && row["verb_slot"].trimmed.isEmpty {
                issues.append(DeckIssue(kind: .missingField, id: id, message: "verb_slot is empty"))
            }
            guard rowOK else { continue }

            func int(_ col: String) -> Int? {
                guard let v = Int(row[col].trimmed) else {
                    issues.append(DeckIssue(kind: .badValue, id: id, message: "\(col) is not a whole number")); return nil
                }
                return v
            }
            guard let level = int("level"), let order = int("order"), let diff = int("deck_difficulty"), let tier = int("tier")
            else { continue }
            if !(1...57).contains(level) { issues.append(DeckIssue(kind: .badValue, id: id, message: "level \(level) is outside 1 to 57")) }
            if !(isSituation || isVerbForm) && !(1...20).contains(order) { issues.append(DeckIssue(kind: .badValue, id: id, message: "order \(order) is outside 1 to 20")) }
            if !(1...10).contains(diff) {
                issues.append(DeckIssue(kind: .difficultyRange, id: id, message: "deck_difficulty \(diff) is outside 1 to 10"))
            }
            guard let type = CardType(rawValue: row["type"].trimmed) else {
                issues.append(DeckIssue(kind: .badValue, id: id, message: "type must be word, phrase or verb_form")); continue
            }
            let g = row["gender"].trimmed
            let gender = Gender(rawValue: g)
            if !g.isEmpty && gender == nil { issues.append(DeckIssue(kind: .badValue, id: id, message: "gender must be m, f or blank")) }
            let freq = row["freq_rank"].trimmed
            if !freq.isEmpty && Int(freq) == nil { issues.append(DeckIssue(kind: .badValue, id: id, message: "freq_rank is not a whole number")) }

            cards.append(Card(
                id: id, level: level, order: order, english: row["english"].trimmed, catalan: row["catalan"].trimmed,
                alternates: list(row["alternates"]), doNotPair: list(row["do_not_pair"]),
                pos: row["pos"].trimmed, gender: gender, theme: row["theme"].trimmed, type: type,
                deckDifficulty: diff, freqRank: Int(freq), tier: tier,
                hint: row["pronunciation_hint"].trimmed, hook: row["memory_hook"].trimmed.nilIfEmpty,
                distractors: [row["distractor_1"], row["distractor_2"], row["distractor_3"]].map(\.trimmed),
                note: row["note"].trimmed.nilIfEmpty,
                gridAnswer: row["grid_answer"].trimmed.nilIfEmpty,
                sameAsEnglish: row["same_as_english"].trimmed == "yes" ? true : nil,
                clueCa: row["clue_ca"].trimmed.nilIfEmpty,
                situation: row["situation"].trimmed.nilIfEmpty, verbSlot: row["verb_slot"].trimmed.nilIfEmpty))
            if let slot = row["verb_slot"].trimmed.nilIfEmpty, VerbSlot(slot) == nil {
                issues.append(DeckIssue(kind: .badValue, id: id, message: "verb_slot \"\(slot)\" must look like parlar|present|1"))
            }
            if !row["clue_ca"].trimmed.isEmpty && row["grid_answer"].trimmed.isEmpty {
                issues.append(DeckIssue(kind: .badValue, id: id, message: "clue_ca is set but the card has no grid_answer"))
            }
            if let g = row["grid_answer"].trimmed.nilIfEmpty, let problem = GridAnswer.problem(g, catalan: row["catalan"].trimmed) {
                issues.append(DeckIssue(kind: .badValue, id: id, message: "grid_answer \"\(g)\" \(problem)"))
            }
        }

        // Order gaps: each level's orders must be exactly 1...n.
        for (level, group) in Dictionary(grouping: cards.filter { !$0.isExtra }, by: \.level).sorted(by: { $0.key < $1.key }) {
            let orders = group.map(\.order).sorted()
            if orders != Array(1...orders.count) {
                let first = group.sorted { $0.order < $1.order }.first!.id
                issues.append(DeckIssue(kind: .orderGap, id: first,
                    message: "level \(level) orders are \(orders.map(String.init).joined(separator: ",")); expected 1 to \(orders.count) with no gaps"))
            }
        }

        // Distractors.
        var byCatalan: [String: Card] = [:]
        for c in cards where byCatalan[c.catalan].map({ $0.level > c.level }) ?? true { byCatalan[c.catalan] = c }
        for card in cards {
            for d in card.distractors {
                if d == card.catalan {
                    issues.append(DeckIssue(kind: .distractorIsAnswer, id: card.id, message: "distractor \"\(d)\" is the answer")); continue
                }
                if card.alternates.contains(d) || card.doNotPair.contains(d) {
                    issues.append(DeckIssue(kind: .distractorForbidden, id: card.id, message: "distractor \"\(d)\" is in alternates or do_not_pair")); continue
                }
                guard let target = byCatalan[d] else {
                    issues.append(DeckIssue(kind: .unknownDistractor, id: card.id, message: "distractor \"\(d)\" is not the catalan of any card")); continue
                }
                if target.level > card.level {
                    issues.append(DeckIssue(kind: .laterDistractor, id: card.id,
                        message: "distractor \"\(d)\" is from level \(target.level), after this card's level \(card.level)"))
                }
            }
            if !card.distractors.allSatisfy({ OptionStyle.matches(answer: card, option: $0) }) {
                issues.append(DeckIssue(kind: .mixedStyle, id: card.id,
                    message: "options mix styles (article or capital): \(([card.catalan] + card.distractors).joined(separator: " / "))"))
            }
        }

        if !issues.isEmpty { return .failure(DeckErrors(issues: issues)) }
        return .success(cards.sorted { ($0.level, $0.order) < ($1.level, $1.order) })
    }

    static func list(_ s: String) -> [String] {
        s.split(separator: ";").map { String($0).trimmed }.filter { !$0.isEmpty }
    }
}

public struct DeckErrors: Error, CustomStringConvertible, Sendable {
    public let issues: [DeckIssue]
    public var description: String { issues.map(\.description).joined(separator: "\n") }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// Checks on the deck's crossword answers.
public enum GridAnswer {
    public static let letters = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZÀÉÈÍÏÒÓÚÜÇ")
    public static let lengths = 3...13

    /// What's wrong with a grid answer, or nil. It must be upper case letters only, in one Unicode form,
    /// 3 to 13 long, and spell the end of the Catalan (the part after any article).
    public static func problem(_ g: String, catalan: String) -> String? {
        if g != g.precomposedStringWithCanonicalMapping { return "is not in composed Unicode form" }
        if !g.allSatisfy({ letters.contains($0) }) { return "has a character that isn't an upper case letter" }
        if !lengths.contains(g.count) { return "is \(g.count) letters; grid answers are 3 to 13" }
        let spelled = catalan.precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "l·l", with: "ll").replacingOccurrences(of: "L·L", with: "LL")
            .uppercased().filter { letters.contains($0) }
        if !spelled.hasSuffix(g) { return "doesn't spell the Catalan \"\(catalan)\"" }
        return nil
    }
}
