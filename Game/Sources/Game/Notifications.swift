import Foundation

/// Reminder settings. Local notifications only.
public struct NotificationSettings: Codable, Sendable, Equatable {
    public enum Consent: String, Codable, Sendable { case notAsked, yes, notNow, notNowTwice }

    public var consent: Consent = .notAsked
    public var enabled = true
    public var festivals = true
    /// Minutes after midnight.
    public var sendMinute = 18 * 60
    public var quietStartMinute = 21 * 60 + 30
    public var quietEndMinute = 8 * 60 + 30
    /// After 7 days of play, the hour most often played moves the send time.
    public var followPlayTime = true

    public init() {}

    public var allowed: Bool { consent == .yes && enabled }

    public func isQuiet(minute m: Int) -> Bool {
        if quietStartMinute == quietEndMinute { return false }
        if quietStartMinute < quietEndMinute { return m >= quietStartMinute && m < quietEndMinute }
        return m >= quietStartMinute || m < quietEndMinute
    }

    /// Ask again after "Not now" only once, after level 5.
    public func shouldAsk(afterFirstSummary: Bool, highestCleared: Int) -> Bool {
        switch consent {
        case .notAsked: afterFirstSummary
        case .notNow: highestCleared >= 5
        case .yes, .notNowTwice: false
        }
    }
}

/// What the engine expects one day to hold, worked out when the app goes to the background.
public struct DayForecast: Sendable, Equatable {
    public var dueCount: Int
    /// Blocks that will crack within 24 hours of the send time.
    public var crackingLevels: [Int]
    /// Blocks that will go loose within 48 hours of the send time.
    public var wobblingLevels: [Int]
    public var festival: String?
    public var playedThatDay: Bool

    public init(dueCount: Int, crackingLevels: [Int] = [], wobblingLevels: [Int] = [], festival: String? = nil,
                playedThatDay: Bool = false) {
        self.dueCount = dueCount; self.crackingLevels = crackingLevels; self.wobblingLevels = wobblingLevels
        self.festival = festival; self.playedThatDay = playedThatDay
    }
}

public struct PlannedNotification: Sendable, Equatable {
    public enum Kind: String, Sendable { case wobbling, cracking, fading, festival }
    public var at: Date
    public var kind: Kind
    public var level: Int?
    public var body: String
}

/// Plans the next 7 days of reminders. At most one a day; wobbling beats cracking,
/// cracking beats fading words, festivals come last.
public struct NotificationPlanner: Sendable {
    public var settings: NotificationSettings
    /// Notifications sent and not opened, in a row.
    public var ignoredInARow: Int
    /// Last cracking reminder per level, to keep it to once every 3 days.
    public var lastCrackingReminder: [Int: Date]
    /// The hour most often played, once there are 7 days of play.
    public var preferredMinute: Int?

    public static let fadingThreshold = 10
    public static let backoffAfter = 3

    public init(settings: NotificationSettings, ignoredInARow: Int = 0, lastCrackingReminder: [Int: Date] = [:],
                preferredMinute: Int? = nil) {
        self.settings = settings; self.ignoredInARow = ignoredInARow
        self.lastCrackingReminder = lastCrackingReminder; self.preferredMinute = preferredMinute
    }

    public func plan(from now: Date, calendar: Calendar, days: Int = 7,
                     forecast: (Date) -> DayForecast) -> [PlannedNotification] {
        guard settings.allowed else { return [] }
        let minute = (settings.followPlayTime ? preferredMinute : nil) ?? settings.sendMinute
        let sendMinute = settings.isQuiet(minute: minute) ? settings.sendMinute : minute
        guard !settings.isQuiet(minute: sendMinute) else { return [] }

        var out: [PlannedNotification] = []
        var lastCracking = lastCrackingReminder
        let startOfToday = calendar.startOfDay(for: now)
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: startOfToday),
                  let at = calendar.date(byAdding: .minute, value: sendMinute, to: day), at > now else { continue }
            // Backoff: after 3 ignored in a row, at most one a week.
            if ignoredInARow >= Self.backoffAfter && !out.isEmpty { break }
            let f = forecast(at)
            if let level = f.wobblingLevels.min() {
                out.append(.init(at: at, kind: .wobbling, level: level,
                                 body: "Your tower is wobbling. Rebuild level \(level) to keep it standing."))
            } else if let level = f.crackingLevels.sorted().first(where: { lv in
                lastCracking[lv].map { at.timeIntervalSince($0) >= 3 * 86_400 } ?? true
            }) {
                lastCracking[level] = at
                out.append(.init(at: at, kind: .cracking, level: level,
                                 body: "Level \(level) is starting to crack. Two minutes fixes it."))
            } else if f.dueCount >= Self.fadingThreshold && !f.playedThatDay {
                let body = f.dueCount >= 30
                    ? "About \(f.dueCount / 10 * 10) words are fading. A quick round brings them back."
                    : "\(f.dueCount) words are fading. A quick round brings them back."
                out.append(.init(at: at, kind: .fading, level: nil, body: body))
            } else if settings.festivals, let festival = f.festival {
                out.append(.init(at: at, kind: .festival, level: nil, body: festival))
            }
        }
        return out
    }
}
