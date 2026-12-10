//  Globe.swift — the game map: a 3D globe drawn from the same Natural Earth data and colours as the atlas.
//
//  Spin it with a finger (it keeps a little momentum), pinch or double-tap to zoom all the way down to a
//  region, tap to plant. While nobody touches it, it turns slowly so the whole world comes round.
//  Coarse 110m outlines when zoomed out, 50m (with US state lines) when closer; the quiet labels of the
//  atlas, more of them as you zoom. Orthographic projection: north stays up, no roll.
//  Offline, no SDK. The flat atlas (AtlasMap.swift) is still used for small static maps (Me, onboarding).

import SwiftUI
import CoreLocation
import Observation

typealias Vec3 = SIMD3<Double>

@inline(__always) func unitVector(lat: Double, lon: Double) -> Vec3 {
    let r = Double.pi / 180, φ = lat * r, λ = lon * r
    return Vec3(cos(φ) * cos(λ), cos(φ) * sin(λ), sin(φ))
}
@inline(__always) func dot(_ a: Vec3, _ b: Vec3) -> Double { a.x * b.x + a.y * b.y + a.z * b.z }

// MARK: - Data

/// Country outlines, lakes, US state lines and labels as unit vectors on the sphere, converted once from the
/// pre-projected Equal Earth atlas files.
final class GlobeData: @unchecked Sendable {
    static let shared = GlobeData()

    struct Country {
        let name: String
        let colour: Int
        let rings: [[Vec3]]
        let centre: Vec3          // mean direction
        let reach: Double         // largest angle (rad) from centre to any vertex
    }
    struct Layer { var countries: [Country] = []; var lakes: [[Vec3]] = []; var states: [[Vec3]] = [] }

    let coarse: Layer
    private var _fine: Layer?
    private let lock = NSLock()
    var fine: Layer? { lock.lock(); defer { lock.unlock() }; return _fine }

    struct Label { let name: String; let v: Vec3; let width: Double; let tier: Int; let minZoom: Double }
    let countryLabels: [Label]
    let stateLabels: [Label]
    let cityLabels: [Label]
    let seaLabels: [Label]

    private init() {
        coarse = Self.load("atlas-110m", states: false)
        let l = AtlasData.shared.labels
        func v(_ x: CGFloat, _ y: CGFloat) -> Vec3? {
            EqualEarth.invert(CGPoint(x: x, y: y)).map { unitVector(lat: $0.latitude, lon: $0.longitude) }
        }
        countryLabels = l.countries.compactMap { c in v(c.x, c.y).map { Label(name: c.n, v: $0, width: Double(c.w), tier: 0, minZoom: 0) } }
        stateLabels = l.states.compactMap { c in v(c.x, c.y).map { Label(name: c.n, v: $0, width: Double(c.w), tier: 0, minZoom: 0) } }
        cityLabels = l.cities.compactMap { c in v(c.x, c.y).map { Label(name: c.n, v: $0, width: 0, tier: c.t, minZoom: 0) } }
        var seenSea = Set<String>()
        seaLabels = l.seas.compactMap { s in
            guard !seenSea.contains(s.n) else { return nil }
            seenSea.insert(s.n)
            return v(s.x, s.y).map { Label(name: s.n, v: $0, width: 0, tier: 0, minZoom: Double(s.minZoom)) }
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fine = Self.load("atlas-50m", states: true)
            self?.lock.lock(); self?._fine = fine; self?.lock.unlock()
        }
    }

    private struct Raw: Decodable {
        struct Country: Decodable { let n: String; let c: Int; let p: [[[[Double]]]] }
        let countries: [Country]; let states: [[[Double]]]?; let lakes: [[[[[Double]]]]]?
    }

    private static func ring(_ pts: [[Double]]) -> [Vec3] {
        pts.compactMap { q in
            guard q.count >= 2, let g = EqualEarth.invert(CGPoint(x: q[0], y: q[1])) else { return nil }
            return unitVector(lat: g.latitude, lon: g.longitude)
        }
    }

