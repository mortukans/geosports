//  Motion.swift — the shared motion vocabulary of the design canvas (handoff/canvas/*.dc.html keyframes):
//  rise, wipe, pop, flap, shine, floodlight sweeps, the cloth flutter and the tally draw.
//  Every piece respects Reduce Motion: it shows its end state at once and loops stop.

import SwiftUI

// MARK: - Curves (03-motion-and-haptics.md)

enum Curve {
    static let snap = Animation.spring(response: 0.25, dampingFraction: 0.7)
    static let settle = Animation.spring(response: 0.45, dampingFraction: 0.78)
    static let wipe = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.42)
    static let camera = Animation.timingCurve(0.65, 0, 0.35, 1, duration: 1.1)
    /// cubic-bezier(.3,.7,.4,1): drops and pops on the canvas.
    static func drop(_ d: Double) -> Animation { .timingCurve(0.3, 0.7, 0.4, 1, duration: d) }
    /// cubic-bezier(.2,.8,.2,1): slides, sheets and wipes.
    static func out(_ d: Double) -> Animation { .timingCurve(0.2, 0.8, 0.2, 1, duration: d) }
}

/// A CSS cubic-bezier evaluated at t (0…1), for loops driven by TimelineView.
struct CubicBezier {
    let x1, y1, x2, y2: Double
    func callAsFunction(_ t: Double) -> Double {
        guard t > 0 else { return 0 }; guard t < 1 else { return 1 }
        var u = t
        for _ in 0..<8 {   // solve x(u) = t
            let x = bez(u, x1, x2) - t
            let dx = dbez(u, x1, x2)
            if abs(dx) < 1e-6 { break }
            u = min(1, max(0, u - x / dx))
        }
        return bez(u, y1, y2)
    }
    private func bez(_ u: Double, _ a: Double, _ b: Double) -> Double { 3 * a * u * (1 - u) * (1 - u) + 3 * b * u * u * (1 - u) + u * u * u }
    private func dbez(_ u: Double, _ a: Double, _ b: Double) -> Double { 3 * a * (1 - u) * (1 - u) + 6 * (b - a) * u * (1 - u) + 3 * (1 - b) * u * u }
}

/// True when a looping animation should run (not under Reduce Motion, not in a screenshot test).
struct MotionEnv {
    static func loops(_ reduce: Bool) -> Bool { !reduce && !LaunchConfig.isUITest }
}

// MARK: - One-shot entrances

/// rise: from translateY(n) and opacity 0, after a delay.
struct RiseIn: ViewModifier {
    var delay: Double
    var distance: CGFloat = 14
    var duration: Double = 0.5
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(on || reduce ? 1 : 0)
            .offset(y: on || reduce ? 0 : distance)
            .onAppear { withAnimation(.easeOut(duration: duration).delay(delay)) { on = true } }
    }
}

/// wipe: revealed left to right (clip-path inset 100% → 0).
struct WipeIn: ViewModifier {
    var delay: Double
    var duration: Double = 0.42
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .mask(alignment: .leading) { Rectangle().scaleEffect(x: on || reduce ? 1 : 0.001, anchor: .leading) }
            .onAppear { withAnimation(Curve.out(duration).delay(delay)) { on = true } }
    }
}

/// pop: scale 0 → 1.14 → 1.
struct PopIn: ViewModifier {
    var delay: Double
    var from: CGFloat = 0
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : max(0.001, from))
            .opacity(on || reduce ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.38, dampingFraction: 0.55).delay(delay)) { on = true } }
    }
}

/// slide: from translateX(n) and opacity 0.
struct SlideIn: ViewModifier {
    var delay: Double
    var distance: CGFloat = -24
    var duration: Double = 0.45
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(on || reduce ? 1 : 0)
            .offset(x: on || reduce ? 0 : distance)
            .onAppear { withAnimation(Curve.out(duration).delay(delay)) { on = true } }
    }
}

/// flap: rotateX(90°) → 0, a split-flap tile landing.
struct FlapIn: ViewModifier {
    var delay: Double
    var duration: Double = 0.4
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .rotation3DEffect(.degrees(on || reduce ? 0 : 90), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            .opacity(on || reduce ? 1 : 0)
            .onAppear { withAnimation(.spring(response: duration, dampingFraction: 0.62).delay(delay)) { on = true } }
    }
}

