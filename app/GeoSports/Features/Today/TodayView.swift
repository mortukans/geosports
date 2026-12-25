//  TodayView.swift — board 02. Matchday number, the run, one KICK OFF button, the Specials shelf.

import SwiftUI

struct TodayView: View {
    @Environment(AppState.self) private var app
    @State private var showAllSpecials = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                if app.store.db.run.justEnded(on: app.today) && app.todayResult == nil { runEnded }
                if app.todayPlaces.isEmpty {
                    StateCard(title: "state.offline.title", message: "error.load", action: "common.tryAgain") { app.clockTick += 1 }
                } else if let result = app.todayResult {
                    fullTimeCard(result).riseIn(0.15)
                } else {
                    kickOffCard.riseIn(0.15)
                }
                if !app.seasonal.isEmpty {
                    SpecialsShelf(specials: app.seasonal, title: "specials.christmas.title", sub: "specials.christmas.sub", symbol: "snowflake",
                                  progress: { app.progress($0) }, open: { app.openSpecial = $0 })
                        .padding(.horizontal, -16)
                        .accessibilityIdentifier("today.christmas")
                }
                SpecialsShelf(specials: app.shelf, progress: { app.progress($0) }, open: { app.openSpecial = $0 }, seeAll: { showAllSpecials = true })
                    .padding(.horizontal, -16)
                bottomCards.riseIn(0.5)
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { app.feedback.currentScreen = "today" }
        .sheet(isPresented: $showAllSpecials) { AllSpecialsView().environment(app) }
    }

    // MARK: header + number

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                GSLabel(DayClock.shortLabel(app.today), color: GS.Palette.ink)
                Spacer()
                RunChipView(days: app.run)
            }
            .accessibilityElement(children: .combine)
            // Yesterday's best flag (option E): the matchday number moved into the ticket below.
            let best = app.bestFlag
            YesterdayBestFlag(best: best.flag, isToday: best.isToday, isNew: best.isNew) {
                if let f = best.flag { app.openDay(f.day) }
            }
            .padding(.top, 10)
        }
    }

    private var runEnded: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: L("state.runEnded.title", app.store.db.run.current)).font(GS.Font.display(26)).textCase(.uppercase)
            Text(verbatim: L("state.runEnded.body", app.store.db.run.best)).font(.system(size: 15)).foregroundStyle(GS.Palette.mute)
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .gsCard()
    }

    // MARK: hero card

    private var kickOffCard: some View {
        let progress = app.todayProgress
        return VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        GSLabel(text: "today.five", color: GS.Palette.floodlight)
                        Text(verbatim: L("today.matchday", app.todayNumber)).font(GS.Font.display(40)).textCase(.uppercase)
                            .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)      // two lines pushed KICK OFF under the tab bar on small iPhones
                            .accessibilityIdentifier("today.number")
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 8)
                    Text("today.five.sub").font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.trailing).frame(maxWidth: 110, alignment: .trailing)
                }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Array(app.todayPlaces.enumerated()), id: \.element.id) { i, p in
                        VStack(spacing: 8) {
                            Image(systemName: i < progress ? "checkmark" : SportIcon.symbol(p.sport))
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(i < progress ? GS.Palette.ink : .white)
                                .frame(width: 52, height: 52)
                                .background(i < progress ? GS.Palette.floodlight : .white.opacity(0.12), in: Circle())
                                .overlay(Circle().stroke(.white.opacity(i < progress ? 0 : 0.35), lineWidth: 1))
                            Text(verbatim: p.sport).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 18)
            TicketDivider()
            Button { app.playToday() } label: {
                Text(verbatim: progress == 0 ? L("today.cta") : L("today.carryOn", progress + 1))
            }
            .buttonStyle(GSButtonStyle(fill: GS.Palette.floodlight, text: GS.Palette.ink))
            .shine(delay: 1.2, period: 2.8)
            .accessibilityIdentifier("today.kickoff")
            .padding(20)
        }
        .background(TurfStripes())
        .clipShape(RoundedRectangle(cornerRadius: 28))
    }

    private func fullTimeCard(_ result: DayResult) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                GSLabel(L("fullTime.label", result.number), color: GS.Palette.floodlight)
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    Text(verbatim: result.total.grouped).font(GS.Font.display(88)).foregroundStyle(.white)
                    Text("fullTime.outOf").font(GS.Font.display(26, .bold)).foregroundStyle(.white.opacity(0.7))
                }
                .padding(.vertical, -10)
                HStack(spacing: 6) { ForEach(Array(result.scores.enumerated()), id: \.offset) { _, s in TierTile(tier: ScoreTier(score: s), size: 26) } }
            }
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { app.playToday() }
            TicketDivider()
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    GSLabel(text: "today.next.label", color: .white.opacity(0.75))
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        Text(verbatim: DayClock.countdown(from: DayClock.nowOverride ?? t.date))
                            .font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundStyle(.white)
                            .contentTransition(.numericText())
                    }
                }
                Spacer()
                ShareScoreButton(data: .matchday(result.number, day: result.day, scores: result.scores, run: app.run)) {
                    Label("fullTime.share.short", systemImage: "square.and.arrow.up").font(GS.Font.display(20)).tracking(1)
                        .textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                        .padding(.horizontal, 20).frame(height: 48).background(GS.Palette.floodlight, in: Capsule())
                }
                .accessibilityIdentifier("today.share")
            }
            .padding(20)
        }
        .background(TurfStripes())
        .clipShape(RoundedRectangle(cornerRadius: 28))
    }

    // MARK: yesterday + best day

    private var bottomCards: some View {
        HStack(alignment: .top, spacing: 12) {
            let y = app.yesterday
            let yNumber = DayClock.number(for: y)
            if yNumber >= 1 {
                Button { app.openDay(y) } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        GSLabel(L("today.yesterday", yNumber), color: GS.Palette.mute)
                        if let r = app.store.db.dayResults[y] {
                            Text(verbatim: r.total.grouped).font(GS.Font.display(36)).foregroundStyle(GS.Palette.ink)
                            HStack(spacing: 4) { ForEach(Array(r.scores.enumerated()), id: \.offset) { _, s in TierTile(tier: ScoreTier(score: s), size: 18) } }
                        } else {
                            Text("today.yesterday.play").font(GS.Font.display(26)).textCase(.uppercase).foregroundStyle(GS.Palette.turf)
                            Text("today.yesterday.sub").font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
                    .gsCard()
                }
                .buttonStyle(.plain)
            }
            VStack(alignment: .leading, spacing: 8) {
                GSLabel(text: "today.best", color: GS.Palette.mute)
                if let best = app.store.onTimeResults.max(by: { $0.total < $1.total }) {
                    Text(verbatim: best.total.grouped).font(GS.Font.display(36)).foregroundStyle(GS.Palette.ink)
                    Text(verbatim: L("today.best.sub", best.number)).font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
                } else {
                    Text(verbatim: "–").font(GS.Font.display(36)).foregroundStyle(GS.Palette.mute)
                    Text("today.best.empty").font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
                }
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .gsCard()
        }
    }
}

/// The dashed tear line of a ticket, with a notch at each end.
struct TicketDivider: View {
    var notch: Color = GS.Palette.chalk
    var body: some View {
        ZStack {
            Line().stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])).frame(height: 1).padding(.horizontal, 18)
            HStack {
                Circle().fill(notch).frame(width: 24, height: 24).offset(x: -12)
                Spacer()
                Circle().fill(notch).frame(width: 24, height: 24).offset(x: 12)
            }
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }
    struct Line: Shape {
        func path(in r: CGRect) -> Path { Path { p in p.move(to: CGPoint(x: 0, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
    }
}

/// Board 17: a message card with one action (offline, load error).
struct StateCard: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let action: LocalizedStringKey
    var run: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(GS.Font.display(34)).textCase(.uppercase)
            Text(message).font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
            Button(action, action: run).buttonStyle(GSButtonStyle(fill: GS.Palette.ink)).padding(.top, 6)
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .gsCard()
    }
}
