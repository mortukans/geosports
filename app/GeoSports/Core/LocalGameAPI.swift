//  LocalGameAPI.swift — the game rules running on the phone against the in-app database.
//  Same contract as the future Supabase RPCs: get the clues (never the answers), submit one guess per clue,
//  get the answer and the score back. Scoring lives here for now; on the server later.

import Foundation
import CoreLocation

@MainActor
final class LocalGameAPI: GameAPI {
    let content: GameContent
    let store: LocalStore
    /// A short pause so the "submitting" state is visible, as it will be with a network call.
    var latency: Duration = .milliseconds(250)
    /// Called after each locked flag (the online outbox sends it on).
    var onGuess: (() -> Void)?

    init(content: GameContent, store: LocalStore) { self.content = content; self.store = store }

    // MARK: lookups

    func places(for context: RoundContext) -> [Place] {
        switch context {
        case .daily(let day), .archive(let day): content.dayPlaces(number: DayClock.number(for: day))
        case .special(let id): content.places(content.special(id)?.placeIds ?? [])
        case .pack(let id): content.places(content.pack(id)?.placeIds ?? [])
        case .random(let id): content.places(store.db.randomRounds[id] ?? [])
        }
    }

    func title(for context: RoundContext) -> String {
        switch context {
        case .daily(let day), .archive(let day): L("round.title.matchday", DayClock.number(for: day))
        case .special(let id): content.special(id)?.title ?? ""
        case .pack(let id): content.pack(id)?.title ?? ""
        case .random: L("archive.random")
        }
    }

    /// Results so far, in clue order (nil = not guessed yet).
    func results(for context: RoundContext) -> [GuessResult?] {
        let saved = Dictionary(store.guesses(in: context).map { ($0.placeID, $0) }, uniquingKeysWith: { a, _ in a })
        return places(for: context).map { p in saved[p.id].map { Self.result(place: p, record: $0) } }
    }

    /// The answer's longitude moved by a fixed −30°…30° that depends only on the place, so the map opens on the
    /// right part of the world but the answer is not in the middle (and is the same every time for that clue).
    nonisolated static func hintLongitude(for p: Place) -> Double {
        var h: UInt64 = 1469598103934665603                       // FNV-1a over the id: stable across launches
        for b in p.id.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        let offset = Double(h % 6001) / 100 - 30                   // −30.00…30.00
        var lon = p.lon + offset
        if lon > 180 { lon -= 360 }
        if lon < -180 { lon += 360 }
        return lon
    }

    static func result(place p: Place, record g: GuessRecord) -> GuessResult {
        GuessResult(placeID: p.id, sport: p.sport, guess: Coordinate(lat: g.lat, lon: g.lon), shownKm: g.km, score: g.score,
                    answer: Coordinate(lat: p.lat, lon: p.lon), answerName: p.answer, place: p.place, venue: p.venue, year: p.year,
                    storyTitle: p.storyTitle, story: p.story, sourceName: p.sourceName, sourceURL: p.sourceURL)
    }

    /// Creates a random round of five places the player has not flagged yet (falls back to any five).
    func newRandomRound() -> RoundContext {
        let seen = Set(store.db.guesses.map(\.placeID))
        var pool = content.dailyPool.filter { !seen.contains($0.id) }
        if pool.count < 5 { pool = content.dailyPool }
        let ids = Array(pool.shuffled().prefix(5)).map(\.id)
        let id = UUID().uuidString
        store.mutate { $0.randomRounds[id] = ids }
        return .random(id)
    }

    // MARK: GameAPI

    func getRound(_ context: RoundContext) async throws -> RoundData {
        let list = places(for: context)
        guard !list.isEmpty else { throw GameError.notFound }
        let clues = list.enumerated().map { Clue(id: $1.id, index: $0, sport: $1.sport, text: $1.clue, hintLon: Self.hintLongitude(for: $1)) }
        return RoundData(title: title(for: context), clues: clues, results: results(for: context))
    }

    func submitGuess(context: RoundContext, clueID: String, at: Coordinate) async throws -> GuessResult {
        let list = places(for: context)
        guard let place = list.first(where: { $0.id == clueID }) else { throw GameError.notFound }
        if store.guesses(in: context).contains(where: { $0.placeID == clueID }) { throw GameError.alreadyGuessed }
        try? await Task.sleep(for: latency)

        let r = Scoring.result(guess: at.coordinate, answer: place.coordinate, radiusKm: place.radiusKm)
        let record = GuessRecord(context: context.key, placeID: place.id, sport: place.sport, lat: at.lat, lon: at.lon,
                                 km: r.shownKm, score: r.score, at: DayClock.now)
        store.mutate { $0.guesses.append(record) }
        finishIfComplete(context, places: list)
        onGuess?()
        return Self.result(place: place, record: record)
    }

    /// When the last flag of a round is locked: write the day result, move the run, award the stamp.
    private func finishIfComplete(_ context: RoundContext, places list: [Place]) {
        let done = store.guesses(in: context)
        guard done.count >= list.count else { return }
        let scores = list.map { p in done.first(where: { $0.placeID == p.id })?.score ?? 0 }
        let total = scores.reduce(0, +)
        switch context {
        case .daily(let day):
            let onTime = day == DayClock.today
            store.mutate { db in
                db.dayResults[day] = DayResult(day: day, number: DayClock.number(for: day), total: total, scores: scores,
                                               finishedAt: DayClock.now, onTime: onTime)
                if onTime { db.run.finish(day: day); db.dailyFinishes += 1 }
            }
        case .archive(let day):
            store.mutate { db in
                if db.dayResults[day] == nil {
                    db.dayResults[day] = DayResult(day: day, number: DayClock.number(for: day), total: total, scores: scores,
                                                   finishedAt: DayClock.now, onTime: false)
                }
            }
        case .special(let id):
            store.mutate { db in
                if db.stamps[id] == nil { db.stamps[id] = StampRecord(specialID: id, total: total, earnedAt: DayClock.now) }
            }
        case .pack, .random:
            break
        }
    }
}
