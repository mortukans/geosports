//  YesterdayBestFlag.swift — the top of Today (board 02, option E on the "Today options" board).
//
//  A small floating globe, turned so yesterday's best flag faces you, with the flag planted on it,
//  and next to it: YESTERDAY'S BEST FLAG · place · tier chip · km off · "Matchday 213 ›".
//  Tap anywhere → that day's reveal for that clue (archive view, read-only).
//
//  States
//    • normal         best flag of yesterday's Matchday (highest score; ties → closest km)
//    • missed / new   globe turned to the player's region, no flag; text: "YOUR FIRST FLAG GOES HERE" / "No flag yesterday.
//                     Today's five are waiting." Link: "How it works ›"
//    • after playing today   switches to TODAY'S BEST FLAG with today's best (same layout)
//
//  Motion (see docs/03): globe scales in from 0.6 / −25° (0.9 s), floats ±6 pt (5 s loop) with a soft shadow that breathes,
//  a dashed orbit ring turns once every 40 s with a small lime dot riding it, the flag drops at 0.8 s with a lime ripple
//  every 2.4 s, the tier chip wipes in at 1.1 s. Reduce Motion: everything static, flag already planted.

import SwiftUI
import CoreLocation

struct BestFlag: Hashable {
    let place: String             // "Monaco"
    let coordinate: CLLocationCoordinate2D
    let score: Int                // 991
    let kmOff: Int                // 9
    let matchday: Int             // 213
    static func == (a: Self, b: Self) -> Bool { a.place == b.place && a.score == b.score && a.matchday == b.matchday }
    func hash(into h: inout Hasher) { h.combine(place); h.combine(matchday) }
}

struct YesterdayBestFlag: View {
    let best: BestFlag?
    var open: () -> Void
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                ZStack {
                    Ellipse().fill(RadialGradient(colors: [GS.Palette.ink.opacity(0.18), .clear], center: .center, startRadius: 0, endRadius: 63))
                        .frame(width: 126, height: 12).offset(y: 92)
                    FloatingGlobe(focus: best?.coordinate ?? CLLocationCoordinate2D(latitude: 50, longitude: 15), flag: best != nil, shown: shown)
                        .frame(width: 176, height: 176)
                }
                .frame(width: 186, height: 200)

                VStack(alignment: .leading, spacing: 0) {
                    GSLabel(text: best == nil ? "today.best.none.kicker" : "today.best.kicker")
                    Text(verbatim: (best?.place ?? String(localized: "today.best.none.title")).uppercased())
                        .font(GS.Font.display(38)).lineLimit(2).minimumScaleFactor(0.7).padding(.top, 8)
                    if let best {
                        let tier = ScoreTier(score: best.score)
                        HStack(spacing: 0) { Text(tier.title); Text(verbatim: " · \(best.score)") }.textCase(.uppercase)
                            .font(GS.Font.display(16)).tracking(1).padding(.leading, 9).padding(.trailing, 11).frame(height: 24)
                            .background(tier.fill).clipShape(LowerThirdShape(slant: 7))
                            .mask(alignment: .leading) { Rectangle().scaleEffect(x: shown ? 1 : 0, anchor: .leading) }
                            .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45).delay(1.1), value: shown)
                            .padding(.top, 10)
                        Text("today.best.km \(best.kmOff)").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).padding(.top, 10)
                        Label { Text("today.best.matchday \(best.matchday)") } icon: { Image(systemName: "chevron.right") }
                            .labelStyle(TrailingIcon()).font(.system(size: 13, weight: .semibold)).foregroundStyle(GS.Palette.turf).padding(.top, 10)
                    } else {
                        Text("today.best.none.body").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).padding(.top, 10)
                    }
                }
                .rise(shown, delay: 0.35)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .onAppear { shown = true }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("today.best.a11y.hint"))
    }
}

struct TrailingIcon: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 5) { configuration.title; configuration.icon.font(.system(size: 10, weight: .bold)) } }
}

