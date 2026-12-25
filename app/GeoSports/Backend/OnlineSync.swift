//  OnlineSync.swift — keeps the in-app database and Supabase in step.
//  The phone stays the source of truth for play (instant, works offline). Every locked flag goes into an outbox
//  that is sent to `submit_guess`, where the server recomputes the score; tables are read from the server.
//  Guest → Apple: a one-time merge code moves the guest's results to the Apple account.

import Foundation
import AuthenticationServices
import Observation
import UIKit

struct LeaderRow: Decodable, Identifiable, Hashable {
    let pos: Int
    let player: String
    let name: String
    let days: Int
    let points: Int
    let isYou: Bool
    var id: String { player }
}

@MainActor @Observable
final class OnlineSync {
    let client: SupabaseClient
    private let store: LocalStore
    /// The player's friend code (shown on Table → Invite). Nil until the first contact with the server.
    private(set) var friendCode: String?
    private(set) var lastError: String?
    @ObservationIgnored private var flushing = false
    @ObservationIgnored private var again = false
    /// Called with a message to show (e.g. a username that was taken).
    @ObservationIgnored var notice: ((String) -> Void)?
    /// The sport of a place id (my_state does not send it).
    @ObservationIgnored var sportFor: ((String) -> String)?

    init(client: SupabaseClient, store: LocalStore) {
        self.client = client
        self.store = store
        friendCode = store.db.online.friendCode
    }

    var isSignedInWithApple: Bool { client.session.map { !$0.isAnonymous } ?? false }

    // MARK: outbox

    /// Sends everything that is waiting: profile changes, flags, feedback. Safe to call often.
    func flush() {
        if flushing { again = true; return }
        flushing = true
        Task {
            defer { flushing = false; if again { again = false; flush() } }
            do {
                let uid = try await client.ensureSession().userID
                claimBookkeeping(for: uid)
                try await pushProfile(uid)
                try await pushGuesses(uid)
                try await pushFeedback(uid)
                lastError = nil
            } catch SupabaseError.accountChanged {
                again = true                                 // start over with the account of now
            } catch {
                lastError = (error as? LocalizedError)?.errorDescription ?? "\(error)"
            }
        }
    }

    /// What was sent, and the friend code, belong to one account. When the server gave this phone another one
    /// (the old one was deleted on another phone), everything is sent again.
    private func claimBookkeeping(for uid: String) {
        guard store.db.online.userID != uid else { return }
        let known = store.db.online.userID != nil            // nil: saved by 1.0.2 or older, or nothing sent yet
        store.mutate { if known { $0.online = OnlineState() }; $0.online.userID = uid }
        friendCode = store.db.online.friendCode
    }

    /// After every answer: it may only be written down if the player is still on the account that asked.
    private func stillOn(_ uid: String) throws { if client.userID != uid { throw SupabaseError.accountChanged } }

    private func guessKey(_ g: GuessRecord) -> String { "\(g.context)|\(g.placeID)" }

    private func pushGuesses(_ uid: String) async throws {
        let done = Set(store.db.online.syncedGuesses)
        for g in store.db.guesses where !done.contains(guessKey(g)) {
            do {
                try await client.rpc("submit_guess", ["p_context": g.context, "p_place_id": g.placeID, "p_lat": g.lat, "p_lon": g.lon,
                                                      "p_played_at": ISO8601DateFormatter().string(from: g.at)])
            } catch let e as SupabaseError where e.isFinal {
                // e.g. a place this server doesn't know (older content): skip it rather than block the outbox
            }
            try stillOn(uid)
            store.mutate { $0.online.syncedGuesses.append(self.guessKey(g)) }
        }
    }

    private var profileSignature: String {
        let p = store.db.profile
        return [p.username, p.givenName ?? "", p.sports.joined(separator: ",")].joined(separator: "|")
    }

