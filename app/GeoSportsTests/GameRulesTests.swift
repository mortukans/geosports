import XCTest
import CoreLocation
import SwiftUI
@testable import GeoSports

final class ScoringTests: XCTestCase {
    func testInsideRadiusIsPerfect() {
        let answer = CLLocationCoordinate2D(latitude: -34.8945, longitude: -56.1528)
        let near = CLLocationCoordinate2D(latitude: -34.90, longitude: -56.16)
        let r = Scoring.result(guess: near, answer: answer, radiusKm: 10)
        XCTAssertEqual(r.score, 1000)
        XCTAssertEqual(r.shownKm, 0)
    }

    func testScoreFallsWithDistance() {
        let answer = CLLocationCoordinate2D(latitude: 0, longitude: 0)
        // 1° of longitude on the equator ≈ 111.19 km
        let far = CLLocationCoordinate2D(latitude: 0, longitude: 18)
        let r = Scoring.result(guess: far, answer: answer, radiusKm: 10)
        XCTAssertEqual(Double(r.shownKm), 18 * 111.19 - 10, accuracy: 3)
        XCTAssertEqual(Double(r.score), 1000 * exp(-Double(r.shownKm) / 2000), accuracy: 2)
        XCTAssertTrue((360...380).contains(r.score), "≈ 2,000 km should score about 370, got \(r.score)")
    }

    func testBuenosAiresForMontevideoIsOnTarget() {
        let montevideo = CLLocationCoordinate2D(latitude: -34.8945, longitude: -56.1528)
        let buenosAires = CLLocationCoordinate2D(latitude: -34.6037, longitude: -58.3816)
        let r = Scoring.result(guess: buenosAires, answer: montevideo, radiusKm: 10)
        XCTAssertEqual(Double(r.shownKm), 197, accuracy: 12)
        XCTAssertEqual(ScoreTier(score: r.score), .onTarget)
    }

    func testTierThresholds() {
        XCTAssertEqual(ScoreTier(score: 1000), .topBins)
        XCTAssertEqual(ScoreTier(score: 950), .topBins)
        XCTAssertEqual(ScoreTier(score: 949), .onTarget)
        XCTAssertEqual(ScoreTier(score: 700), .onTarget)
        XCTAssertEqual(ScoreTier(score: 699), .offThePost)
        XCTAssertEqual(ScoreTier(score: 400), .offThePost)
        XCTAssertEqual(ScoreTier(score: 399), .wide)
        XCTAssertEqual(ScoreTier(score: 150), .wide)
        XCTAssertEqual(ScoreTier(score: 149), .rowZ)
        XCTAssertEqual(ScoreTier(score: 0), .rowZ)
    }

    func testProjectionRoundTrip() {
        for (lat, lon) in [(51.43, -0.21), (-34.89, -56.15), (35.68, 139.69), (-33.86, 151.21), (64.14, -21.94), (0.0, 0.0)] {
            let p = EqualEarth.project(CLLocationCoordinate2D(latitude: lat, longitude: lon))
            guard let back = EqualEarth.invert(p) else { return XCTFail("no inverse for \(lat), \(lon)") }
            XCTAssertEqual(back.latitude, lat, accuracy: 0.001)
            XCTAssertEqual(back.longitude, lon, accuracy: 0.001)
        }
        XCTAssertNil(EqualEarth.invert(CGPoint(x: 9, y: 0)), "outside the world outline")
    }

    func testGreatCircleEndsAtBothPoints() {
        let a = CLLocationCoordinate2D(latitude: 48.85, longitude: 2.35), b = CLLocationCoordinate2D(latitude: 40.71, longitude: -74.0)
        let pts = GreatCircle.points(from: a, to: b, count: 16)
        XCTAssertEqual(pts.count, 17)
        XCTAssertEqual(pts.first?.latitude ?? 0, a.latitude, accuracy: 0.001)
        XCTAssertEqual(pts.last?.longitude ?? 0, b.longitude, accuracy: 0.001)
        XCTAssertGreaterThan(pts[8].latitude, 50, "the great circle bows north of both cities")
    }
}

final class RunTests: XCTestCase {
    func testConsecutiveDaysGrowTheRun() {
        var run = RunState()
        run.finish(day: "2026-12-10"); run.finish(day: "2026-12-11"); run.finish(day: "2026-12-12")
        XCTAssertEqual(run.current, 3)
        XCTAssertEqual(run.best, 3)
        XCTAssertEqual(run.live(on: "2026-12-13"), 3, "still alive the next morning")
        XCTAssertEqual(run.live(on: "2026-12-14"), 0, "gone after a missed day with no rain delay")
        XCTAssertTrue(run.justEnded(on: "2026-12-14"))
    }

