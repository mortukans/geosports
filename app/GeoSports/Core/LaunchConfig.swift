//  LaunchConfig.swift — launch arguments for UI tests and screenshots. None of them do anything in a normal launch.
//    -uitest                 in-memory database, no animations that loop forever in the way of screenshots
//    -gsOnboarded YES|NO       skip or force the onboarding
//    -now 2026-12-24T10:00   pin the clock
//    -seed demo|done|fresh   demo = two weeks of played Matchdays; done = demo + today finished; fresh = empty
//    -pro YES                Season Ticket on
//    -tab today|table|archive|me
//    -promo christmas|update   the pop-up on Today (never shown in UI tests otherwise)
//    -remindAt 18:05          UI tests only: really schedule the daily reminder, at this time
//    -open paywall|settings|login|special|savearun|reminder|bug|feature|share|scoring|specials

import Foundation

enum LaunchConfig {
    static let args = ProcessInfo.processInfo.arguments
    static var isUITest: Bool { args.contains("-uitest") }
    static var isUnitTest: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }
    static func value(_ name: String) -> String? {
        guard let i = args.firstIndex(of: name), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    static var now: Date? {
        guard let raw = value("-now") else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f.date(from: raw)
    }
    static var seed: String { value("-seed") ?? "fresh" }
    static var open: String? { value("-open") }
}

/// Deterministic pseudo-random numbers for demo data.
struct SeededRandom {
    private var state: UInt64
    init(_ seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double((state >> 33) % 1_000_000) / 1_000_000
    }
}

@MainActor
enum DemoData {
    /// Two weeks of play ending yesterday (one missed day covered by a rain delay), plus a finished Special.
    static func make(content: GameContent, today: String, finishToday: Bool) -> Database {
        var db = Database()
        db.profile.username = "flagplanter"
        db.profile.sports = ["Football", "Tennis", "Formula 1"]
        db.profile.createdAt = DayClock.date(for: DayClock.epochKey)
        var rng = SeededRandom(214)
        let lastNumber = DayClock.number(for: today) - (finishToday ? 0 : 1)
        guard lastNumber >= 1 else { return db }
        let first = max(1, lastNumber - 13)
        for n in first...lastNumber {
            if n == lastNumber - 6 && lastNumber - first > 8 { continue }          // one missed day
            let day = DayClock.key(forNumber: n)
            let places = content.dayPlaces(number: n)
            guard !places.isEmpty else { continue }
            var scores: [Int] = []
            for p in places {
                let g = guess(near: p, rng: &rng)
                let r = Scoring.result(guess: g.coordinate, answer: p.coordinate, radiusKm: p.radiusKm)
                db.guesses.append(GuessRecord(context: "daily:\(day)", placeID: p.id, sport: p.sport, lat: g.lat, lon: g.lon,
                                              km: r.shownKm, score: r.score, at: DayClock.date(for: day)))
                scores.append(r.score)
            }
            db.dayResults[day] = DayResult(day: day, number: n, total: scores.reduce(0, +), scores: scores,
                                           finishedAt: DayClock.date(for: day), onTime: true)
            if n == lastNumber - 7 { db.run.rainDelays = 1 }
            db.run.finish(day: day)
            db.dailyFinishes += 1
        }
        if let special = content.specials.dropFirst().first {
            var total = 0
            for p in content.places(special.placeIds) {
                let g = guess(near: p, rng: &rng)
                let r = Scoring.result(guess: g.coordinate, answer: p.coordinate, radiusKm: p.radiusKm)
                db.guesses.append(GuessRecord(context: "special:\(special.id)", placeID: p.id, sport: p.sport, lat: g.lat, lon: g.lon,
                                              km: r.shownKm, score: r.score, at: DayClock.date(for: today)))
                total += r.score
            }
            db.stamps[special.id] = StampRecord(specialID: special.id, total: total, earnedAt: DayClock.date(for: today))
        }
        db.askedSaveRun = true
        db.askedReminder = true
        return db
    }

    private static func guess(near p: Place, rng: inout SeededRandom) -> Coordinate {
        let roll = rng.next()
        let km = roll < 0.15 ? 0 : roll < 0.6 ? rng.next() * 400 : roll < 0.9 ? 300 + rng.next() * 1400 : 1500 + rng.next() * 4000
        let bearing = rng.next() * 2 * Double.pi
        let dLat = km / 111 * cos(bearing)
        let dLon = km / (111 * max(0.2, cos(p.lat * Double.pi / 180))) * sin(bearing)
        return Coordinate(lat: max(-80, min(80, p.lat + dLat)), lon: max(-179, min(179, p.lon + dLon)))
    }
}
