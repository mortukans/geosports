//  Specials.swift — the free event bundles: shelf on Today (02), the detail screen (02b) and the full list.
//  A Special is a themed set of 5–10 clues about one big event. Free for everyone, played with the normal
//  round (context .special), never touches the run or the tables. Finishing one awards its stamp, shown on Me.

import SwiftUI

enum SpecialStyle {
    static func bg(_ s: String) -> Color {
        switch s {
        case "gold": return GS.Palette.gold
        case "paper": return Color.white
        case "turf": return GS.Palette.turf
        default: return GS.Palette.ink
        }
    }
    static func fg(_ s: String) -> Color { s == "gold" || s == "paper" ? GS.Palette.ink : Color.white }
}

/// Horizontal shelf under the hero card on Today.
struct SpecialsShelf: View {
    let specials: [SpecialDef]
    var progress: (SpecialDef) -> AppState.SpecialProgress
    var open: (SpecialDef) -> Void
    var seeAll: () -> Void
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("specials.title").font(GS.Font.display(30)).textCase(.uppercase)
                Text("specials.free").font(GS.Font.label).tracking(1.1).textCase(.uppercase).padding(.horizontal, 8).frame(height: 22)
                    .background(GS.Palette.floodlight, in: Capsule())
                Spacer()
                Button("specials.seeAll", action: seeAll).font(.system(size: 15, weight: .semibold)).tint(GS.Palette.turf)
                    .accessibilityIdentifier("specials.seeAll")
            }
            .padding(.horizontal, 16)
            Text("specials.sub").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute).padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(specials.enumerated()), id: \.element.id) { i, s in
                        Button { open(s) } label: { SpecialCard(special: s, progress: progress(s)) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("special.\(s.id)")
                            .offset(x: appeared ? 0 : 60).opacity(appeared ? 1 : 0)
                            .animation(.spring(response: 0.55, dampingFraction: 0.85).delay(0.2 + Double(i) * 0.1), value: appeared)
                            .scrollTransition(.interactive, axis: .horizontal) { v, phase in
                                v.scaleEffect(phase.isIdentity ? 1 : 0.94)
                                    .rotation3DEffect(.degrees(phase.value * -8), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                            }
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 10)
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .frame(height: 372)
        }
        .onAppear { appeared = true }
    }
}

/// Host-city positions on the pre-rendered World Cup art (canvas Today/Special, in that art's own points).
enum SpecialPins {
    /// Card art: 240 × 170.
    static let card: [String: CGPoint] = ["NYNJ": .init(x: 222.2, y: 45.5), "MEX": .init(x: 90.2, y: 158.7), "TOR": .init(x: 207.7, y: 31.9),
        "VAN": .init(x: 66.2, y: 5.7), "LA": .init(x: 38.9, y: 80.1), "MIA": .init(x: 175.5, y: 122.3), "SEA": .init(x: 63.2, y: 13.3),
        "DAL": .init(x: 119.2, y: 86.3), "GDL": .init(x: 74.1, y: 151.1), "MTY": .init(x: 94.4, y: 123.9), "ATL": .init(x: 170.5, y: 81.1),
        "BOS": .init(x: 234.9, y: 39.3), "HOU": .init(x: 120.3, y: 102.4), "KC": .init(x: 142.1, y: 54.2), "PHI": .init(x: 216.5, y: 50.0),
        "SF": .init(x: 33.7, y: 62.5)]
    /// Hero art: 390 × 330.
    static let hero: [String: CGPoint] = ["NYNJ": .init(x: 361.1, y: 128.9), "MEX": .init(x: 139.6, y: 318.8), "TOR": .init(x: 336.9, y: 106.1),
        "VAN": .init(x: 99.4, y: 62.1), "LA": .init(x: 53.6, y: 186.9), "MIA": .init(x: 282.7, y: 257.7), "SEA": .init(x: 94.4, y: 74.9),
        "DAL": .init(x: 188.3, y: 197.3), "GDL": .init(x: 112.7, y: 306.0), "MTY": .init(x: 146.7, y: 260.3), "ATL": .init(x: 274.4, y: 188.5),
        "BOS": .init(x: 382.4, y: 118.5), "HOU": .init(x: 190.1, y: 224.3), "KC": .init(x: 226.7, y: 143.5), "PHI": .init(x: 351.5, y: 136.5),
        "SF": .init(x: 44.8, y: 157.4)]
    /// Order the flags drop in on the detail hero: the opener first, the final last.
    static let order = ["MEX", "TOR", "LA", "SEA", "VAN", "SF", "GDL", "MTY", "DAL", "HOU", "KC", "ATL", "MIA", "BOS", "PHI", "NYNJ"]
    static func has(_ special: SpecialDef) -> Bool { special.id == "world-cup-2026" }
}