    private static func load(_ name: String, states: Bool) -> Layer {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return Layer() }
        var layer = Layer()
        for c in raw.countries {
            var rings: [[Vec3]] = []
            var sum = Vec3(0, 0, 0)
            for polygon in c.p { for r in polygon { let pts = ring(r); if pts.count > 2 { rings.append(pts); for p in pts { sum += p } } } }
            guard !rings.isEmpty else { continue }
            let len = (sum * sum).sum().squareRoot()
            let centre = len > 1e-9 ? sum / len : rings[0][0]
            var reach = 0.0
            for r in rings { for p in r { reach = max(reach, acos(max(-1, min(1, dot(p, centre))))) } }
            layer.countries.append(Country(name: c.n, colour: max(0, min(5, c.c)), rings: rings, centre: centre, reach: reach))
        }
        for lake in raw.lakes ?? [] { for polygon in lake { for r in polygon { let pts = ring(r); if pts.count > 2 { layer.lakes.append(pts) } } } }
        if states { for line in raw.states ?? [] { let pts = ring(line); if pts.count > 1 { layer.states.append(pts) } } }
        return layer
    }

    /// The country under a coordinate (VoiceOver).
    func country(at c: CLLocationCoordinate2D) -> String? {
        AtlasData.shared.country(at: EqualEarth.project(c))
    }
}

// MARK: - Camera

/// Where the globe looks: the point in the middle (degrees), the globe's radius on screen (points), and how far
/// the globe's centre sits below the middle of the view (so it can centre between the clue card and a sheet).
struct GlobeCamera: Equatable {
    var lat: Double
    var lon: Double
    var radius: CGFloat
    var offsetY: CGFloat = 0

    static let minRadius: CGFloat = 120
    static let maxRadius: CGFloat = 14_000
    /// Same scale as the atlas: 1 = the whole world 1,000 pt wide.
    var worldZoom: CGFloat { radius / 181.8026 }

    var basis: (c: Vec3, e: Vec3, n: Vec3) {
        let r = Double.pi / 180, φ = lat * r, λ = lon * r
        return (Vec3(cos(φ) * cos(λ), cos(φ) * sin(λ), sin(φ)),
                Vec3(-sin(λ), cos(λ), 0),
                Vec3(-sin(φ) * cos(λ), -sin(φ) * sin(λ), cos(φ)))
    }

    func centre(in size: CGSize) -> CGPoint { CGPoint(x: size.width / 2, y: size.height / 2 + offsetY) }

    /// The whole globe in view, a little above the middle (the start of every clue).
    static func world(size: CGSize, lat: Double = 18, lon: Double = 0) -> GlobeCamera {
        GlobeCamera(lat: lat, lon: lon, radius: max(minRadius, min(size.width * 0.45, size.height * 0.3)), offsetY: 10)
    }

    /// Turn and zoom so both points sit inside `rect` (screen points).
    static func fit(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, in rect: CGRect, size: CGSize) -> GlobeCamera {
        let va = unitVector(lat: a.latitude, lon: a.longitude), vb = unitVector(lat: b.latitude, lon: b.longitude)
        let d = acos(max(-1, min(1, dot(va, vb))))
        var mid = va + vb
        let len = (mid * mid).sum().squareRoot()
        if len < 1e-6 { mid = va } else { mid /= len }
        let lat = asin(max(-1, min(1, mid.z))) * 180 / .pi, lon = atan2(mid.y, mid.x) * 180 / .pi
        let half = min(rect.width, rect.height) / 2 * 0.86
        let s = sin(min(d / 2, .pi / 2 * 0.98))
        var r = s < 1e-4 ? maxRadius : half / CGFloat(s)
        r = min(max(r, 92), 5_000)          // far-apart pairs may shrink the globe below the aiming minimum
        return GlobeCamera(lat: max(-80, min(80, lat)), lon: lon, radius: r, offsetY: rect.midY - size.height / 2)
    }

