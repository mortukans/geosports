//  LocalStore.swift — the in-app database. One Codable document saved as JSON in Application Support.
//  Tables mirror the Supabase plan (docs/04-tech-plan.md §4) so the move to the server is a straight copy:
//  profile → profiles, guesses → guesses, dayResults → day_results, run → runs, stamps → stamps, feedback → feedback.

import Foundation
import Observation

struct Profile: Codable, Equatable {
    var username = ""
    var createdAt = Date()
    var sports: [String] = []
    var signedInWith: String?        // "apple" once signed in; nil = guest
    var appleUserID: String?
    var email: String?
    var givenName: String?           // from Sign in with Apple (first sign-in only), shown until a username is picked
    var localID = UUID().uuidString  // becomes the guest id for merge_guest
}

struct GuessRecord: Codable, Hashable {
    var context: String              // RoundContext.key
    var placeID: String
    var sport: String
    var lat: Double
    var lon: Double
    var km: Int
    var score: Int
    var at: Date
}

struct DayResult: Codable, Hashable {
    var day: String
    var number: Int
    var total: Int
    var scores: [Int]
    var finishedAt: Date
    var onTime: Bool                 // only on-time days count for the run and the tables
}

struct StampRecord: Codable, Hashable {
    var specialID: String
    var total: Int
    var earnedAt: Date
}

struct FeedbackRecord: Codable, Hashable {
    var ticket: String
    var kind: String
    var area: String?
    var body: String
    var importance: Int?
    var screen: String
    var via: String
    var device: [String: String]?
    var wantsReply: Bool
    var imageFiles: [String]
    var createdAt: Date
    var sent = false                 // flips when the outbox is flushed to the server
}

struct Database: Codable {
    var version = 1
    var profile = Profile()
    var guesses: [GuessRecord] = []
    var dayResults: [String: DayResult] = [:]
    var run = RunState()
    var stamps: [String: StampRecord] = [:]
    var randomRounds: [String: [String]] = [:]      // round id → place ids
    var feedback: [FeedbackRecord] = []
    var feedbackSeq = 0
    var dailyFinishes = 0                           // on-time Matchdays finished, ever
    var askedSaveRun = false
    var askedReminder = false
    var reminderOn = false
    var reminderHour = 9
    var reminderMinute = 0
    var isProOverride = false                       // test builds only
    var online = OnlineState()                      // outbox bookkeeping for Supabase

    init() {}

    /// Lenient decoding: a field added in a later build must never wipe a player's saved run.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        version = try c.decodeIfPresent(Int.self, forKey: .version) ?? 1
        profile = try c.decodeIfPresent(Profile.self, forKey: .profile) ?? Profile()
        guesses = try c.decodeIfPresent([GuessRecord].self, forKey: .guesses) ?? []
        dayResults = try c.decodeIfPresent([String: DayResult].self, forKey: .dayResults) ?? [:]
        run = try c.decodeIfPresent(RunState.self, forKey: .run) ?? RunState()
        stamps = try c.decodeIfPresent([String: StampRecord].self, forKey: .stamps) ?? [:]
        randomRounds = try c.decodeIfPresent([String: [String]].self, forKey: .randomRounds) ?? [:]
        feedback = try c.decodeIfPresent([FeedbackRecord].self, forKey: .feedback) ?? []
        feedbackSeq = try c.decodeIfPresent(Int.self, forKey: .feedbackSeq) ?? 0
        dailyFinishes = try c.decodeIfPresent(Int.self, forKey: .dailyFinishes) ?? 0
        askedSaveRun = try c.decodeIfPresent(Bool.self, forKey: .askedSaveRun) ?? false
        askedReminder = try c.decodeIfPresent(Bool.self, forKey: .askedReminder) ?? false
        reminderOn = try c.decodeIfPresent(Bool.self, forKey: .reminderOn) ?? false
        reminderHour = try c.decodeIfPresent(Int.self, forKey: .reminderHour) ?? 9
        reminderMinute = try c.decodeIfPresent(Int.self, forKey: .reminderMinute) ?? 0
        isProOverride = try c.decodeIfPresent(Bool.self, forKey: .isProOverride) ?? false
        online = try c.decodeIfPresent(OnlineState.self, forKey: .online) ?? OnlineState()
    }
}

@MainActor @Observable
final class LocalStore {
    private(set) var db: Database
    @ObservationIgnored private let url: URL?

    /// `persistent: false` keeps everything in memory (unit tests, UI tests, previews).
    init(persistent: Bool = true, seed: Database? = nil) {
        if persistent, let dir = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true) {
            let file = dir.appendingPathComponent("geosports-db.json")
            url = file
            if let data = try? Data(contentsOf: file), let saved = try? LocalStore.decoder.decode(Database.self, from: data) {
                db = saved
            } else {
                db = seed ?? Database()
            }
        } else {
            url = nil
            db = seed ?? Database()
        }
    }

    func mutate(_ change: (inout Database) -> Void) {
        change(&db)
        save()
    }

    /// Delete account: everything goes.
    func wipe() {
        db = Database()
        save()
    }

    private func save() {
        guard let url, let data = try? LocalStore.encoder.encode(db) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e }()
    static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()

    // MARK: queries

    func guesses(in context: RoundContext) -> [GuessRecord] { db.guesses.filter { $0.context == context.key } }
    /// All daily + archive guesses (what the Me screen counts as "your flags").
    var allGuesses: [GuessRecord] { db.guesses }
    var onTimeResults: [DayResult] { db.dayResults.values.filter(\.onTime).sorted { $0.day < $1.day } }
}