/// Host dots on the card: pop in one by one (0.8 s + 70 ms each), then pulse (2.4 s, staggered).
struct PulsingHostDots: View {
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let pts = SpecialPins.order.compactMap { SpecialPins.card[$0] }
        return TimelineView(.animation(paused: !MotionEnv.loops(reduce))) { t in
            let e = t.date.timeIntervalSince(start)
            Canvas { ctx, _ in
                for (i, p) in pts.enumerated() {
                    let appear = (reduce || LaunchConfig.isUITest) ? 1 : min(1, max(0, (e - 0.8 - Double(i) * 0.07) / 0.3))
                    if appear <= 0 { continue }
                    let pulsePhase = max(0, e - (1.8 + Double(i % 5) * 0.4))
                    let pulse = MotionEnv.loops(reduce) ? (1 - cos(pulsePhase / 2.4 * 2 * .pi)) / 2 : 0
                    let pop = appear < 1 ? appear * 1.15 : 1
                    let r = 3 * pop * (1 + 0.7 * pulse)
                    var c = ctx
                    c.opacity = 1 - 0.65 * pulse
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r - 1.5, y: p.y - r - 1.5, width: (r + 1.5) * 2, height: (r + 1.5) * 2)), with: .color(GS.Palette.ink))
                    c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(GS.Palette.floodlight))
                }
            }
        }
        .frame(width: 240, height: 170)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The art window of a Special: a pre-rendered atlas image when one is bundled, otherwise big poster type.
struct SpecialArt: View {
    let special: SpecialDef
    var body: some View {
        ZStack {
            if UIImage(named: special.id) != nil {
                Image(special.id).resizable().scaledToFill()
            } else {
                SpecialStyle.fg(special.style).opacity(0.08)
                Text(verbatim: special.poster).font(GS.Font.display(190)).foregroundStyle(SpecialStyle.fg(special.style).opacity(0.9))
                    .minimumScaleFactor(0.3).lineLimit(1).fixedSize().offset(x: 20, y: 6)
            }
        }
        .accessibilityHidden(true)
    }
}

struct SpecialCard: View {
    let special: SpecialDef
    let progress: AppState.SpecialProgress

    var body: some View {
        let fg = SpecialStyle.fg(special.style)
        return VStack(alignment: .leading, spacing: 0) {
            SpecialArt(special: special)
                .frame(width: 240, height: 170)
                .overlay { if SpecialPins.has(special) { PulsingHostDots() } }
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .topLeading) {
                    if special.isNew && progress.played == 0 {
                        Text("specials.new").font(GS.Font.label).tracking(1.1).textCase(.uppercase).padding(.horizontal, 8).frame(height: 22)
                            .background(GS.Palette.floodlight, in: Capsule()).foregroundStyle(GS.Palette.ink).padding(10)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if progress.stamp {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 24)).foregroundStyle(GS.Palette.floodlight).padding(10)
                    }
                }
                .padding(.top, 8)
            Text(verbatim: special.title).font(GS.Font.display(32)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6).padding(.top, 10)
            Text(verbatim: special.meta).font(.system(size: 13.5)).opacity(0.75).lineLimit(1).padding(.top, 2)
            Spacer(minLength: 8)
            if progress.stamp {
                Text("specials.complete").font(GS.Font.display(20)).textCase(.uppercase).foregroundStyle(fg)
                    .frame(maxWidth: .infinity, minHeight: 44).overlay(Capsule().stroke(fg.opacity(0.5), lineWidth: 1.5))
            } else if progress.played == 0 {
                Text("specials.playFree").font(GS.Font.display(22)).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                    .frame(maxWidth: .infinity, minHeight: 44).background(GS.Palette.floodlight, in: Capsule())
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(progress.played), total: Double(max(1, progress.total))).tint(special.style == "ink" || special.style == "turf" ? GS.Palette.floodlight : GS.Palette.ink)
                    Text(verbatim: "\(progress.played)/\(progress.total)").font(GS.Font.data)
                }
                .frame(minHeight: 44)
            }
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 8).padding(.bottom, 16)
        .frame(width: 256, height: 340)
        .background(SpecialStyle.bg(special.style), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(special.style == "paper" ? GS.Palette.line : .clear))
        .shadow(color: GS.Palette.ink.opacity(0.16), radius: 12, y: 10)
        .accessibilityElement(children: .combine)
    }
}

