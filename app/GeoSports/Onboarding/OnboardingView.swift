//  OnboardingView.swift — boards 01 · 01a · 01b · 01c · 01d.
//  Kick-off splash → Read the clue → Plant your flag → Get the story → Your sports → Sign in (LoginView).
//  Every page owns its animation and restarts it each time it appears (`.id(page)`).
//  Reduce Motion: pages cross-fade, loops stop, the final frame of each animation is shown.

import SwiftUI

struct OnboardingView: View {
    var finish: (_ pickedSports: Set<String>) -> Void      // → LoginView
    @State private var page = 0
    @State private var picked: Set<String> = ["Football", "Tennis", "Formula 1"]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            switch page {
            case 0: KickOffSplash(start: { go(1) }, signIn: { finish(picked) })
            default:
                VStack(spacing: 0) {
                    header
                    Group {
                        switch page {
                        case 1: ClueStage()
                        case 2: FlagStage()
                        case 3: StoryStage()
                        default: SportsPicker(picked: $picked)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .id(page)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                      removal: .move(edge: .leading).combined(with: .opacity)))
                    if page < 4 {
                        OnboardingCopy(page: page).id("copy\(page)")
                            .transition(.opacity)
                    }
                    Button { if page < 4 { go(page + 1) } else { finish(picked) } } label: { Text(verbatim: L(page < 4 ? "onb.next" : "onb.continue")) }
                        .buttonStyle(GSButtonStyle())
                        .accessibilityIdentifier("onb.primary")
                        .padding(.horizontal, 20).padding(.bottom, 8)
                }
                .background(GS.Palette.chalk)
                .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                    if v.translation.width < -60 { if page < 4 { go(page + 1) } } else if v.translation.width > 60 { go(page - 1) }
                })
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: page)
        .sensoryFeedback(.selection, trigger: page) { _, _ in Haptics.enabled }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { go(page - 1) } label: { Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold)) }
                .frame(width: 36, height: 36).background(.white, in: Circle()).tint(GS.Palette.ink)
                .accessibilityLabel(Text("common.back"))
            HStack(spacing: 5) {
                ForEach(1...4, id: \.self) { i in
                    Capsule().fill(GS.Palette.line).frame(height: 5)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in Capsule().fill(GS.Palette.turf).frame(width: i <= page ? g.size.width : 0) }
                        }
                }
            }
            .accessibilityElement().accessibilityLabel(Text(verbatim: L("onb.progress", page, 4)))
            Button("onb.skip") { finish(picked) }.font(.system(size: 15, weight: .semibold)).tint(GS.Palette.mute)
                .accessibilityIdentifier("onb.skip")
        }
        .padding(.horizontal, 20).padding(.top, 8)
    }

    private func go(_ p: Int) { page = min(4, max(0, p)) }
}

// MARK: - 01 · Kick-off splash

struct KickOffSplash: View {
    var start: () -> Void
    var signIn: () -> Void
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            PitchStripes()
            Floodlights()
            VStack(spacing: 0) {
                Spacer(minLength: 60)
                ZStack {
                    if !reduceMotion { RippleRings(color: GS.Palette.floodlight, size: 150) }
                    Image("mark-white").resizable().frame(width: 200, height: 200)
                        .scaleEffect(shown ? 1 : 0.25).rotationEffect(.degrees(shown ? 0 : -140)).opacity(shown ? 1 : 0)
                        .animation(.spring(response: 0.8, dampingFraction: 0.62).delay(0.15), value: shown)
                }
                Text(verbatim: "GEOSPORTS").font(GS.Font.display(78)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.6)
                    .mask(alignment: .leading) { Rectangle().scaleEffect(x: shown ? 1 : 0, anchor: .leading) }
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.55).delay(1.0), value: shown)
                Text("onb.splash.tagline").font(.system(size: 17)).foregroundStyle(.white.opacity(0.86))
                    .multilineTextAlignment(.center).padding(.horizontal, 40).padding(.top, 8)
                    .rise(shown, delay: 1.35)
                CrowdWave().frame(height: 90).padding(.top, 36)
                Spacer()
                Button("onb.getStarted", action: start)
                    .buttonStyle(GSButtonStyle(fill: GS.Palette.floodlight, text: GS.Palette.ink))
                    .shine(delay: 2.0, period: 2.6)
                    .accessibilityIdentifier("onb.getStarted")
                    .padding(.horizontal, 20).rise(shown, delay: 1.6)
                Button(action: signIn) { Text("onb.alreadyPlaying") + Text(verbatim: " ") + Text("onb.signIn").bold() }
                    .font(.system(size: 15)).tint(.white).padding(.vertical, 14).rise(shown, delay: 1.8)
            }
        }
        .onAppear { shown = true }
        .sensoryFeedback(.impact(weight: .medium), trigger: shown) { _, _ in Haptics.enabled }   // the globe lands
    }
}

