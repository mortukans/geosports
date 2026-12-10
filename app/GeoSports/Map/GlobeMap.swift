//  GlobeMap.swift — EXPERIMENT (branch experiment/globe). A 3D globe for the zoomed-out view of a round.
//
//  Same data and colours as the flat atlas (Natural Earth 110m, six tints, white borders, the quiet labels),
//  drawn in an orthographic projection that you spin with a finger. Pinch in past the hand-over zoom and the
//  globe gives way to the flat Equal Earth atlas centred on the same spot; pinch out of the atlas and the globe
//  comes back. Tap anywhere on the globe to plant the flag. Offline, no new dependency.

import SwiftUI
import CoreLocation

/// Country outlines in longitude/latitude (degrees), converted once from the atlas's Equal Earth units.
final class GlobeData {
    static let shared = GlobeData()
    struct Country { let colour: Int; let rings: [[SIMD2<Double>]] }
    let countries: [Country]
    let cities: [(name: String, lat: Double, lon: Double)]
    let seas: [(name: String, lat: Double, lon: Double)]

    private init() {
        var out: [Country] = []
        if let url = Bundle.main.url(forResource: "atlas-110m", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let raw = try? JSONDecoder().decode(Raw.self, from: data) {
            for c in raw.countries {
                var rings: [[SIMD2<Double>]] = []
                for polygon in c.p {
                    for ring in polygon {
                        let pts: [SIMD2<Double>] = ring.compactMap { q in
                            guard q.count >= 2, let g = EqualEarth.invert(CGPoint(x: q[0], y: q[1])) else { return nil }
                            return SIMD2(g.longitude, g.latitude)
                        }
                        if pts.count > 2 { rings.append(pts) }
                    }
                }
                out.append(Country(colour: max(0, min(5, c.c)), rings: rings))
            }
        }
        countries = out
        let labels = AtlasData.shared.labels
        cities = labels.cities.filter { $0.t == 0 }.compactMap { c in
            EqualEarth.invert(CGPoint(x: c.x, y: c.y)).map { (c.n, $0.latitude, $0.longitude) }
        }
        seas = labels.seas.filter { $0.minZoom <= 0.6 }.compactMap { s in
            EqualEarth.invert(CGPoint(x: s.x, y: s.y)).map { (s.n, $0.latitude, $0.longitude) }
        }
    }
    private struct Raw: Decodable {
        struct Country: Decodable { let n: String; let c: Int; let p: [[[[Double]]]] }
        let countries: [Country]
    }
}

/// Where the globe looks: the point at the centre (degrees) and the globe's radius on screen (points).
struct GlobeCamera: Equatable {
    var lon: Double
    var lat: Double
    var radius: CGFloat

    static let handOver: CGFloat = 520          // bigger than this → switch to the flat atlas
    static let minRadius: CGFloat = 120

    /// Screen point of a coordinate, and whether it faces us.
    func project(lon l: Double, lat p: Double, center c: CGPoint) -> (CGPoint, Bool) {
        let r = Double.pi / 180
        let φ = p * r, λ = l * r, φ0 = lat * r, λ0 = lon * r
        let cosc = sin(φ0) * sin(φ) + cos(φ0) * cos(φ) * cos(λ - λ0)
        var x = cos(φ) * sin(λ - λ0)
        var y = cos(φ0) * sin(φ) - sin(φ0) * cos(φ) * cos(λ - λ0)
        if cosc < 0 {                               // behind the horizon: pin it to the rim so fills close cleanly
            let n = max(1e-9, sqrt(x * x + y * y)); x /= n; y /= n
        }
        return (CGPoint(x: c.x + CGFloat(x) * radius, y: c.y - CGFloat(y) * radius), cosc >= 0)
    }

