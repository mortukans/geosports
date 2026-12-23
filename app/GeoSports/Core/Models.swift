//  Models.swift — content and game value types shared by the local store, the game API and the views.

import Foundation
import CoreLocation

// MARK: - Content (bundled content.json; moves to Supabase `places`, `days`, `specials`, `packs` later)

struct Place: Codable, Identifiable, Hashable {
    let id: String
    let sport: String
    let clue: String
    let answer: String
    let place: String
    let venue: String
    let year: String
    let lat: Double
    let lon: Double
    let radiusKm: Double
    let storyTitle: String
    let story: String
    let sourceName: String
    let sourceURL: String
    let difficulty: Int

    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }

    enum CodingKeys: String, CodingKey { case id, sport, clue, answer, place, venue, year, lat, lon, radiusKm, storyTitle, story, sourceName, sourceURL, difficulty }

    init(id: String, sport: String, clue: String, answer: String, place: String, venue: String = "", year: String = "",
         lat: Double, lon: Double, radiusKm: Double = 10, storyTitle: String = "", story: String = "",
         sourceName: String = "", sourceURL: String = "", difficulty: Int = 3) {
        self.id = id; self.sport = sport; self.clue = clue; self.answer = answer; self.place = place; self.venue = venue; self.year = year
        self.lat = lat; self.lon = lon; self.radiusKm = radiusKm; self.storyTitle = storyTitle; self.story = story
        self.sourceName = sourceName; self.sourceURL = sourceURL; self.difficulty = difficulty
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        sport = try c.decode(String.self, forKey: .sport)
        clue = try c.decode(String.self, forKey: .clue)
        answer = try c.decode(String.self, forKey: .answer)
        place = try c.decodeIfPresent(String.self, forKey: .place) ?? ""
        venue = try c.decodeIfPresent(String.self, forKey: .venue) ?? ""
        year = try c.decodeIfPresent(String.self, forKey: .year) ?? ""
        lat = try c.decode(Double.self, forKey: .lat)
        lon = try c.decode(Double.self, forKey: .lon)
        radiusKm = try c.decodeIfPresent(Double.self, forKey: .radiusKm) ?? 10
        storyTitle = try c.decodeIfPresent(String.self, forKey: .storyTitle) ?? ""
        story = try c.decodeIfPresent(String.self, forKey: .story) ?? ""
        sourceName = try c.decodeIfPresent(String.self, forKey: .sourceName) ?? ""
        sourceURL = try c.decodeIfPresent(String.self, forKey: .sourceURL) ?? ""
        difficulty = try c.decodeIfPresent(Int.self, forKey: .difficulty) ?? 3
    }
}

struct SpecialDef: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let sport: String
    let dateLine: String
    let blurb: String
    let meta: String
    let style: String
    let poster: String
    let isNew: Bool
    let teasers: [String]
    let placeIds: [String]
    /// "christmas" for seasonal bundles: their own row on Today while in season, then the normal shelf.
    let season: String?

    enum CodingKeys: String, CodingKey { case id, title, sport, dateLine, blurb, meta, style, poster, isNew, teasers, placeIds, season }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        sport = try c.decodeIfPresent(String.self, forKey: .sport) ?? ""
        dateLine = try c.decodeIfPresent(String.self, forKey: .dateLine) ?? ""
        blurb = try c.decodeIfPresent(String.self, forKey: .blurb) ?? ""
        meta = try c.decodeIfPresent(String.self, forKey: .meta) ?? ""
        style = try c.decodeIfPresent(String.self, forKey: .style) ?? "ink"
        poster = try c.decodeIfPresent(String.self, forKey: .poster) ?? ""
        season = try c.decodeIfPresent(String.self, forKey: .season)
        isNew = try c.decodeIfPresent(Bool.self, forKey: .isNew) ?? false
        teasers = try c.decodeIfPresent([String].self, forKey: .teasers) ?? []
        placeIds = try c.decode([String].self, forKey: .placeIds)
    }
}

extension SpecialDef {
    /// Christmas runs from 1 December to 6 January, in the player's own calendar, every year.
    static func isChristmas(_ day: String) -> Bool {
        let p = day.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 && (p[1] == 12 || (p[1] == 1 && p[2] <= 6))
    }
    func inSeason(on day: String) -> Bool { season == "christmas" && Self.isChristmas(day) }
    /// A seasonal bundle stops being "new" once its season is over.
    func showsNew(on day: String) -> Bool { isNew && (season == nil || inSeason(on: day)) }
}