    func testFinishingTheSameDayTwiceCountsOnce() {
        var run = RunState()
        run.finish(day: "2026-12-10"); run.finish(day: "2026-12-10")
        XCTAssertEqual(run.current, 1)
    }

    func testMissedDayBreaksTheRunButKeepsTheBest() {
        var run = RunState()
        for d in 10...13 { run.finish(day: "2026-12-\(d)") }
        run.finish(day: "2026-12-16")
        XCTAssertEqual(run.current, 1)
        XCTAssertEqual(run.best, 4)
    }

    func testSevenDayRunEarnsARainDelayThatCoversOneMissedDay() {
        var run = RunState()
        for d in 10...16 { run.finish(day: "2026-12-\(d)") }
        XCTAssertEqual(run.current, 7)
        XCTAssertEqual(run.rainDelays, 1)
        XCTAssertEqual(run.live(on: "2026-12-18"), 7, "the rain delay keeps it alive over the 17th")
        run.finish(day: "2026-12-18")
        XCTAssertEqual(run.current, 8)
        XCTAssertEqual(run.rainDelays, 0)
    }

    func testOnlyOneRainDelayIsHeld() {
        var run = RunState()
        for i in 0..<14 { run.finish(day: DayClock.add("2026-12-10", days: i)) }
        XCTAssertEqual(run.current, 14)
        XCTAssertEqual(run.rainDelays, 1)
    }
}

final class DayClockTests: XCTestCase {
    func testMatchdayNumbers() {
        XCTAssertEqual(DayClock.number(for: DayClock.epochKey), 1)
        XCTAssertEqual(DayClock.number(for: DayClock.add(DayClock.epochKey, days: 213)), 214)
        XCTAssertEqual(DayClock.key(forNumber: 15), DayClock.add(DayClock.epochKey, days: 14))
        XCTAssertEqual(DayClock.number(for: DayClock.add(DayClock.epochKey, days: -1)), 0)
    }

    func testDayArithmeticCrossesMonthsAndYears() {
        XCTAssertEqual(DayClock.add("2026-12-31", days: 1), "2027-01-01")
        XCTAssertEqual(DayClock.add("2027-03-01", days: -1), "2027-02-28")
        XCTAssertEqual(DayClock.daysBetween("2026-12-10", "2027-01-10"), 31)
    }
}

final class ContentTests: XCTestCase {
    func testBundledContentIsPlayable() {
        let content = GameContent.load()
        XCTAssertGreaterThanOrEqual(content.days.count, 14, "at least two weeks of Matchdays")
        for (i, day) in content.days.enumerated() {
            let places = content.places(day)
            XCTAssertEqual(places.count, 5, "day \(i + 1) has five known places")
            XCTAssertEqual(Set(places.map(\.sport)).count, 5, "day \(i + 1) covers five different sports")
        }
        for p in content.places.values {
            XCTAssertLessThanOrEqual(p.clue.count, 110, p.id)
            XCTAssertFalse(p.story.isEmpty, p.id)
            XCTAssertTrue((-90...90).contains(p.lat) && (-180...180).contains(p.lon), p.id)
            XCTAssertFalse(p.clue.localizedCaseInsensitiveContains(p.answer), "the clue names the answer: \(p.id)")
        }
        XCTAssertFalse(content.specials.isEmpty)
        for s in content.specials { XCTAssertEqual(content.places(s.placeIds).count, s.placeIds.count, s.id) }
        for pack in content.packs { XCTAssertEqual(content.places(pack.placeIds).count, 5, pack.id) }
        XCTAssertEqual(content.dayPlaces(number: 1).first?.id, "montevideo-1930")
        XCTAssertEqual(content.dayPlaces(number: content.days.count + 1).map(\.id), content.dayPlaces(number: 1).map(\.id), "the schedule wraps")
    }
}

@MainActor
final class RoundFlowTests: XCTestCase {
    private func makeAPI() -> (LocalGameAPI, LocalStore) {
        let store = LocalStore(persistent: false)
        let api = LocalGameAPI(content: GameContent.load(), store: store)
        api.latency = .zero
        return (api, store)
    }

    override func tearDown() async throws { DayClock.nowOverride = nil }

