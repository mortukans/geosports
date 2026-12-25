//  RoundScreen.swift — boards 03 · 03a · 04 · 05 · 06 and 17. One clue at a time on the atlas map.

import SwiftUI
import CoreLocation

struct RoundScreen: View {
    let context: RoundContext
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var model: RoundModel
    @State private var confirmLeave = false
    /// Markers of the reveal appear once the camera has landed.
    @State private var revealShown = false
    @State private var revealShownOnce = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bottom edge of the clue card on screen (measured), so the map can start right under it.
    @State private var cardBottom: CGFloat = 0
    /// Bottom safe area of the play screen (grows by the ad bay's height for free players).
    @State private var bottomInset: CGFloat = 34
    /// Bumped when a lock-in fails: the button shakes.
    @State private var failTick = 0

    init(context: RoundContext, api: GameAPI) {
        self.context = context
        _model = State(initialValue: RoundModel(context: context, api: api))
    }

    var body: some View {
        ZStack {
            switch model.phase {
            case .loading:
                GS.Palette.chalk.ignoresSafeArea()
                DotLoader()
            case .failed:
                GS.Palette.chalk.ignoresSafeArea()
                VStack(spacing: 14) {
                    StateCard(title: "state.offline.title", message: "error.load", action: "common.tryAgain") { Task { await model.load() } }
                    Button("common.close") { dismiss() }.font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf)
                }
                .padding(20)
            case .fullTime:
                FullTimeView(model: model) { dismiss() }
                    .transition(.opacity)
            default:
                play
            }
        }
        .animation(.easeInOut(duration: 0.3), value: model.phase == .fullTime)
        .task { await model.load() }
        .onChange(of: model.sendFailed) { _, failed in if failed { failTick += 1 } }
        .sensoryFeedback(.selection, trigger: model.current) { _, _ in Haptics.enabled }
        .onAppear { app.feedback.level = 1; app.feedback.currentScreen = "round" }
        .onDisappear { app.feedback.level = 0 }
        .feedbackHost(app.feedback, level: 1)
        .alert(Text(verbatim: L("round.leave.title", model.title)), isPresented: $confirmLeave) {
            Button("round.leave.confirm", role: .destructive) { dismiss() }
            Button("common.cancel", role: .cancel) { }
        } message: { Text("round.leave.body") }
    }

    // MARK: the playing screen

    private var play: some View {
        GeometryReader { geo in
            let size = CGSize(width: geo.size.width, height: geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom)
            let top = geo.safeAreaInsets.top
            let interactive = model.phase == .aiming || model.phase == .planted
            ZStack(alignment: .top) {
                AtlasMap(model: model.map, interactive: interactive, showLabels: true,
                         reserved: reserved(size: size, top: top),
                         onTap: { c in model.plant(at: Coordinate(c)) }) { cam, mapSize in
                    markers(cam: cam, size: mapSize)
                }
                .ignoresSafeArea()
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: mapLabel))
                .accessibilityAction(named: Text("a11y.plantCentre")) {
                    if let c = model.map.camera.coordinate(at: CGPoint(x: size.width / 2, y: size.height / 2), in: size) { model.plant(at: Coordinate(c)) }
                }
                .accessibilityIdentifier("round.map")

                VStack(spacing: 12) {
                    topBar
                    if let clue = model.clue, model.phase != .story { clueCard(clue).transition(.move(edge: .top).combined(with: .opacity)) }
                    Spacer(minLength: 0)
                    bottom
                }
                .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 8)

                if model.phase == .story, let r = model.result {
                    StoryView(result: r, index: model.current, count: model.clues.count, isLast: model.isLast,
                              report: { app.feedback.open(.bug, area: "reveal") }, next: { advance() })
                        .transition(.move(edge: .bottom))
                        .zIndex(2)
                }
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: model.phase)
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: model.current)
            .onChange(of: model.cameraTick, initial: true) { _, _ in fly(size: size) }
            .onChange(of: cardBottom) { _, _ in if !revealShownOnce && model.phase == .aiming { fly(size: size) } }   // card measured after the first frame
            .onChange(of: geo.safeAreaInsets.bottom, initial: true) { _, b in bottomInset = b }
        }
        // free players: one AdMob banner under the controls while aiming and planted (Ads/Ads.swift)
        .roundBanner(isClue: model.phase == .aiming || model.phase == .planted)
    }

    private func fly(size: CGSize) {
        switch model.camera {
        case .world:
            revealShown = false
            // the map's top edge just under the clue card, its bottom just above the hint
            let top = (cardBottom > 0 ? cardBottom : 54 + 200) + 8, bottom = size.height - bottomInset - 70
            let world = MapCamera.wholeWorld(size: size, top: top, bottom: bottom)
            model.map.minScale = world.scale
            guard let lon = model.clue?.hintLon else { model.map.fly(to: world, duration: 0); break }
            let region = MapCamera.clueRegion(lon: lon, size: size, top: top, bottom: bottom)
            // every clue opens straight on its region: the first one in place, later ones fly in from the reveal
            model.map.fly(to: region, duration: revealShownOnce && !reduceMotion ? 1.1 : 0)
        case .fit(let a, let b):
            revealShown = false
            // between the clue card (with room for the flag's pole above) and the result sheet
            var top: CGFloat = 54 + 200 + 52, bottom = size.height - 412
            if bottom < top + 140 {          // small iPhones: use the real gap, or flag and answer end up under the sheet
                top = (cardBottom > 0 ? cardBottom : 224) + 50
                bottom = max(top + 40, size.height - bottomInset - 300)
            }
            let rect = CGRect(x: 50, y: top, width: size.width - 100, height: bottom - top)
            var target = MapCamera.fit(a.coordinate, b.coordinate, in: rect, viewSize: size, wraps: true)
            target.scale = max(target.scale, model.map.minScale)
            model.map.fly(to: target)
            revealShownOnce = true
            Task {
                try? await Task.sleep(for: .milliseconds(1150))
                revealShown = true
            }
        }
    }

    private func advance() {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { model.next() }
    }

    private var mapLabel: String {
        if let f = model.flag {
            let unit = EqualEarth.project(f.coordinate)
            let country = AtlasData.shared.country(at: unit)
            let city = AtlasLabels.nearestCity(to: unit, data: AtlasData.shared.labels)
            let near = [country, city].compactMap { $0 }.joined(separator: ", ")
            return L("a11y.map") + " " + L("a11y.flagNear", near)
        }
        return L("a11y.map")
    }

    /// Screen rects the map labels must avoid.
    private func reserved(size: CGSize, top: CGFloat) -> [CGRect] {
        var r = [CGRect(x: 0, y: 0, width: size.width, height: top + 190)]
        switch model.phase {
        case .revealed: r.append(CGRect(x: 0, y: size.height - 400, width: size.width, height: 400))
        case .planted, .submitting: r.append(CGRect(x: 0, y: size.height - 170, width: size.width, height: 170))
        default: r.append(CGRect(x: 0, y: size.height - 110, width: size.width, height: 110))
        }
        let cam = model.map.camera
        if let f = model.flag {
            let p = cam.point(for: f.coordinate, in: size)
            r.append(CGRect(x: p.x - 8, y: p.y - 52, width: 46, height: 60))
        }
        if revealShown, let a = model.result?.answer {
            let p = cam.point(for: a.coordinate, in: size)
            r.append(CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32))
        }
        return r
    }

    // MARK: markers

    @ViewBuilder
    private func markers(cam: MapCamera, size: CGSize) -> some View {
        let showAnswer = revealShown && (model.phase == .revealed || model.phase == .story)
        if showAnswer, let r = model.result {
            let line = Self.chalkPoints(from: r.guess.coordinate, to: r.answer.coordinate, cam: cam, size: size)
            ChalkLine(points: line)
            let a = cam.point(for: r.answer.coordinate, in: size)
            AnswerSpot().position(a)
            if r.shownKm > 0, line.count > 2 {
                let mid = line[line.count / 2]
                Text(verbatim: L("round.kmTag", r.shownKm.grouped)).font(GS.Font.data.weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 8))
                    .position(x: mid.x, y: mid.y - 16)
                    .wipeIn(0.5, duration: 0.35)
            }
        }
        if showAnswer, let r = model.result, r.score == 1000 {
            let p = cam.point(for: r.guess.coordinate, in: size)
            ForEach(0..<3, id: \.self) { i in
                RingPulse(size: 26, color: GS.Palette.floodlight, delay: 0.3 + Double(i) * 0.25, scale: 3.4).position(p)
            }
        }
        if let f = model.flag ?? model.result?.guess {
            let p = cam.point(for: f.coordinate, in: size)
            FlagPin(plantID: model.plantID, flutter: !LaunchConfig.isUITest)
                .position(x: p.x + 20, y: p.y - 20)
                .allowsHitTesting(false)
        }
    }

    // MARK: chrome

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                if model.finished.isEmpty && model.flag == nil { dismiss() } else { confirmLeave = true }
            } label: {
                Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundStyle(GS.Palette.ink)
                    .frame(width: 44, height: 44).background(.white, in: Circle())
            }
            .accessibilityLabel(Text("common.close"))
            .accessibilityIdentifier("round.close")
            HStack(spacing: 5) {
                ForEach(0..<max(1, model.clues.count), id: \.self) { i in
                    let done = model.results.indices.contains(i) && model.results[i] != nil
                    Capsule().fill(done ? GS.Palette.pitch : i == model.current ? GS.Palette.ink : GS.Palette.ink.opacity(0.18)).frame(height: 5)
                }
            }
            .accessibilityHidden(true)
            Text(verbatim: "\(model.current + 1)/\(model.clues.count)").font(GS.Font.data.weight(.bold)).foregroundStyle(GS.Palette.ink)
        }
    }

    private func clueCard(_ clue: Clue) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GSLabel(L("round.clueLabel", clue.index + 1, model.clues.count, clue.sport))
            Text(verbatim: clue.text).font(GS.Font.clue).foregroundStyle(GS.Palette.ink).fixedSize(horizontal: false, vertical: true)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.card))
        .gsFloat()
        .accessibilityElement(children: .combine)
        .accessibilitySortPriority(10)
        .accessibilityIdentifier("round.clue")
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { cardBottom = $0 }
        .id(clue.id)
    }

    @ViewBuilder
    private var bottom: some View {
        switch model.phase {
        case .aiming:
            HStack(spacing: 10) {
                Image(systemName: "flag.fill").foregroundStyle(GS.Palette.floodlight)
                Text("round.hint").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
            }
            .padding(.horizontal, 22).frame(height: 52)
            .background(GS.Palette.ink.opacity(0.92), in: Capsule())
            .padding(.bottom, 10)
            .transition(.opacity)
        case .planted, .submitting:
            VStack(spacing: 12) {
                HStack {
                    if let f = model.flag { Text(verbatim: Self.coords(f)).font(GS.Font.data.weight(.bold)).foregroundStyle(GS.Palette.ink) }
                    Spacer()
                    Text(verbatim: L(model.sendFailed ? "state.flagFailed.title" : "round.moveIt")).font(.system(size: 13)).foregroundStyle(model.sendFailed ? GS.Palette.danger : GS.Palette.mute)
                }
                Button { Task { await model.lockIn() } } label: {
                    if model.phase == .submitting { DotLoader(color: .white).frame(height: 24) }
                    else { Text(verbatim: L(model.sendFailed ? "round.tryAgain" : "round.lockIn")) }
                }
                .buttonStyle(GSButtonStyle())
                .disabled(model.phase == .submitting)
                .keyframeAnimator(initialValue: CGFloat(0), trigger: failTick) { v, x in v.offset(x: x) } keyframes: { _ in
                    KeyframeTrack {
                        LinearKeyframe(-6, duration: 0.05); LinearKeyframe(6, duration: 0.05); LinearKeyframe(-6, duration: 0.05)
                        LinearKeyframe(6, duration: 0.05); LinearKeyframe(-6, duration: 0.05); LinearKeyframe(0, duration: 0.05)
                    }
                }
                .sensoryFeedback(.error, trigger: failTick) { _, _ in Haptics.enabled }
                .accessibilityIdentifier("round.lockIn")
                .sensoryFeedback(.impact(weight: .medium), trigger: model.phase == .submitting) { _, new in new && Haptics.enabled }
            }
            .padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 28))
            .gsFloat()
            .transition(.move(edge: .bottom).combined(with: .opacity))
        case .revealed:
            if let r = model.result {
                RevealSheet(result: r, quip: Quips.line(for: r), isLast: model.isLast,
                            readStory: { withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) { model.readStory() } },
                            next: { advance() })
                    .padding(.horizontal, -16).padding(.bottom, -8)
                    .transition(.move(edge: .bottom))
            }
        default:
            EmptyView()
        }
    }

    /// The great circle as screen points that never jump a lap: each point is unwrapped next to the one before,
    /// then the whole line is moved to the lap nearest the camera.
    static func chalkPoints(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, cam: MapCamera, size: CGSize) -> [CGPoint] {
        var units = GreatCircle.points(from: a, to: b).map { EqualEarth.project($0) }
        for i in units.indices.dropFirst() { units[i].x = MapCamera.nearestCopy(units[i].x, to: units[i - 1].x) }
        let shift = MapCamera.nearestCopy(units[units.count / 2].x, to: cam.center.x) - units[units.count / 2].x
        var flat = cam
        flat.wraps = false
        return units.map { flat.point(unit: CGPoint(x: $0.x + shift, y: $0.y), in: size) }
    }

    static func coords(_ c: Coordinate) -> String {
        String(format: "%.2f°%@ %.2f°%@", abs(c.lat), c.lat >= 0 ? "N" : "S", abs(c.lon), c.lon >= 0 ? "E" : "W")
    }
}

