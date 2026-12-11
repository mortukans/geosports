//  MeView.swift — board 13. Name, the run, every flag on a small world, how the flags landed, stamps.

import SwiftUI
import CoreLocation

struct MeView: View {
    @Environment(AppState.self) private var app
    @State private var showSettings = false

    private var guesses: [GuessRecord] { app.store.allGuesses }
    private var results: [DayResult] { app.store.onTimeResults }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                statTiles
                flagsCard
                tiersCard
                stampsCard
                if app.isGuest { guestCard }
                if !app.isPro { ticketBanner }
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .navigationDestination(isPresented: $showSettings) { SettingsView() }
        .onAppear {
            app.feedback.currentScreen = "me"
            if LaunchConfig.isUITest && LaunchConfig.open == "settings" { showSettings = true }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Avatar(name: app.displayName, size: 56)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: app.displayName).font(GS.Font.display(34)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
                Text(verbatim: L("me.since", since, results.count)).font(.system(size: 14)).foregroundStyle(GS.Palette.mute)
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape").font(.system(size: 18, weight: .medium)).foregroundStyle(GS.Palette.ink)
                    .frame(width: 44, height: 44).background(.white, in: Circle())
            }
            .accessibilityLabel(Text("settings.title"))
            .accessibilityIdentifier("me.settings")
        }
    }

    private var since: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_GB"); f.dateFormat = "LLLL"
        return f.string(from: app.store.db.profile.createdAt)
    }

    private var statTiles: some View {
        let avg = results.isEmpty ? 0 : results.map(\.total).reduce(0, +) / results.count
        return HStack(spacing: 8) {
            stat("\(app.run)", "me.stat.run", fill: GS.Palette.floodlight, fg: GS.Palette.ink)
            stat("\(app.store.db.run.best)", "me.stat.best", fill: .white, fg: GS.Palette.ink)
            stat("\(results.count)", "me.stat.played", fill: .white, fg: GS.Palette.ink)
            stat(avg.grouped, "me.stat.average", fill: GS.Palette.ink, fg: .white)
        }
    }
    private func stat(_ value: String, _ key: LocalizedStringKey, fill: Color, fg: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(GS.Font.display(34)).lineLimit(1).minimumScaleFactor(0.5)
            Text(key).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(fg)
        .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }

    // MARK: every flag on the world

    private var flagsCard: some View {
        let closest = guesses.min { $0.km < $1.km }
        let closestName = closest.flatMap { app.content.places[$0.placeID]?.answer }
        return VStack(alignment: .leading, spacing: 0) {
            GSLabel(L("me.flags", guesses.count), color: GS.Palette.ink).padding(14)
            GeometryReader { geo in
                let cam = MapCamera.wholeWorld(width: geo.size.width)
                ZStack {
                    Canvas { ctx, size in AtlasRenderer.drawMap(&ctx, size: size, cam: cam, data: AtlasData.shared) }
                    FlagDots(guesses: guesses, cam: cam)
                }
            }
            .frame(height: 170)
            .background(AtlasStyle.current.sea)
            .accessibilityHidden(true)
            if let closest, let closestName {
                Text(verbatim: L("me.closest", closest.km.grouped, closestName)).font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
                    .frame(maxWidth: .infinity, alignment: .trailing).padding(.horizontal, 14).padding(.vertical, 10)
            }
        }
        .gsCard()
        .clipShape(RoundedRectangle(cornerRadius: GS.Radius.card))
    }

    // MARK: tiers + best sport

    private var tiersCard: some View {
        let counts = ScoreTier.allCases.map { tier in (tier, guesses.filter { ScoreTier(score: $0.score) == tier }.count) }
        let top = max(1, counts.map(\.1).max() ?? 1)
        let bySport = Dictionary(grouping: guesses, by: \.sport).filter { $0.value.count >= 2 }
            .mapValues { $0.map(\.score).reduce(0, +) / $0.count }
        let best = bySport.max { $0.value < $1.value }
        return VStack(alignment: .leading, spacing: 10) {
            GSLabel(text: "me.tiers", color: GS.Palette.ink)
            ForEach(Array(counts.enumerated()), id: \.offset) { i, c in
                HStack(spacing: 10) {
                    Text(verbatim: c.0.name.uppercased()).font(GS.Font.display(17, .extraBold)).frame(width: 104, alignment: .leading)
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(GS.Palette.hairline)
                            Capsule().fill(c.0.fill).frame(width: max(c.1 > 0 ? 10 : 0, g.size.width * CGFloat(c.1) / CGFloat(top)))
                                .modifier(GrowX(delay: 0.2 + Double(i) * 0.08))
                        }
                    }
                    .frame(height: 12)
                    Text(verbatim: "\(c.1)").font(GS.Font.data).frame(width: 34, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
            }
            Divider().padding(.vertical, 2)
            HStack {
                Text("me.bestSport").font(.system(size: 15)).foregroundStyle(GS.Palette.mute)
                Spacer()
                Text(verbatim: best.map { L("me.bestSport.value", $0.key, $0.value) } ?? "–").font(.system(size: 15, weight: .bold))
            }
        }
        .padding(16).gsCard()
    }

    // MARK: stamps

    private var stampsCard: some View {
        let all = app.content.specials
        let earned = all.filter { app.store.db.stamps[$0.id] != nil }.count
        return VStack(alignment: .leading, spacing: 10) {
            GSLabel(L("me.stamps", earned, all.count), color: GS.Palette.ink)
            // one stamp per Special: a wrapping grid, so more Specials never widen the screen
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 10, alignment: .top)], alignment: .leading, spacing: 12) {
                ForEach(all) { s in
                    VStack(spacing: 4) {
                        StampBadge(earned: app.store.db.stamps[s.id] != nil, onLight: true).frame(width: 52, height: 52)
                        Text(verbatim: s.title).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(GS.Palette.mute)
                            .lineLimit(2).multilineTextAlignment(.center)
                            .frame(width: 76)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).gsCard()
    }

    private var guestCard: some View {
        Button { app.showLogin = true } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("me.save.title").font(GS.Font.display(24)).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                    Text("me.save.sub").font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute)
                }
                Spacer()
                Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold)).foregroundStyle(GS.Palette.turf)
            }
            .padding(16).gsCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("me.signIn")
    }

    private var ticketBanner: some View {
        Button { app.paywallSource = "me" } label: {
            HStack {
                Text("me.getTicket").font(GS.Font.display(24)).textCase(.uppercase).foregroundStyle(.white)
                Spacer()
                Text("me.trial").font(.system(size: 14, weight: .bold)).foregroundStyle(GS.Palette.floodlight)
            }
            .padding(.horizontal, 18).frame(height: 60)
            .background(TurfStripes()).clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("me.ticket")
    }
}