    func testADailyRoundFromKickOffToFullTime() async {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        let (api, store) = makeAPI()
        let model = RoundModel(context: .daily(DayClock.today), api: api)
        await model.load()
        XCTAssertEqual(model.phase, .aiming)
        XCTAssertEqual(model.clues.count, 5)

        for i in 0..<5 {
            XCTAssertEqual(model.current, i)
            await model.lockIn()
            XCTAssertEqual(model.phase, .aiming, "nothing to lock in before a flag is planted")
            model.plant(at: Coordinate(lat: -34.6, lon: -58.4))
            model.plant(at: Coordinate(lat: -34.9, lon: -56.2))      // moving the flag is allowed
            XCTAssertEqual(model.phase, .planted)
            await model.lockIn()
            XCTAssertEqual(model.phase, .revealed)
            XCTAssertNotNil(model.result)
            model.readStory()
            XCTAssertEqual(model.phase, .story)
            model.next()
        }
        XCTAssertEqual(model.phase, .fullTime)
        XCTAssertEqual(model.finished.count, 5)
        XCTAssertEqual(model.finished.first?.score, 1000, "Montevideo, planted on Montevideo")

        let result = store.db.dayResults["2026-12-10"]
        XCTAssertEqual(result?.total, model.total)
        XCTAssertEqual(result?.onTime, true)
        XCTAssertEqual(store.db.run.current, 1)
        XCTAssertEqual(store.db.dailyFinishes, 1)
    }

    func testOneGuessPerClue() async throws {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        let (api, _) = makeAPI()
        let round = try await api.getRound(.daily("2026-12-10"))
        _ = try await api.submitGuess(context: .daily("2026-12-10"), clueID: round.clues[0].id, at: Coordinate(lat: 0, lon: 0))
        do {
            _ = try await api.submitGuess(context: .daily("2026-12-10"), clueID: round.clues[0].id, at: Coordinate(lat: 1, lon: 1))
            XCTFail("a second guess must be rejected")
        } catch { }
    }

    func testLeavingMidRoundKeepsLockedFlags() async {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        let (api, _) = makeAPI()
        let first = RoundModel(context: .daily(DayClock.today), api: api)
        await first.load()
        first.plant(at: Coordinate(lat: 10, lon: 10)); await first.lockIn(); first.next()
        first.plant(at: Coordinate(lat: 20, lon: 20)); await first.lockIn()

        let again = RoundModel(context: .daily(DayClock.today), api: api)
        await again.load()
        XCTAssertEqual(again.current, 2, "carries on at clue 3")
        XCTAssertEqual(again.finished.count, 2)
        XCTAssertEqual(again.phase, .aiming)
    }

    func testArchiveAndSpecialsNeverTouchTheRun() async {
        DayClock.nowOverride = DayClock.date(for: "2026-12-12")
        let (api, store) = makeAPI()
        let content = api.content
        for context in [RoundContext.archive("2026-12-11"), .special(content.specials[0].id)] {
            let model = RoundModel(context: context, api: api)
            await model.load()
            while model.phase != .fullTime {
                model.plant(at: Coordinate(lat: 0, lon: 0)); await model.lockIn(); model.next()
            }
        }
        XCTAssertEqual(store.db.run.current, 0)
        XCTAssertEqual(store.db.dayResults["2026-12-11"]?.onTime, false)
        XCTAssertNotNil(store.db.stamps[content.specials[0].id], "finishing a Special earns its stamp")
        XCTAssertEqual(store.onTimeResults.count, 0)
    }

    func testRandomRoundAvoidsPlacesAlreadyFlagged() async throws {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        let (api, store) = makeAPI()
        let round = try await api.getRound(.daily("2026-12-10"))
        for clue in round.clues { _ = try await api.submitGuess(context: .daily("2026-12-10"), clueID: clue.id, at: Coordinate(lat: 0, lon: 0)) }
        let seen = Set(store.db.guesses.map(\.placeID))
        let random = try await api.getRound(api.newRandomRound())
        XCTAssertEqual(random.clues.count, 5)
        XCTAssertTrue(Set(random.clues.map(\.id)).isDisjoint(with: seen))
    }

    func testShareTextHasNoPlaceNamesAndNoDeadLink() {
        let share = ShareData.matchday(214, day: "2026-12-10", scores: [903, 985, 812, 610, 905], run: 14)
        XCTAssertEqual(share.total, 4215)
        XCTAssertTrue(share.text.hasPrefix("Think you know sports geography better than me?"))
        XCTAssertTrue(share.text.contains("GeoSports Matchday 214 · 4,215/5,000"))
        XCTAssertTrue(share.text.contains("🟩🎯🟩🟨🟩  14-day run"))
        XCTAssertFalse(share.text.contains("geosports.app"), "no placeholder domain in shared text")
        for place in ["Montevideo", "Marathon", "Kinshasa", "Mexico City", "Wimbledon"] { XCTAssertFalse(share.text.contains(place)) }
    }

