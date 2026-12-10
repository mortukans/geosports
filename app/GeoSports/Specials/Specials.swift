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
                                v.scaleEffect(phase.isIdentity ? 1 : 0.95)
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
                .frame(width: 240, height: 170).clipShape(RoundedRectangle(cornerRadius: 18))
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
                        Image("\(special.id)-hero").resizable().scaledToFill()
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
                    StampBadge(earned: progress.stamp).frame(width: 56, height: 56)
                }
                .padding(.horizontal, 16).padding(.top, 16)
            }
            .background(SpecialStyle.bg(special.style))
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    GSLabel("\(special.sport) · \(special.dateLine)")
                    Text(verbatim: special.title).font(GS.Font.display(52)).textCase(.uppercase).lineLimit(2).minimumScaleFactor(0.6)
                    Text(verbatim: special.blurb).font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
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
                .accessibilityIdentifier("special.play")
                Text("specials.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20).padding(.bottom, 10)
        }
        .background(GS.Palette.chalk)
        .onAppear { on = true }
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
