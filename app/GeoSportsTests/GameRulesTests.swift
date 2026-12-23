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
        XCTAssertEqual(content.specials.filter { $0.season == "christmas" }.count, 3)
        for s in content.specials where s.season != nil {
            XCTAssertTrue(s.inSeason(on: "2026-12-01") && s.inSeason(on: "2027-01-06") && s.inSeason(on: "2027-12-25"), s.id)
            XCTAssertFalse(s.inSeason(on: "2026-11-30") || s.inSeason(on: "2027-01-07"), s.id)
            XCTAssertFalse(s.showsNew(on: "2027-01-07"), s.id)
        }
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

final class WrappingMapTests: XCTestCase {
    private let size = CGSize(width: 402, height: 874)

    func testEveryClueStartsWithTheWholeWorldOnScreen() {
        let home = MapCamera.wholeWorld(size: size, top: 254, bottom: 764)
        for (lat, lon) in [(35.68, 139.69), (1.29, 103.85), (-33.86, 151.21), (14.65, 121.0), (-34.9, -56.15), (64.1, -21.9), (-17.7, 178.0), (21.3, -157.8)] {
            let p = home.point(for: CLLocationCoordinate2D(latitude: lat, longitude: lon), in: size)
            XCTAssertTrue(p.x >= -1 && p.x <= size.width + 1, "\(lat), \(lon) is on screen horizontally: \(p.x)")
            XCTAssertTrue(p.y > 254 && p.y < 764, "\(lat), \(lon) sits between the clue card and the hint: \(p.y)")
        }
    }

    func testTappingAWrappedCopyGivesTheRealCoordinate() {
        var cam = MapCamera.wholeWorld(size: size, top: 254, bottom: 764)
        cam.scale *= 4
        cam.center.x += MapCamera.worldWidth * 0.48           // panned more than a half lap east
        cam = cam.clamped()
        let tokyo = CLLocationCoordinate2D(latitude: 35.68, longitude: 139.69)
        let p = cam.point(for: tokyo, in: size)
        guard let back = cam.coordinate(at: p, in: size) else { return XCTFail("no coordinate") }
        XCTAssertEqual(back.latitude, tokyo.latitude, accuracy: 0.01)
        XCTAssertEqual(back.longitude, tokyo.longitude, accuracy: 0.01)
        XCTAssertLessThanOrEqual(abs(cam.center.x), MapCamera.worldWidth / 2 + 1e-6, "the centre stays in the first lap")
    }

    @MainActor func testRevealAcrossTheDateLineTakesTheShortWay() {
        let fiji = CLLocationCoordinate2D(latitude: -17.7, longitude: 178.0), samoa = CLLocationCoordinate2D(latitude: -13.8, longitude: -171.8)
        let rect = CGRect(x: 50, y: 306, width: 302, height: 156)
        let cam = MapCamera.fit(fiji, samoa, in: rect, viewSize: size, wraps: true)
        for c in [fiji, samoa] {
            let p = cam.point(for: c, in: size)
            XCTAssertTrue(rect.insetBy(dx: -4, dy: -4).contains(p), "\(c) inside the reveal area: \(p)")
        }
        XCTAssertGreaterThan(cam.scale, 500, "zoomed in on two islands ~1,100 km apart, not out to the whole world")
        let line = RoundScreen.chalkPoints(from: fiji, to: samoa, cam: cam, size: size)
        for i in line.indices.dropFirst() { XCTAssertLessThan(abs(line[i].x - line[i - 1].x), 60, "the chalk line never jumps a lap") }
    }

    func testLerpGoesTheShortWayRound() {
        let a = MapCamera(center: CGPoint(x: 2.5, y: 0), scale: 100, wraps: true)
        let b = MapCamera(center: CGPoint(x: -2.5, y: 0), scale: 100, wraps: true)
        let mid = MapCamera.lerp(a, b, 0.5)
        XCTAssertGreaterThan(abs(mid.center.x), 2.4, "crosses the seam instead of sweeping across the whole world")
    }

