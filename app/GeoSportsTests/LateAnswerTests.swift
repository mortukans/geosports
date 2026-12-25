import XCTest
@testable import GeoSports

/// A slow answer from the server that belongs to an account the player has already left must change nothing.
@MainActor
final class LateAnswerTests: XCTestCase {
    private var store: LocalStore!
    private var client: SupabaseClient!
    private var online: OnlineSync!

    override func setUp() async throws {
        FakeServer.reset()
        let c = URLSessionConfiguration.ephemeral
        c.protocolClasses = [FakeServer.self]
        client = SupabaseClient(config: SupabaseConfig(url: URL(string: "https://example.invalid")!, anonKey: "k"), http: c)
        client.forgetSession()
        store = LocalStore(persistent: false)
        online = OnlineSync(client: client, store: store)
    }
    override func tearDown() async throws {
        FakeServer.releaseAll()
        try? await Task.sleep(for: .milliseconds(300))
        client.forgetSession()
    }

    private func eventually(_ what: String, file: StaticString = #filePath, line: UInt = #line, _ ok: () -> Bool) async {
        for _ in 0..<100 { if ok() { return }; try? await Task.sleep(for: .milliseconds(50)) }
        XCTFail("never happened: " + what, file: file, line: line)
    }
    private func settle() async { try? await Task.sleep(for: .milliseconds(700)) }
    private func addFlags(_ n: Int) {
        store.mutate { db in
            for i in 0..<n { db.guesses.append(GuessRecord(context: "daily:2026-12-25", placeID: "p\(i)", sport: "", lat: 0, lon: 0, km: 0, score: 1000, at: Date())) }
        }
    }
    private func signInWithApple() async throws { try await online.signIn(idToken: "t", authorizationCode: nil, rawNonce: "n") }

    func testATokenRefreshThatEndsAfterSignOutDoesNotSignBackIn() async throws {
        FakeServer.expiresIn = 0                                   // the saved session needs a refresh, as after a night
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        FakeServer.expiresIn = 3600
        FakeServer.hold("refresh_token")
        online.flush()
        await eventually("refresh asked") { FakeServer.count("refresh_token") == 1 }
        await online.signOut()
        XCTAssertNil(client.userID)
        FakeServer.release("refresh_token")
        await settle()
        XCTAssertEqual(client.userID, "guest-1", "still signed out")
    }

    func testALateFriendCodeOfTheOldAccountIsDropped() async throws {
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        FakeServer.hold("update_profile")
        online.flush()
        await eventually("profile sent") { FakeServer.count("update_profile") == 1 }
        await online.signOut()
        FakeServer.release("update_profile")
        await settle()
        XCTAssertEqual(client.userID, "guest-1")
        XCTAssertEqual(online.friendCode, "CODE-guest-1")
        XCTAssertEqual(store.db.online.friendCode, "CODE-guest-1")
    }

    func testAFlagOnItsWayDuringSignOutStillReachesTheGuest() async throws {
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        addFlags(5)
        FakeServer.hold("submit_guess")
        online.flush()
        await eventually("first flag sent") { FakeServer.count("submit_guess") == 1 }
        await online.signOut()
        FakeServer.release("submit_guess")
        await settle()
        XCTAssertEqual(FakeServer.flags(of: "guest-1"), ["p0", "p1", "p2", "p3", "p4"], "a Matchday with four flags never gets into the table")
    }

    func testAFlagOnItsWayDuringSignInReachesTheAppleAccount() async throws {
        addFlags(5)
        FakeServer.hold("submit_guess")
        online.flush()
        await eventually("first flag sent") { FakeServer.count("submit_guess") == 1 }
        try await signInWithApple()                                 // merges a guest that has no flags yet
        FakeServer.release("submit_guess")
        await settle()
        XCTAssertEqual(FakeServer.flags(of: "apple-1"), ["p0", "p1", "p2", "p3", "p4"])
    }

    func testFlagsReachTheAppleAccountWhenTheMergeFails() async throws {
        addFlags(5)
        online.flush()
        await eventually("all sent as a guest") { FakeServer.flags(of: "guest-1").count == 5 && self.store.db.online.syncedGuesses.count == 5 }
        FakeServer.failing = ["merge_guest"]
        try await signInWithApple()
        await settle()
        XCTAssertEqual(FakeServer.flags(of: "apple-1"), ["p0", "p1", "p2", "p3", "p4"])
    }

    func testSigningInWhileTheSignOutIsStillOnItsWay() async throws {
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        FakeServer.hold("logout")
        let out = Task { await online.signOut() }
        await eventually("logout sent") { FakeServer.count("logout") == 1 }
        try await signInWithApple()
        FakeServer.release("logout")
        await out.value
        await settle()
        XCTAssertEqual(client.userID, "apple-1")
    }

