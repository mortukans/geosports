//  SupabaseClient.swift — a small REST client for Supabase Auth (GoTrue), RPC (PostgREST) and Storage.
//  No SDK: the app needs anonymous sign-in, Sign in with Apple (id token), a handful of RPCs and one upload.
//  The session lives in the Keychain. Configuration comes from Info.plist (SupabaseURL, SupabaseAnonKey);
//  when those are empty the app runs fully offline on its in-app database, as before.

import Foundation
import Security
import CryptoKit

struct SupabaseConfig {
    let url: URL
    let anonKey: String

    static let current: SupabaseConfig? = {
        guard !LaunchConfig.isUITest, !LaunchConfig.isUnitTest,
              let s = Bundle.main.object(forInfoDictionaryKey: "SupabaseURL") as? String, !s.isEmpty, let url = URL(string: s),
              let key = Bundle.main.object(forInfoDictionaryKey: "SupabaseAnonKey") as? String, !key.isEmpty else { return nil }
        return SupabaseConfig(url: url, anonKey: key)
    }()
}

struct SupabaseSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var userID: String
    var isAnonymous: Bool
}

enum SupabaseError: Error, LocalizedError {
    case notConfigured, offline, server(Int, String), decoding
    /// The player signed in, out or deleted the account while this call was on its way.
    case accountChanged
    var errorDescription: String? {
        switch self {
        case .notConfigured: "Online play is not set up in this build."
        case .offline: "No connection."
        case .server(_, let m): m
        case .decoding: "Unexpected answer from the server."
        case .accountChanged: "The account changed."
        }
    }
    /// The server said no (bad input, taken name…) rather than the network failing: don't retry.
    var isFinal: Bool { if case .server(let code, _) = self { return (400..<500).contains(code) && code != 401 && code != 408 && code != 429 }; return false }
}

@MainActor
final class SupabaseClient {
    let config: SupabaseConfig
    private(set) var session: SupabaseSession? { didSet { Keychain.save(session) } }
    private var refreshing: Task<SupabaseSession, Error>?
    private var signingUp: Task<SupabaseSession, Error>?
    private let http: URLSession

    init(config: SupabaseConfig, http c: URLSessionConfiguration = .default) {
        self.config = config
        c.timeoutIntervalForRequest = 15
        c.waitsForConnectivity = false
        http = URLSession(configuration: c)
        session = Keychain.load()
    }

    var userID: String? { session?.userID }
    var isAnonymous: Bool { session?.isAnonymous ?? true }

    // MARK: auth

    /// A valid session: the saved one, refreshed if it is about to expire, or a new anonymous (guest) one.
    func ensureSession() async throws -> SupabaseSession {
        if let s = session {
            if s.expiresAt > Date().addingTimeInterval(60) { return s }
            return try await refresh()
        }
        return try await signUpGuest()
    }

    private func refresh() async throws -> SupabaseSession {
        if let refreshing { return try await refreshing.value }
        guard let token = session?.refreshToken else { return try await signUpGuest() }
        let task = Task { () throws -> SupabaseSession in
            try await self.authRequest("token?grant_type=refresh_token", body: ["refresh_token": token])
        }
        refreshing = task
        defer { if refreshing == task { refreshing = nil } }
        do {
            let s = try await task.value
            guard session?.refreshToken == token else { throw SupabaseError.accountChanged }     // signed out meanwhile: stay signed out
            session = s
            return s
        } catch let e as SupabaseError where e.isFinal {
            guard session?.refreshToken == token else { throw SupabaseError.accountChanged }
            session = nil                                   // refresh token revoked: start again as a guest
            return try await signUpGuest()
        }
    }

    /// One guest per install: calls that arrive while the first sign-up is on its way share it, otherwise the
    /// player's flags and friend code would end up on two different guests.
    private func signUpGuest() async throws -> SupabaseSession {
        if let signingUp { return try await signingUp.value }
        let task = Task { try await self.authRequest("signup", body: ["data": [String: String]()]) }
        signingUp = task
        defer { signingUp = nil }
        let s = try await task.value
        if let current = session { return current }          // signed in with Apple in the meantime
        session = s
        return s
    }

    /// Sign in with Apple's identity token. `rawNonce` is the nonce whose SHA-256 went into the Apple request.
    func signInWithApple(idToken: String, rawNonce: String) async throws -> SupabaseSession {
        let s = try await authRequest("token?grant_type=id_token", body: ["provider": "apple", "id_token": idToken, "nonce": rawNonce])
        forgetSession()
        session = s
        return s
    }