    func testNonWrappingMapsAreUnchanged() {
        let me = MapCamera.wholeWorld(width: 362)
        XCTAssertFalse(me.wraps)
        let p = me.point(unit: CGPoint(x: 2.6, y: 0), in: CGSize(width: 362, height: 170))
        XCTAssertGreaterThan(p.x, 181, "the east stays on the right on the Me map")
    }
}


@MainActor
final class DesignPackage2Tests: XCTestCase {
    override func tearDown() async throws { DayClock.nowOverride = nil; UserDefaults.standard.removeObject(forKey: "mapStyle") }

    private func app(_ db: Database) -> AppState {
        AppState(content: GameContent.load(), store: LocalStore(persistent: false, seed: db), shop: Shop())
    }

    func testBestFlagIsYesterdaysHighestScore() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        let content = GameContent.load()
        let state = app(DemoData.make(content: content, today: "2026-12-24", finishToday: false))
        let best = state.bestFlag
        XCTAssertFalse(best.isToday)
        XCTAssertFalse(best.isNew)
        guard let flag = best.flag else { return XCTFail("demo data played yesterday") }
        XCTAssertEqual(flag.day, "2026-12-23")
        XCTAssertEqual(flag.matchday, 14)
        let yesterday = state.store.db.guesses.filter { $0.context == "daily:2026-12-23" }
        XCTAssertEqual(flag.score, yesterday.map(\.score).max())
        XCTAssertFalse(flag.place.isEmpty)
    }

    func testAfterPlayingTodayItShowsTodaysBest() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        let state = app(DemoData.make(content: GameContent.load(), today: "2026-12-24", finishToday: true))
        XCTAssertTrue(state.bestFlag.isToday)
        XCTAssertEqual(state.bestFlag.flag?.day, "2026-12-24")
    }

    func testNewPlayerAndMissedDay() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        let fresh = app(Database())
        XCTAssertNil(fresh.bestFlag.flag)
        XCTAssertTrue(fresh.bestFlag.isNew)
        var db = Database()
        db.guesses = [GuessRecord(context: "daily:2026-12-20", placeID: "montevideo-1930", sport: "Football", lat: 0, lon: 0, km: 100, score: 950, at: Date())]
        let missed = app(db)
        XCTAssertNil(missed.bestFlag.flag, "nothing yesterday")
        XCTAssertFalse(missed.bestFlag.isNew)
    }

    func testTiesGoToTheCloserFlag() {
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        var db = Database()
        db.guesses = [
            GuessRecord(context: "daily:2026-12-23", placeID: "montevideo-1930", sport: "Football", lat: 0, lon: 0, km: 9, score: 1000, at: Date()),
            GuessRecord(context: "daily:2026-12-23", placeID: "wimbledon-1877", sport: "Tennis", lat: 0, lon: 0, km: 0, score: 1000, at: Date())]
        XCTAssertEqual(app(db).bestFlag.flag?.kmOff, 0)
    }

    func testMapStyleDefaultsToAtlasAndReadsTheSetting() {
        UserDefaults.standard.removeObject(forKey: "mapStyle")
        XCTAssertEqual(MapStyle.current, .atlas)
        UserDefaults.standard.set("pitch", forKey: "mapStyle")
        XCTAssertEqual(MapStyle.current, .pitch)
        XCTAssertNotNil(AtlasStyle.current.mow, "pitch mows the land")
        UserDefaults.standard.set("nonsense", forKey: "mapStyle")
        XCTAssertEqual(MapStyle.current, .atlas)
        for style in MapStyle.allCases { XCTAssertEqual(style.palette.fills.count, 6) }
    }

    func testSmallGlobeDataLoadsAndFacesTheFlag() {
        XCTAssertGreaterThan(SmallGlobeData.shared.countries.count, 150)
        let proj = Ortho(lon0: 7.4 + 4, lat0: 43.7 - 6, r: 80, c: CGPoint(x: 88, y: 92))
        guard let monaco = proj.point(7.4, 43.7) else { return XCTFail("the flag faces the viewer") }
        XCTAssertLessThan(hypot(monaco.x - 88, monaco.y - 92), 20, "a little up-left of the centre")
        XCTAssertNil(proj.point(7.4 + 180, -43.7), "the far side is hidden")
    }
}