struct PackDef: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let sub: String
    let isSample: Bool
    let placeIds: [String]

    enum CodingKeys: String, CodingKey { case id, title, sub, isSample, placeIds }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        sub = try c.decodeIfPresent(String.self, forKey: .sub) ?? ""
        isSample = try c.decodeIfPresent(Bool.self, forKey: .isSample) ?? false
        placeIds = try c.decode([String].self, forKey: .placeIds)
    }
}

struct ContentFile: Codable {
    let places: [Place]
    let days: [[String]]
    let specials: [SpecialDef]
    let packs: [PackDef]
}

/// The bundled question bank.
final class GameContent {
    let places: [String: Place]
    let days: [[String]]
    let specials: [SpecialDef]
    let packs: [PackDef]

    init(file: ContentFile) {
        places = Dictionary(file.places.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        days = file.days; specials = file.specials; packs = file.packs
    }

    static func load(from bundle: Bundle = .main) -> GameContent {
        guard let url = bundle.url(forResource: "content", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(ContentFile.self, from: data) else {
            return GameContent(file: ContentFile(places: [], days: [], specials: [], packs: []))
        }
        return GameContent(file: file)
    }

    /// The five places of a Matchday. Matchday numbers start at 1; the schedule repeats when it runs out.
    func dayPlaces(number: Int) -> [Place] {
        guard !days.isEmpty else { return [] }
        let index = ((number - 1) % days.count + days.count) % days.count
        return days[index].compactMap { places[$0] }
    }
    func places(_ ids: [String]) -> [Place] { ids.compactMap { places[$0] } }
    func special(_ id: String) -> SpecialDef? { specials.first { $0.id == id } }
    func pack(_ id: String) -> PackDef? { packs.first { $0.id == id } }
    /// Every place that appears in a daily Matchday (the pool for random rounds).
    var dailyPool: [Place] { Array(Set(days.flatMap { $0 })).sorted().compactMap { places[$0] } }
}

// MARK: - Round types

struct Clue: Identifiable, Codable, Hashable {
    let id: String            // place id
    let index: Int
    let sport: String
    let text: String
    /// Where the map opens: a longitude within ±30° of the answer (a small hint where to look, never the spot).
    /// The server will send the same field; nil = open on the whole world.
    var hintLon: Double? = nil
}

struct Coordinate: Codable, Hashable {
    let lat: Double
    let lon: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    init(lat: Double, lon: Double) { self.lat = lat; self.lon = lon }
    init(_ c: CLLocationCoordinate2D) { lat = c.latitude; lon = c.longitude }
}

struct GuessResult: Codable, Hashable, Identifiable {
    var id: String { placeID }
    let placeID: String
    let sport: String
    let guess: Coordinate
    let shownKm: Int          // already minus the radius
    let score: Int
    let answer: Coordinate
    let answerName: String    // "Montevideo"
    let place: String         // "Uruguay"
    let venue: String         // "Estadio Centenario, Montevideo"
    let year: String
    let storyTitle: String
    let story: String
    let sourceName: String
    let sourceURL: String
    var tier: ScoreTier { ScoreTier(score: score) }
}

/// What a round is played for. Only `.daily` counts for the run and the tables.
enum RoundContext: Hashable, Identifiable {
    case daily(String)        // day key "2026-12-10"
    case archive(String)      // a past day, played late
    case special(String)      // special id
    case pack(String)         // pack id
    case random(String)       // stored random round id

    var id: String { key }
    var key: String {
        switch self {
        case .daily(let d): "daily:\(d)"
        case .archive(let d): "archive:\(d)"
        case .special(let s): "special:\(s)"
        case .pack(let p): "pack:\(p)"
        case .random(let r): "random:\(r)"
        }
    }
    var isDaily: Bool { if case .daily = self { return true }; return false }
    var isSpecial: Bool { if case .special = self { return true }; return false }
}

struct RoundData {
    var title: String                 // "Matchday 214", "World Cup 2026"
    var clues: [Clue]
    var results: [GuessResult?]       // same count as clues
}

enum GameError: Error { case notFound, alreadyGuessed, offline }

/// The seam between the app and the backend. Today: `LocalGameAPI` (in-app database). Later: Supabase RPCs
/// `get_day` / `get_special` / `get_pack` and `submit_guess` (docs/04-tech-plan.md §5).
@MainActor
protocol GameAPI: AnyObject {
    func getRound(_ context: RoundContext) async throws -> RoundData
    func submitGuess(context: RoundContext, clueID: String, at: Coordinate) async throws -> GuessResult
}