/// Mowed-pitch stripes, 78 pt pairs.
struct PitchStripes: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(GS.Palette.turf))
            var x: CGFloat = 39
            while x < size.width { ctx.fill(Path(CGRect(x: x, y: 0, width: 39, height: size.height)), with: .color(.white.opacity(0.045))); x += 78 }
        }
        .ignoresSafeArea()
    }
}

/// Two floodlight beams swaying from the top corners (canvas swayL/swayR: −24° ↔ −6°, 3.2 s and 3.6 s, alternate).
struct Floodlights: View {
    var wide: Double = 24
    var narrow: Double = 6
    var left: Double = 3.2
    var right: Double = 3.6
    @State private var swingL = false
    @State private var swingR = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        GeometryReader { g in
            ZStack {
                beam.rotationEffect(.degrees(swingL ? -narrow : -wide), anchor: .top).position(x: 40, y: g.size.height / 2)
                beam.rotationEffect(.degrees(swingR ? narrow : wide), anchor: .top).position(x: g.size.width - 40, y: g.size.height / 2)
            }
        }
        .allowsHitTesting(false).ignoresSafeArea()
        .onAppear {
            guard MotionEnv.loops(reduce) else { return }
            withAnimation(.easeInOut(duration: left).repeatForever(autoreverses: true)) { swingL = true }
            withAnimation(.easeInOut(duration: right).repeatForever(autoreverses: true)) { swingR = true }
        }
    }
    private var beam: some View {
        Triangle().fill(LinearGradient(colors: [.white.opacity(0.34), .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.72)))
            .frame(width: 260, height: 900).blendMode(.plusLighter)
    }
    struct Triangle: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: .init(x: r.midX - 10, y: 0)); p.addLine(to: .init(x: r.midX + 10, y: 0)); p.addLine(to: .init(x: r.maxX, y: r.maxY)); p.addLine(to: .init(x: r.minX, y: r.maxY)); p.closeSubpath() } }
    }
}

/// The stands: 6 × 28 dots doing a Mexican wave (2.8 s loop, 70 ms per column).
struct CrowdWave: View {
    var body: some View {
        TimelineView(.animation) { t in
            Canvas { ctx, size in
                let time = t.date.timeIntervalSinceReferenceDate
                for r in 0..<6 { for c in 0..<28 {
                    let phase = (time - Double(c) * 0.07 - Double(r) * 0.02).truncatingRemainder(dividingBy: 2.8) / 2.8
                    let lift = phase < 0.18 ? sin(phase / 0.18 * .pi) : 0                 // 0…1 for the wave crest
                    let x = 6 + CGFloat(c) * 13.6 + CGFloat(r % 2) * 6.8, y = 6 + CGFloat(r) * 14 - lift * 9
                    let lime = (c * 7 + r * 3) % 9 == 0
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 7, height: 7)),
                             with: .color((lime ? GS.Palette.floodlight : .white).opacity(0.32 + 0.68 * lift)))
                } }
            }
        }
        .accessibilityHidden(true)
    }
}