/// Board 05: the result sheet. Tier lower-third, scoreboard, the answer, a quip, READ THE STORY.
struct RevealSheet: View {
    let result: GuessResult
    let quip: String
    var isLast = false
    var readStory: () -> Void
    var next: () -> Void
    @State private var heavy = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TierBanner(tier: result.tier, data: result.shownKm == 0 ? L("round.spotOn") : L("round.kmOff", result.shownKm.grouped))
                .padding(.leading, -2)
            HStack(alignment: .bottom) {
                Scoreboard(target: result.score, tileSize: CGSize(width: 56, height: 80), startDelay: .milliseconds(350))
                    .overlay {
                        // TOP BINS: one floodlight sweep across the scoreboard as the last digit lands
                        if result.score >= 950 && !reduce {
                            Color.clear.shineOnce(delay: 1.3)
                        }
                    }
                    .background(alignment: .bottom) {
                        // A perfect 1,000: two beams cross behind the score
                        if result.score == 1000 && !reduce {
                            FloodlightSweep(duration: 1.2, delay: 0.9, from: 34, to: -10, endOpacity: 0, tint: GS.Palette.gold)
                                .frame(width: 260, height: 160).offset(y: -20)
                        }
                    }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 3) {
                    GSLabel(text: "round.answer", color: GS.Palette.mute)
                    Text(verbatim: result.answerName).font(.system(size: 19, weight: .bold)).foregroundStyle(GS.Palette.ink)
                        .multilineTextAlignment(.trailing).lineLimit(2).minimumScaleFactor(0.7)
                    Text(verbatim: result.place).font(.system(size: 15)).foregroundStyle(GS.Palette.mute).lineLimit(1).minimumScaleFactor(0.7)
                }
                .accessibilityElement(children: .combine)
            }
            Text(verbatim: quip).font(.system(size: 17, weight: .semibold)).foregroundStyle(GS.Palette.ink)
            // Two ways on: read the story, or go straight to the next clue (or Full time after the last one).
            HStack(spacing: 10) {
                Button(action: readStory) { Text("round.readStory") }
                    .buttonStyle(GSButtonStyle(fill: GS.Palette.ink, size: 21))
                    .accessibilityIdentifier("round.readStory")
                Button(action: next) { Text(verbatim: L(isLast ? "round.next.fullTime" : "round.next")) }
                    .buttonStyle(GSButtonStyle(size: 21))
                    .frame(maxWidth: 150)
                    .accessibilityIdentifier("round.next")
            }
        }
        .padding(.horizontal, 22).padding(.top, 26).padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: UnevenRoundedRectangle(topLeadingRadius: GS.Radius.sheet, topTrailingRadius: GS.Radius.sheet))
        .background(alignment: .bottom) { Color.white.frame(height: 80).offset(y: 80) }
        .gsFloat()
        .sensoryFeedback(.success, trigger: result.score) { _, new in new >= 950 && Haptics.enabled }
        .sensoryFeedback(.impact(weight: .heavy), trigger: heavy) { _, new in new && Haptics.enabled }
        .task(id: result.placeID) {
            heavy = false
            guard result.score == 1000 else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            heavy = true
        }
    }
}