    /// The coordinate under a screen point, or nil off the globe.
    func coordinate(at pt: CGPoint, center c: CGPoint) -> CLLocationCoordinate2D? {
        let x = Double((pt.x - c.x) / radius), y = Double((c.y - pt.y) / radius)
        let ρ = sqrt(x * x + y * y)
        guard ρ <= 1 else { return nil }
        let r = Double.pi / 180, φ0 = lat * r, λ0 = lon * r
        let cc = asin(ρ)
        if ρ < 1e-9 { return CLLocationCoordinate2D(latitude: lat, longitude: lon) }
        let φ = asin(cos(cc) * sin(φ0) + y * sin(cc) * cos(φ0) / ρ)
        let λ = λ0 + atan2(x * sin(cc), ρ * cos(cc) * cos(φ0) - y * sin(cc) * sin(φ0))
        var lonDeg = λ / r
        while lonDeg > 180 { lonDeg -= 360 }
        while lonDeg < -180 { lonDeg += 360 }
        return CLLocationCoordinate2D(latitude: φ / r, longitude: lonDeg)
    }
}

struct GlobeMap<Overlay: View>: View {
    @Binding var camera: GlobeCamera
    var interactive = true
    var onTap: (CLLocationCoordinate2D) -> Void
    /// Asked to hand over to the flat atlas, centred on this coordinate.
    var onZoomIn: (CLLocationCoordinate2D) -> Void
    @ViewBuilder var overlay: (GlobeCamera, CGPoint) -> Overlay