    func testShareCardRenders() {
        let data = ShareData.matchday(15, day: "2026-12-24", scores: [903, 985, 812, 610, 905], run: 14)
        let renderer = ImageRenderer(content: ShareCard(data: data))
        renderer.scale = 3
        let image = renderer.uiImage
        XCTAssertNotNil(image)
        XCTAssertEqual(image?.size.width ?? 0, 360, accuracy: 1)
        XCTAssertEqual((image?.size.height ?? 0) / (image?.size.width ?? 1), 16.0 / 9.0, accuracy: 0.01, "story format 9:16")
    }

    func testNextSkipsTheStoryAndRepeatedTapsMoveOnlyOnce() async {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        let (api, store) = makeAPI()
        let model = RoundModel(context: .daily(DayClock.today), api: api)
        await model.load()
        model.plant(at: Coordinate(lat: 0, lon: 0)); await model.lockIn()
        XCTAssertEqual(model.phase, .revealed)
        model.next(); model.next(); model.next()          // a fast triple tap on Next
        XCTAssertEqual(model.current, 1)
        XCTAssertEqual(model.phase, .aiming)
        // play the rest with Next only: the last Next goes to Full time and the day is saved
        for _ in 1..<5 { model.plant(at: Coordinate(lat: 1, lon: 1)); await model.lockIn(); model.next() }
        XCTAssertEqual(model.phase, .fullTime)
        model.next()
        XCTAssertEqual(model.phase, .fullTime, "Next after Full time does nothing")
        XCTAssertEqual(store.db.dayResults["2026-12-10"]?.scores.count, 5)
    }

    func testTickerSteps() {
        XCTAssertEqual(ClueStage.tickerPosition(elapsed: 0).0, 0)
        XCTAssertEqual(ClueStage.tickerPosition(elapsed: 1.0).0, 0, "holds on FOOTBALL")
        XCTAssertEqual(ClueStage.tickerPosition(elapsed: 1.55).0, 84, accuracy: 0.5, "TENNIS after the first step")
        XCTAssertEqual(ClueStage.tickerPosition(elapsed: 8.99).0, 504, accuracy: 1, "the duplicate FOOTBALL at the end")
        XCTAssertEqual(ClueStage.tickerPosition(elapsed: 9.2).0, 0, accuracy: 0.5, "loops without a jump")
        let mid = ClueStage.tickerPosition(elapsed: 1.5 - 0.0366 * 9 / 2).0
        XCTAssertTrue(mid > 0 && mid < 84, "moves smoothly between rows")
    }

    func testUsernameRule() {
        XCTAssertTrue(AppState.validUsername("martins"))
        XCTAssertTrue(AppState.validUsername("anna_k9"))
        XCTAssertFalse(AppState.validUsername("ab"))
        XCTAssertFalse(AppState.validUsername("has space"))
        XCTAssertFalse(AppState.validUsername("seventeen_letters"))
        XCTAssertFalse(AppState.validUsername("jānis"))
    }

    func testDemoDataMatchesTheRules() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        let content = GameContent.load()
        let db = DemoData.make(content: content, today: "2026-12-24", finishToday: false)
        XCTAssertEqual(db.dayResults.count, 13, "14 days with one missed")
        XCTAssertNil(db.dayResults["2026-12-24"])
        XCTAssertEqual(db.run.live(on: "2026-12-24"), db.run.current)
        XCTAssertGreaterThanOrEqual(db.run.current, 6)
        for r in db.dayResults.values { XCTAssertEqual(r.total, r.scores.reduce(0, +)); XCTAssertLessThanOrEqual(r.total, 5000) }
    }
}

final class GlobeTests: XCTestCase {
    private let size = CGSize(width: 402, height: 874)