    /// Screen point of a direction, and whether it faces the viewer. Points behind are pinned to the rim.
    @inline(__always) func project(_ v: Vec3, basis b: (c: Vec3, e: Vec3, n: Vec3), centre o: CGPoint) -> (CGPoint, Bool) {
        var x = dot(v, b.e), y = dot(v, b.n)
        let z = dot(v, b.c)
        if z < 0 { let m = max(1e-9, (x * x + y * y).squareRoot()); x /= m; y /= m }
        return (CGPoint(x: o.x + CGFloat(x) * radius, y: o.y - CGFloat(y) * radius), z >= 0)
    }
    func project(_ c: CLLocationCoordinate2D, in size: CGSize) -> (CGPoint, Bool) {
        project(unitVector(lat: c.latitude, lon: c.longitude), basis: basis, centre: centre(in: size))
    }

    /// The coordinate under a screen point, or nil off the globe.
    func coordinate(at pt: CGPoint, in size: CGSize) -> CLLocationCoordinate2D? {
        let o = centre(in: size)
        let x = Double((pt.x - o.x) / radius), y = Double((o.y - pt.y) / radius)
        let rr = x * x + y * y
        guard rr <= 1 else { return nil }
        let b = basis
        let v = b.e * x + b.n * y + b.c * (1 - rr).squareRoot()
        return CLLocationCoordinate2D(latitude: asin(max(-1, min(1, v.z))) * 180 / .pi, longitude: atan2(v.y, v.x) * 180 / .pi)
    }

    static func lerp(_ a: GlobeCamera, _ b: GlobeCamera, _ t: Double) -> GlobeCamera {
        var dLon = b.lon - a.lon
        while dLon > 180 { dLon -= 360 }
        while dLon < -180 { dLon += 360 }
        let lr = log(Double(a.radius)) + (log(Double(b.radius)) - log(Double(a.radius))) * t
        return GlobeCamera(lat: a.lat + (b.lat - a.lat) * t, lon: a.lon + dLon * t, radius: CGFloat(exp(lr)),
                           offsetY: a.offsetY + (b.offsetY - a.offsetY) * CGFloat(t))
    }

    func clamped() -> GlobeCamera {
        var c = self
        c.lat = max(-85, min(85, c.lat))
        while c.lon > 180 { c.lon -= 360 }
        while c.lon < -180 { c.lon += 360 }
        c.radius = min(max(c.radius, Self.minRadius), Self.maxRadius)
        return c
    }
}

@MainActor @Observable
final class GlobeModel {
    var camera: GlobeCamera
    private var flight: (from: GlobeCamera, to: GlobeCamera, start: Date, duration: Double, ease: CubicBezier)?
    /// Idle turn: degrees of longitude a second, from when it started.
    private var spin: (start: Date, rate: Double)?
    var isFlying: Bool { flight != nil }
    var isSpinning: Bool { spin != nil }
    var isMoving: Bool { flight != nil || spin != nil }

    init(camera: GlobeCamera = GlobeCamera(lat: 18, lon: 0, radius: 175)) { self.camera = camera }

    func fly(to target: GlobeCamera, duration: Double = 1.1, ease: CubicBezier = CubicBezier(x1: 0.65, y1: 0, x2: 0.35, y2: 1)) {
        let goal = target.clamped()
        let from = displayCamera(at: Date())
        spin = nil
        if duration <= 0 { flight = nil; camera = goal; return }
        let f = (from: from, to: goal, start: Date(), duration: duration, ease: ease)
        flight = f
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self, let cur = self.flight, cur.start == f.start else { return }
            self.camera = goal; self.flight = nil
        }
    }

    func startSpin(rate: Double = 3.5) { stop(); spin = (Date(), rate) }

    /// Freezes any fly or spin where it is (the player touched the globe).
    func stop() {
        guard flight != nil || spin != nil else { return }
        camera = displayCamera(at: Date())
        flight = nil; spin = nil
    }

    func displayCamera(at now: Date) -> GlobeCamera {
        if let f = flight {
            let t = min(1, max(0, now.timeIntervalSince(f.start) / f.duration))
            return GlobeCamera.lerp(f.from, f.to, f.ease(t))
        }
        if let s = spin {
            var c = camera
            c.lon -= now.timeIntervalSince(s.start) * s.rate
            return c.clamped()
        }
        return camera
    }
}

