import Testing
import Foundation
@testable import ContentKit
import Engine
import Game

let header = "id,level,order,english,catalan,alternates,do_not_pair,pos,gender,theme,type,deck_difficulty,freq_rank,tier,pronunciation_hint,memory_hook,distractor_1,distractor_2,distractor_3,note,example,source,review_status"

/// A valid four-card level 1. Each test breaks one thing.
let goodRows = [
    "L01-01,1,1,Hello,Hola,,,interjection,,greetings,word,2,1000,0,OH-luh,,Adéu,Gràcies,Perdó,,,s,ok",
    "L01-02,1,2,Thank you,Gràcies,Moltes gràcies,,interjection,,greetings,word,1,96,0,GRAH-see-uhs,Grace,Hola,Adéu,Perdó,,,s,ok",
    "L01-03,1,3,Goodbye,Adéu,,,interjection,,greetings,word,2,3248,0,uh-DAY-oo,,Hola,Gràcies,Perdó,,,s,ok",
    "L01-04,1,4,Sorry,Perdó,,,interjection,,greetings,word,2,,0,pur-DOH,,Hola,Gràcies,Adéu,\"A note, with a comma\",,s,ok",
]

func csv(_ rows: [String]) -> String { ([header] + rows).joined(separator: "\n") + "\n" }

func issues(_ rows: [String]) -> [DeckIssue] {
    switch DeckValidator.build(csv: csv(rows)) {
    case .success: return []
    case .failure(let e): return e.issues
    }
}

func replacing(_ id: String, _ field: Int, with value: String, in rows: [String] = goodRows) -> [String] {
    rows.map { row in
        guard row.hasPrefix(id + ",") else { return row }
        var parts = CSVTestSplit.split(row)
        parts[field] = value
        return parts.joined(separator: ",")
    }
}

enum CSVTestSplit {
    /// Splits a test row (only the note column is ever quoted, and it has no inner quotes).
    static func split(_ row: String) -> [String] {
        var out: [String] = [], cur = "", q = false
        for c in row {
            if c == "\"" { q.toggle(); cur.append(c) }
            else if c == "," && !q { out.append(cur); cur = "" }
            else { cur.append(c) }
        }
        out.append(cur)
        return out
    }
}

@Suite struct PackBuilderTests {
    @Test func validSampleBuilds() throws {
        let cards = try DeckValidator.build(csv: csv(goodRows)).get()
        #expect(cards.count == 4)
        #expect(cards[1].alternates == ["Moltes gràcies"])
        #expect(cards[3].note == "A note, with a comma")
        #expect(cards[0].hook == nil)
    }

    @Test func crlfAndBOMAreFine() throws {
        let text = "\u{FEFF}" + csv(goodRows).replacingOccurrences(of: "\n", with: "\r\n")
        #expect(try DeckValidator.build(csv: text).get().count == 4)
    }

    @Test func missingRequiredField() {
        let found = issues(replacing("L01-02", 4, with: ""))
        #expect(found.contains { $0.kind == .missingField && $0.id == "L01-02" && $0.description.contains("catalan") })
    }

    @Test func missingColumn() {
        let text = csv(goodRows).replacingOccurrences(of: ",review_status", with: "")
            .split(separator: "\n").enumerated()
            .map { $0.offset == 0 ? String($0.element) : String($0.element.dropLast(3)) }.joined(separator: "\n")
        if case .failure(let e) = DeckValidator.build(csv: text) {
            #expect(e.description.contains("review_status"))
        } else { Issue.record("should fail") }
    }

    @Test func duplicateId() {
        let rows = goodRows + [goodRows[0].replacingOccurrences(of: ",1,1,", with: ",1,5,")]
        #expect(issues(rows).contains { $0.kind == .duplicateId && $0.id == "L01-01" })
    }

    @Test func orderGap() {
        let found = issues(replacing("L01-04", 2, with: "6"))
        #expect(found.contains { $0.kind == .orderGap && $0.description.contains("L01-01") })
    }

    @Test func distractorEqualsAnswer() {
        #expect(issues(replacing("L01-01", 16, with: "Hola")).contains { $0.kind == .distractorIsAnswer && $0.id == "L01-01" })
    }

    @Test func distractorInAlternates() {
        // Make "Adéu" an alternate of Thank you, which also lists Adéu as a distractor.
        #expect(issues(replacing("L01-02", 5, with: "Adéu")).contains { $0.kind == .distractorForbidden && $0.id == "L01-02" })
    }

    @Test func distractorInDoNotPair() {
        #expect(issues(replacing("L01-02", 6, with: "Perdó")).contains { $0.kind == .distractorForbidden && $0.id == "L01-02" })
    }

    @Test func unknownDistractor() {
        #expect(issues(replacing("L01-03", 16, with: "Bon dia")).contains { $0.kind == .unknownDistractor && $0.id == "L01-03" })
    }