/// 02b · Special detail: hero art, title, blurb, teaser list, PLAY THE SPECIAL.
struct SpecialDetail: View {
    let special: SpecialDef
    let progress: AppState.SpecialProgress
    var play: () -> Void
    @State private var on = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                Group {
                    if UIImage(named: "\(special.id)-hero") != nil {
                        SpecialHero(special: special)
                    } else {
                        ZStack { SpecialStyle.bg(special.style); SpecialArt(special: special) }
                    }
                }
                .frame(height: 300).frame(maxWidth: .infinity).clipped()
                .mask { Circle().scale(on ? 2.2 : 0.01) }
                .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.1), value: on)
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold)).frame(width: 40, height: 40)
                            .background(.white, in: Circle()).foregroundStyle(GS.Palette.ink)
                    }
                    .accessibilityLabel(Text("common.close"))
                    Text("specials.chip").font(GS.Font.label).tracking(1.3).textCase(.uppercase).padding(.horizontal, 10).frame(height: 26)
                        .background(GS.Palette.floodlight, in: Capsule()).foregroundStyle(GS.Palette.ink)
                    Spacer()
                    StampRing(title: special.title, earned: progress.stamp).frame(width: 74, height: 74)
                }
                .padding(.horizontal, 16).padding(.top, 16)
            }
            .background(SpecialStyle.bg(special.style))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    GSLabel("\(special.sport) · \(special.dateLine)").riseIn(0.4, distance: 12)
                    Text(verbatim: special.title).font(GS.Font.display(52)).textCase(.uppercase).lineLimit(2).minimumScaleFactor(0.6)
                        .wipeIn(0.7, duration: 0.5)
                    Text(verbatim: special.blurb).font(.system(size: 16)).foregroundStyle(GS.Palette.mute).riseIn(0.75, distance: 12)
                    GSLabel(L("specials.meta", special.placeIds.count, (special.placeIds.count * 1000).grouped), color: GS.Palette.ink)
                    VStack(spacing: 0) {
                        ForEach(Array(special.teasers.enumerated()), id: \.offset) { i, t in
                            HStack(spacing: 12) {
                                Text(verbatim: "\(i + 1)").font(GS.Font.display(17)).foregroundStyle(.white).frame(width: 26, height: 26)
                                    .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 7))
                                Text(verbatim: t).font(.system(size: 16, weight: .semibold))
                                Spacer()
                                Text(verbatim: "?").font(GS.Font.data).foregroundStyle(GS.Palette.mute)
                            }
                            .frame(height: 46).padding(.horizontal, 14)
                            .riseIn(0.8 + Double(i) * 0.08, distance: 12, duration: 0.35)
                            if i < special.teasers.count - 1 { Divider() }
                        }
                    }
                    .background(.white, in: RoundedRectangle(cornerRadius: 18))
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
            }
            VStack(spacing: 8) {
                Button(action: play) {
                    Text(verbatim: L(progress.stamp ? "specials.review" : progress.played > 0 ? "specials.carryOn" : "specials.play"))
                }
                .buttonStyle(GSButtonStyle())
                .shine(delay: 1.6, period: 2.8)
                .accessibilityIdentifier("special.play")
                .riseIn(0.9, duration: 0.4)
                Text("specials.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20).padding(.bottom, 10)
        }
        .background(GS.Palette.chalk)
        .onAppear { on = true }
    }
}