// MARK: - View

struct GlobeView<Overlay: View>: View {
    let model: GlobeModel
    var interactive = true
    /// Screen rects labels must avoid (clue card, sheet, flag, answer, km tag).
    var reserved: [CGRect] = []
    var onTap: (CLLocationCoordinate2D) -> Void
    var overlay: (GlobeCamera, CGSize) -> Overlay

    init(model: GlobeModel, interactive: Bool = true, reserved: [CGRect] = [],
         onTap: @escaping (CLLocationCoordinate2D) -> Void = { _ in },
         @ViewBuilder overlay: @escaping (GlobeCamera, CGSize) -> Overlay) {
        self.model = model; self.interactive = interactive; self.reserved = reserved; self.onTap = onTap; self.overlay = overlay
    }

    @State private var dragBase: GlobeCamera?
    @State private var pinchBase: (camera: GlobeCamera, anchor: Vec3?)?
    @State private var lastTap: (at: Date, point: CGPoint)?
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let _ = model.camera
        GeometryReader { geo in
            TimelineView(.animation(paused: !model.isMoving)) { t in
                let cam = model.displayCamera(at: t.date)
                let flying = model.isFlying
                ZStack {
                    Canvas(rendersAsynchronously: false) { ctx, size in GlobeRenderer.draw(&ctx, size: size, cam: cam) }
                    if !flying {
                        Canvas(rendersAsynchronously: false) { ctx, size in
                            GlobeRenderer.drawLabels(&ctx, size: size, cam: cam, reserved: reserved)
                        }
                        .allowsHitTesting(false)
                        .transition(.opacity.animation(.easeOut(duration: 0.3)))
                    }
                    overlay(cam, geo.size)
                }
                .animation(.easeOut(duration: 0.15), value: flying)
            }
            .contentShape(Rectangle())
            .gesture(spinAndZoom(size: geo.size), including: interactive ? .all : .subviews)
            .simultaneousGesture(SpatialTapGesture().onEnded { v in tapped(v.location, size: geo.size) }, including: interactive ? .all : .subviews)
        }
        .background(GlobeRenderer.space.ignoresSafeArea())
        .clipped()
    }

    /// One tap plants at once; a second tap close by within 0.3 s zooms in ×2.4 there instead.
    private func tapped(_ pt: CGPoint, size: CGSize) {
        guard interactive else { return }
        let now = Date()
        model.stop()
        if let last = lastTap, now.timeIntervalSince(last.at) < 0.3, hypot(pt.x - last.point.x, pt.y - last.point.y) < 40,
           let c = model.camera.coordinate(at: pt, in: size) {
            lastTap = nil
            var target = model.camera
            target.lat = c.latitude; target.lon = c.longitude; target.radius *= 2.4
            model.fly(to: target, duration: reduce ? 0 : 0.45, ease: CubicBezier(x1: 0.2, y1: 0.8, x2: 0.2, y2: 1))
            return
        }
        lastTap = (now, pt)
        guard let c = model.camera.coordinate(at: pt, in: size) else { return }
        onTap(c)
    }

    private func spinAndZoom(size: CGSize) -> some Gesture {
        SimultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { v in
                    guard pinchBase == nil else { dragBase = nil; return }
                    if dragBase == nil { model.stop(); dragBase = model.camera }
                    guard let s = dragBase else { return }
                    model.camera = Self.dragged(s, by: v.translation)
                }
                .onEnded { v in
                    guard let s = dragBase else { return }
                    dragBase = nil
                    // a little momentum: carry on towards where the flick was heading
                    let extra = CGSize(width: (v.predictedEndTranslation.width - v.translation.width) * 0.5,
                                       height: (v.predictedEndTranslation.height - v.translation.height) * 0.5)
                    guard !reduce, hypot(extra.width, extra.height) > 12 else { return }
                    model.fly(to: Self.dragged(s, by: CGSize(width: v.translation.width + extra.width, height: v.translation.height + extra.height)),
                              duration: 0.7, ease: CubicBezier(x1: 0.2, y1: 0.8, x2: 0.2, y2: 1))
                },
            MagnifyGesture()
                .onChanged { v in
                    if pinchBase == nil {
                        model.stop()
                        let anchor = model.camera.coordinate(at: v.startLocation, in: size).map { unitVector(lat: $0.latitude, lon: $0.longitude) }
                        pinchBase = (model.camera, anchor)
                    }
                    guard let s = pinchBase else { return }
                    model.camera = Self.zoomed(s.camera, to: s.camera.radius * v.magnification, keeping: s.anchor,
                                               finger: v.startLocation, size: size)
                }
                .onEnded { _ in pinchBase = nil; dragBase = nil }
        )
    }

    /// The point under the finger follows the finger (one degree of arc per radius-point at the centre).
    static func dragged(_ s: GlobeCamera, by t: CGSize) -> GlobeCamera {
        var c = s
        let k = 180 / (Double.pi * Double(s.radius))
        c.lat = s.lat + Double(t.height) * k
        c.lon = s.lon - Double(t.width) * k / max(0.25, cos(s.lat * .pi / 180))
        return c.clamped()
    }

    /// Zooms while keeping the coordinate under the fingers where it is.
    /// `finger` and `size` let it correct the small drift that keeping north up adds.
    static func zoomed(_ s: GlobeCamera, to radius: CGFloat, keeping anchor: Vec3?, finger: CGPoint? = nil, size: CGSize? = nil) -> GlobeCamera {
        var c = s
        c.radius = min(max(radius, GlobeCamera.minRadius), GlobeCamera.maxRadius)
        guard let a = anchor else { return c.clamped() }
        let b = s.basis
        let θ0 = acos(max(-1, min(1, dot(a, b.c))))
        guard θ0 > 1e-5 else { return c.clamped() }
        let θ1 = asin(max(-1, min(1, Double(s.radius / c.radius) * sin(θ0))))
        // new centre: on the arc from the anchor through the old centre, θ1 away from the anchor
        let f = θ1 / θ0
        let s0 = sin(θ0)
        let nc = a * (sin((1 - f) * θ0) / s0) + b.c * (sin(f * θ0) / s0)
        let n = (nc * nc).sum().squareRoot()
        let v = nc / n
        c.lat = asin(max(-1, min(1, v.z))) * 180 / .pi
        c.lon = atan2(v.y, v.x) * 180 / .pi
        c = c.clamped()
        if let finger, let size {
            for _ in 0..<3 {
                let (p, visible) = c.project(a, basis: c.basis, centre: c.centre(in: size))
                guard visible else { break }
                let d = CGSize(width: finger.x - p.x, height: finger.y - p.y)
                if hypot(d.width, d.height) < 0.2 { break }
                c = dragged(c, by: d)
            }
        }
        return c
    }
}

