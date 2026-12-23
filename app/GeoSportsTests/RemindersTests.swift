import XCTest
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
