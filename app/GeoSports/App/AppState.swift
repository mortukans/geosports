//  AppState.swift — what the whole app shares: content, the in-app database, the game API, the shop and navigation.

import SwiftUI
import Observation

@MainActor @Observable
final class AppState {
    let content: GameContent
    let store: LocalStore
    let api: LocalGameAPI
    let shop: Shop
    let feedback = FeedbackCenter()
    /// Supabase sync; nil when this build has no backend configured (and in tests).
    let online: OnlineSync?

    enum Tab: String, CaseIterable { case today, table, archive, me }
    var tab: Tab = .today
    var activeRound: RoundContext?
    var paywallSource: String?
    var showLogin = false
    var openSpecial: SpecialDef?
    var toast: String?
    /// The pop-up on the front page (Promo.swift).
    var promo: Promo?
    @ObservationIgnored var promoChecking = false
    /// Bumped when the app comes back to the front, so "today" is re-read after midnight.
    var clockTick = 0
    @ObservationIgnored private var clockWatch: NSObjectProtocol?

    init(content: GameContent, store: LocalStore, shop: Shop) {
        self.content = content; self.store = store; self.shop = shop
        api = LocalGameAPI(content: content, store: store)
        online = SupabaseConfig.current.map { OnlineSync(client: SupabaseClient(config: $0), store: store) }
        online?.notice = { [weak self] text in self?.showToast(text) }
        online?.sportFor = { [content] id in content.places[id]?.sport ?? "" }
        api.onGuess = { [weak self] in self?.online?.flush() }
        feedback.submit = { [weak self] submission in self?.saveFeedback(submission) ?? "GS-0000" }
        feedback.notice = { [weak self] text in self?.showToast(text) }
    }