extension View {
    func riseIn(_ delay: Double, distance: CGFloat = 14, duration: Double = 0.5) -> some View { modifier(RiseIn(delay: delay, distance: distance, duration: duration)) }
    func wipeIn(_ delay: Double, duration: Double = 0.42) -> some View { modifier(WipeIn(delay: delay, duration: duration)) }
    func popIn(_ delay: Double, from: CGFloat = 0) -> some View { modifier(PopIn(delay: delay, from: from)) }
    func slideIn(_ delay: Double, distance: CGFloat = -24, duration: Double = 0.45) -> some View { modifier(SlideIn(delay: delay, distance: distance, duration: duration)) }
    func flapIn(_ delay: Double, duration: Double = 0.4) -> some View { modifier(FlapIn(delay: delay, duration: duration)) }
    /// A white shine sweeping across, every `period` seconds after `delay` (GET STARTED, KICK OFF, PLAY THE SPECIAL).
    func shine(delay: Double = 1.2, period: Double = 2.8, radius: CGFloat = 29) -> some View { modifier(Shine(delay: delay, period: period, radius: radius)) }
    /// One shine pass of `sweep` seconds after `delay` (the TOP BINS sweep over the scoreboard).
    func shineOnce(delay: Double, sweep: Double = 0.8, radius: CGFloat = 10) -> some View { modifier(Shine(delay: delay, period: 10_000, radius: radius, sweep: sweep)) }
}

// MARK: - Loops

struct Shine: ViewModifier {
    var delay: Double
    var period: Double
    var radius: CGFloat
    /// When set, the pass lasts this long and the rest of the period is a pause.
    var sweep: Double? = nil
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content.overlay {
            if MotionEnv.loops(reduce) {
                GeometryReader { g in
                    TimelineView(.animation) { t in
                        let e = t.date.timeIntervalSince(start) - delay
                        let inPeriod = e < 0 ? 0 : e.truncatingRemainder(dividingBy: period)
                        let p = min(1, inPeriod / (sweep ?? period))
                        let x = -1.2 + 4.4 * CubicBezier(x1: 0.42, y1: 0, x2: 0.58, y2: 1)(p)   // translateX(-120% → 320%)
                        LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: g.size.width * 0.32)
                            .rotationEffect(.degrees(18))
                            .offset(x: x * g.size.width * 0.32)
                            .opacity(e < 0 || p >= 1 ? 0 : 1)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: radius))
                .allowsHitTesting(false)
                .blendMode(.plusLighter)
            }
        }
    }
}

/// The pennant flutter (keyframes "cloth": skewY 0 → −6° and scaleX 0.9, 1.3 s).
struct Cloth: ViewModifier {
    var period: Double = 1.3
    var delay: Double = 0
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        if MotionEnv.loops(reduce) {
            TimelineView(.animation) { t in
                let e = max(0, t.date.timeIntervalSince(start) - delay)
                let k = (1 - cos(e / period * 2 * .pi)) / 2          // 0 → 1 → 0
                content.transformEffect(CGAffineTransform(a: 1 - 0.1 * k, b: -tan(6 * .pi / 180) * k, c: 0, d: 1, tx: 0, ty: 0))
            }
        } else {
            content
        }
    }
}
extension View { func cloth(period: Double = 1.3, delay: Double = 0) -> some View { modifier(Cloth(period: period, delay: delay)) } }

// MARK: - Floodlight beams