    func testProjectionRoundTrip() {
        let cam = GlobeCamera(lat: 30, lon: -20, radius: 600, offsetY: 40)
        for (lat, lon) in [(51.43, -0.21), (-34.89, -56.15), (40.7, -74.0), (14.7, -17.4), (30.0, -20.0)] {
            let c = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            let (p, visible) = cam.project(c, in: size)
            XCTAssertTrue(visible, "\(lat), \(lon) faces the viewer")
            guard let back = cam.coordinate(at: p, in: size) else { return XCTFail("no inverse for \(lat), \(lon)") }
            XCTAssertEqual(back.latitude, lat, accuracy: 0.01)
            XCTAssertEqual(back.longitude, lon, accuracy: 0.01)
        }
        // the camera's centre point sits at the globe's centre on screen
        let (centre, _) = cam.project(CLLocationCoordinate2D(latitude: 30, longitude: -20), in: size)
        XCTAssertEqual(centre.x, size.width / 2, accuracy: 0.01)
        XCTAssertEqual(centre.y, size.height / 2 + 40, accuracy: 0.01)
        // the far side is hidden, and a point off the disc has no coordinate
        XCTAssertFalse(cam.project(CLLocationCoordinate2D(latitude: -30, longitude: 160), in: size).1)
        XCTAssertNil(cam.coordinate(at: CGPoint(x: -900, y: 0), in: size))
    }

    func testRevealFitsBothPointsInTheFreeArea() {
        let rect = CGRect(x: 40, y: 262, width: 322, height: 202)
        let pairs: [(CLLocationCoordinate2D, CLLocationCoordinate2D)] = [
            (.init(latitude: -34.6, longitude: -58.4), .init(latitude: -34.9, longitude: -56.15)),   // 200 km
            (.init(latitude: 48.85, longitude: 2.35), .init(latitude: 14.6, longitude: 121.0)),      // Paris → Manila
            (.init(latitude: -33.9, longitude: 151.2), .init(latitude: 51.5, longitude: -0.1))]      // nearly antipodal
        for (a, b) in pairs {
            let cam = GlobeCamera.fit(a, b, in: rect, size: size)
            for c in [a, b] {
                let (p, visible) = cam.project(c, in: size)
                XCTAssertTrue(visible, "both points face the viewer")
                XCTAssertTrue(rect.insetBy(dx: -24, dy: -24).contains(p), "\(c) lands in the free area: \(p)")
            }
        }
    }

    func testPinchKeepsTheCoordinateUnderTheFingers() {
        let start = GlobeCamera(lat: 20, lon: 10, radius: 300)
        let finger = CGPoint(x: 260, y: 380)
        guard let anchor = start.coordinate(at: finger, in: size) else { return XCTFail() }
        let v = unitVector(lat: anchor.latitude, lon: anchor.longitude)
        let zoomed = GlobeView<EmptyView>.zoomed(start, to: 900, keeping: v, finger: finger, size: size)
        let (p, visible) = zoomed.project(anchor, in: size)
        XCTAssertTrue(visible)
        XCTAssertEqual(p.x, finger.x, accuracy: 1.5)
        XCTAssertEqual(p.y, finger.y, accuracy: 1.5)
        XCTAssertEqual(zoomed.radius, 900)
    }

    func testDragMovesTheGlobeWithTheFinger() {
        let start = GlobeCamera(lat: 0, lon: 0, radius: 400)
        let moved = GlobeView<EmptyView>.dragged(start, by: CGSize(width: 100, height: 0))
        XCTAssertLessThan(moved.lon, 0, "dragging right brings the west into view")
        XCTAssertEqual(moved.lat, 0, accuracy: 1e-9)
        let up = GlobeView<EmptyView>.dragged(GlobeCamera(lat: 80, lon: 0, radius: 400), by: CGSize(width: 0, height: 900))
        XCTAssertLessThanOrEqual(up.lat, 85, "never past the pole")
    }

    @MainActor func testSpinTurnsWestToEastAndStopFreezesIt() async throws {
        let model = GlobeModel(camera: GlobeCamera(lat: 10, lon: 50, radius: 200))
        model.startSpin(rate: 20)
        try await Task.sleep(for: .milliseconds(300))
        let during = model.displayCamera(at: Date())
        XCTAssertLessThan(during.lon, 50)
        model.stop()
        XCTAssertFalse(model.isMoving)
        XCTAssertEqual(model.camera.lon, during.lon, accuracy: 2)
    }

    func testGlobeDataLoads() {
        let data = GlobeData.shared
        XCTAssertGreaterThan(data.coarse.countries.count, 150)
        XCTAssertGreaterThan(data.cityLabels.count, 300)
        XCTAssertEqual(Set(data.seaLabels.map(\.name)).count, data.seaLabels.count, "each sea named once")
        for c in data.coarse.countries.prefix(50) {
            XCTAssertEqual((c.centre * c.centre).sum(), 1, accuracy: 1e-6)
            XCTAssertLessThanOrEqual(c.reach, .pi)
        }
    }
}