    /// Tells the server that a session is over. The phone has already forgotten it, so a slow answer can't end a newer one.
    func logOut(_ s: SupabaseSession) async {
        var r = request("auth/v1/logout", method: "POST")
        r.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        _ = try? await http.data(for: r)
    }

    func forgetSession() { session = nil; refreshing = nil }

    private func authRequest(_ path: String, body: [String: Any]) async throws -> SupabaseSession {
        var r = request("auth/v1/\(path)", method: "POST")
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        let data = try await send(r)
        guard let o = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let access = o["access_token"] as? String, let refresh = o["refresh_token"] as? String,
              let user = o["user"] as? [String: Any], let id = user["id"] as? String else { throw SupabaseError.decoding }
        let expiresIn = (o["expires_in"] as? Double) ?? 3600
        return SupabaseSession(accessToken: access, refreshToken: refresh, expiresAt: Date().addingTimeInterval(expiresIn),
                               userID: id, isAnonymous: (user["is_anonymous"] as? Bool) ?? false)
    }

    // MARK: data

    /// Calls a Postgres function. Returns the raw JSON body.
    @discardableResult
    func rpc(_ name: String, _ params: [String: Any] = [:]) async throws -> Data {
        let s = try await ensureSession()
        var r = request("rest/v1/rpc/\(name)", method: "POST")
        r.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        r.httpBody = try JSONSerialization.data(withJSONObject: params)
        do { return try await send(r) } catch SupabaseError.server(401, _) {
            _ = try await refresh()                            // token expired early: one retry
            r.setValue("Bearer \(session?.accessToken ?? "")", forHTTPHeaderField: "Authorization")
            return try await send(r)
        }
    }

    func rpc<T: Decodable>(_ name: String, _ params: [String: Any] = [:], as: T.Type) async throws -> T {
        let data = try await rpc(name, params)
        do { return try SupabaseClient.decoder.decode(T.self, from: data) } catch { throw SupabaseError.decoding }
    }

    /// Calls an Edge Function as the signed-in player. Returns the raw JSON body.
    @discardableResult
    func invoke(_ function: String, _ body: [String: Any]) async throws -> Data {
        let s = try await ensureSession()
        var r = request("functions/v1/\(function)", method: "POST")
        r.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await send(r)
    }

    /// Inserts one row into a table the player may insert into (feedback).
    func insert(_ table: String, _ row: [String: Any]) async throws {
        let s = try await ensureSession()
        var r = request("rest/v1/\(table)", method: "POST")
        r.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        r.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        r.httpBody = try JSONSerialization.data(withJSONObject: row)
        _ = try await send(r)
    }

    /// Uploads a file to Storage. `path` must start with the player's user id (bucket policy).
    func upload(bucket: String, path: String, data: Data, contentType: String) async throws {
        let s = try await ensureSession()
        var r = request("storage/v1/object/\(bucket)/\(path)", method: "POST")
        r.setValue("Bearer \(s.accessToken)", forHTTPHeaderField: "Authorization")
        r.setValue(contentType, forHTTPHeaderField: "Content-Type")
        r.setValue("true", forHTTPHeaderField: "x-upsert")
        r.httpBody = data
        _ = try await send(r)
    }

    // MARK: plumbing

    private func request(_ path: String, method: String) -> URLRequest {
        var r = URLRequest(url: config.url.appendingPathComponent(path.components(separatedBy: "?")[0]))
        if let q = path.split(separator: "?", maxSplits: 1).dropFirst().first, var c = URLComponents(url: r.url!, resolvingAgainstBaseURL: false) {
            c.percentEncodedQuery = String(q)
            r.url = c.url
        }
        r.httpMethod = method
        r.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        r.setValue("Bearer \(config.anonKey)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return r
    }

    private func send(_ r: URLRequest) async throws -> Data {
        let data: Data, response: URLResponse
        do { (data, response) = try await http.data(for: r) } catch { throw SupabaseError.offline }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(code) else {
            let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let message = (o?["message"] as? String) ?? (o?["msg"] as? String) ?? (o?["error_description"] as? String) ?? "HTTP \(code)"
            throw SupabaseError.server(code, message)
        }
        return data
    }

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    // MARK: nonce for Sign in with Apple

    static func makeNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
    static func sha256(_ s: String) -> String {
        SHA256.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// The session in the Keychain (this device only, readable after first unlock so background refresh works).
enum Keychain {
    private static let account = "supabase-session"
    private static var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "lv.geosports.app", kSecAttrAccount as String: account]
    }

    static func save(_ session: SupabaseSession?) {
        SecItemDelete(base as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var q = base
        q[kSecValueData as String] = data
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    static func load() -> SupabaseSession? {
        var q = base
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return try? JSONDecoder().decode(SupabaseSession.self, from: data)
    }
}