/// 02b hero: the atlas art revealed by the sheet's circular wipe, with a flag dropping on each host city
/// (90 ms apart, white ripple), the opener and the final bigger and lime.
struct SpecialHero: View {
    let special: SpecialDef
    var body: some View {
        ZStack(alignment: .topLeading) {
            Image("\(special.id)-hero").resizable().frame(width: 390, height: 330)
            if SpecialPins.has(special) {
                ForEach(Array(SpecialPins.order.enumerated()), id: \.offset) { i, key in
                    if let p = SpecialPins.hero[key] {
                        let big = key == "NYNJ" || key == "MEX"
                        RingPulse(size: 18, color: GS.Palette.turf, delay: 1.2 + Double(i) * 0.09, scale: 3).position(p)
                        MiniFlag(height: big ? 30 : 20, pennant: big ? CGSize(width: 22, height: 15) : CGSize(width: 15, height: 10),
                                 fill: big ? GS.Palette.floodlight : .white, delay: 1 + Double(i) * 0.09, dropFrom: -50)
                            .position(x: p.x + (big ? 12 : 8.5), y: p.y - (big ? 15 : 10))
                    }
                }
            }
        }
        .frame(width: 390, height: 330)
        .scaleEffect(0.88, anchor: .top)
        .padding(.top, 30)
    }
}

/// The detail hero's stamp: the event name on a slowly rotating text ring (22 s), lime once earned.
struct StampRing: View {
    let title: String
    let earned: Bool
    @State private var spin = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let text = Array((title.uppercased() + " · STAMP · ").map(String.init))
        return ZStack {
            Circle().fill(earned ? GS.Palette.floodlight : GS.Palette.ink.opacity(0.55))
            Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [3, 4])).foregroundStyle(earned ? GS.Palette.ink : Color.white.opacity(0.7)).padding(4)
            ZStack {
                ForEach(text.indices, id: \.self) { i in
                    Text(verbatim: text[i]).font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(earned ? GS.Palette.ink : Color.white)
                        .offset(y: -27)
                        .rotationEffect(.degrees(Double(i) / Double(text.count) * 360))
                }
            }
            .rotationEffect(.degrees(spin ? 360 : 0))
            Image(systemName: earned ? "flag.fill" : "lock.fill").font(.system(size: 15, weight: .bold))
                .foregroundStyle(earned ? GS.Palette.ink : Color.white)
        }
        .onAppear { if MotionEnv.loops(reduce) { withAnimation(.linear(duration: 22).repeatForever(autoreverses: false)) { spin = true } } }
        .accessibilityLabel(Text(verbatim: L(earned ? "specials.stamp.earned" : "specials.stamp.locked")))
    }
}

/// Dashed "passport" stamp ring. Grey until earned; lime once earned.
struct StampBadge: View {
    let earned: Bool
    var onLight = false
    @State private var spin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        let idle: Color = onLight ? GS.Palette.mute.opacity(0.6) : .white.opacity(0.6)
        return ZStack {
            Circle().fill(earned ? GS.Palette.floodlight : (onLight ? GS.Palette.mint : .black.opacity(0.35)))
            Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [3, 4])).foregroundStyle(earned ? GS.Palette.ink : idle)
                .padding(3)
                .rotationEffect(.degrees(spin ? 360 : 0))
            Image(systemName: earned ? "flag.fill" : "lock.fill").font(.system(size: 16, weight: .bold))
                .foregroundStyle(earned ? GS.Palette.ink : idle)
        }
        .onAppear { if !reduceMotion && !LaunchConfig.isUITest { withAnimation(.linear(duration: 22).repeatForever(autoreverses: false)) { spin = true } } }
        .accessibilityLabel(Text(verbatim: L(earned ? "specials.stamp.earned" : "specials.stamp.locked")))
    }
}

/// "See all": every Special, newest first, with earned stamps.
struct AllSpecialsView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(app.content.specials) { s in
                        let p = app.progress(s)
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { app.openSpecial = s }
                        } label: {
                            HStack(spacing: 14) {
                                SpecialArt(special: s).frame(width: 84, height: 64).background(SpecialStyle.bg(s.style)).clipShape(RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(verbatim: s.title).font(GS.Font.display(24)).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                                    Text(verbatim: s.meta).font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
                                }
                                Spacer()
                                if p.stamp { StampBadge(earned: true, onLight: true).frame(width: 40, height: 40) }
                                else if p.played > 0 { Text(verbatim: "\(p.played)/\(p.total)").font(GS.Font.data).foregroundStyle(GS.Palette.mute) }
                                else { Image(systemName: "chevron.right").foregroundStyle(GS.Palette.mute) }
                            }
                            .padding(12).gsCard(radius: 20)
                        }
                        .buttonStyle(.plain)
                    }
                    Text("specials.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).padding(.top, 6)
                }
                .padding(16)
            }
            .background(GS.Palette.chalk)
            .navigationTitle(Text("specials.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("common.close") { dismiss() } } }
        }
    }
}