struct RippleRings: View {
    var color: Color; var size: CGFloat
    var body: some View {
        TimelineView(.animation) { t in
            let p = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
            ZStack { ForEach(0..<2) { i in
                let q = (p + Double(i) * 0.33).truncatingRemainder(dividingBy: 1)
                Circle().stroke(color, lineWidth: 3).frame(width: size, height: size).scaleEffect(0.6 + 1.7 * q).opacity(0.8 * (1 - q))
            } }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 01a · Read the clue (canvas Onboarding step 1)

/// Lays out a fixed design-size stage (canvas coordinates) and scales it to fit the space it gets,
/// so animated pieces keep their designed distance from each other and never drift over the copy below.
struct DesignStage<Content: View>: View {
    let size: CGSize
    var maxScale: CGFloat = 1.1
    @ViewBuilder var content: () -> Content
    var body: some View {
        GeometryReader { g in
            let k = max(0.4, min(g.size.width / size.width, g.size.height / size.height, maxScale))
            content()
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .scaleEffect(k, anchor: .top)
                .frame(width: g.size.width, height: g.size.height, alignment: .top)
        }
    }
}

struct ClueStage: View {
    /// Canvas order; the last FOOTBALL repeats the first so the strip loops without a jump.
    static let ticker = ["FOOTBALL", "TENNIS", "FORMULA 1", "BOXING", "CRICKET", "ATHLETICS", "FOOTBALL"]
    private let clue = "The oldest tennis tournament in the world has been played here since 1877."
    /// Corner floaters (canvas: 52 pt white discs, pop then bob ±10 pt with a small tilt, 3.4 s, desynchronised).
    private let floaters: [(x: CGFloat, y: CGFloat, icon: String, tilt: Double, pop: Double, bob: Double)] = [
        (24, 19, "soccerball", -8, 0.2, 0), (314, 19, "tennisball", 6, 0.3, 0.6),
        (36, 392, "figure.boxing", 7, 0.6, 0.9), (302, 392, "figure.run", -5, 0.7, 1.5)]
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        DesignStage(size: CGSize(width: 390, height: 450)) {
            ZStack(alignment: .topLeading) {
                ForEach(floaters.indices, id: \.self) { i in
                    let f = floaters[i]
                    Floater(symbol: f.icon, tilt: f.tilt, bobDelay: f.bob)
                        .popIn(f.pop)
                        .offset(x: f.x, y: f.y)
                }
                VStack(spacing: 10) {
                    GSLabel(text: "onb.clue.kicker")
                    ticker
                }
                .frame(width: 300)
                .offset(x: 45, y: 57)
                .riseIn(0.1, distance: 18)
                VStack(alignment: .leading, spacing: 8) {
                    GSLabel(text: "onb.clue.label")
                    FlowLayout(spacing: 5.5) {
                        ForEach(Array(clue.split(separator: " ").enumerated()), id: \.offset) { i, w in
                            Text(verbatim: String(w)).font(.system(size: 21, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                                .modifier(WordIn(delay: 0.8 + Double(i) * 0.09))
                        }
                    }
                    .accessibilityElement().accessibilityLabel(Text(verbatim: clue))
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
                .frame(width: 342, alignment: .leading)
                .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.card))
                .shadow(color: GS.Palette.ink.opacity(0.12), radius: 17, y: 14)
                .offset(x: 24, y: 207)
                .riseIn(0.4, distance: 18)
                HStack(spacing: 8) {
                    Image(systemName: "mappin").font(.system(size: 13, weight: .bold))
                    Text("onb.clue.chip").font(.system(size: 13.5, weight: .semibold))
                }
                .foregroundStyle(GS.Palette.turf)
                .padding(.horizontal, 14).frame(height: 34)
                .background(GS.Palette.mint, in: Capsule())
                .frame(width: 390)
                .offset(y: 352)
                .popIn(2.2)
            }
        }
    }

    /// The split-flap board: a strip of names that steps up one row every 1.5 s (canvas keyframes "ticker",
    /// 9 s loop from 1 s, each step 0.33 s on cubic-bezier(.7,0,.3,1)). Clipped to the board, so it never overlaps anything.
    private var ticker: some View {
        TimelineView(.animation(paused: !MotionEnv.loops(reduce))) { t in
            let (offset, step) = Self.tickerPosition(elapsed: t.date.timeIntervalSince(start) - 1)
            ZStack(alignment: .top) {
                VStack(spacing: 0) {
                    ForEach(Self.ticker.indices, id: \.self) { i in
                        Text(verbatim: Self.ticker[i]).font(GS.Font.display(54)).tracking(2).foregroundStyle(GS.Palette.floodlight)
                            .lineLimit(1).minimumScaleFactor(0.6).frame(width: 300, height: 84)
                    }
                }
                .offset(y: MotionEnv.loops(reduce) ? -offset : 0)
                Rectangle().fill(GS.Palette.chalk.opacity(0.9)).frame(height: 2).offset(y: 41)
            }
            .frame(width: 300, height: 84, alignment: .top)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 16))
            .overlay(alignment: .leading) { RoundedRectangle(cornerRadius: 3).fill(GS.Palette.chalk).frame(width: 10, height: 12).offset(x: -5) }
            .overlay(alignment: .trailing) { RoundedRectangle(cornerRadius: 3).fill(GS.Palette.chalk).frame(width: 10, height: 12).offset(x: 5) }
            .shadow(color: GS.Palette.ink.opacity(0.22), radius: 17, y: 16)
            .sensoryFeedback(.selection, trigger: step) { _, _ in Haptics.enabled }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Football, Tennis, Formula 1, Boxing, Cricket, Athletics"))
    }

    /// Strip offset (pt) and completed step count at `elapsed` seconds into the loop.
    static func tickerPosition(elapsed: Double) -> (CGFloat, Int) {
        guard elapsed > 0 else { return (0, 0) }
        let cycle = 9.0, row: CGFloat = 84
        let loops = Int(elapsed / cycle)
        let p = elapsed.truncatingRemainder(dividingBy: cycle) / cycle
        let ease = CubicBezier(x1: 0.7, y1: 0, x2: 0.3, y2: 1)
        for k in 1...6 {
            let end = Double(k) / 6, begin = end - 0.0366
            if p < begin { return (row * CGFloat(k - 1), loops * 6 + k - 1) }
            if p < end { return (row * (CGFloat(k - 1) + CGFloat(ease((p - begin) / 0.0366))), loops * 6 + k - 1) }
        }
        return (row * 6, loops * 6 + 6)
    }
}

/// A sport icon in a white disc that bobs ±10 pt and tilts between ±tilt (3.4 s).
private struct Floater: View {
    let symbol: String
    let tilt: Double
    let bobDelay: Double
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        TimelineView(.animation(paused: !MotionEnv.loops(reduce))) { t in
            let e = max(0, t.date.timeIntervalSince(start) - bobDelay)
            let k = MotionEnv.loops(reduce) ? (1 - cos(e / 3.4 * 2 * .pi)) / 2 : 0      // 0 → 1 → 0
            Image(systemName: symbol).font(.system(size: 22, weight: .medium)).foregroundStyle(GS.Palette.turf)
                .frame(width: 52, height: 52)
                .background(.white, in: Circle())
                .overlay(Circle().stroke(GS.Palette.line, lineWidth: 1.5))
                .rotationEffect(.degrees(tilt * (1 - 2 * k)))
                .offset(y: -10 * k)
        }
        .accessibilityHidden(true)
    }
}

/// A word that fades up from blur (canvas keyframes "word": 8 pt, blur 3 → 0, 0.35 s).
struct WordIn: ViewModifier {
    let delay: Double
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content
            .opacity(on || reduce ? 1 : 0).blur(radius: on || reduce ? 0 : 3).offset(y: on || reduce ? 0 : 8)
            .onAppear { withAnimation(.easeOut(duration: 0.35).delay(delay)) { on = true } }
    }
}

