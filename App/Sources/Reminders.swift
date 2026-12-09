import Foundation
import UserNotifications
import Engine
import Game

/// Local reminders. No server, no push. Rescheduled every time the app goes to the background.
@MainActor
final class Reminders: NSObject, UNUserNotificationCenterDelegate {
    private unowned let app: AppModel
    private let center = UNUserNotificationCenter.current()
    private var openedFromNotification = false

    init(app: AppModel) {
        self.app = app
        super.init()
        center.delegate = self
    }

    private struct Log: Codable {
        var ignoredInARow = 0
        var lastCracking: [Int: Date] = [:]
        /// Minute of day of recent plays, for the preferred send time.
        var plays: [Date] = []
    }

    private var log: Log {
        get { (try? app.store?.game(kind: "state", id: "reminderLog", as: Log.self)) ?? Log() }
        set { app.save(newValue, id: "reminderLog") }
    }

    func requestPermission() async {
        let granted = await Self.authorize()
        app.notifications.consent = granted ? .yes : .notNowTwice
        app.saveNotifications()
    }

    /// Count notifications that were delivered but not tapped, then clear them.
    func appOpened() {
        let tapped = openedFromNotification
        openedFromNotification = false
        Task {
            let count = await Self.deliveredCount()
            var l = self.log
            if tapped { l.ignoredInARow = 0 } else { l.ignoredInARow += count }
            self.log = l
            self.center.removeAllDeliveredNotifications()
            self.reschedule()
        }
    }

    func played() {
        var l = log
        l.plays.append(Date())
        l.plays = Array(l.plays.suffix(60))
        log = l
    }

    /// The hour most often played, once there are 7 different days of play.
    private func preferredMinute(_ plays: [Date]) -> Int? {
        let cal = app.calendar
        guard Set(plays.map { cal.startOfDay(for: $0) }).count >= 7 else { return nil }
        let hours = plays.map { cal.component(.hour, from: $0) }
        let top = Dictionary(grouping: hours, by: { $0 }).max { $0.value.count < $1.value.count }?.key
        return top.map { $0 * 60 }
    }

    /// Cancel everything pending and plan the next 7 days from the engine's forecast.
    func reschedule() {
        center.removeAllPendingNotificationRequests()
        guard app.notifications.allowed else { return }
        let l = log
        let planner = NotificationPlanner(settings: app.notifications, ignoredInARow: l.ignoredInARow,
                                          lastCrackingReminder: l.lastCracking, preferredMinute: preferredMinute(l.plays))
        let items = app.items
        let foundations = app.foundations
        let cal = app.calendar
        let playedToday = l.plays.contains { cal.isDateInToday($0) }
        let plan = planner.plan(from: Date(), calendar: cal) { at in
            let tuning = foundations.tuning
            let cleared = foundations.clearedLevels.sorted()
            func fresh(_ level: Int, _ t: Date) -> Double { foundations.blockFreshness(level: level, items: items, at: t) }
            let in24 = at.addingTimeInterval(86_400), in48 = at.addingTimeInterval(2 * 86_400)
            return DayForecast(
                dueCount: items.values.filter { $0.isMet && $0.due <= at }.count,
                crackingLevels: cleared.filter { fresh($0, at) >= tuning.blockCracked && fresh($0, in24) < tuning.blockCracked },
                wobblingLevels: cleared.filter { fresh($0, at) >= tuning.blockLoose && fresh($0, in48) < tuning.blockLoose },
                festival: nil,
                playedThatDay: cal.isDateInToday(at) && playedToday)
        }
        var updated = l
        for n in plan {
            if n.kind == .cracking, let level = n.level { updated.lastCracking[level] = n.at }
            let content = UNMutableNotificationContent()
            content.body = n.body
            content.sound = .default
            let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: n.at)
            let request = UNNotificationRequest(identifier: "rapid.\(n.kind.rawValue).\(Int(n.at.timeIntervalSince1970))",
                                                content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false))
            center.add(request)
        }
        log = updated
    }

    /// Asked off the main actor so the shared notification centre is never sent across actors.
    private nonisolated static func authorize() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    private nonisolated static func deliveredCount() async -> Int {
        await UNUserNotificationCenter.current().deliveredNotifications().count
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        await MainActor.run { self.openedFromNotification = true }
    }
}