/// Orthographic globe drawn from map/globe-110m.json (lon/lat), atlas tints, turned to `focus`, with the flag planted there.
struct FloatingGlobe: View {
    let focus: CLLocationCoordinate2D
    var flag = true
    var shown = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("mapStyle") private var styleRaw = MapStyle.atlas.rawValue
    private let data = GlobeData.shared

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { t in
            let time = t.date.timeIntervalSinceReferenceDate
            let float = reduceMotion ? 0 : sin(time * 2 * .pi / 5) * 6
            GeometryReader { geo in
                let r = min(geo.size.width, geo.size.height) / 2
                let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
                // the flag sits a little up-left of centre so it reads as "on" the globe, like the canvas
                let lon0 = focus.longitude + 4, lat0 = focus.latitude - 6
                ZStack {
                    Circle().strokeBorder(style: .init(lineWidth: 1.5, dash: [4, 4])).foregroundStyle(GS.Palette.turf.opacity(0.28))
                        .frame(width: r * 2 + 18, height: r * 2 + 18)
                        .rotationEffect(.degrees(reduceMotion ? 0 : (time / 40).truncatingRemainder(dividingBy: 1) * 360))
                    Canvas { ctx, size in
                        let style = (MapStyle(rawValue: styleRaw) ?? .atlas).palette
                        let proj = Ortho(lon0: lon0, lat0: lat0, r: r, c: c)
                        let sphere = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
                        ctx.fill(sphere, with: .color(style.sea))
                        for country in data.countries {
                            let p = proj.path(country.polygons)
                            ctx.fill(p, with: .color(style.fills[country.colour]))
                            ctx.stroke(p, with: .color(style.border), lineWidth: 1)
                        }
                        let lakes = proj.path(data.lakes)
                        ctx.fill(lakes, with: .color(style.sea)); ctx.stroke(lakes, with: .color(style.coast), lineWidth: 0.6)
                        // light from the top-left
                        ctx.fill(sphere, with: .radialGradient(Gradient(stops: [.init(color: .clear, location: 0), .init(color: GS.Palette.ink.opacity(0.06), location: 0.75), .init(color: GS.Palette.ink.opacity(0.22), location: 1)]),
                                                                center: CGPoint(x: c.x - r * 0.24, y: c.y - r * 0.36), startRadius: 0, endRadius: r * 1.5))
                        ctx.stroke(sphere, with: .color(style.shadow), lineWidth: 1.5)
                    }
                    .scaleEffect(shown ? 1 : 0.6).rotationEffect(.degrees(shown ? 0 : -25)).opacity(shown ? 1 : 0)
                    .animation(.spring(response: 0.8, dampingFraction: 0.7).delay(0.1), value: shown)
                    if flag, let pt = Ortho(lon0: lon0, lat0: lat0, r: r, c: c).point(focus.longitude, focus.latitude) {
                        RippleRings(color: GS.Palette.floodlight, size: 26).position(pt)
                        FlagPin(plantID: shown ? 1 : 0).scaleEffect(0.8).position(x: pt.x + 14, y: pt.y - 18)
                    }
                }
            }
            .offset(y: -float)
        }
        .accessibilityHidden(true)
    }
}

/// Orthographic projection with back-face culling (points on the far side are dropped; good enough at this size).
struct Ortho {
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
        for polygon in polygons { for ring in polygon {
            var started = false
            for v in ring {
                guard let q = point(v.x, v.y) else { if started { p.closeSubpath(); started = false }; continue }
                if started { p.addLine(to: q) } else { p.move(to: q); started = true }
            }
            if started { p.closeSubpath() }
        } }
        return p
    }
}

final class GlobeData {
    static let shared = GlobeData()
    struct Country { let colour: Int; let polygons: [[[CGPoint]]] }   // CGPoint(x: lon, y: lat)
    let countries: [Country]; let lakes: [[[CGPoint]]]
    private struct Raw: Decodable { struct C: Decodable { let c: Int; let p: [[[[Double]]]] }; let countries: [C]; let lakes: [[[[[Double]]]]] }
    private init() {
        let url = Bundle.main.url(forResource: "globe-110m", withExtension: "json")!
        let raw = try! JSONDecoder().decode(Raw.self, from: Data(contentsOf: url))
        let conv: ([[[Double]]]) -> [[CGPoint]] = { $0.map { $0.map { CGPoint(x: $0[0], y: $0[1]) } } }
        countries = raw.countries.map { Country(colour: $0.c, polygons: $0.p.map(conv)) }
        lakes = raw.lakes.flatMap { $0.map(conv) }
    }
}

/// Lower-third chip shape with a slanted right edge (same as TierBanner).
struct LowerThirdShape: Shape {
    var slant: CGFloat
    func path(in r: CGRect) -> Path { Path { p in p.move(to: r.origin); p.addLine(to: .init(x: r.maxX, y: r.minY)); p.addLine(to: .init(x: r.maxX - slant, y: r.maxY)); p.addLine(to: .init(x: r.minX, y: r.maxY)); p.closeSubpath() } }
}