// MARK: - 01b · Plant your flag (6 s loop, matches the canvas keyframes)

struct FlagStage: View {
    // Positions in a 390 × 520 stage; map image "onb-map" (pre-rendered atlas with labels, Paris → Wimbledon, zoom 11).
    // Or render it live: AtlasMap(model: MapModel(camera: …), interactive: false) — same look as the round.
    private let flag = CGPoint(x: 227, y: 340), answer = CGPoint(x: 163, y: 260)
    var body: some View {
        TimelineView(.animation) { t in
            let p: Double = LaunchConfig.isUITest ? 0.86 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6     // 0…1
            ZStack(alignment: .topLeading) {
                Image("onb-map").resizable().frame(width: 390, height: 520)
                Path { $0.move(to: flag); $0.addLine(to: answer) }
                    .trim(from: 0, to: ramp(p, 0.46, 0.58)).stroke(GS.Palette.ink, style: .init(lineWidth: 3, lineCap: .round))
                AnswerSpot().scaleEffect(pop(p, at: 0.38)).position(answer)
                // finger tap at the flag spot (0–13 %): scale 1.7 → 1 → 0.7 while it flashes in and out
                Circle().stroke(GS.Palette.ink.opacity(0.7), lineWidth: 2.5).frame(width: 34, height: 34)
                    .scaleEffect(tapScale(p))
                    .opacity(tapOpacity(p))
                    .position(flag)
                // drawn from `p`: a FlagPin replaying its own keyframes in here jumped to the map's corner
                PlantedFlagMark(foot: flag, drop: CGFloat(ramp(p, 0.13, 0.19)))
                    .frame(width: 390, height: 520)
                    .scaleEffect(1.25, anchor: UnitPoint(x: flag.x / 390, y: flag.y / 520))
                    .opacity(p > 0.13 && p < 0.95 ? 1 : 0)
                Text(verbatim: "328 KM").font(GS.Font.data.weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 4).background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 8))
                    .opacity(ramp(p, 0.58, 0.63)).position(x: 135, y: 302)
                ScoreCardMini(score: 849, tier: .onTarget, place: "Wimbledon, London", progress: ramp(p, 0.6, 0.8))
                    .offset(y: (1 - ramp(p, 0.6, 0.68)) * 130).position(x: 195, y: 470)
            }
            .frame(width: 390, height: 520).clipped()
        }
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .modifier(StageFit(size: CGSize(width: 390, height: 520)))
        .padding(.top, 8)
        .accessibilityElement().accessibilityLabel(Text("onb.flag.a11y"))
    }
    private func ramp(_ p: Double, _ a: Double, _ b: Double) -> Double { p > 0.95 ? 0 : min(1, max(0, (p - a) / (b - a))) }
    private func tapScale(_ p: Double) -> CGFloat {
        if p < 0.07 { return CGFloat(1.7 - 0.7 * p / 0.07) }
        return CGFloat(1 - 0.3 * min(1, (p - 0.07) / 0.06))
    }
    private func tapOpacity(_ p: Double) -> Double {
        if p < 0.07 { return 0.95 * p / 0.07 }
        return max(0, 0.95 * (1 - (p - 0.07) / 0.06))
    }
    private func pop(_ p: Double, at a: Double) -> Double { let q = ramp(p, a, a + 0.1); return q < 0.6 ? q / 0.6 * 1.35 : 1.35 - (q - 0.6) / 0.4 * 0.35 }
}

