import SwiftUI
import Engine
import Game

/// The library: Words by topic (or level), Phrases by situation, and the Verbs book.
struct LibraryView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    private var tab: Tab { app.libraryTab }
    private var byLevel: Bool { app.libraryByLevel }

    enum Tab: String, CaseIterable, Identifiable {
        case words, phrases, verbs
        var id: String { rawValue }
        var title: String {
            switch self {
            case .words: String(localized: "Words")
            case .phrases: String(localized: "Phrases")
            case .verbs: String(localized: "Verbs")
            }
        }
    }

    struct Row: Identifiable {
        let card: Card
        let freshness: Double
        var id: String { card.id }
    }

    /// A titled group with its Practise button.
    struct ListGroup: Identifiable {
        let id: String
        let title: String
        var subtitle: String? = nil
        let rows: [Row]
        /// The group's cards. Practise uses only the ones already met.
        let practise: [String]
        var locked: Int? = nil
    }

    private func matches(_ card: Card) -> Bool {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return q.isEmpty || card.english.lowercased().contains(q) || card.catalan.lowercased().contains(q)
    }

    private func row(_ card: Card, now: Date) -> Row? {
        guard let item = app.items[card.id], item.isMet, matches(card) else { return nil }
        return Row(card: card, freshness: app.scheduler.retrievability(item, at: now))
    }

    private var wordGroups: [ListGroup] {
        let now = Date()
        let words = app.deck.main.filter { $0.type != .phrase }
        if byLevel {
            return Dictionary(grouping: words, by: \.level).sorted { $0.key < $1.key }.compactMap { level, cards in
                let rows = cards.compactMap { row($0, now: now) }
                guard !rows.isEmpty else { return nil }
                return ListGroup(id: "level-\(level)", title: String(localized: "Level \(level)"), rows: rows, practise: rows.map(\.id))
            }
        }
        let grouped = Dictionary(grouping: words) { Topics.topic(for: $0).id }
        return (Topics.all + [Topics.more]).compactMap { topic in
            guard let cards = grouped[topic.id] else { return nil }
            let rows = cards.compactMap { row($0, now: now) }
            guard !rows.isEmpty || search.isEmpty else { return nil }
            return ListGroup(id: topic.id, title: topic.name, subtitle: String(localized: "\(rows.count) of \(cards.count)"),
                         rows: rows, practise: cards.map(\.id))
        }
    }

    private var phraseGroups: [ListGroup] {
        let now = Date()
        var out: [ListGroup] = []
        for s in Topics.situations {
            let cards = app.deck.extras.filter { $0.situation == s.id }.sorted { $0.order < $1.order }
            let open = s.opensAt <= app.currentLevel
            let rows = cards.compactMap { row($0, now: now) }
            if !search.isEmpty && rows.isEmpty { continue }
            out.append(ListGroup(id: s.id, title: s.name, subtitle: s.english, rows: rows,
                             practise: open ? cards.map(\.id) : [], locked: open ? nil : s.opensAt))
        }
        let everyday = app.deck.main.filter { $0.type == .phrase }
        let grouped = Dictionary(grouping: everyday) { Topics.topic(for: $0).id }
        for topic in Topics.all + [Topics.more] {
            guard let cards = grouped[topic.id] else { continue }
            let rows = cards.compactMap { row($0, now: now) }
            guard !rows.isEmpty else { continue }
            out.append(ListGroup(id: "everyday-\(topic.id)", title: topic.name, rows: rows, practise: rows.map(\.id)))
        }
        return out
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    summary.listRowBackground(Paper.card)
                    Picker("Show", selection: Binding(get: { app.libraryTab }, set: { app.libraryTab = $0 })) {
                        ForEach(Tab.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .accessibilityIdentifier("library.tabs")
                }
                switch tab {
                case .words: groups(wordGroups, cards: false)
                case .phrases: groups(phraseGroups, cards: true)
                case .verbs: VerbsBookSection(search: search)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Paper.background)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search"))
            .contentMargins(.bottom, 40, for: .scrollContent)
            .navigationTitle("Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("library.done")
                }
                if tab == .words {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(byLevel ? "By topic" : "By level") { app.libraryByLevel.toggle() }
                            .accessibilityIdentifier("library.grouping")
                    }
                }
            }
        }
        .tint(Paper.ink)
    }

    private var summary: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("^[\(app.metCount) word](inflect: true)").font(.title3.weight(.bold))
                if let health = app.libraryHealth {
                    Text("\(Int((health * 100).rounded()))% fresh").foregroundStyle(Paper.softInk)
                }
            }
            Spacer()
            if app.dueCount > 0 {
                Button("Review \(app.dueCount)") { dismiss(); app.startReview(); app.backToLibrary = true }
                    .buttonStyle(.borderedProminent)
                    .tint(Paper.coral)
                    .accessibilityIdentifier("library.review")
            }
        }
    }

    @ViewBuilder private func groups(_ groups: [ListGroup], cards: Bool) -> some View {
        if groups.allSatisfy({ $0.rows.isEmpty && $0.locked == nil }) {
            Text(search.isEmpty ? "Words you meet show up here." : "Nothing matches.")
                .foregroundStyle(Paper.softInk)
                .listRowBackground(Color.clear)
        }
        ForEach(groups) { g in
            Section {
                if let level = g.locked {
                    Text("Opens at level \(level)").font(.callout).foregroundStyle(Paper.softInk)
                        .listRowBackground(Paper.card.opacity(0.6))
                } else if g.rows.isEmpty {
                    Text("Nothing met yet. Play levels to meet them.").font(.callout).foregroundStyle(Paper.softInk)
                        .listRowBackground(Paper.card.opacity(0.6))
                }
                ForEach(g.rows) { row in
                    if cards { PhraseRow(row: row) } else { WordRow(row: row) }
                }
            } header: {
                GroupHeader(title: g.title, subtitle: g.subtitle, canPractise: !app.met(g.practise).isEmpty) {
                    app.practise(g.practise, title: g.title)
                }
                .accessibilityIdentifier("library.group.\(g.id)")
            }
        }
    }
}

