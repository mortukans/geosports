//  RoundModel.swift — the state machine behind boards 03 → 07.
//  loading → aiming → planted → submitting → revealed → story → (next clue | fullTime)

import SwiftUI
import Observation
import CoreLocation

@MainActor @Observable
final class RoundModel {
    enum Phase: Equatable { case loading, aiming, planted, submitting, revealed, story, fullTime, failed }

    private(set) var phase: Phase = .loading
    private(set) var title = ""
    private(set) var clues: [Clue] = []
    private(set) var current = 0
    private(set) var results: [GuessResult?] = []
    /// Where the player planted on the current clue.
    private(set) var flag: Coordinate?
    /// Bumped on every plant to replay the plant animation.
    private(set) var plantID = 0
    /// True when the last lock-in failed: the flag stays planted and the button reads TRY AGAIN.
    private(set) var sendFailed = false

    enum CameraTarget: Equatable { case world, fit(Coordinate, Coordinate) }
    private(set) var camera: CameraTarget = .world
    /// Bumped whenever the camera target is set, so the view flies even to an equal target.
    private(set) var cameraTick = 0

    let map = MapModel()
    let context: RoundContext
    private let api: GameAPI

    init(context: RoundContext, api: GameAPI) { self.context = context; self.api = api }

    var clue: Clue? { clues.indices.contains(current) ? clues[current] : nil }
    var result: GuessResult? { results.indices.contains(current) ? results[current] : nil }
    var finished: [GuessResult] { results.compactMap { $0 } }
    var total: Int { finished.map(\.score).reduce(0, +) }
    var maxTotal: Int { clues.count * 1000 }
    var isLast: Bool { current >= clues.count - 1 }

    func load() async {
        phase = .loading
        do {
            let round = try await api.getRound(context)
            title = round.title
            clues = round.clues
            results = round.results
            if let next = results.firstIndex(where: { $0 == nil }) {
                current = next; flag = nil; phase = .aiming
                setCamera(.world)
            } else {
                current = max(0, clues.count - 1)
                phase = .fullTime
            }
        } catch {
            phase = .failed
        }
    }

    /// Tap on the map. Re-planting is allowed until LOCK IT IN.
    func plant(at c: Coordinate) {
        guard phase == .aiming || phase == .planted else { return }
        var c = c
        // store screenshots only: plant a believable near miss instead of where the test tapped
        if LaunchConfig.isUITest, LaunchConfig.value("-nearFlags") == "YES", let local = api as? LocalGameAPI,
           let clue, let p = local.content.places[clue.id] {
            let miss = [(0.05, 0.08), (0.35, -0.4), (-0.15, 0.2), (0.9, 1.1), (0.02, -0.03)][current % 5]
            c = Coordinate(lat: p.lat + miss.0, lon: p.lon + miss.1)
        }
        flag = c; plantID += 1; phase = .planted; sendFailed = false
    }

    func lockIn() async {
        guard phase == .planted, let flag, let clue else { return }
        phase = .submitting
        do {
            let r = try await api.submitGuess(context: context, clueID: clue.id, at: flag)
            results[current] = r
            sendFailed = false
            phase = .revealed
            setCamera(.fit(flag, r.answer))
        } catch {
            sendFailed = true
            phase = .planted                 // the flag stays; never scored locally on failure
        }
    }

    func readStory() { if phase == .revealed { phase = .story } }

    func next() {
        guard phase == .revealed || phase == .story else { return }
        if isLast { phase = .fullTime; return }
        current += 1; flag = nil; phase = .aiming
        setCamera(.world)
    }

    private func setCamera(_ target: CameraTarget) { camera = target; cameraTick += 1 }
}
