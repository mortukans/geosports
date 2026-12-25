import XCTest
import UIKit
import UserNotifications
@testable import GeoSports

final class RemindersTests: XCTestCase {
    private func at(_ key: String, _ hour: Int, _ minute: Int = 0) -> Date {
        let p = key.split(separator: "-").compactMap { Int($0) }
        return DayClock.calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2], hour: hour, minute: minute))!
    }

    func testSkipsTodayWhenAlreadyPlayed() {
        var run = RunState(); run.finish(day: "2026-12-20")
        let plan = Reminders.plan(run: run, hour: 18, minute: 0, now: at("2026-12-20", 9))
        XCTAssertEqual(plan.count, Reminders.horizon - 1)
        XCTAssertEqual(plan.first?.id, "daily-2026-12-21")
    }

    func testTodayIncludedWhenNotPlayedAndTimeAhead() {
        let plan = Reminders.plan(run: RunState(), hour: 18, minute: 0, now: at("2026-12-20", 9))
        XCTAssertEqual(plan.count, Reminders.horizon)
        XCTAssertEqual(plan.first?.id, "daily-2026-12-20")
        XCTAssertEqual(plan.first?.fire.hour, 18)
    }

    func testTodaySkippedWhenTimePassed() {
        let plan = Reminders.plan(run: RunState(), hour: 9, minute: 0, now: at("2026-12-20", 9, 30))
        XCTAssertEqual(plan.first?.id, "daily-2026-12-21")
    }

    /// The dated triggers must be read as Gregorian on every phone (the Mac test script also runs this with Thai settings).
    func testRemindersFireOnPhonesWithAnotherCalendar() throws {
        let tomorrow = DayClock.add(DayClock.key(for: Date()), days: 1)
        let plan = Reminders.plan(run: RunState(), hour: 9, minute: 0, now: Date())
        let p = try XCTUnwrap(plan.first { $0.id == "daily-" + tomorrow })
        let d = tomorrow.split(separator: "-").compactMap { Int($0) }
        let bare = DateComponents(year: d[0], month: d[1], day: d[2], hour: 9, minute: 0)          // what 1.0.2 sends
        print("REMINDER-CALENDAR", Calendar.current.identifier, "fixed:", String(describing: UNCalendarNotificationTrigger(dateMatching: p.fire, repeats: false).nextTriggerDate()),
              "1.0.2:", String(describing: UNCalendarNotificationTrigger(dateMatching: bare, repeats: false).nextTriggerDate()))
        let next = try XCTUnwrap(UNCalendarNotificationTrigger(dateMatching: p.fire, repeats: false).nextTriggerDate())
        XCTAssertEqual(DayClock.key(for: next), tomorrow)
        XCTAssertEqual(DayClock.calendar.component(.hour, from: next), 9)
    }

    /// The phone keeps a stored copy of the reminder; read in another time zone it must still mean 9 in the morning there.
    func testTheHourFollowsThePhoneToAnotherTimeZone() throws {
        let home = TimeZone.current
        defer { NSTimeZone.default = home }
        let away = try XCTUnwrap(TimeZone(secondsFromGMT: home.secondsFromGMT() > 0 ? -9 * 3600 : 9 * 3600))
        let p = try XCTUnwrap(Reminders.plan(run: RunState(), hour: 9, minute: 0, now: Date()).last)
        let stored = try NSKeyedArchiver.archivedData(withRootObject: UNCalendarNotificationTrigger(dateMatching: p.fire, repeats: false), requiringSecureCoding: true)
        NSTimeZone.default = away
        var cal = Calendar(identifier: .gregorian); cal.timeZone = away
        func hour(_ d: Data) throws -> Int? {
            let t = try NSKeyedUnarchiver.unarchivedObject(ofClass: UNCalendarNotificationTrigger.self, from: d)
            print("REMINDER-CALENDAR tz", Calendar.current.identifier, "zone kept:", String(describing: t?.dateComponents.calendar?.timeZone), "next:", String(describing: t?.nextTriggerDate()))
            return t?.nextTriggerDate().map { cal.component(.hour, from: $0) }
        }
        XCTAssertEqual(try hour(stored), 9)
    }

    /// Finished the 26th in Tokyo, landed in Los Angeles on the 25th: both days are played, nothing to remind of.
    func testNoReminderForDaysFinishedBeforeFlyingWest() {
        var run = RunState(); run.finish(day: "2026-12-25"); run.finish(day: "2026-12-26")
        let plan = Reminders.plan(run: run, hour: 18, minute: 0, now: at("2026-12-25", 9))
        XCTAssertEqual(plan.first?.id, "daily-2026-12-27")
        XCTAssertEqual(plan.count, Reminders.horizon - 2)
    }

    func testRunAtStakeNamesTheRun() {
        var run = RunState()
        for d in ["2026-12-17", "2026-12-18", "2026-12-19"] { run.finish(day: d) }
        let body = Reminders.body(run: run, day: "2026-12-20")
        XCTAssertTrue(body.contains("3"), body)
        XCTAssertTrue(body.contains(String(DayClock.number(for: "2026-12-20"))), body)
    }

    func testChristmasNewsRidesOnTheDailyReminder() {
        let open = Reminders.plan(run: RunState(), hour: 18, minute: 0, christmasOpen: true, now: at("2026-12-26", 9))
        XCTAssertEqual(open.count, Reminders.horizon, "still one a day")
        XCTAssertEqual(open.filter { $0.body.contains("Christmas") }.map(\.id), ["daily-2026-12-27", "daily-2027-01-03"])
        let done = Reminders.plan(run: RunState(), hour: 18, minute: 0, christmasOpen: false, now: at("2026-12-26", 9))
        XCTAssertFalse(done.contains { $0.body.contains("Christmas") }, "all three stamps collected")
    }

    func testUpdateCheck() {
        XCTAssertTrue(AppUpdate.isNewer("1.0.10", than: "1.0.9"))
        XCTAssertTrue(AppUpdate.isNewer("1.1", than: "1.0.9"))
        XCTAssertFalse(AppUpdate.isNewer("1.1.0", than: "1.1"))
        XCTAssertFalse(AppUpdate.isNewer("1.0.2", than: "1.0.3"), "TestFlight is ahead of the store")
        let json = Data(#"{"resultCount":1,"results":[{"version":"1.0.4","releaseNotes":"New","minimumOsVersion":"17.0","price":0}]}"#.utf8)
        XCTAssertEqual(AppUpdate.decode(json)?.version, "1.0.4")
        XCTAssertNil(AppUpdate.decode(Data(#"{"resultCount":0,"results":[]}"#.utf8)))
    }

    @MainActor func testChristmasPopUpIsOncePerSeason() {
        XCTAssertEqual(AppState.christmasSeenKey("2026-12-25"), AppState.christmasSeenKey("2027-01-06"))
        XCTAssertNotEqual(AppState.christmasSeenKey("2026-12-25"), AppState.christmasSeenKey("2027-12-25"))
    }
}

@MainActor
final class ClockAndSessionTests: XCTestCase {
    override func tearDown() async throws { DayClock.nowOverride = nil; DayClock.calendar.timeZone = .autoupdatingCurrent }

    private func makeApp() -> AppState {
        AppState(content: GameContent.load(), store: LocalStore(persistent: false), shop: Shop())
    }

    func testTodayMovesOnAtMidnightWhileTheAppIsOpen() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-31")
        let app = makeApp()
        app.watchClock()
        let tick = app.clockTick
        XCTAssertEqual(app.todayNumber, 22)
        DayClock.nowOverride = DayClock.date(for: "2027-01-01")
        NotificationCenter.default.post(name: UIApplication.significantTimeChangeNotification, object: nil)
        XCTAssertEqual(app.clockTick, tick + 1, "Today is redrawn")
        XCTAssertEqual(app.today, "2027-01-01")
        XCTAssertEqual(app.todayNumber, 23)
        XCTAssertEqual(app.seasonal.count, 3, "still Christmas after New Year")
    }

    func testTheChristmasWindowFollowsThePlayersOwnCalendarDay() {
        // 2027-01-06 11:00 UTC: already the 7th on Kiritimati (UTC+14), still the 6th in Honolulu (UTC-10)
        DayClock.nowOverride = ISO8601DateFormatter().date(from: "2027-01-06T11:00:00Z")
        let app = makeApp()
        DayClock.calendar.timeZone = TimeZone(identifier: "Pacific/Kiritimati")!
        XCTAssertEqual(app.today, "2027-01-07")
        XCTAssertTrue(app.seasonal.isEmpty)
        DayClock.calendar.timeZone = TimeZone(identifier: "Pacific/Honolulu")!
        XCTAssertEqual(app.today, "2027-01-06")
        XCTAssertEqual(app.seasonal.count, 3)
        DayClock.nowOverride = ISO8601DateFormatter().date(from: "2026-12-01T05:00:00Z")
        XCTAssertTrue(app.seasonal.isEmpty, "30 November in Honolulu")
    }

    func testAPopUpLeftOpenGoesAwayWithTheSeason() {
        DayClock.nowOverride = DayClock.date(for: "2027-01-06")
        let app = makeApp()
        app.promo = .christmas
        app.dropStalePromo()
        XCTAssertEqual(app.promo, .christmas)
        DayClock.nowOverride = DayClock.date(for: "2027-01-07")
        app.dropStalePromo()
        XCTAssertNil(app.promo)
    }

    func testCallsAtTheSameTimeShareOneGuest() async throws {
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [FakeAuth.self]
        let client = SupabaseClient(config: SupabaseConfig(url: URL(string: "https://example.invalid")!, anonKey: "k"), http: c)
        client.forgetSession()
        defer { client.forgetSession() }
        FakeAuth.signups = 0
        async let a = client.ensureSession()
        async let b = client.ensureSession()
        let (x, y) = try await (a, b)
        XCTAssertEqual(x.userID, y.userID)
        XCTAssertEqual(client.userID, x.userID)
        XCTAssertEqual(FakeAuth.signups, 1)
    }
}

/// Answers every sign-up with a new guest, a little later, like the real server.
private final class FakeAuth: URLProtocol {
    nonisolated(unsafe) static var signups = 0
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        Self.signups += 1
        let body = Data(#"{"access_token":"a","refresh_token":"r","expires_in":3600,"user":{"id":"guest-\#(Self.signups)","is_anonymous":true}}"#.utf8)
        Thread.sleep(forTimeInterval: 0.2)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }
}
