//  RoundModel.swift — the state machine behind artboards 03 → 07.
//  loading → aiming → planted → submitting → revealed → story → (next clue | fullTime)
//  The server scores. Scoring.result() is used only to sanity-check and to animate the count-up.

import SwiftUI
import Observation
import CoreLocation

struct Clue: Identifiable, Codable, Hashable {
    let id: UUID
    let index: Int            // 0...4
    let sport: String         // "Football"
    let text: String          // the clue line
}

struct GuessResult: Codable, Hashable {
    let distanceKm: Double    // already minus radius (shown km)
    let score: Int
    let answer: CLLocationCoordinate2DCodable
    let answerName: String    // "Estadio Centenario"
    let place: String         // "Montevideo, Uruguay"
    let storyTitle: String
    let story: String
    let sourceName: String
    let sourceURL: URL?
    var tier: ScoreTier { ScoreTier(score: score) }
}

struct CLLocationCoordinate2DCodable: Codable, Hashable {
    let lat: Double; let lon: Double
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
}

enum RoundContext: Hashable { case daily(Date), archive(Date), featured(UUID), random, special(UUID) }   // special = free event bundle, any clue count

@MainActor @Observable
final class RoundModel {
    enum Phase: Equatable { case loading, aiming, planted, submitting, revealed, story, fullTime, failed(String) }

    private(set) var phase: Phase = .loading
    private(set) var clues: [Clue] = []
    private(set) var current = 0
    private(set) var results: [GuessResult?] = Array(repeating: nil, count: 5)
    var flag: CLLocationCoordinate2DCodable?          // where the player planted
    var plantID = 0                                   // bump to replay the plant animation
    let map = MapModel()
    /// The view watches this and calls map.fly(to: MapCamera.world(...) / .fit(...)) with its geometry.
    enum CameraTarget: Equatable { case world, fit(CLLocationCoordinate2D, CLLocationCoordinate2D)
        static func == (l: Self, r: Self) -> Bool { switch (l, r) { case (.world, .world): true; case let (.fit(a, b), .fit(c, d)): a.latitude == c.latitude && a.longitude == c.longitude && b.latitude == d.latitude && b.longitude == d.longitude; default: false } } }
    private(set) var camera: CameraTarget = .world
    let context: RoundContext
    private let api: GameAPI

    init(context: RoundContext, api: GameAPI) { self.context = context; self.api = api }

    var clue: Clue? { clues.indices.contains(current) ? clues[current] : nil }
    var result: GuessResult? { results[current] }
    var total: Int { results.compactMap { $0?.score }.reduce(0, +) }
    var isLast: Bool { current == clues.count - 1 }

    func load() async {
        phase = .loading
        do {
            let day = try await api.getRound(context)
            clues = day.clues
            results = day.results + Array(repeating: nil, count: max(0, 5 - day.results.count))
            current = results.firstIndex(where: { $0 == nil }) ?? 4
            phase = results.allSatisfy({ $0 != nil }) ? .fullTime : .aiming
            if phase == .aiming { camera = .world }
        } catch { phase = .failed("error.load") }
    }

    /// Tap on the map. Re-planting is allowed until LOCK IT IN.
    func plant(at c: CLLocationCoordinate2DCodable) {
        guard phase == .aiming || phase == .planted else { return }
        flag = c; plantID += 1; phase = .planted
    }

    func lockIn() async {
        guard phase == .planted, let flag, let clue else { return }
        phase = .submitting
        do {
            let r = try await api.submitGuess(context: context, clueID: clue.id, at: flag)
            results[current] = r
            camera = .fit(flag.coordinate, r.answer.coordinate)   // 1.1 s camera move, then the chalk line draws
            phase = .revealed
        } catch {
            phase = .planted                          // the flag stays; button reads TRY AGAIN
        }
    }

    func readStory() { if phase == .revealed { phase = .story } }

    func next() {
        guard phase == .revealed || phase == .story else { return }
        if isLast { phase = .fullTime; return }
        current += 1; flag = nil; phase = .aiming
        camera = .world
    }
}

/// One function per RPC (docs/04-tech-plan.md §4).
protocol GameAPI {
    func getRound(_ context: RoundContext) async throws -> (clues: [Clue], results: [GuessResult])
    func submitGuess(context: RoundContext, clueID: UUID, at: CLLocationCoordinate2DCodable) async throws -> GuessResult
}