/// DesignStage as a modifier for a view that already has its design size.
struct StageFit: ViewModifier {
    let size: CGSize
    func body(content: Content) -> some View {
        DesignStage(size: size, maxScale: 1) { content }
    }
}

struct ScoreCardMini: View {
    let score: Int; let tier: ScoreTier; let place: String; let progress: Double
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(tier.title).font(GS.Font.tier).textCase(.uppercase).foregroundStyle(tier.text).padding(.horizontal, 10).frame(height: 26)
                    .background(tier.fill).mask(alignment: .leading) { Rectangle().scaleEffect(x: progress > 0.4 ? 1 : 0, anchor: .leading) }
                Text(verbatim: place).font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
            }
            Spacer()
            HStack(spacing: 4) {
                ForEach(Array(String(score).enumerated()), id: \.offset) { i, ch in
                    Text(String(ch)).font(GS.Font.display(40)).foregroundStyle(.white).frame(width: 38, height: 50)
                        .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 8))
                        .rotation3DEffect(.degrees(progress > 0.5 + Double(i) * 0.15 ? 0 : 90), axis: (1, 0, 0))
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: progress > 0.5 + Double(i) * 0.15)
                }
            }
        }
        .padding(14).frame(width: 342)
        .background(.white, in: RoundedRectangle(cornerRadius: 22)).shadow(color: GS.Palette.ink.opacity(0.16), radius: 15, y: 14)
    }
}

// MARK: - 01c · Get the story

struct StoryStage: View {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        DesignStage(size: CGSize(width: 390, height: 440)) {
            ZStack(alignment: .topLeading) {
                // ticket slides in from the left, tilted −7° (0.7 s at 0.1 s)
                FullTimeTicketMini().rotationEffect(.degrees(-7)).offset(x: on || reduce ? 22 : -420, y: 48)
                    .animation(Curve.out(0.7).delay(0.1), value: on)
                // story card rises with a small overshoot, tilted 3° (0.8 s at 0.55 s)
                StoryCardMini().rotationEffect(.degrees(3)).offset(x: 34, y: on || reduce ? 192 : 760)
                    .animation(.spring(response: 0.62, dampingFraction: 0.74).delay(0.55), value: on)
                RunChip(days: 14).offset(x: 252, y: 32).popIn(1.4)
            }
        }
        .onAppear { on = true }
        .sensoryFeedback(.success, trigger: on) { _, _ in Haptics.enabled }
    }
}

// MARK: - 01d · Your sports