extension GlobeView where Overlay == EmptyView {
    init(model: GlobeModel, interactive: Bool = false) {
        self.init(model: model, interactive: interactive, reserved: [], onTap: { _ in }, overlay: { _, _ in EmptyView() })
    }
}

// MARK: - Drawing

enum GlobeRenderer {
    static let space = RadialGradient(colors: [GS.Palette.chalk, Color(hex: 0xDDE8E3)], center: .center, startRadius: 60, endRadius: 560)

    static func draw(_ ctx: inout GraphicsContext, size: CGSize, cam: GlobeCamera) {
        let o = cam.centre(in: size)
        let R = cam.radius
        let b = cam.basis
        let disc = Path(ellipseIn: CGRect(x: o.x - R, y: o.y - R, width: R * 2, height: R * 2))
        let z = cam.worldZoom

        // atmosphere halo and the sea with a soft drop shadow
        if R < size.width * 1.6 {
            ctx.fill(Path(ellipseIn: CGRect(x: o.x - R - 14, y: o.y - R - 14, width: (R + 14) * 2, height: (R + 14) * 2)),
                     with: .radialGradient(Gradient(colors: [AtlasStyle.sea.opacity(0.0), AtlasStyle.sea.opacity(0.9), AtlasStyle.sea.opacity(0)]),
                                           center: o, startRadius: R - 2, endRadius: R + 14))
        }
        ctx.drawLayer { l in
            l.addFilter(.shadow(color: GS.Palette.ink.opacity(0.16), radius: 22, y: 12))
            l.fill(disc, with: .color(AtlasStyle.sea))
        }

        // what part of the sphere is on screen (for culling)
        let halfDiag = Double(hypot(size.width, size.height)) / 2
        let view = asin(min(1, halfDiag / Double(R)))           // angular radius of the screen around the centre
        let layer = (z >= 1.5 ? GlobeData.shared.fine : nil) ?? GlobeData.shared.coarse

        ctx.drawLayer { l in
            l.clip(to: disc)
            // graticule
            var grid = Path()
            let step = z < 3 ? 30.0 : 10.0
            var lat = -90.0 + step
            while lat < 90 { arc(&grid, b: b, o: o, cam: cam, from: -180, to: 180, lat: lat); lat += step }
            var lon = -180.0
            while lon < 180 { meridian(&grid, b: b, o: o, cam: cam, lon: lon); lon += step }
            l.stroke(grid, with: .color(.white.opacity(0.55)), lineWidth: 0.6)

            // land
            var byColour = Array(repeating: Path(), count: 6)
            var all = Path()
            for country in layer.countries {
                let angle = acos(max(-1, min(1, dot(country.centre, b.c))))
                guard angle - country.reach < view + 0.02 else { continue }
                var p = Path()
                for ring in country.rings {
                    var first = true
                    for v in ring {
                        let (pt, _) = cam.project(v, basis: b, centre: o)
                        if first { p.move(to: pt); first = false } else { p.addLine(to: pt) }
                    }
                    p.closeSubpath()
                }
                byColour[country.colour].addPath(p)
                all.addPath(p)
            }
            for i in 0..<6 { l.fill(byColour[i], with: .color(AtlasStyle.tints[i])) }
            l.stroke(all, with: .color(AtlasStyle.border), style: StrokeStyle(lineWidth: z < 1.5 ? 0.9 : 1.2, lineJoin: .round))
            if !layer.lakes.isEmpty {
                var lakes = Path()
                for ring in layer.lakes {
                    guard let f = ring.first, dot(f, b.c) > 0 else { continue }
                    var first = true
                    for v in ring { let (pt, _) = cam.project(v, basis: b, centre: o); if first { lakes.move(to: pt); first = false } else { lakes.addLine(to: pt) } }
                    lakes.closeSubpath()
                }
                l.fill(lakes, with: .color(AtlasStyle.sea))
                l.stroke(lakes, with: .color(AtlasStyle.coast), lineWidth: 0.6)
            }
            if z >= 1.6 && !layer.states.isEmpty {
                var states = Path()
                for line in layer.states {
                    var pen = false
                    for v in line {
                        let (pt, visible) = cam.project(v, basis: b, centre: o)
                        if visible { if pen { states.addLine(to: pt) } else { states.move(to: pt); pen = true } } else { pen = false }
                    }
                }
                l.stroke(states, with: .color(AtlasStyle.border.opacity(0.85)), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
            }
            l.stroke(all, with: .color(AtlasStyle.coast.opacity(0.5)), style: StrokeStyle(lineWidth: 0.55, lineJoin: .round))
        }
        // light from the upper left, darker limb: reads as a ball, not a disc
        if R < size.width * 2 {
            ctx.fill(disc, with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(0.22), location: 0),
                                                                  .init(color: .clear, location: 0.55),
                                                                  .init(color: GS.Palette.ink.opacity(0.13), location: 1)]),
                                                 center: CGPoint(x: o.x - R * 0.35, y: o.y - R * 0.4), startRadius: 0, endRadius: R * 1.45))
            ctx.stroke(disc, with: .color(AtlasStyle.coast.opacity(0.45)), lineWidth: 1)
        }
    }

    private static func arc(_ path: inout Path, b: (c: Vec3, e: Vec3, n: Vec3), o: CGPoint, cam: GlobeCamera, from: Double, to: Double, lat: Double) {
        var pen = false
        var lon = from
        while lon <= to {
            let (pt, v) = cam.project(unitVector(lat: lat, lon: lon), basis: b, centre: o)
            if v { if pen { path.addLine(to: pt) } else { path.move(to: pt); pen = true } } else { pen = false }
            lon += 3
        }
    }
    private static func meridian(_ path: inout Path, b: (c: Vec3, e: Vec3, n: Vec3), o: CGPoint, cam: GlobeCamera, lon: Double) {
        var pen = false
        var lat = -84.0
        while lat <= 84 {
            let (pt, v) = cam.project(unitVector(lat: lat, lon: lon), basis: b, centre: o)
            if v { if pen { path.addLine(to: pt) } else { path.move(to: pt); pen = true } } else { pen = false }
            lat += 3
        }
    }

    /// The atlas's label rules on the sphere: few names far out, more as you zoom; generous gaps; nothing under
    /// the reserved rects or close to the rim, where names would be squashed.
    static func drawLabels(_ ctx: inout GraphicsContext, size: CGSize, cam: GlobeCamera, reserved: [CGRect]) {
        let data = GlobeData.shared
        let o = cam.centre(in: size), b = cam.basis, R = cam.radius
        let z = cam.worldZoom
        let gap: CGFloat = z < 1.6 ? 14 : z < 4 ? 10 : 7
        var boxes: [CGRect] = []
        var halo = ctx
        halo.addFilter(.shadow(color: .white.opacity(0.95), radius: 1.5))

        func spot(_ v: Vec3) -> CGPoint? {
            let (pt, visible) = cam.project(v, basis: b, centre: o)
            guard visible, dot(v, b.c) > 0.3 else { return nil }                  // not on the squashed rim
            guard pt.x > -40, pt.x < size.width + 40, pt.y > -20, pt.y < size.height + 20 else { return nil }
            return pt
        }
        func free(_ box: CGRect) -> Bool {
            guard box.minX >= 4, box.maxX <= size.width - 4, box.minY >= 4, box.maxY <= size.height - 4,
                  !boxes.contains(where: { $0.insetBy(dx: -gap, dy: -gap).intersects(box) }),
                  !reserved.contains(where: { $0.insetBy(dx: -2, dy: -2).intersects(box) }) else { return false }
            boxes.append(box); return true
        }
        func city(_ l: GlobeData.Label) {
            guard let p = spot(l.v) else { return }
            let tw = CGFloat(l.name.count) * 6.9 + 2
            let tries: [(CGRect, CGPoint, UnitPoint)] = [
                (CGRect(x: p.x - 3, y: p.y - 6, width: tw + 10, height: 12), CGPoint(x: p.x + 6, y: p.y), .leading),
                (CGRect(x: p.x - 7 - tw, y: p.y - 6, width: tw + 10, height: 12), CGPoint(x: p.x - 6, y: p.y), .trailing),
                (CGRect(x: p.x - tw / 2, y: p.y - 19, width: tw, height: 21), CGPoint(x: p.x, y: p.y - 7), .bottom),
                (CGRect(x: p.x - tw / 2, y: p.y - 3, width: tw, height: 22), CGPoint(x: p.x, y: p.y + 7), .top)]
            for (box, at, anchor) in tries where free(box) {
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - 2, y: p.y - 2, width: 4, height: 4)), with: .color(AtlasStyle.cityDot))
                halo.draw(Text(verbatim: l.name.uppercased()).font(.system(size: l.tier == 0 ? 10 : 9.5, weight: l.tier == 0 ? .bold : .semibold))
                    .tracking(l.tier == 0 ? 1 : 0.95).foregroundColor(l.tier == 0 ? AtlasStyle.coreCityLabel : AtlasStyle.cityLabel), at: at, anchor: anchor)
                return
            }
        }
        func country(_ l: GlobeData.Label, minWidth: CGFloat) {
            guard l.name != "Antarctica", let p = spot(l.v) else { return }
            let big = z > 3, tw = CGFloat(l.name.count) * (big ? 8.6 : 7.8) + 4, h: CGFloat = big ? 13 : 12
            guard CGFloat(l.width) * R * CGFloat(dot(l.v, b.c)) >= max(tw * 1.1, minWidth) else { return }
            guard free(CGRect(x: p.x - tw / 2, y: p.y - h / 2, width: tw, height: h)) else { return }
            halo.draw(Text(verbatim: l.name.uppercased()).font(.system(size: big ? 11.5 : 10.5, weight: .semibold)).tracking(big ? 1.4 : 1.26)
                .foregroundColor(AtlasStyle.countryLabel), at: p, anchor: .center)
        }
        func sea(_ l: GlobeData.Label, extra: Double) {
            guard Double(z) >= l.minZoom + extra, let p = spot(l.v) else { return }
            let tw = CGFloat(l.name.count) * 7.4
            guard free(CGRect(x: p.x - tw / 2, y: p.y - 6, width: tw, height: 12)) else { return }
            ctx.draw(Text(verbatim: l.name.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(1.6).foregroundColor(AtlasStyle.seaLabel), at: p, anchor: .center)
        }
        func state(_ l: GlobeData.Label) {
            guard let p = spot(l.v) else { return }
            let tw = CGFloat(l.name.count) * 6.2 + 2
            guard CGFloat(l.width) * R >= tw * 1.1, free(CGRect(x: p.x - tw / 2, y: p.y - 6, width: tw, height: 12)) else { return }
            halo.draw(Text(verbatim: l.name.uppercased()).font(.system(size: 8.5, weight: .semibold)).tracking(0.85).foregroundColor(AtlasStyle.stateLabel), at: p, anchor: .center)
        }

        let maxTier = z >= 8 ? 4 : z >= 4 ? 3 : z >= 2.4 ? 2 : z >= 1.4 ? 1 : 0
        let bigCountry: CGFloat = z < 1.4 ? 120 : z < 2.4 ? 80 : 0
        for s in data.seaLabels where s.minZoom <= 0.6 { sea(s, extra: 0) }
        for c in data.cityLabels where c.tier == 0 { city(c) }
        if z >= 4 { for c in data.cityLabels where c.tier == 1 || c.tier == 2 { city(c) } }
        for c in data.countryLabels { country(c, minWidth: bigCountry) }
        for s in data.seaLabels where s.minZoom > 0.6 { sea(s, extra: 0.8) }
        if z >= 2.4 { for s in data.stateLabels { state(s) } }
        if maxTier >= 1 { for t in 1...maxTier { for c in data.cityLabels where c.tier == t { city(c) } } }
    }
}

// MARK: - The chalk line on the globe

/// Flag → answer along the great circle, drawn like a line-marking machine; the part behind the globe is hidden.
struct GlobeChalkLine: View {
    let cam: GlobeCamera
    let size: CGSize
    let from: CLLocationCoordinate2D
    let to: CLLocationCoordinate2D
    @State private var progress: CGFloat = 0
    var body: some View {
        let pts = GreatCircle.points(from: from, to: to, count: 64).map { cam.project($0, in: size) }
        Path { p in
            var pen = false
            for (pt, visible) in pts {
                if visible { if pen { p.addLine(to: pt) } else { p.move(to: pt); pen = true } } else { pen = false }
            }
        }
        .trim(from: 0, to: progress)
        .stroke(GS.Palette.ink, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        .onAppear { withAnimation(.easeOut(duration: 0.6)) { progress = 1 } }
        .allowsHitTesting(false)
    }
}