    private func pushProfile(_ uid: String) async throws {
        let sig = profileSignature
        guard sig != store.db.online.pushedProfile || friendCode == nil else { return }
        let p = store.db.profile
        var params: [String: Any] = ["p_sports": p.sports]
        if !p.username.isEmpty { params["p_username"] = p.username }
        if let g = p.givenName, !g.isEmpty { params["p_given_name"] = g }
        do {
            struct Out: Decodable { let friendCode: String? }
            let out = try await client.rpc("update_profile", params, as: Out.self)
            try stillOn(uid)
            friendCode = out.friendCode
            store.mutate { $0.online.pushedProfile = sig; $0.online.friendCode = out.friendCode }
        } catch SupabaseError.server(let code, let message) where code == 409 || message.contains("taken") {
            try stillOn(uid)
            store.mutate { $0.profile.username = "" }
            notice?(L("online.usernameTaken"))
        }
    }

    private func pushFeedback(_ uid: String) async throws {
        let folder = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false)
            .appendingPathComponent("feedback", isDirectory: true)
        for (i, f) in store.db.feedback.enumerated() where !f.sent {
            var paths: [String] = []
            for name in f.imageFiles {
                guard let url = folder?.appendingPathComponent(name), let data = try? Data(contentsOf: url) else { continue }
                let path = "\(uid)/\(name)"
                try await client.upload(bucket: "feedback", path: path, data: data, contentType: "image/jpeg")
                try stillOn(uid)
                paths.append(path)
            }
            var row: [String: Any] = ["ticket": f.ticket, "user_id": uid, "kind": f.kind, "body": f.body, "screen": f.screen, "via": f.via,
                                      "wants_reply": f.wantsReply, "image_paths": paths,
                                      "app_version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""]
            if let a = f.area { row["area"] = a }
            if let imp = f.importance { row["importance"] = imp }
            if let d = f.device { row["device"] = d }
            try await client.insert("feedback", row)
            try stillOn(uid)                                 // deleted account: the list is empty now
            store.mutate { $0.feedback[i].sent = true }
        }
    }

    // MARK: account