/// Two beams from the top corners that sweep once, cross and fade (Full time 2.2 s, Season Ticket 2.4 s).
struct FloodlightSweep: View {
    var duration: Double = 2.2
    var delay: Double = 0.2
    var from: Double = 38
    var to: Double = -8
    var endOpacity: Double = 0
    var tint: Color = GS.Palette.floodlight
    @State private var on = false
    @State private var lit = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { g in
            ZStack {
                beam.rotationEffect(.degrees(on ? -to : -from), anchor: .top).position(x: 30, y: g.size.height * 0.55)
                beam.rotationEffect(.degrees(on ? to : from), anchor: .top).position(x: g.size.width - 30, y: g.size.height * 0.55)
            }
            .opacity(reduce ? 0 : (on ? endOpacity : (lit ? 1 : 0)))
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
        .onAppear {
            guard !reduce else { return }
            withAnimation(.easeIn(duration: duration * 0.3).delay(delay)) { lit = true }
            withAnimation(.easeInOut(duration: duration).delay(delay)) { on = true }
        }
        .accessibilityHidden(true)
    }
    private var beam: some View {
        Floodlights.Triangle()
            .fill(LinearGradient(colors: [tint.opacity(0.42), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.8)))
            .frame(width: 240, height: 1100)
            .blendMode(.plusLighter)
    }
}

// MARK: - Small drawn pieces

/// The tally icon of the run chip; the fifth (diagonal) stroke draws itself (keyframes "tally").
struct TallyMark: View {
    var draw = true
    var delay: Double = 1.6
    var color: Color = GS.Palette.ink
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            Path { p in for x in [2.0, 6, 10, 14] { p.move(to: CGPoint(x: x, y: 1)); p.addLine(to: CGPoint(x: x, y: 13)) } }
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            Path { p in p.move(to: CGPoint(x: 1, y: 11)); p.addLine(to: CGPoint(x: 19, y: 3)) }
                .trim(from: 0, to: on || reduce || !draw ? 1 : 0)
                .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }
        .frame(width: 20, height: 14)
        .onAppear { withAnimation(.easeOut(duration: 0.5).delay(delay)) { on = true } }
        .accessibilityHidden(true)
    }
}

/// A small planted flag (pole + pennant) that drops in and flutters: Today's Matchday number, Special host cities.
struct MiniFlag: View {
    var height: CGFloat = 46
    var pennant = CGSize(width: 30, height: 20)
    var fill: Color = GS.Palette.floodlight
    var delay: Double = 0.3
    var dropFrom: CGFloat = -60
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 1.5).fill(GS.Palette.ink).frame(width: max(2.5, height * 0.065), height: height)
            Pennant().fill(fill).overlay(Pennant().stroke(GS.Palette.ink, style: StrokeStyle(lineWidth: 1.6, lineJoin: .round)))
                .frame(width: pennant.width, height: pennant.height)
                .cloth(delay: delay + 0.6)
                .offset(x: 2)
        }
        .frame(width: pennant.width + 4, height: height, alignment: .topLeading)
        .keyframeAnimator(initialValue: MiniFlagState(), trigger: landed) { v, s in
            v.scaleEffect(x: 1, y: s.squash, anchor: .bottom).offset(y: s.y).opacity(s.opacity)
        } keyframes: { _ in
            KeyframeTrack(\.y) { LinearKeyframe(reduce ? 0 : dropFrom, duration: 0.001); CubicKeyframe(0, duration: 0.33) }
            KeyframeTrack(\.opacity) { LinearKeyframe(reduce ? 1 : 0, duration: 0.001); LinearKeyframe(1, duration: 0.2) }
            KeyframeTrack(\.squash) { LinearKeyframe(1, duration: 0.33); CubicKeyframe(reduce ? 1 : 0.85, duration: 0.09); SpringKeyframe(1, duration: 0.2) }
        }
        .opacity(landed || reduce ? 1 : 0)
        .task {
            try? await Task.sleep(for: .seconds(delay))
            landed = true
        }
        .accessibilityHidden(true)
    }
    struct MiniFlagState { var y: CGFloat = 0; var opacity: Double = 1; var squash: CGFloat = 1 }
}

/// An outward ring (keyframes "ring": scale .15 → 3.2, fade), once after `delay`.
struct RingPulse: View {
    var size: CGFloat = 18
    var color: Color = GS.Palette.turf
    var delay: Double = 0
    var scale: CGFloat = 3
    @State private var go = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        Circle().stroke(color, lineWidth: 2)
            .frame(width: size, height: size)
            .scaleEffect(go ? scale : 0.2)
            .opacity(reduce ? 0 : (go ? 0 : 0.9))
            .onAppear { withAnimation(.easeOut(duration: 1).delay(delay)) { go = true } }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
