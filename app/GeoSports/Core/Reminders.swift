//  Reminders.swift — at most one local notification a day, at the time the player picked, and only on days
//  they haven't finished the Matchday yet. The next 14 days are scheduled one by one (no repeating trigger), and
//  re-planned every time the app becomes active or goes to the background, so finishing today removes today's.
//  Days with a live run of 2+ say what's at stake. If the player stops opening the app, reminders stop after 14 days.

import Foundation
import UserNotifications

enum Reminders {
    private static let prefix = "daily-"
    private static let legacyID = "daily-matchday"          // 1.0.x repeating reminder
    static let horizon = 14

    struct Planned: Equatable {
        let id: String
        let fire: DateComponents
        let body: String
    }

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Pure: what should be pending right now. `run.lastDay == today` means today's Matchday is already done.
    static func plan(run: RunState, hour: Int, minute: Int, now: Date = DayClock.now) -> [Planned] {
        let today = DayClock.key(for: now)
        var out: [Planned] = []
        for offset in 0..<horizon {
            let day = DayClock.add(today, days: offset)
            if offset == 0 {
                if run.lastDay == today { continue }
                let c = DayClock.calendar.dateComponents([.hour, .minute], from: now)
                if (c.hour ?? 0, c.minute ?? 0) >= (hour, minute) { continue }   // time already passed today
            }
            let p = day.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { continue }
            let fire = DateComponents(year: p[0], month: p[1], day: p[2], hour: hour, minute: minute)
            out.append(Planned(id: prefix + day, fire: fire, body: body(run: run, day: day)))
        }
        return out
    }

    static func body(run: RunState, day: String) -> String {
        let n = DayClock.number(for: day)
        let live = run.live(on: day)
        if live >= 2 { return String(format: L("reminder.push.run"), n, live) }
        if run.justEnded(on: day) && run.live(on: DayClock.add(day, days: -1)) > 0 { return String(format: L("reminder.push.newRun"), n) }
        let lines = ["reminder.push", "reminder.push.2", "reminder.push.3"]
        return String(format: L(lines[abs(n) % lines.count]), n)
    }

    /// Replaces everything pending with the current plan (or nothing when the reminder is off).
    static func sync(on: Bool, run: RunState, hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            let old = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
            center.removePendingNotificationRequests(withIdentifiers: old + [legacyID])
            guard on else { return }
            for p in plan(run: run, hour: hour, minute: minute) {
                let content = UNMutableNotificationContent()
                content.title = "GeoSports"
                content.body = p.body
                content.sound = .default
                center.add(UNNotificationRequest(identifier: p.id, content: content,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: p.fire, repeats: false)))
            }
        }
    }

    static func cancel() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) } + [legacyID])
        }
    }
}

extension AppState {
    /// Re-plan the daily reminders from the saved settings and run.
    func syncReminders() {
        guard !LaunchConfig.isUITest, !LaunchConfig.isUnitTest else { return }
        let db = store.db
        Reminders.sync(on: db.reminderOn, run: db.run, hour: db.reminderHour, minute: db.reminderMinute)
    }
}
