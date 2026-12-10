//  Markers.swift — the player's flag, the answer spot, friends' pennants and the chalk line.
//  All sizes in points. Anchor = the exact coordinate (the lime spot at the foot of the pole).

import SwiftUI
import CoreLocation

/// The player's guess. Plant animation: drop from −110 pt with scale 1.2 → land (spring) → squash 0.84 → 1.05 → 1,
/// two Turf rings ripple out (1 s, staggered 200 ms), light haptic on landing. The pennant flutters while placed.
struct FlagPin: View {
    var plantID: Int               // change it to replay the plant animation (each new tap)
    var flutter = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if !reduceMotion {
                Ripple().id(plantID)
                Ripple(delay: 0.2).id(plantID)
            }
            Flag(flutter: flutter && !reduceMotion)
                .keyframeAnimator(initialValue: PlantState(), trigger: plantID) { v, s in
                    v.scaleEffect(x: 1, y: s.squash, anchor: .bottom)
                        .scaleEffect(s.scale, anchor: .bottom)
                        .offset(y: s.y)
                        .opacity(s.opacity)
                } keyframes: { _ in
                    KeyframeTrack(\.y) { CubicKeyframe(-110, duration: 0); SpringKeyframe(0, duration: 0.33, spring: .snappy) }
                    KeyframeTrack(\.scale) { CubicKeyframe(1.2, duration: 0); CubicKeyframe(1, duration: 0.33) }
                    KeyframeTrack(\.opacity) { CubicKeyframe(0, duration: 0); LinearKeyframe(1, duration: 0.12) }
                    KeyframeTrack(\.squash) {
                        CubicKeyframe(1, duration: 0.33); CubicKeyframe(0.84, duration: 0.09)
                        CubicKeyframe(1.05, duration: 0.1); SpringKeyframe(1, duration: 0.2)
                    }
                }
        }
        .frame(width: 44, height: 52, alignment: .bottomLeading)   // 44 pt drag/tap target
        .sensoryFeedback(.impact(weight: .light), trigger: plantID) { _, _ in Haptics.enabled }
        .accessibilityLabel(Text("a11y.flag"))
    }

    struct PlantState { var y: CGFloat = 0; var scale: CGFloat = 1; var opacity: Double = 1; var squash: CGFloat = 1 }
}

private struct Flag: View {
    let flutter: Bool
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 2).fill(GS.Palette.ink).frame(width: 4, height: 46)
            TimelineView(.animation(paused: !flutter)) { t in
                let phase = flutter ? sin(t.date.timeIntervalSinceReferenceDate * 2 * .pi / 1.2) : 0
                Pennant()
                    .fill(GS.Palette.floodlight)
                    .overlay(Pennant().stroke(GS.Palette.ink, style: .init(lineWidth: 2, lineJoin: .round)))
                    .frame(width: 32, height: 22)
                    .transformEffect(CGAffineTransform(a: 1 - 0.05 * (1 - phase) , b: CGFloat(-0.05 * (1 - phase)), c: 0, d: 1, tx: 0, ty: 0))
                    .offset(x: 3)
            }
            Circle().fill(GS.Palette.floodlight).overlay(Circle().stroke(GS.Palette.ink, lineWidth: 2.5))
                .frame(width: 12, height: 12).offset(x: -4, y: 40)
        }
        .frame(width: 44, height: 52, alignment: .topLeading)
    }
}

struct Pennant: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 38, sy = r.height / 22
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 1 * sy))
        p.addCurve(to: CGPoint(x: 38 * sx, y: 4 * sy), control1: CGPoint(x: 12 * sx, y: -1 * sy), control2: CGPoint(x: 20 * sx, y: 5 * sy))
        p.addCurve(to: CGPoint(x: 0, y: 22 * sy), control1: CGPoint(x: 26 * sx, y: 9 * sy), control2: CGPoint(x: 14 * sx, y: 14 * sy))
        p.closeSubpath()
        return p
    }
}

private struct Ripple: View {
    var delay: Double = 0
    @State private var go = false
    var body: some View {
        Circle().stroke(GS.Palette.turf, lineWidth: 2.5)
            .frame(width: 52, height: 52)
            .scaleEffect(go ? 3.4 : 0.15)
            .opacity(go ? 0 : 0.95)
            .offset(x: -24, y: 26)
            .onAppear { withAnimation(.easeOut(duration: 1).delay(0.25 + delay)) { go = true } }
            .allowsHitTesting(false)
    }
}

/// The answer: the "penalty spot". Pops in with a spring (scale 0 → 1.35 → 1) once the camera arrives.
struct AnswerSpot: View {
    @State private var on = false
    var body: some View {
        ZStack {
            Circle().fill(.white).overlay(Circle().stroke(GS.Palette.ink, lineWidth: 3)).frame(width: 24, height: 24)
            Circle().fill(GS.Palette.turf).frame(width: 8, height: 8)
        }
        .scaleEffect(on ? 1 : 0)
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { on = true } }
        .accessibilityLabel(Text("a11y.answer"))
    }
}

/// A friend's flag after you lock in: 26 pt pole, white pennant with initials.
struct FriendPennant: View {
    let initials: String
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Rectangle().fill(GS.Palette.ink).frame(width: 2, height: 26)
            Text(initials).font(.system(size: 9, weight: .bold, design: .monospaced))
                .padding(.horizontal, 4).frame(height: 14)
                .background(.white).overlay(UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4).stroke(GS.Palette.ink, lineWidth: 1.5))
        }
        .frame(width: 30, height: 26, alignment: .topLeading)
    }
}

/// The chalk line: flag → answer, drawn like a line-marking machine (trim 0 → 1, 600 ms ease-out).
/// For long distances draw the great circle (sample 64 points with slerp, project each with the camera).
struct ChalkLine: View {
    let points: [CGPoint]
    @State private var progress: CGFloat = 0
    var body: some View {
        Path { p in p.addLines(points) }
            .trim(from: 0, to: progress)
            .stroke(GS.Palette.ink, style: .init(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .onAppear { withAnimation(.easeOut(duration: 0.6)) { progress = 1 } }
            .allowsHitTesting(false)
    }
}

enum GreatCircle {
    /// Points along the great circle from a to b (inclusive), for the chalk line.
    static func points(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D, count: Int = 32) -> [CLLocationCoordinate2D] {
        let r = Double.pi / 180
        let la1 = a.latitude * r, lo1 = a.longitude * r, la2 = b.latitude * r, lo2 = b.longitude * r
        let d = 2 * asin(min(1, sqrt(pow(sin((la2 - la1) / 2), 2) + cos(la1) * cos(la2) * pow(sin((lo2 - lo1) / 2), 2))))
        guard d > 1e-9 else { return [a, b] }
        return (0...count).map { i in
            let f = Double(i) / Double(count)
            let A = sin((1 - f) * d) / sin(d), B = sin(f * d) / sin(d)
            let x = A * cos(la1) * cos(lo1) + B * cos(la2) * cos(lo2)
            let y = A * cos(la1) * sin(lo1) + B * cos(la2) * sin(lo2)
            let z = A * sin(la1) + B * sin(la2)
            return CLLocationCoordinate2D(latitude: atan2(z, sqrt(x * x + y * y)) / r, longitude: atan2(y, x) / r)
        }
    }
}
