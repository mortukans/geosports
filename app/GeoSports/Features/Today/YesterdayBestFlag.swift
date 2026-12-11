//  YesterdayBestFlag.swift — the top of Today (board 02, option E on the designer's "Today options" board).
//
//  A small floating globe turned so the best flag faces you, the flag planted on it, and beside it:
//  YESTERDAY'S BEST FLAG · place · tier chip · km off · "Matchday 213 ›". Tap → that Matchday's Full time.
//  States: yesterday's best · today's best (after playing today) · no flag yesterday · a new player.
//  Motion (docs/03 "Today"): globe scales in from 0.6 / −25° (spring, 0.1 s), floats ±6 pt (5 s) with a breathing
//  shadow, a dashed orbit ring turns once per 40 s with a lime dot, the flag drops at 0.8 s (light haptic) with a
//  lime ripple every 2.4 s, the text rises at 0.35 s, the tier chip wipes in at 1.1 s. Reduce Motion: all static.

import SwiftUI
import CoreLocation

struct BestFlag: Equatable {
    let place: String               // "Monaco"
    let coordinate: CLLocationCoordinate2D
    let score: Int
    let kmOff: Int
    let matchday: Int
    let day: String
    static func == (a: Self, b: Self) -> Bool { a.place == b.place && a.score == b.score && a.day == b.day }
}

extension AppState {
    /// The best flag (highest score; ties → fewer km) of today's game once it is finished, otherwise of yesterday's.
    var bestFlag: (flag: BestFlag?, isToday: Bool, isNew: Bool) {
        func best(on day: String) -> BestFlag? {
            let records = store.db.guesses.filter { $0.context == "daily:\(day)" || $0.context == "archive:\(day)" }
            guard let top = records.max(by: { ($0.score, -$0.km) < ($1.score, -$1.km) }) else { return nil }
            let name = content.places[top.placeID]?.answer ?? ""
            return BestFlag(place: name, coordinate: CLLocationCoordinate2D(latitude: top.lat, longitude: top.lon),
                            score: top.score, kmOff: top.km, matchday: DayClock.number(for: day), day: day)
        }
        if todayResult != nil, let t = best(on: today) { return (t, true, false) }
        return (best(on: yesterday), false, store.db.guesses.isEmpty)
    }
}

struct YesterdayBestFlag: View {
    let best: BestFlag?
    var isToday = false
    var isNew = false
    var open: () -> Void
    @State private var shown = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                FloatingGlobe(focus: best?.coordinate ?? Self.homeRegion, flag: best != nil, shown: shown)
                VStack(alignment: .leading, spacing: 0) {
                    GSLabel(L(best == nil ? "today.best.none.kicker" : isToday ? "today.best.today" : "today.best.kicker"))
                    Text(verbatim: (best?.place ?? L(isNew ? "today.best.none.title" : "today.best.none.kicker")).uppercased())
                        .font(GS.Font.display(38)).foregroundStyle(GS.Palette.ink)
                        .lineLimit(2).minimumScaleFactor(0.6).padding(.top, 8)
                    if let best {
                        let tier = ScoreTier(score: best.score)
                        Text(verbatim: "\(tier.name.uppercased()) · \(best.score)")
                            .font(GS.Font.display(16)).tracking(1).foregroundStyle(tier.text)
                            .padding(.leading, 9).padding(.trailing, 14).frame(height: 24)
                            .background(tier.fill).clipShape(TierBanner.SlantedRight())
                            .wipeIn(1.1, duration: 0.45)
                            .padding(.top, 10)
                        Text(verbatim: best.kmOff == 0 ? L("today.best.spotOn") : L("today.best.km", best.kmOff.grouped))
                            .font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).padding(.top, 10)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 5) {
                            Text(verbatim: L("today.best.matchday", best.matchday))
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                        }
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(GS.Palette.turf).padding(.top, 10)
                    } else {
                        Text("today.best.none.body").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).padding(.top, 10)
                    }
                }
                .riseIn(0.35)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .disabled(best == nil)
        .onAppear { shown = true }
        .accessibilityElement(children: .combine)
        .accessibilityHint(best == nil ? Text(verbatim: "") : Text("today.best.a11y.hint"))
        .accessibilityIdentifier("today.bestFlag")
    }

    /// No flag to show: the globe faces the player's part of the world (from the time zone).
    static var homeRegion: CLLocationCoordinate2D {
        let hours = Double(TimeZone.current.secondsFromGMT()) / 3600
        return CLLocationCoordinate2D(latitude: 42, longitude: max(-170, min(170, hours * 15)))
    }
}