    @Test func distractorFromALaterLevel() {
        let later = "L02-01,2,1,Good morning,Bon dia,,,interjection,,greetings,word,2,,1,bon DEE-uh,,Hola,Adéu,Perdó,,,s,ok"
        let rows = replacing("L01-03", 16, with: "Bon dia") + [later]
        #expect(issues(rows).contains { $0.kind == .laterDistractor && $0.id == "L01-03" && $0.description.contains("level 2") })
    }

    @Test func mixedCapitals() {
        let lower = "L01-05,1,5,please,si us plau,,,interjection,,greetings,word,2,,0,see oos PLOW,,Hola,Adéu,Perdó,,,s,ok"
        #expect(issues(goodRows + [lower]).contains { $0.kind == .mixedStyle && $0.id == "L01-05" })
    }

    @Test func mixedArticles() {
        let rows = goodRows + [
            "L02-01,2,1,the house,la casa,,,noun,f,home,word,2,,1,luh KAH-zuh,,el gos,la taula,gat,,,s,ok",
            "L02-02,2,2,the dog,el gos,,,noun,m,home,word,2,,1,ul GOS,,la casa,la taula,gat,,,s,ok",
            "L02-03,2,3,the table,la taula,,,noun,f,home,word,2,,1,luh TOW-luh,,la casa,el gos,gat,,,s,ok",
            "L02-04,2,4,cat,gat,,,noun,m,home,word,2,,1,GAT,,la casa,el gos,la taula,,,s,ok",
        ]
        let found = issues(rows)
        #expect(found.contains { $0.kind == .mixedStyle && $0.id == "L02-01" })
        #expect(found.contains { $0.kind == .mixedStyle && $0.id == "L02-04" })
    }

    @Test(arguments: ["0", "11"])
    func difficultyOutOfRange(value: String) {
        #expect(issues(replacing("L01-01", 11, with: value)).contains { $0.kind == .difficultyRange && $0.id == "L01-01" })
    }

    @Test func badEnums() {
        #expect(issues(replacing("L01-01", 10, with: "sentence")).contains { $0.id == "L01-01" && $0.description.contains("type") })
        #expect(issues(replacing("L01-01", 8, with: "n")).contains { $0.id == "L01-01" && $0.description.contains("gender") })
    }

    @Test func everyMessageNamesTheRow() {
        let rows = replacing("L01-04", 11, with: "12", in: replacing("L01-03", 16, with: "Nope"))
        let found = issues(rows)
        #expect(found.count == 2)
        #expect(found.allSatisfy { $0.description.hasPrefix($0.id + ":") })
    }

    // MARK: Full deck

    static let repoRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()

    @Test func fullDeckBuildsAndPacksAreUpToDate() throws {
        let text = try String(contentsOf: Self.repoRoot.appendingPathComponent("Content/items.csv"), encoding: .utf8)
        let cards = try DeckValidator.build(csv: text).get()
        #expect(cards.count == 1675)
        #expect(cards.filter { !$0.isExtra }.count == 1140)
        #expect(cards.filter { $0.situation != nil }.count == 180)
        #expect(Set(cards.compactMap(\.verbSlot)).count == 432, "Every Verbs book slot has exactly one card")
        #expect(cards.first?.catalan == "Hola")
        let themes = Set(cards.filter { !$0.isExtra }.map(\.theme))
        let unmapped = themes.filter { t in !Topics.all.contains { $0.themes.contains(t) } }
        #expect(unmapped.isEmpty, "Themes with no library topic: \(unmapped.sorted())")
        let situations = Set(cards.compactMap(\.situation))
        #expect(situations == Set(Topics.situations.map(\.id)))
        for s in Topics.situations {
            #expect(cards.filter { $0.situation == s.id }.allSatisfy { $0.level == s.opensAt })
        }
        let book = VerbBook.verbs(deck: Deck(cards))
        #expect(book.count == 24 && book.allSatisfy { $0.slots.count == 18 })
        #expect(Set(cards.map(\.level)) == Set(1...57))
        let version = Int(try String(contentsOf: Self.repoRoot.appendingPathComponent("Content/DECK_VERSION"), encoding: .utf8)
            .trimmingCharacters(in: .whitespacesAndNewlines))!
        let files = try PackWriter.files(cards: cards, deckVersion: version)
        for (name, data) in files {
            let onDisk = try Data(contentsOf: Self.repoRoot.appendingPathComponent("Content/packs/\(name)"))
            #expect(onDisk == data, "\(name) is out of date: run PackBuilder")
        }
    }

    @Test func packsSplitByStage() throws {
        let text = try String(contentsOf: Self.repoRoot.appendingPathComponent("Content/items.csv"), encoding: .utf8)
        let cards = try DeckValidator.build(csv: text).get()
        let (manifest, packs) = PackWriter.makePacks(cards: cards, deckVersion: 1)
        #expect(packs.count == 5)
        #expect(manifest.cardCount == 1675)
        #expect(packs.map { $0.cards.filter { !$0.isExtra }.count } == [200, 200, 200, 200, 340])
        for p in packs { #expect(p.cards.allSatisfy { p.stage.levels.contains($0.level) }) }
    }
}