/// Every flag the player planted, as lime dots that blink slowly out of step (2.6 s).
private struct FlagDots: View {
    let guesses: [GuessRecord]
    let cam: MapCamera
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: !MotionEnv.loops(reduce))) { t in
            let e = t.date.timeIntervalSince(start)
            Canvas { ctx, size in
                for (i, g) in guesses.enumerated() {
                    let p = cam.point(for: CLLocationCoordinate2D(latitude: g.lat, longitude: g.lon), in: size)
                    var c = ctx
                    if MotionEnv.loops(reduce) {
                        let phase = (e + Double(i % 9) * 0.29) / 2.6 * 2 * .pi
                        c.opacity = 1 - 0.65 * (1 - cos(phase)) / 2
                    }
                    c.fill(Path(ellipseIn: CGRect(x: p.x - 3.5, y: p.y - 3.5, width: 7, height: 7)), with: .color(GS.Palette.ink))
                    c.fill(Path(ellipseIn: CGRect(x: p.x - 2.2, y: p.y - 2.2, width: 4.4, height: 4.4)), with: .color(GS.Palette.floodlight))
                }
            }
        }
    }
}

/// grow: scaleX 0 → 1 from the leading edge.
private struct GrowX: ViewModifier {
    let delay: Double
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content.scaleEffect(x: on || reduce ? 1 : 0.001, anchor: .leading)
            .onAppear { withAnimation(Curve.out(0.7).delay(delay)) { on = true } }
    }
}