/// One line under the score. Generic by tier (the server will send a place-specific one later).
enum Quips {
    static func line(for r: GuessResult) -> String {
        let keys: [String]
        if r.score == 1000 { keys = ["quip.perfect.1", "quip.perfect.2"] }
        else {
            switch r.tier {
            case .topBins: keys = ["quip.topBins.1", "quip.topBins.2"]
            case .onTarget: keys = ["quip.onTarget.1", "quip.onTarget.2", "quip.onTarget.3"]
            case .offThePost: keys = ["quip.offThePost.1", "quip.offThePost.2"]
            case .wide: keys = ["quip.wide.1", "quip.wide.2"]
            case .rowZ: keys = ["quip.rowZ.1", "quip.rowZ.2"]
            }
        }
        let pick = abs(r.placeID.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % keys.count
        return L(keys[pick])
    }
}

/// Board 06: the story. Always shown, 40–70 words, with its source.
struct StoryView: View {
    let result: GuessResult
    let index: Int
    let count: Int
    let isLast: Bool
    var report: (() -> Void)?
    var next: () -> Void
    var nextTitle: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: 56)
            VStack(alignment: .leading, spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(verbatim: result.storyTitle).font(.system(size: 32, weight: .bold)).foregroundStyle(GS.Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(verbatim: result.story).font(.system(size: 17.5)).lineSpacing(5).foregroundStyle(GS.Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .riseIn(0.12, distance: 6, duration: 0.3)
                        HStack {
                            if let url = URL(string: result.sourceURL), !result.sourceURL.isEmpty {
                                Button { openURL(url) } label: {
                                    HStack(spacing: 4) {
                                        Text(verbatim: L("round.source", result.sourceName))
                                        Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .bold))
                                    }
                                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(GS.Palette.turf)
                                }
                            } else if !result.sourceName.isEmpty {
                                Text(verbatim: L("round.source", result.sourceName)).font(.system(size: 15, weight: .semibold)).foregroundStyle(GS.Palette.mute)
                            }
                            Spacer()
                            if let report {
                                Button("round.reportQuestion", action: report).font(.system(size: 14)).tint(GS.Palette.mute)
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 22).padding(.top, 22).padding(.bottom, 16)
                }
                Button(action: next) { Text(verbatim: nextTitle ?? L(isLast ? "round.seeFullTime" : "round.nextClue")) }
                    .buttonStyle(GSButtonStyle())
                    .accessibilityIdentifier("story.next")
                    .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .background(.white)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: GS.Radius.sheet, topTrailingRadius: GS.Radius.sheet))
            .background(alignment: .bottom) { Color.white.frame(height: 120).offset(y: 60) }
            .gsFloat()
        }
    }

    private var header: some View {
        ZStack(alignment: .bottomTrailing) {
            // the year is an overlay: as a sibling it was taller than the header and pushed the text to its edges
            TurfStripes().overlay(alignment: .bottomTrailing) {
                if !result.year.isEmpty {
                    Text(verbatim: result.year).font(GS.Font.display(150)).foregroundStyle(GS.Palette.floodlight.opacity(0.28))
                        .lineLimit(1).fixedSize().offset(x: 14, y: 60)
                        .accessibilityHidden(true)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                GSLabel(L("story.label", result.sport), color: GS.Palette.floodlight)
                Text(verbatim: result.venue.isEmpty ? result.answerName : result.venue).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                Text(verbatim: "+ \(result.score.grouped) · \(result.tier.name.uppercased())").font(GS.Font.label).tracking(1.1)
                    .foregroundStyle(GS.Palette.ink).padding(.horizontal, 10).frame(height: 24)
                    .background(GS.Palette.floodlight, in: Capsule())
            }
            .padding(.horizontal, 22).padding(.top, 20).padding(.bottom, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 150)
        .clipped()
    }
}
