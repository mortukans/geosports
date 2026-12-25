//  DayClock.swift — local days and Matchday numbers. A day key is "yyyy-MM-dd" in the player's own calendar day.
//  Matchday 1 is `epoch`; the next Matchday unlocks at local midnight.

import Foundation

enum DayClock {
    /// Matchday 1.
    static let epochKey = "2026-12-10"
    /// Tests and screenshots can pin "now".
    static var nowOverride: Date?
    static var now: Date { nowOverride ?? Date() }

    static var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .autoupdatingCurrent // follows the phone when the player travels with the app open
        c.firstWeekday = 2 // Monday
        return c
    }()

    static func key(for date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Noon of that day (stable against DST when adding days).
    static func date(for key: String) -> Date {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return now }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: 12)) ?? now
    }

    static var today: String { key(for: now) }
    static func add(_ key: String, days: Int) -> String {
        self.key(for: calendar.date(byAdding: .day, value: days, to: date(for: key)) ?? date(for: key))
    }
    static func daysBetween(_ a: String, _ b: String) -> Int {
        let da = calendar.startOfDay(for: date(for: a)), db = calendar.startOfDay(for: date(for: b))
        return calendar.dateComponents([.day], from: da, to: db).day ?? 0
    }

    /// Matchday number of a day (1 on the epoch day; ≤ 0 before the game started).
    static func number(for key: String) -> Int { daysBetween(epochKey, key) + 1 }
    static func key(forNumber n: Int) -> String { add(epochKey, days: n - 1) }
    static var todayNumber: Int { number(for: today) }

    static var nextMidnight: Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
    }

    /// "THU 10 DEC"
    static func shortLabel(_ key: String) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.calendar = calendar; f.dateFormat = "EEE d MMM"
        return f.string(from: date(for: key)).uppercased()
    }
    /// "DECEMBER 2026"
    static func monthLabel(_ date: Date) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.calendar = calendar; f.dateFormat = "LLLL yyyy"
        return f.string(from: date).uppercased()
    }
    /// "11:24:06" until the next local midnight.
    static func countdown(from date: Date) -> String {
        let s = max(0, Int(nextMidnight.timeIntervalSince(date)))
        return String(format: "%02d:%02d:%02d", s / 3600, (s / 60) % 60, s % 60)
    }
}

// MARK: - The run (streak) and rain delays

struct RunState: Codable, Equatable {
    var current = 0
    var best = 0
    var lastDay: String?
    var rainDelays = 0

    /// Called when the fifth daily flag of `day` is locked on time.
    /// One rain delay is earned per 7-day run (max one held) and is used automatically on a single missed day.
    mutating func finish(day: String) {
        if let last = lastDay {
            let gap = DayClock.daysBetween(last, day)
            if gap <= 0 { return }                                  // already counted
            if gap == 1 { current += 1 }
            else if gap == 2 && rainDelays > 0 { rainDelays -= 1; current += 1 }
            else { current = 1 }
        } else {
            current = 1
        }
        lastDay = day
        best = max(best, current)
        if current > 0 && current % 7 == 0 { rainDelays = min(1, rainDelays + 1) }
    }

    /// The run as it stands on `today`, before today's game: 0 if it has already been broken.
    func live(on today: String) -> Int {
        guard let last = lastDay else { return 0 }
        let gap = DayClock.daysBetween(last, today)
        if gap <= 1 { return current }
        if gap == 2 && rainDelays > 0 { return current }
        return 0
    }

    /// True when a run of 2+ days was lost and today has not been played yet.
    func justEnded(on today: String) -> Bool { current >= 2 && live(on: today) == 0 }
}
