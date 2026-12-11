//  Specials.swift — the free event bundles: shelf on Today (02) and the detail screen (02b).
//  A Special is a themed set of 5–10 clues about one big event (World Cup 2026, Ali's big nights…).
//  Free for everyone, played with the normal RoundModel (context .special), never touches the run or tables.
//  Finishing one awards its stamp, shown on Me.

import SwiftUI

struct Special: Identifiable, Codable, Hashable {
    let id: UUID
    let slug: String                // "world-cup-2026"
    let title: String               // "World Cup 2026"
    let sport: String               // "Football"
    let blurb: String
    let meta: String                // "16 host cities · 8 clues · 1 stamp"
    let clueCount: Int
    let style: Style                // card colourway
    let art: String                 // asset name: pre-rendered atlas region (e.g. "world-cup-2026") or poster art
    let pins: [CGPoint]             // card-art coordinates for the pulsing dots (0…1 of the art size)
    let isNew: Bool
    var played: Int                 // clues locked so far
    var stampEarned: Bool
    let teasers: [String]           // "Opening night", "Canada kicks off at home", … (never answers)

    enum Style: String, Codable { case ink, gold, paper, turf
        var bg: Color { switch self { case .ink: GS.Palette.ink; case .gold: GS.Palette.gold; case .paper: .white; case .turf: GS.Palette.turf } }
        var fg: Color { switch self { case .ink, .turf: .white; default: GS.Palette.ink } }
    }
}

/// Horizontal shelf under the hero card on Today.
struct SpecialsShelf: View {
    let specials: [Special]
    var open: (Special) -> Void
    @State private var appeared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("specials.title").font(GS.Font.display(28))
                Text("specials.free").font(GS.Font.label).tracking(1.1).padding(.horizontal, 8).frame(height: 22)
                    .background(GS.Palette.floodlight, in: Capsule())
                Spacer()
                Button("specials.seeAll") { }.font(.system(size: 15, weight: .semibold)).tint(GS.Palette.turf)
            }
            Text("specials.sub").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(specials.enumerated()), id: \.element.id) { i, s in
                        Button { open(s) } label: { SpecialCard(special: s) }
                            .buttonStyle(.plain)
                            .offset(x: appeared ? 0 : 60).opacity(appeared ? 1 : 0)
                            .animation(.spring(response: 0.55, dampingFraction: 0.85).delay(0.35 + Double(i) * 0.1), value: appeared)
                            .scrollTransition(.interactive, axis: .horizontal) { v, phase in
                                v.scaleEffect(phase.isIdentity ? 1 : 0.94).rotation3DEffect(.degrees(phase.value * -8), axis: (0, 1, 0))
                            }
                    }
                }
                .scrollTargetLayout()
                .padding(.vertical, 8)
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .padding(.horizontal, -16)
        }
        .padding(.horizontal, 16)
        .onAppear { appeared = true }
    }
}

struct SpecialCard: View {
    let special: Special
    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(special.art).resizable().frame(width: 240, height: 170).offset(x: 8, y: 28)
            PulsingPins(points: special.pins, size: CGSize(width: 240, height: 170)).offset(x: 8, y: 28)
            HStack {
                if special.isNew { Text("specials.new").font(GS.Font.label).padding(.horizontal, 8).frame(height: 22)
                    .background(GS.Palette.floodlight, in: Capsule()).foregroundStyle(GS.Palette.ink) }
                Spacer()
                Text(verbatim: special.sport.uppercased()).font(GS.Font.label).tracking(1.1).opacity(0.6)
            }
            .padding(16)
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: special.title.uppercased()).font(GS.Font.display(32)).lineLimit(2)
                Text(verbatim: special.meta).font(.system(size: 13.5)).opacity(0.75)
                Spacer()
                if special.played == 0 {
                    Text("specials.playFree").font(GS.Font.display(20)).foregroundStyle(GS.Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 40).background(GS.Palette.floodlight, in: Capsule())
                } else {
                    ProgressView(value: Double(special.played), total: Double(special.clueCount)).tint(special.style.fg)
                    Text(verbatim: "\(special.played)/\(special.clueCount)").font(GS.Font.data)
                }
            }
            .padding(.horizontal, 18).padding(.top, 196).padding(.bottom, 16)
        }
        .foregroundStyle(special.style.fg)
        .frame(width: 256, height: 340)
        .background(special.style.bg, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).stroke(special.style == .paper ? GS.Palette.line : .clear))
        .shadow(color: GS.Palette.ink.opacity(0.16), radius: 15, y: 14)
        .accessibilityElement(children: .combine)
    }
}