struct SportsPicker: View {
    @Binding var picked: Set<String>
    static let all: [(String, String)] = [("Football", "soccerball"), ("Tennis", "tennisball"), ("Formula 1", "flag.checkered"),
        ("Basketball", "basketball"), ("Athletics", "figure.run"), ("Cycling", "bicycle"), ("Boxing", "figure.boxing"),
        ("Golf", "figure.golf"), ("Cricket", "cricket.ball"), ("Rugby", "figure.rugby"), ("Ice hockey", "hockey.puck"),
        ("Winter sports", "snowflake"), ("Olympics", "medal"), ("Swimming", "figure.pool.swim")]
    @State private var appeared = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: L("onb.sports.kicker", picked.count)).font(GS.Font.label).tracking(1.3).textCase(.uppercase).foregroundStyle(GS.Palette.turf)
                .contentTransition(.numericText())
            Text("onb.sports.title").font(GS.Font.display(46)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
            Text("onb.sports.body").font(.system(size: 15.5)).foregroundStyle(GS.Palette.mute)
            FlowLayout(spacing: 8) {
                ForEach(Array(Self.all.enumerated()), id: \.offset) { i, s in
                    let on = picked.contains(s.0)
                    Button { if on { picked.remove(s.0) } else { picked.insert(s.0) } } label: {
                        Label { Text(verbatim: s.0) } icon: { Image(systemName: s.1) }.font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 44)
                            .foregroundStyle(on ? .white : GS.Palette.ink)
                            .background(on ? GS.Palette.ink : .white, in: Capsule())
                            .overlay(Capsule().stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: 1.5))
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .scaleEffect(appeared ? 1 : 0)
                    .animation(.spring(response: 0.4, dampingFraction: 0.6).delay(0.2 + Double(i) * 0.045), value: appeared)
                    .sensoryFeedback(.selection, trigger: on) { _, _ in Haptics.enabled }
                    .accessibilityIdentifier("sport.\(s.0)")
                }
            }
            .padding(.top, 12)
        }
        .padding(.horizontal, 20).padding(.top, 32)
        .onAppear { appeared = true }
    }
}

// MARK: - Shared bits

struct OnboardingCopy: View {
    let page: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GSLabel(L("onb.\(page).kicker")).riseIn(0.05, duration: 0.45)
            Text(verbatim: L("onb.\(page).title")).font(GS.Font.display(52)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
                .riseIn(0.12, duration: 0.45)
            Text(verbatim: L("onb.\(page).body")).font(.system(size: 16)).foregroundStyle(GS.Palette.mute).fixedSize(horizontal: false, vertical: true)
                .riseIn(0.2, duration: 0.45)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.bottom, 24)
    }
}

extension View {
    /// Rise 18 pt + fade in after a delay, once `on` becomes true.
    func rise(_ on: Bool, delay: Double) -> some View {
        self.opacity(on ? 1 : 0).offset(y: on ? 0 : 18).animation(.easeOut(duration: 0.5).delay(delay), value: on)
    }
}

// 01c pieces: the Full time ticket, the story card and the run chip.
struct FullTimeTicketMini: View {
    private let scores = [903, 985, 812, 610, 905]
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            GSLabel(L("fullTime.label", 214), color: GS.Palette.floodlight)
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                Text(verbatim: "4,215").font(GS.Font.display(54)).foregroundStyle(.white)
                Text(verbatim: "/5,000").font(GS.Font.display(18, .bold)).foregroundStyle(.white.opacity(0.7))
            }
            .padding(.vertical, -8)
            HStack(spacing: 5) { ForEach(scores.indices, id: \.self) { i in TierTile(tier: ScoreTier(score: scores[i]), size: 24).flapIn(0.7 + Double(i) * 0.12, duration: 0.35) } }
        }
        .padding(18).frame(width: 290, height: 140, alignment: .topLeading)
        .background(TurfStripes()).clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: GS.Palette.ink.opacity(0.18), radius: 14, y: 10)
    }
}
struct StoryCardMini: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: "ON TARGET · 849").font(GS.Font.tier).tracking(0.8).foregroundStyle(.white)
                .padding(.horizontal, 10).frame(height: 28).background(GS.Palette.pitch)
                .wipeIn(1.3)
                .offset(x: -18)
            GSLabel("Tennis · Wimbledon · 1877")
            Text(verbatim: "STARTED TO PAY FOR A ROLLER").font(GS.Font.display(28)).foregroundStyle(GS.Palette.ink)
            Text(verbatim: "The club held its first lawn tennis championship in 1877 to buy a pony-drawn roller for its lawns. About 200 people paid a shilling each.")
                .font(.system(size: 13.5)).foregroundStyle(GS.Palette.ink).fixedSize(horizontal: false, vertical: true)
                .wipeIn(1.5, duration: 0.9)
        }
        .padding(18).frame(width: 320, alignment: .topLeading)
        .background(.white, in: RoundedRectangle(cornerRadius: 24))
        .shadow(color: GS.Palette.ink.opacity(0.16), radius: 15, y: 12)
    }
}
struct RunChip: View {
    let days: Int
    var body: some View { RunChipView(days: days, lime: true) }
}