    func testDeletingTheAccountWhileFlagsAreOnTheirWay() async throws {
        addFlags(5)
        FakeServer.hold("submit_guess")
        online.flush()
        await eventually("first flag sent") { FakeServer.count("submit_guess") == 1 }
        try await online.deleteAccount()
        store.wipe()
        FakeServer.release("submit_guess")
        await settle()
        XCTAssertEqual(FakeServer.calls("submit_guess").filter { $0.user != "guest-1" }.count, 0, "deleted flags must not come back on a new guest")
        XCTAssertTrue(store.db.online.syncedGuesses.isEmpty)
    }

    func testADeletedAccountElsewhereStartsACleanGuest() async throws {
        FakeServer.expiresIn = 0
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        FakeServer.expiresIn = 3600
        store.mutate { $0.online = OnlineState(syncedGuesses: ["daily:2026-12-25|p0", "daily:2026-12-25|p1"], pushedProfile: "||", friendCode: "CODE-apple-1") }
        online = OnlineSync(client: client, store: store)
        addFlags(5)
        online.flush()                                             // first contact after the update: all is well
        await eventually("sent to Apple") { FakeServer.flags(of: "apple-1").count == 3 }
        FakeServer.expiresIn = 0
        _ = try await client.signInWithApple(idToken: "t", rawNonce: "n")
        FakeServer.expiresIn = 3600
        FakeServer.failing = ["refresh_token"]                     // the account was deleted on another phone
        online.flush()
        await settle(); online.flush(); await settle()
        XCTAssertEqual(client.userID, "guest-1")
        XCTAssertEqual(online.friendCode, "CODE-guest-1")
        XCTAssertEqual(FakeServer.flags(of: "guest-1").count, 5)
    }

    /// Last on purpose: before the fix this one crashed the app (index out of range).
    func testZDeletingTheAccountWhileFeedbackIsOnItsWay() async throws {
        store.mutate { $0.feedback.append(FeedbackRecord(ticket: "GS-0001", kind: "bug", area: nil, body: "b", importance: nil, screen: "today", via: "menu", device: nil,
                                                         wantsReply: false, imageFiles: [], createdAt: Date())) }
        FakeServer.hold("v1/feedback")
        online.flush()
        await eventually("feedback sent") { FakeServer.count("v1/feedback") == 1 }
        try await online.deleteAccount()
        store.wipe()
        FakeServer.release("v1/feedback")
        await settle()
        XCTAssertTrue(store.db.feedback.isEmpty)
    }

    func testATableNeverShowsAnotherTablesPoints() {
        let row = LeaderRow(pos: 1, player: "a", name: "a", days: 1, points: 10, isYou: true)
        var t = LoadedTable()
        t.accept([row], for: "0-0-2026-12-25", showing: "0-0-2026-12-25")
        XCTAssertEqual(t.rows(for: "0-0-2026-12-25")?.count, 1)
        XCTAssertNil(t.rows(for: "0-1-2026-12-25"), "week, still loading")
        XCTAssertNil(t.rows(for: "0-0-2026-12-26"), "after midnight")
        t.accept([row, row], for: "0-0-2026-12-25", showing: "0-1-2026-12-25")
        XCTAssertNil(t.rows(for: "0-1-2026-12-25"), "late answer of the table before")
    }

    // MARK: the day changes during a round

    private func makeApp() -> AppState { AppState(content: GameContent.load(), store: LocalStore(persistent: false), shop: Shop()) }
    private func play(_ model: RoundModel, flags: Int) async {
        for _ in 0..<flags { model.plant(at: Coordinate(lat: 0, lon: 0)); await model.lockIn(); model.next() }
    }

    func testMidnightInTheMiddleOfARound() async {
        defer { DayClock.nowOverride = nil }
        DayClock.nowOverride = DayClock.date(for: "2026-12-24")
        let app = makeApp(); app.api.latency = .zero
        let first = RoundModel(context: .daily(app.today), api: app.api)
        await first.load(); await play(first, flags: 5)
        XCTAssertEqual(app.run, 1)
        DayClock.nowOverride = DayClock.date(for: "2026-12-25").addingTimeInterval(11 * 3600 + 3540)          // 23:59
        let model = RoundModel(context: .daily(app.today), api: app.api)
        await model.load(); await play(model, flags: 3)
        DayClock.nowOverride = DayClock.date(for: "2026-12-25").addingTimeInterval(12 * 3600 + 60)            // 00:01
        app.clockTick += 1
        await play(model, flags: 2)
        XCTAssertEqual(model.phase, .fullTime)
        XCTAssertEqual(app.store.db.dayResults["2026-12-25"]?.scores.count, 5)
        XCTAssertEqual(app.store.db.dayResults["2026-12-25"]?.onTime, false)
        XCTAssertNil(app.todayResult, "the new Matchday is untouched")
        XCTAssertEqual(app.todayProgress, 0)
        XCTAssertEqual(app.store.db.run.lastDay, "2026-12-24")
    }

