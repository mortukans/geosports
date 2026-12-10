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
                    .id(page)
                    .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                                      removal: .move(edge: .leading).combined(with: .opacity)))
                    Spacer(minLength: 0)
                    if page < 4 { OnboardingCopy(page: page).id("copy\(page)") }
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

/// Two floodlight beams sweeping slowly from the top corners.
struct Floodlights: View {
    @State private var swing = false
    var body: some View {
        GeometryReader { g in
            ZStack {
                beam.rotationEffect(.degrees(swing ? -6 : -24), anchor: .top).position(x: 40, y: g.size.height / 2)
                beam.rotationEffect(.degrees(swing ? 6 : 24), anchor: .top).position(x: g.size.width - 40, y: g.size.height / 2)
            }
        }
        .allowsHitTesting(false).ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: true)) { swing = true } }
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

// MARK: - 01a · Read the clue

struct ClueStage: View {
    private let sports = ["FOOTBALL", "TENNIS", "FORMULA 1", "BOXING", "CRICKET", "ATHLETICS"]
    private let clue = "The oldest tennis tournament in the world has been played here since 1877."
    @State private var index = 0
    @State private var wordsShown = 0
    var body: some View {
        VStack(spacing: 18) {
            GSLabel(text: "onb.clue.kicker").padding(.top, 34)
            Text(verbatim: sports[index])                                  // split-flap ticker
                .font(GS.Font.display(54)).foregroundStyle(GS.Palette.floodlight)
                .lineLimit(1).minimumScaleFactor(0.5)
                .id(index)
                .transition(.asymmetric(insertion: .move(edge: .bottom), removal: .move(edge: .top)))
                .frame(width: 300, height: 84).clipped()
                .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 16))
                .overlay { Rectangle().fill(GS.Palette.chalk).frame(height: 2) }
                .shadow(color: GS.Palette.ink.opacity(0.22), radius: 17, y: 16)
            VStack(alignment: .leading, spacing: 8) {
                GSLabel(text: "onb.clue.label")
                WrappingWords(words: clue.split(separator: " ").map(String.init), shown: wordsShown)
            }
            .padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: GS.Radius.card))
            .padding(.horizontal, 24)
        }
        .task {
            for i in 1...14 { try? await Task.sleep(for: .milliseconds(i == 1 ? 800 : 90)); withAnimation(.easeOut(duration: 0.35)) { wordsShown = i } }
        }
        .task {
            while !Task.isCancelled { try? await Task.sleep(for: .seconds(1.5)); withAnimation(.timingCurve(0.7, 0, 0.3, 1, duration: 0.35)) { index = (index + 1) % sports.count } }
        }
        .sensoryFeedback(.selection, trigger: index) { _, _ in Haptics.enabled }
    }
}

/// Words fade up one by one (blur 3 → 0, y 8 → 0).
struct WrappingWords: View {
    let words: [String]; let shown: Int
    var body: some View {
        FlowLayout(spacing: 5) {
            ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                Text(verbatim: w).font(.system(size: 21, weight: .semibold))
                    .opacity(i < shown ? 1 : 0).blur(radius: i < shown ? 0 : 3).offset(y: i < shown ? 0 : 8)
            }
        }
        .accessibilityElement().accessibilityLabel(Text(verbatim: words.joined(separator: " ")))
    }
}

// MARK: - 01b · Plant your flag (6 s loop, matches the canvas keyframes)