/// A small orthographic globe from globe-110m.json (lon/lat), in the chosen map style, turned to `focus`.
/// Laid out on a fixed 176 × 200 stage with explicit offsets (no GeometryReader), so every piece lands exactly.
struct FloatingGlobe: View {
    let focus: CLLocationCoordinate2D
    var flag = true
    var shown = true
    @State private var start = Date()
    @State private var planted = false
    @AppStorage("mapStyle") private var styleRaw = MapStyle.atlas.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduce

    static let size = CGSize(width: 176, height: 200)
    private let r: CGFloat = 78
    private var c: CGPoint { CGPoint(x: Self.size.width / 2, y: r + 12) }
    /// The flag sits a little up-left of centre so it reads as planted "on" the globe.
    private var proj: Ortho { Ortho(lon0: focus.longitude + 4, lat0: focus.latitude - 6, r: r, c: c) }

    var body: some View {
        let loops = MotionEnv.loops(reduce)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !loops)) { t in
            let e = t.date.timeIntervalSince(start)
            let lift = loops ? sin(e * 2 * .pi / 5) : 0             // −1…1
            ZStack(alignment: .topLeading) {
                // breathing shadow under the floating globe
                Ellipse().fill(RadialGradient(colors: [GS.Palette.ink.opacity(0.18), .clear], center: .center, startRadius: 0, endRadius: r * 0.75))
                    .frame(width: r * 1.45, height: 12)
                    .scaleEffect(1 - 0.07 * (lift + 1))
                    .offset(x: c.x - r * 0.725, y: c.y + r + 6)
                ZStack(alignment: .topLeading) {
                    // dashed orbit ring (one turn per 40 s) with a lime dot riding it
                    ZStack(alignment: .top) {
                        Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [4, 4])).foregroundStyle(GS.Palette.turf.opacity(0.28))
                        Circle().fill(GS.Palette.floodlight).overlay(Circle().stroke(GS.Palette.ink, lineWidth: 1.5)).frame(width: 9, height: 9).offset(y: -4)
                    }
                    .frame(width: r * 2 + 18, height: r * 2 + 18)
                    .rotationEffect(.degrees(loops ? (e / 40).truncatingRemainder(dividingBy: 1) * 360 : 20))
                    .offset(x: c.x - r - 9, y: c.y - r - 9)
                    GlobeBall(proj: proj, styleRaw: styleRaw).equatable()
                        .frame(width: Self.size.width, height: Self.size.height)
                        .scaleEffect(shown || reduce ? 1 : 0.6).rotationEffect(.degrees(shown || reduce ? 0 : -25)).opacity(shown || reduce ? 1 : 0)
                        .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.1), value: shown)
                    if flag, let pt = proj.point(focus.longitude, focus.latitude) {
                        if loops { RippleRings(color: GS.Palette.floodlight, size: 24).frame(width: 24, height: 24).offset(x: pt.x - 12, y: pt.y - 12) }
                        // FlagPin's foot is at (2, 46) in its 44 × 52 frame; scaled 0.78 from the bottom-left that is (1.6, 47.3)
                        FlagPin(plantID: planted ? 1 : 0, flutter: loops)
                            .scaleEffect(0.78, anchor: .bottomLeading)
                            .opacity(planted || reduce ? 1 : 0)
                            .offset(x: pt.x - 1.6, y: pt.y - 47.3)
                    }
                }
                .offset(y: -6 * lift)
            }
            .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .task {
            try? await Task.sleep(for: .milliseconds(reduce ? 0 : 800))
            planted = true
        }
        .accessibilityHidden(true)
    }
}