    func testFlyingWestKeepsTheRunAndTheFinishedDays() async {
        defer { DayClock.nowOverride = nil; DayClock.calendar.timeZone = .autoupdatingCurrent }
        DayClock.calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let app = makeApp(); app.api.latency = .zero
        for t in ["2026-12-25T01:00:00Z", "2026-12-26T01:00:00Z"] {
            DayClock.nowOverride = ISO8601DateFormatter().date(from: t)
            let m = RoundModel(context: .daily(app.today), api: app.api); await m.load(); await play(m, flags: 5)
        }
        XCTAssertEqual(app.run, 2)
        DayClock.calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        XCTAssertEqual(app.today, "2026-12-25")
        XCTAssertEqual(app.run, 2)
        XCTAssertNotNil(app.todayResult)
        DayClock.nowOverride = ISO8601DateFormatter().date(from: "2026-12-27T20:00:00Z")
        let m = RoundModel(context: .daily(app.today), api: app.api); await m.load(); await play(m, flags: 5)
        XCTAssertEqual(app.run, 3)
    }
}

/// A tiny Supabase: the access token is the player's id. Any call can be held back and released later.
final class FakeServer: URLProtocol {
    struct Call { let what: String; let user: String; let body: [String: Any] }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var log: [Call] = []
    nonisolated(unsafe) private static var held: [String: DispatchSemaphore] = [:]
    nonisolated(unsafe) private static var guests = 0
    nonisolated(unsafe) static var expiresIn = 3600
    nonisolated(unsafe) static var failing: Set<String> = []

    static func reset() { releaseAll(); lock.withLock { log = []; guests = 0 }; expiresIn = 3600; failing = [] }
    static func hold(_ what: String) { lock.withLock { held[what] = DispatchSemaphore(value: 0) } }
    static func release(_ what: String) { lock.withLock { held.removeValue(forKey: what) }.map { s in for _ in 0..<50 { s.signal() } } }
    static func releaseAll() { for k in lock.withLock({ Array(held.keys) }) { release(k) } }
    static func calls(_ what: String) -> [Call] { lock.withLock { log.filter { $0.what.contains(what) } } }
    static func count(_ what: String) -> Int { calls(what).count }
    static func flags(of user: String) -> [String] { Set(calls("submit_guess").filter { $0.user == user }.compactMap { $0.body["p_place_id"] as? String }).sorted() }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let what = request.url!.absoluteString
        let user = (request.value(forHTTPHeaderField: "Authorization") ?? "").replacingOccurrences(of: "Bearer ", with: "")
        var data = request.httpBody ?? Data()
        if data.isEmpty, let s = request.httpBodyStream {
            s.open(); var buf = [UInt8](repeating: 0, count: 4096)
            while case let n = s.read(&buf, maxLength: buf.count), n > 0 { data.append(contentsOf: buf[0..<n]) }
            s.close()
        }
        let body = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:]
        let gate = Self.lock.withLock { () -> DispatchSemaphore? in
            Self.log.append(Call(what: what, user: user, body: body))
            return Self.held.first { what.contains($0.key) }?.value
        }
        DispatchQueue.global().async { [self] in
            gate?.wait()
            let fails = Self.failing.contains { what.contains($0) }
            let answer = fails ? #"{"message":"no"}"# : Self.answer(what, user: user, body: body)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: fails ? 400 : 200, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(answer.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    private static func session(_ id: String) -> String {
        #"{"access_token":"\#(id)","refresh_token":"\#(id)","expires_in":\#(expiresIn),"user":{"id":"\#(id)","is_anonymous":\#(id.hasPrefix("guest"))}}"#
    }
    private static func answer(_ what: String, user: String, body: [String: Any]) -> String {
        if what.contains("signup") { return session("guest-\(lock.withLock { guests += 1; return guests })") }
        if what.contains("grant_type=id_token") { return session("apple-1") }
        if what.contains("grant_type=refresh_token") { return session(body["refresh_token"] as? String ?? "?") }
        if what.contains("update_profile") { return #"{"friend_code":"CODE-\#(user)"}"# }
        if what.contains("create_merge_code") { return #""m""# }
        return "{}"
    }
}