    /// Sign in with Apple → Supabase. Moves the guest's results to the account and pulls the account's history.
    func signInWithApple(_ credential: ASAuthorizationAppleIDCredential, rawNonce: String) async throws {
        guard let tokenData = credential.identityToken, let token = String(data: tokenData, encoding: .utf8) else { throw SupabaseError.decoding }
        try await signIn(idToken: token, authorizationCode: credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }, rawNonce: rawNonce)
    }

    func signIn(idToken token: String, authorizationCode: String?, rawNonce: String) async throws {
        var mergeCode: String?
        if client.session?.isAnonymous == true {
            mergeCode = try? await client.rpc("create_merge_code", as: String.self)
        }
        _ = try await client.signInWithApple(idToken: token, rawNonce: rawNonce)
        if let mergeCode { _ = try? await client.rpc("merge_guest", ["p_code": mergeCode]) }
        // keep Apple's refresh token on the server so deleting the account can revoke it (Guideline 5.1.1(v))
        if let code = authorizationCode {
            _ = try? await client.invoke("account", ["action": "apple-code", "code": code])
        }
        // a new account: send name and sports, and every flag the merge did not bring over (pullState marks those it did)
        store.mutate { $0.online = OnlineState(); $0.online.userID = self.client.userID }
        try? await pullState()
        flush()
    }

    func signOut() async {
        let old = client.session
        client.forgetSession()
        store.mutate { $0.online = OnlineState() }
        friendCode = nil
        flush()                                          // a fresh guest session
        if let old { await client.logOut(old) }
    }

    /// Deletes the account on the server. Throws when offline: the local data is kept until this succeeds.
    func deleteAccount() async throws {
        // revokes Sign in with Apple (if used), then deletes the account and everything in it
        try await client.invoke("account", ["action": "delete"])
        client.forgetSession()
        friendCode = nil
    }

    /// Rebuilds missing local history from the server (a new phone, or an account that played elsewhere).
    func pullState() async throws {
        let uid = client.userID
        let data = try await client.rpc("my_state")
        guard client.userID == uid else { throw SupabaseError.accountChanged }
        guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        let iso = ISO8601DateFormatter(); iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoPlain = ISO8601DateFormatter()
        func date(_ v: Any?) -> Date { (v as? String).flatMap { iso.date(from: $0) ?? isoPlain.date(from: $0) } ?? Date() }

        store.mutate { db in
            if let p = o["profile"] as? [String: Any] {
                if db.profile.username.isEmpty, let u = p["username"] as? String { db.profile.username = u }
                if db.profile.givenName == nil, let g = p["given_name"] as? String { db.profile.givenName = g }
                if db.profile.sports.isEmpty, let s = p["sports"] as? [String] { db.profile.sports = s }
                if let c = p["friend_code"] as? String { db.online.friendCode = c }
            }
            var have = Set(db.guesses.map { "\($0.context)|\($0.placeID)" })
            for g in (o["guesses"] as? [[String: Any]]) ?? [] {
                guard let ctx = g["context"] as? String, let pid = g["place_id"] as? String else { continue }
                let key = "\(ctx)|\(pid)"
                if !have.contains(key) {
                    let sport = self.sportFor?(pid) ?? ""
                    db.guesses.append(GuessRecord(context: ctx, placeID: pid, sport: sport, lat: (g["lat"] as? Double) ?? 0, lon: (g["lon"] as? Double) ?? 0,
                                                  km: (g["km"] as? Int) ?? 0, score: (g["score"] as? Int) ?? 0, at: date(g["played_at"])))
                    have.insert(key)
                }
                if !db.online.syncedGuesses.contains(key) { db.online.syncedGuesses.append(key) }
            }
            for d in (o["days"] as? [[String: Any]]) ?? [] {
                guard let day = d["day"] as? String, db.dayResults[day] == nil else { continue }
                db.dayResults[day] = DayResult(day: day, number: (d["number"] as? Int) ?? DayClock.number(for: day), total: (d["total"] as? Int) ?? 0,
                                               scores: (d["scores"] as? [Int]) ?? [], finishedAt: date(d["finished_at"]), onTime: (d["on_time"] as? Bool) ?? false)
            }
            for s in (o["stamps"] as? [[String: Any]]) ?? [] {
                guard let id = s["special_id"] as? String, db.stamps[id] == nil else { continue }
                db.stamps[id] = StampRecord(specialID: id, total: (s["total"] as? Int) ?? 0, earnedAt: date(s["earned_at"]))
            }
            if let r = o["run"] as? [String: Any], let last = r["last_day"] as? String, last > (db.run.lastDay ?? "") {
                db.run = RunState(current: (r["current"] as? Int) ?? 0, best: max(db.run.best, (r["best"] as? Int) ?? 0),
                                  lastDay: last, rainDelays: (r["rain_delays"] as? Int) ?? 0)
            }
        }
        // the sport of pulled guesses comes from content
        friendCode = store.db.online.friendCode
    }

    // MARK: tables and friends

    func leaderboard(scope: String, period: String) async throws -> [LeaderRow] {
        flush()
        return try await client.rpc("leaderboard", ["p_scope": scope, "p_period": period, "p_today": DayClock.today], as: [LeaderRow].self)
    }

    func addFriend(code: String) async throws -> String {
        struct Out: Decodable { let name: String }
        return try await client.rpc("add_friend", ["p_code": code], as: Out.self).name
    }

    func ensureFriendCode() async -> String? {
        if friendCode == nil { flush(); try? await Task.sleep(for: .seconds(1.5)) }
        return friendCode
    }
}

/// What the phone remembers about its last contact with the server.
struct OnlineState: Codable, Equatable {
    var syncedGuesses: [String] = []      // "context|placeID" already accepted by submit_guess
    var pushedProfile: String?            // signature of the last profile sent
    var friendCode: String?
    var userID: String?                   // the account all this belongs to
}