    @State private var dragStart: GlobeCamera?
    @State private var pinchStart: GlobeCamera?
    @State private var spin: Double = 0             // slow idle spin while nobody touches it
    @State private var touched = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let data = GlobeData.shared

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.52)
            TimelineView(.animation(paused: touched || reduce || !interactive)) { t in
                let cam = idle(camera, at: t.date)
                ZStack {
                    Canvas { ctx, _ in draw(&ctx, cam: cam, center: center) }
                    overlay(cam, center)
                }
            }
            .contentShape(Rectangle())
            .gesture(rotateAndZoom(center: center), including: interactive ? .all : .subviews)
            .simultaneousGesture(SpatialTapGesture().onEnded { v in
                guard interactive, let c = camera.coordinate(at: v.location, center: center) else { return }
                touched = true
                onTap(c)
            }, including: interactive ? .all : .subviews)
        }
        .background(spaceBackground)
    }

    private var spaceBackground: some View {
        RadialGradient(colors: [GS.Palette.chalk, Color(hex: 0xDCE7E2)], center: .center, startRadius: 40, endRadius: 520).ignoresSafeArea()
    }

    /// 4° a second of idle spin until the first touch.
    private func idle(_ c: GlobeCamera, at date: Date) -> GlobeCamera {
        guard !touched, !reduce else { return c }
        var c = c
        c.lon -= date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 90) * 4
        return c
    }

    private func draw(_ ctx: inout GraphicsContext, cam: GlobeCamera, center: CGPoint) {
        let disc = Path(ellipseIn: CGRect(x: center.x - cam.radius, y: center.y - cam.radius, width: cam.radius * 2, height: cam.radius * 2))
        // soft shadow + sea
        ctx.drawLayer { l in
            l.addFilter(.shadow(color: GS.Palette.ink.opacity(0.18), radius: 24, y: 14))
            l.fill(disc, with: .color(AtlasStyle.sea))
        }
        // graticule
        var grid = Path()
        for lat in stride(from: -60.0, through: 60, by: 30) { line(&grid, cam: cam, center: center, from: -180, to: 180, fixedLat: lat) }
        for lon in stride(from: -180.0, to: 180, by: 30) { meridian(&grid, cam: cam, center: center, lon: lon) }
        ctx.stroke(grid, with: .color(.white.opacity(0.6)), lineWidth: 0.6)
        // land
        var byColour = Array(repeating: Path(), count: 6)
        var all = Path()
        for country in data.countries {
            var p = Path()
            var anyVisible = false
            for ring in country.rings {
                var first = true
                for v in ring {
                    let (pt, visible) = cam.project(lon: v.x, lat: v.y, center: center)
                    anyVisible = anyVisible || visible
                    if first { p.move(to: pt); first = false } else { p.addLine(to: pt) }
                }
                p.closeSubpath()
            }
            guard anyVisible else { continue }
            byColour[country.colour].addPath(p)
            all.addPath(p)
        }
        ctx.drawLayer { l in
            l.clip(to: disc)
            for i in 0..<6 { l.fill(byColour[i], with: .color(AtlasStyle.tints[i])) }
            l.stroke(all, with: .color(AtlasStyle.border), style: StrokeStyle(lineWidth: 0.9, lineJoin: .round))
            l.stroke(all, with: .color(AtlasStyle.coast.opacity(0.5)), lineWidth: 0.5)
        }
        // limb shading: a light from the upper left
        ctx.fill(disc, with: .radialGradient(Gradient(colors: [.white.opacity(0.18), .clear, GS.Palette.ink.opacity(0.10)]),
                                             center: CGPoint(x: center.x - cam.radius * 0.35, y: center.y - cam.radius * 0.4),
                                             startRadius: 0, endRadius: cam.radius * 1.4))
        ctx.stroke(disc, with: .color(AtlasStyle.coast.opacity(0.5)), lineWidth: 1)
        // labels: oceans and the 16 core cities, only well inside the near side, never touching each other
        var boxes: [CGRect] = []
        func free(_ r: CGRect) -> Bool {
            guard !boxes.contains(where: { $0.insetBy(dx: -8, dy: -6).intersects(r) }) else { return false }
            boxes.append(r); return true
        }
        func inner(_ pt: CGPoint) -> Bool { hypot(pt.x - center.x, pt.y - center.y) < cam.radius * 0.82 }
        for c in data.cities {
            let (pt, visible) = cam.project(lon: c.lon, lat: c.lat, center: center)
            guard visible, inner(pt) else { continue }
            let w = CGFloat(c.name.count) * 6.6 + 8
            guard free(CGRect(x: pt.x - 3, y: pt.y - 6, width: w, height: 12)) else { continue }
            ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 2, y: pt.y - 2, width: 4, height: 4)), with: .color(AtlasStyle.cityDot))
            ctx.draw(Text(verbatim: c.name.uppercased()).font(.system(size: 9, weight: .bold)).tracking(0.9).foregroundColor(AtlasStyle.coreCityLabel),
                     at: CGPoint(x: pt.x + 5, y: pt.y), anchor: .leading)
        }
        var seen = Set<String>()
        for s in data.seas where !seen.contains(s.name) {
            let (pt, visible) = cam.project(lon: s.lon, lat: s.lat, center: center)
            guard visible, inner(pt) else { continue }
            let w = CGFloat(s.name.count) * 6.4
            guard free(CGRect(x: pt.x - w / 2, y: pt.y - 6, width: w, height: 12)) else { continue }
            seen.insert(s.name)
            ctx.draw(Text(verbatim: s.name.uppercased()).font(.system(size: 9, weight: .semibold)).tracking(1.4).foregroundColor(AtlasStyle.seaLabel), at: pt)
        }
    }

    private func line(_ path: inout Path, cam: GlobeCamera, center: CGPoint, from: Double, to: Double, fixedLat: Double) {
        var pen = false
        for lon in stride(from: from, through: to, by: 4) {
            let (pt, v) = cam.project(lon: lon, lat: fixedLat, center: center)
            if v { if pen { path.addLine(to: pt) } else { path.move(to: pt); pen = true } } else { pen = false }
        }
    }
    private func meridian(_ path: inout Path, cam: GlobeCamera, center: CGPoint, lon: Double) {
        var pen = false
        for lat in stride(from: -80.0, through: 80, by: 4) {
            let (pt, v) = cam.project(lon: lon, lat: lat, center: center)
            if v { if pen { path.addLine(to: pt) } else { path.move(to: pt); pen = true } } else { pen = false }
        }
    }

    private func rotateAndZoom(center: CGPoint) -> some Gesture {
        SimultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { v in
                    touched = true
                    if dragStart == nil { dragStart = camera }
                    guard let s = dragStart else { return }
                    let degPerPt = 180 / (Double.pi * Double(s.radius))
                    camera.lon = s.lon - Double(v.translation.width) * degPerPt
                    camera.lat = max(-80, min(80, s.lat + Double(v.translation.height) * degPerPt))
                }
                .onEnded { _ in dragStart = nil },
            MagnifyGesture()
                .onChanged { v in
                    touched = true
                    if pinchStart == nil { pinchStart = camera }
                    guard let s = pinchStart else { return }
                    camera.radius = max(GlobeCamera.minRadius, s.radius * v.magnification)
                    if camera.radius > GlobeCamera.handOver {
                        pinchStart = nil
                        onZoomIn(CLLocationCoordinate2D(latitude: camera.lat, longitude: camera.lon))
                    }
                }
                .onEnded { _ in pinchStart = nil }
        )
    }
}

extension GlobeCamera {
    /// Turns the globe so both points face the viewer (the reveal).
    static func showing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, radius: CGFloat) -> GlobeCamera {
        let mid = GreatCircle.points(from: a, to: b, count: 2)[1]
        return GlobeCamera(lon: mid.longitude, lat: max(-60, min(60, mid.latitude)), radius: radius)
    }
}