/// The ball itself (sea, countries, lakes, light from the top-left). Redrawn only when its inputs change.
private struct GlobeBall: View, Equatable {
    let proj: Ortho
    let styleRaw: String
    static func == (a: Self, b: Self) -> Bool { a.proj == b.proj && a.styleRaw == b.styleRaw }
    var body: some View {
        Canvas { ctx, _ in
            let style = (MapStyle(rawValue: styleRaw) ?? .atlas).palette
            let r = proj.r, c = proj.c
            let sphere = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
            ctx.fill(sphere, with: .color(style.sea))
            var all = Path()
            for country in SmallGlobeData.shared.countries {
                let p = proj.path(country.polygons)
                ctx.fill(p, with: .color(style.fills[country.colour % 6]))
                all.addPath(p)
            }
            if style.mow != nil {
                var m = ctx
                m.clip(to: all)
                m.translateBy(x: c.x, y: c.y); m.rotate(by: .degrees(-35))
                var stripes = Path(); var x = -r * 2
                while x < r * 2 { stripes.addRect(CGRect(x: x, y: -r * 2, width: 7, height: r * 4)); x += 14 }
                m.fill(stripes, with: .color(style.mow ?? .clear))
            }
            ctx.stroke(all, with: .color(style.border), lineWidth: 0.9)
            let lakes = proj.path(SmallGlobeData.shared.lakes)
            ctx.fill(lakes, with: .color(style.sea)); ctx.stroke(lakes, with: .color(style.coast), lineWidth: 0.6)
            ctx.fill(sphere, with: .radialGradient(Gradient(stops: [.init(color: .clear, location: 0),
                                                                    .init(color: GS.Palette.ink.opacity(0.06), location: 0.75),
                                                                    .init(color: GS.Palette.ink.opacity(0.22), location: 1)]),
                                                   center: CGPoint(x: c.x - r * 0.24, y: c.y - r * 0.36), startRadius: 0, endRadius: r * 1.5))
            ctx.stroke(sphere, with: .color(style.shadow), lineWidth: 1.5)
        }
    }
}

/// Orthographic projection with back-face culling (points on the far side are dropped; fine at this size).
struct Ortho: Equatable {
    let lon0: Double, lat0: Double, r: CGFloat, c: CGPoint
    func point(_ lon: Double, _ lat: Double) -> CGPoint? {
        let λ = (lon - lon0) * .pi / 180, φ = lat * .pi / 180, φ0 = lat0 * .pi / 180
        let cosc = sin(φ0) * sin(φ) + cos(φ0) * cos(φ) * cos(λ)
        guard cosc >= 0 else { return nil }
        let x = cos(φ) * sin(λ), y = cos(φ0) * sin(φ) - sin(φ0) * cos(φ) * cos(λ)
        return CGPoint(x: c.x + r * x, y: c.y - r * y)
    }
    func path(_ polygons: [[[CGPoint]]]) -> Path {
        var p = Path()
        for polygon in polygons {
            for ring in polygon {
                var started = false
                for v in ring {
                    guard let q = point(v.x, v.y) else { if started { p.closeSubpath(); started = false }; continue }
                    if started { p.addLine(to: q) } else { p.move(to: q); started = true }
                }
                if started { p.closeSubpath() }
            }
        }
        return p
    }
}

/// globe-110m.json: lon/lat countries (with their atlas colour) and lakes for the small Today globe.
final class SmallGlobeData {
    static let shared = SmallGlobeData()
    struct Country { let colour: Int; let polygons: [[[CGPoint]]] }      // CGPoint(x: lon, y: lat)
    let countries: [Country]
    let lakes: [[[CGPoint]]]
    private struct Raw: Decodable {
        struct C: Decodable { let c: Int; let p: [[[[Double]]]] }
        let countries: [C]; let lakes: [[[[[Double]]]]]?
    }
    private init() {
        guard let url = Bundle.main.url(forResource: "globe-110m", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(Raw.self, from: data) else { countries = []; lakes = []; return }
        let conv: ([[[Double]]]) -> [[CGPoint]] = { rings in rings.map { ring in ring.compactMap { $0.count >= 2 ? CGPoint(x: $0[0], y: $0[1]) : nil } } }
        countries = raw.countries.map { Country(colour: $0.c, polygons: $0.p.map(conv)) }
        lakes = (raw.lakes ?? []).flatMap { $0.map(conv) }
    }
}