final class ClueRegionTests: XCTestCase {
    private let size = CGSize(width: 402, height: 874)

    func testHintIsNearTheAnswerButNotOnIt() {
        let content = GameContent.load()
        var offsets: [Double] = []
        for p in content.places.values {
            let h = LocalGameAPI.hintLongitude(for: p)
            var d = h - p.lon
            if d > 180 { d -= 360 }
            if d < -180 { d += 360 }
            XCTAssertLessThanOrEqual(abs(d), 30.001, p.id)
            XCTAssertEqual(h, LocalGameAPI.hintLongitude(for: p), "stable for the same clue")
            offsets.append(d)
        }
        XCTAssertGreaterThan(Set(offsets.map { Int($0 / 5) }).count, 6, "offsets are spread, not all the same")
    }

    func testTheMapFillsTheSpaceBetweenTheCardAndTheHintAndShowsTheAnswer() {
        let content = GameContent.load()
        let top: CGFloat = 270, bottom: CGFloat = 770
        for p in content.places.values {
            let cam = MapCamera.clueRegion(lon: LocalGameAPI.hintLongitude(for: p), size: size, top: top, bottom: bottom)
            // the 80°N and 58°S lines sit on the card's bottom and the hint's top
            let north = cam.point(for: CLLocationCoordinate2D(latitude: 80, longitude: p.lon), in: size)
            let south = cam.point(for: CLLocationCoordinate2D(latitude: -58, longitude: p.lon), in: size)
            XCTAssertEqual(north.y, top, accuracy: 1, p.id)
            XCTAssertEqual(south.y, bottom, accuracy: 1, p.id)
            // the answer is on screen, away from the edges
            let a = cam.point(for: p.coordinate, in: size)
            XCTAssertTrue(a.x > 20 && a.x < size.width - 20, "\(p.id) answer on screen: \(a.x)")
            XCTAssertTrue(a.y >= top - 1 && a.y <= bottom + 1, "\(p.id) answer between card and hint: \(a.y)")
            // zoomed in compared with the whole world
            XCTAssertGreaterThan(cam.scale, MapCamera.wholeWorld(size: size, top: top, bottom: bottom).scale * 2.5)
            XCTAssertTrue(cam.wraps)
        }
    }

    @MainActor func testCluesCarryTheirHint() async throws {
        DayClock.nowOverride = DayClock.date(for: "2026-12-10")
        defer { DayClock.nowOverride = nil }
        let api = LocalGameAPI(content: GameContent.load(), store: LocalStore(persistent: false))
        let round = try await api.getRound(.daily("2026-12-10"))
        XCTAssertTrue(round.clues.allSatisfy { $0.hintLon != nil })
    }

    @MainActor func testAppleNameShowsUntilAUsernameIsPicked() {
        let app = AppState(content: GameContent.load(), store: LocalStore(persistent: false), shop: Shop())
        XCTAssertEqual(app.displayName, "Guest")
        app.signedInWithApple(userID: "u1", email: nil, givenName: "Martins")
        XCTAssertEqual(app.displayName, "Martins")
        app.signedInWithApple(userID: "u1", email: nil, givenName: nil)       // Apple sends the name only once
        XCTAssertEqual(app.displayName, "Martins")
        app.setUsername("martins_m")
        XCTAssertEqual(app.displayName, "martins_m")
    }
}
