import Foundation
import Engine

/// Groups for the library: topics made from the deck's themes, and the situation packs.
public enum Topics {
    public struct Topic: Identifiable, Sendable, Hashable {
        public let id: String
        public let name: String
        public let themes: Set<String>
    }

    /// Topics in the order the library shows them. A theme not listed falls into "More words".
    public static let all: [Topic] = [
        .init(id: "hello", name: "Hello and thanks", themes: ["greetings", "polite", "small-talk", "saying"]),
        .init(id: "people", name: "People and family", themes: ["people", "family", "describing-people", "nationality", "jobs"]),
        .init(id: "numbers", name: "Numbers and amounts", themes: ["numbers", "amounts", "quantifiers"]),
        .init(id: "time", name: "Days and time", themes: ["time", "days", "dates", "where-when", "place-time"]),
        .init(id: "food", name: "Food and drink", themes: ["food", "cooking"]),
        .init(id: "shopping", name: "Shopping and clothes", themes: ["shopping", "possessions", "clothes", "colours"]),
        .init(id: "around", name: "Getting around", themes: ["transport", "directions", "town", "place", "movement"]),
        .init(id: "home", name: "Home and routine", themes: ["home", "routine"]),
        .init(id: "body", name: "Body and feelings", themes: ["body", "feelings", "states"]),
        .init(id: "weather", name: "Weather and nature", themes: ["weather", "nature", "animals"]),
        .init(id: "fun", name: "Free time and festivals", themes: ["likes", "leisure", "festivals", "events", "plans"]),
        .init(id: "help", name: "Help and services", themes: ["services", "survival", "problems"]),
        .init(id: "talk", name: "Ideas and opinions", themes: ["opinions", "ideas", "linking", "society", "language", "comparing", "describing"]),
        .init(id: "verbs", name: "Doing words", themes: ["verbs", "verbs-ar", "verbs-anar", "verbs-voler-poder", "verbs-fer", "verbs-estar",
                                                       "verbs-action", "verbs-tenir", "verbs-ser", "verbs-movement", "verbs-future",
                                                       "verbs-saber", "verbs-dir", "verbs-conèixer", "past", "past-imperfect",
                                                       "recent-past", "future"]),
        .init(id: "small", name: "Little words", themes: ["possessives", "demonstratives", "pronoun-phrases", "look-alikes", "questions"]),
    ]
    public static let more = Topic(id: "more", name: "More words", themes: [])

    public static func topic(for card: Card) -> Topic {
        all.first { $0.themes.contains(card.theme) } ?? more
    }

    public struct Situation: Identifiable, Sendable, Hashable {
        public let id: String
        /// Catalan name, as on the tauler note.
        public let name: String
        public let english: String
        public let opensAt: Int
    }

    public static let situations: [Situation] = [
        .init(id: "cafe", name: "Al cafè", english: "At the café", opensAt: 5),
        .init(id: "botiga", name: "A la botiga", english: "In a shop", opensAt: 8),
        .init(id: "restaurant", name: "Al restaurant", english: "At a restaurant", opensAt: 12),
        .init(id: "metro", name: "Al metro i al bus", english: "On the metro and bus", opensAt: 16),
        .init(id: "farmacia", name: "A la farmàcia", english: "At the pharmacy", opensAt: 20),
        .init(id: "hotel", name: "A l'hotel", english: "At the hotel", opensAt: 25),
        .init(id: "estacio", name: "A l'estació", english: "At the station", opensAt: 30),
        .init(id: "aeroport", name: "A l'aeroport", english: "At the airport", opensAt: 35),
        .init(id: "metge", name: "Al metge", english: "At the doctor's", opensAt: 40),
    ]

    public static func situation(_ id: String?) -> Situation? { situations.first { $0.id == id } }
}

/// The Verbs book: each verb's 18 forms and how many are stamped.
public enum VerbBook {
    /// A form counts as collected once it's well known: met and over 90% fresh.
    public static let stampFreshness = 0.9

    /// Verbs in the order they first open, with their cards by slot.
    public static func verbs(deck: Deck) -> [(verb: String, slots: [VerbSlot: Card])] {
        var byVerb: [String: [VerbSlot: Card]] = [:]
        for c in deck.cards { if let s = c.slot { byVerb[s.verb, default: [:]][s] = c } }
        return byVerb.map { ($0.key, $0.value) }
            .sorted { a, b in
                let la = a.slots.values.map(\.level).min() ?? 99, lb = b.slots.values.map(\.level).min() ?? 99
                return (la, a.verb) < (lb, b.verb)
            }
    }
}