/// A section title with a small Practise button.
struct GroupHeader: View {
    let title: String
    var subtitle: String?
    let canPractise: Bool
    let practise: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline).foregroundStyle(Paper.ink).textCase(nil)
                if let subtitle { Text(subtitle).font(.caption).foregroundStyle(Paper.softInk).textCase(nil) }
            }
            Spacer()
            if canPractise {
                Button("Practise", action: practise)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Paper.coral)
                    .textCase(nil)
                    .accessibilityLabel(Text("Practise \(title)"))
                    .accessibilityIdentifier("library.practise")
            }
        }
        .padding(.top, 6)
    }
}

/// A phrase on its own small paper card: the Catalan large, the English under it.
private struct PhraseRow: View {
    let row: LibraryView.Row
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text(row.card.catalan).font(.system(.title3, design: .serif).weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    FreshnessBar(value: row.freshness).padding(.top, 8)
                }
                Text(row.card.english).font(.callout).foregroundStyle(Paper.softInk)
                if open {
                    if !row.card.hint.isEmpty { Text("Say it: \(row.card.hint)").font(.callout).padding(.top, 4) }
                    if let note = row.card.note, !note.isEmpty { Text(note).font(.footnote).foregroundStyle(Paper.softInk) }
                }
            }
            .foregroundStyle(Paper.ink)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(Paper.card)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text("\(Int((row.freshness * 100).rounded()))% fresh"))
    }
}

private struct WordRow: View {
    let row: LibraryView.Row
    @State private var open = false

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: 6) {
                if !row.card.hint.isEmpty {
                    Text("Say it: \(row.card.hint)").font(.callout)
                }
                if let hook = row.card.hook, !hook.isEmpty {
                    Text(hook).font(.callout).foregroundStyle(Paper.softInk)
                }
                // Once a word is known well, its Catalan crossword clue shows here too.
                if row.freshness > CrosswordWords.strongFreshness, let clue = CrosswordWords.catalanClue(row.card) {
                    Text("Clue: \(clue)").font(.callout.italic())
                }
                if let url = Report.mailURL(for: row.card) {
                    Link("Report a mistake", destination: url)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(Paper.coral)
                }
            }
            .padding(.vertical, 4)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.card.catalan).font(.body.weight(.semibold))
                    Text(row.card.english).font(.callout).foregroundStyle(Paper.softInk)
                }
                Spacer()
                FreshnessBar(value: row.freshness)
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text("\(Int((row.freshness * 100).rounded()))% fresh"))
        }
        .listRowBackground(Paper.card)
        .foregroundStyle(Paper.ink)
    }
}

struct FreshnessBar: View {
    let value: Double
    var colour: Color {
        switch BlockState(value) {
        case .crisp: Paper.right
        case .faded: Paper.gold
        case .cracked, .loose: Paper.wrong
        }
    }
    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Paper.ink.opacity(0.1))
            Capsule().fill(colour).frame(width: 44 * max(0.06, value))
        }
        .frame(width: 44, height: 6)
    }
}

/// "Report a mistake" opens a mail to the address set at build time. Hidden when none is set.
enum Report {
    static var address: String? {
        guard let a = Bundle.main.object(forInfoDictionaryKey: "ReportsEmail") as? String,
              a.contains("@"), !a.hasSuffix(".invalid"), !a.contains("$(") else { return nil }
        return a
    }

    static func mailURL(for card: Card? = nil) -> URL? {
        guard let address else { return nil }
        var c = URLComponents()
        c.scheme = "mailto"
        c.path = address
        let subject = card.map { "Ràpid: \($0.id) \($0.catalan)" } ?? "Ràpid: a mistake"
        let body = card.map { "Card \($0.id)\n\($0.english) = \($0.catalan)\n\nWhat is wrong:\n" } ?? "What is wrong:\n"
        c.queryItems = [URLQueryItem(name: "subject", value: subject), URLQueryItem(name: "body", value: body)]
        return c.url
    }
}