    /// Midnight or a new time zone while the app is open: Today moves on to the new Matchday by itself.
    func watchClock() {
        guard clockWatch == nil else { return }
        clockWatch = NotificationCenter.default.addObserver(forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.clockTick += 1
                self?.syncReminders()
            }
        }
    }

    /// Feedback goes to the in-app database for now (an outbox); it is sent on when the online backend arrives.
    func saveFeedback(_ s: FeedbackSubmission) -> String {
        let seq = store.db.feedbackSeq + 1
        let ticket = String(format: "GS-%04d", seq)
        var files: [String] = []
        if let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) {
            let folder = dir.appendingPathComponent("feedback", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (i, image) in s.screenshots.prefix(3).enumerated() {
                let name = "\(ticket)-\(i + 1).jpg"
                if let data = image.jpegData(compressionQuality: 0.7), (try? data.write(to: folder.appendingPathComponent(name))) != nil { files.append(name) }
            }
        }
        store.mutate { db in
            db.feedbackSeq = seq
            db.feedback.append(FeedbackRecord(ticket: ticket, kind: s.kind, area: s.area, body: s.body, importance: s.importance, screen: s.screen,
                                              via: s.via, device: s.device, wantsReply: s.wantsReply, imageFiles: files, createdAt: DayClock.now))
        }
        online?.flush()
        return ticket
    }

    static func make() -> AppState {
        if let now = LaunchConfig.now { DayClock.nowOverride = now }
        let content = GameContent.load()
        let testing = LaunchConfig.isUITest || LaunchConfig.isUnitTest
        var seed: Database?
        if LaunchConfig.isUITest {
            switch LaunchConfig.seed {
            case "demo": seed = DemoData.make(content: content, today: DayClock.today, finishToday: false)
            case "done": seed = DemoData.make(content: content, today: DayClock.today, finishToday: true)
            default: seed = Database()
            }
            if LaunchConfig.value("-pro") == "YES" { seed?.isProOverride = true }
            if let t = LaunchConfig.value("-remindAt")?.split(separator: ":").compactMap({ Int($0) }), t.count == 2 { seed?.reminderHour = t[0]; seed?.reminderMinute = t[1] }
            if let o = LaunchConfig.value("-gsOnboarded") { UserDefaults.standard.set(o == "YES", forKey: "onboarded") }
            // a style chosen in one screenshot test must not leak into the next launch (-mapStyle in the
            // arguments still wins, from the argument domain)
            UserDefaults.standard.removeObject(forKey: "mapStyle")
        }
        let app = AppState(content: content, store: LocalStore(persistent: !testing, seed: seed), shop: Shop())
        if let t = LaunchConfig.value("-tab"), let tab = Tab(rawValue: t) { app.tab = tab }
        if !LaunchConfig.isUnitTest { app.shop.start() }
        app.watchClock()
        app.online?.flush()
        return app
    }

    // MARK: today

    var today: String { _ = clockTick; return DayClock.today }
    var todayNumber: Int { DayClock.number(for: today) }
    var todayPlaces: [Place] { content.dayPlaces(number: todayNumber) }
    var todayResult: DayResult? { store.db.dayResults[today] }
    var todayProgress: Int { store.guesses(in: .daily(today)).count }
    var yesterday: String { DayClock.add(today, days: -1) }
    /// The run to show: includes today once it is finished, 0 if it was broken.
    var run: Int { store.db.run.live(on: today) }

    var isPro: Bool { shop.isPro || store.db.isProOverride }
    var isGuest: Bool { store.db.profile.signedInWith == nil }
    var displayName: String {
        let p = store.db.profile
        if !p.username.isEmpty { return p.username }
        if let g = p.givenName, !g.isEmpty { return g }
        return p.signedInWith == nil ? L("me.guest") : L("me.player")
    }

    // MARK: navigation

    func playToday() { activeRound = .daily(today) }

    /// A past Matchday: yesterday is free, older days need the Season Ticket. Played days open their Full time.
    func openDay(_ day: String) {
        if day == today { playToday(); return }
        guard DayClock.number(for: day) >= 1, day < today else { return }
        if !store.guesses(in: .daily(day)).isEmpty { activeRound = .daily(day); return }      // played on time
        if day == yesterday || isPro || !store.guesses(in: .archive(day)).isEmpty { activeRound = .archive(day) }
        else { paywallSource = "archive" }
    }

    func openPack(_ pack: PackDef) {
        if pack.isSample || isPro { activeRound = .pack(pack.id) } else { paywallSource = "pack" }
    }

    func openRandom() {
        if isPro { activeRound = api.newRandomRound() } else { paywallSource = "random" }
    }

    /// The detail sheet has to be gone before the round cover can come up.
    func playSpecial(_ id: String) {
        openSpecial = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.activeRound = .special(id) }
    }

    // MARK: specials

    struct SpecialProgress { let played: Int; let total: Int; let stamp: Bool }
    func progress(_ special: SpecialDef) -> SpecialProgress {
        SpecialProgress(played: store.guesses(in: .special(special.id)).count, total: special.placeIds.count,
                        stamp: store.db.stamps[special.id] != nil)
    }
    /// The Christmas row above the shelf (empty outside the season).
    var seasonal: [SpecialDef] { content.specials.filter { $0.inSeason(on: today) } }
    /// Every Special, the ones in season first ("See all").
    var allSpecials: [SpecialDef] { seasonal + content.specials.filter { !$0.inSeason(on: today) } }
    /// New first, then the sports picked in onboarding, then the rest. Bundles in season have their own row.
    var shelf: [SpecialDef] {
        let mine = Set(store.db.profile.sports)
        let day = today
        return content.specials.filter { !$0.inSeason(on: day) }.enumerated().sorted { a, b in
            let ra = (a.element.showsNew(on: day) ? 0 : 2) + (mine.contains(a.element.sport) ? 0 : 1)
            let rb = (b.element.showsNew(on: day) ? 0 : 2) + (mine.contains(b.element.sport) ? 0 : 1)
            return ra == rb ? a.offset < b.offset : ra < rb
        }.map(\.element)
    }

    // MARK: account (local for now; Supabase auth later)

    func signedInWithApple(userID: String, email: String?, givenName: String? = nil) {
        store.mutate { db in
            db.profile.signedInWith = "apple"
            db.profile.appleUserID = userID
            if let email, !email.isEmpty { db.profile.email = email }
            if let givenName, !givenName.isEmpty { db.profile.givenName = givenName }   // Apple sends it only the first time
        }
    }
    func signOut() {
        store.mutate { db in db.profile.signedInWith = nil; db.profile.appleUserID = nil; db.profile.email = nil }
        Task { await online?.signOut() }
    }
    func setUsername(_ name: String) { store.mutate { $0.profile.username = name }; online?.flush() }
    /// Deletes the account on the server first (when online play is on); keeps everything if that fails.
    func deleteAccount() async {
        if let online {
            do { try await online.deleteAccount() } catch {
                showToast(L("online.deleteNeedsConnection"))
                return
            }
        }
        Reminders.cancel()
        store.wipe()
        UserDefaults.standard.set(false, forKey: "onboarded")
        tab = .today
    }

    static func validUsername(_ s: String) -> Bool {
        s.count >= 3 && s.count <= 16 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
    }

    func showToast(_ text: String) {
        toast = text
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.toast == text { self?.toast = nil }
        }
    }
}