struct FlagStage: View {
    // Positions in a 390 × 520 stage; map image "onb-map" (pre-rendered atlas with labels, Paris → Wimbledon, zoom 11).
    // Or render it live: AtlasMap(model: MapModel(camera: …), interactive: false) — same look as the round.
    private let flag = CGPoint(x: 227, y: 340), answer = CGPoint(x: 163, y: 260)
    var body: some View {
        TimelineView(.animation) { t in
            let p = LaunchConfig.isUITest ? 0.86 : t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6     // 0…1
            ZStack(alignment: .topLeading) {
                Image("onb-map").resizable().frame(width: 390, height: 520)
                Path { $0.move(to: flag); $0.addLine(to: answer) }
                    .trim(from: 0, to: ramp(p, 0.46, 0.58)).stroke(GS.Palette.ink, style: .init(lineWidth: 3, lineCap: .round))
                AnswerSpot().scaleEffect(pop(p, at: 0.38)).position(answer)
                FlagPin(plantID: Int(t.date.timeIntervalSinceReferenceDate / 6), flutter: false).position(x: flag.x + 20, y: flag.y - 20)
                    .opacity(p > 0.13 && p < 0.95 ? 1 : 0)
                Text(verbatim: "328 KM").font(GS.Font.data.weight(.bold)).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 4).background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 8))
                    .opacity(ramp(p, 0.58, 0.63)).position(x: 135, y: 302)
                ScoreCardMini(score: 849, tier: .onTarget, place: "Wimbledon, London", progress: ramp(p, 0.6, 0.8))
                    .offset(y: (1 - ramp(p, 0.6, 0.68)) * 130).position(x: 195, y: 470)
            }
            .frame(width: 390, height: 520).clipped()
        }
        .frame(width: 390, height: 520)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .scaleEffect(0.74, anchor: .top).frame(height: 520 * 0.74)
        .frame(maxWidth: .infinity).padding(.top, 10)
        .accessibilityElement().accessibilityLabel(Text("onb.flag.a11y"))
    }
    private func ramp(_ p: Double, _ a: Double, _ b: Double) -> Double { p > 0.95 ? 0 : min(1, max(0, (p - a) / (b - a))) }
    private func pop(_ p: Double, at a: Double) -> Double { let q = ramp(p, a, a + 0.1); return q < 0.6 ? q / 0.6 * 1.35 : 1.35 - (q - 0.6) / 0.4 * 0.35 }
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
    var body: some View {
        ZStack(alignment: .topLeading) {
            FullTimeTicketMini().rotationEffect(.degrees(-7)).offset(x: on ? 22 : -420, y: 118)
                .animation(.spring(response: 0.7, dampingFraction: 0.8).delay(0.1), value: on)
            StoryCardMini().rotationEffect(.degrees(3)).offset(x: 34, y: on ? 262 : 900)
                .animation(.spring(response: 0.8, dampingFraction: 0.75).delay(0.55), value: on)
            RunChip(days: 14).scaleEffect(on ? 1 : 0).offset(x: 260, y: 104)
                .animation(.spring(response: 0.45, dampingFraction: 0.55).delay(1.4), value: on)
        }
        .frame(maxWidth: .infinity, maxHeight: 430, alignment: .topLeading)
        .offset(y: -70)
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
            Text("onb.sports.title").font(GS.Font.display(46)).textCase(.uppercase)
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
            GSLabel(L("onb.\(page).kicker"))
            Text(verbatim: L("onb.\(page).title")).font(GS.Font.display(52)).textCase(.uppercase)
            Text(verbatim: L("onb.\(page).body")).font(.system(size: 16)).foregroundStyle(GS.Palette.mute).fixedSize(horizontal: false, vertical: true)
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
            HStack(spacing: 5) { ForEach(scores.indices, id: \.self) { i in TierTile(tier: ScoreTier(score: scores[i]), size: 24) } }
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
                .padding(.horizontal, 10).frame(height: 28).background(GS.Palette.pitch).offset(x: -18)
            GSLabel("Tennis · Wimbledon · 1877")
            Text(verbatim: "STARTED TO PAY FOR A ROLLER").font(GS.Font.display(28)).foregroundStyle(GS.Palette.ink)
            Text(verbatim: "The club held its first lawn tennis championship in 1877 to buy a pony-drawn roller for its lawns. About 200 people paid a shilling each.")
                .font(.system(size: 13.5)).foregroundStyle(GS.Palette.ink).fixedSize(horizontal: false, vertical: true)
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