/// Host-city dots that pop in, then pulse (2.4 s, staggered).
struct PulsingPins: View {
    let points: [CGPoint]; let size: CGSize
    var body: some View {
        TimelineView(.animation) { t in
            Canvas { ctx, _ in
                for (i, p) in points.enumerated() {
                    let q = (t.date.timeIntervalSinceReferenceDate + Double(i % 5) * 0.4).truncatingRemainder(dividingBy: 2.4) / 2.4
                    let s = 1 + 0.7 * sin(q * .pi)
                    let r = 3.5 * s, c = CGPoint(x: p.x * size.width, y: p.y * size.height)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r - 2, y: c.y - r - 2, width: (r + 2) * 2, height: (r + 2) * 2)), with: .color(GS.Palette.ink))
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(1.35 - 0.65 * s)))
                }
            }
        }
        .frame(width: size.width, height: size.height).allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// 02b · Special detail: ink hero with flags dropping on every host city, rotating stamp, teaser list, PLAY THE SPECIAL.
struct SpecialDetail: View {
    let special: Special
    var play: () -> Void
    @State private var on = false
    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                Image("\(special.art)-hero").resizable().scaledToFit().padding(.top, 34)
                    .mask { Circle().scale(on ? 1.6 : 0.01) }
                    .animation(.timingCurve(0.2, 0.8, 0.2, 1, duration: 1.3), value: on)
                StampBadge(title: special.title, earned: special.stampEarned).frame(width: 70, height: 70).padding(16)
            }
            .frame(height: 350).frame(maxWidth: .infinity).background(GS.Palette.ink)
            VStack(alignment: .leading, spacing: 10) {
                GSLabel(text: LocalizedStringKey(special.sport.uppercased()))
                Text(verbatim: special.title.uppercased()).font(GS.Font.display(52))
                Text(verbatim: special.blurb).foregroundStyle(GS.Palette.mute)
                VStack(spacing: 0) {
                    ForEach(Array(special.teasers.enumerated()), id: \.offset) { i, t in
                        HStack { Text(verbatim: "\(i + 1)").font(GS.Font.display(17)).foregroundStyle(.white).frame(width: 26, height: 26)
                            .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: 7)); Text(verbatim: t); Spacer(); Text(verbatim: "?") }
                            .frame(height: 46).padding(.horizontal, 14)
                        if i < special.teasers.count - 1 { Divider() }
                    }
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 18))
                Spacer()
                Button("specials.play", action: play).buttonStyle(GSButtonStyle())
                Text("specials.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).frame(maxWidth: .infinity)
            }
            .padding(20)
            .background(GS.Palette.chalk, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30))
            .offset(y: -28)
        }
        .background(GS.Palette.chalk).ignoresSafeArea(edges: .top)
        .onAppear { on = true }
    }
}

/// Circular "passport" stamp with the event name on a rotating text ring. Grey until earned; lime once earned (shown on Me).
struct StampBadge: View {
    let title: String; let earned: Bool
    @State private var spin = false
    var body: some View {
        ZStack {
            Circle().strokeBorder(style: .init(lineWidth: 1.5, dash: [3, 4])).foregroundStyle(earned ? GS.Palette.floodlight : .white.opacity(0.35))
            Image(systemName: earned ? "flag.fill" : "lock.fill").foregroundStyle(earned ? GS.Palette.floodlight : .white.opacity(0.5))
        }
        .rotationEffect(.degrees(spin ? 360 : 0))
        .onAppear { withAnimation(.linear(duration: 22).repeatForever(autoreverses: false)) { spin = true } }
        .accessibilityLabel(Text(earned ? "specials.stamp.earned" : "specials.stamp.locked"))
    }
}
