//  TableView.swift — boards 09 and 10. Friends | World, Today · Week · Season.
//  With online play the rows come from the server (`leaderboard`); without it (tests, offline builds) the table
//  shows your own row from the in-app database and says that friends arrive with online play.

import SwiftUI

/// The rows of the last answer, and the table (scope, period and day) they belong to.
struct LoadedTable {
    private var key = ""
    private var rows: [LeaderRow] = []
    /// Nil while another table's points are all there is: those never show under this heading.
    func rows(for wanted: String) -> [LeaderRow]? { key == wanted ? rows : nil }
    /// A late answer for a table the player has already left is dropped.
    mutating func accept(_ new: [LeaderRow], for asked: String, showing: String) {
        if asked == showing { key = asked; rows = new }
    }
}

struct TableView: View {
    @Environment(AppState.self) private var app
    @State private var scope = 0          // 0 friends, 1 world
    @State private var period = 0         // 0 today, 1 week, 2 season
    @State private var showScoring = false
    @State private var loadedTable = LoadedTable()
    private var tableKey: String { "\(scope)-\(period)-\(app.today)" }
    private var shownRows: [LeaderRow]? { loadedTable.rows(for: tableKey) }
    @State private var loadFailed = false
    @State private var addingFriend = false
    @State private var codeInput = ""
    /// Rows come from the server (or the screenshot demo) instead of the in-app database.
    private var live: Bool { app.online != nil || Self.demo }
    static var demo: Bool { LaunchConfig.value("-demoTable") == "YES" }
    static func demoRows(you: String, today: Bool, yourPoints: Int) -> [LeaderRow] {
        let names = ["tifosi88", "sofia_m", "JK_Riga", "lukas_k", "offside_trap", "emils_v", "pitchside_anna", "GoalLineGeo", "bigsam_23", "netcord"]
        let pts = today ? [4448, 4302, 3977, 3610, 3388, 3152, 2940, 2611, 2285, 1856] : [12060, 11410, 10388, 9598, 8872, 8069, 7421, 6329, 5742, 4516]
        var all = zip(names, pts).map { (name: $0, points: $1, you: false) }
        all.append((name: you, points: today ? yourPoints : yourPoints * 3, you: true))
        all.sort { $0.points > $1.points }
        return all.enumerated().map { i, r in
            LeaderRow(pos: i + 1, player: r.you ? "you" : r.name, name: r.name, days: today ? 1 : 3, points: r.points, isYou: r.you)
        }
    }
    private var periodKey: String { ["today", "week", "season"][period] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    ScreenTitle(key: "table.title")
                    Spacer()
                    ShareLink(item: [app.online?.friendCode.map { L("table.invite.code", $0) } ?? L("table.invite.text"), Links.appStore].compactMap { $0 }.joined(separator: "\n")) {
                        Text("table.invite").font(.system(size: 15, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                            .padding(.horizontal, 14).frame(height: 38).overlay(Capsule().stroke(GS.Palette.ink, lineWidth: 1.5))
                    }
                }
                HStack(spacing: 0) {
                    segment(0, "table.friends", pro: false)
                    segment(1, "table.world", pro: true)
                }
                .padding(4).background(GS.Palette.mint, in: RoundedRectangle(cornerRadius: 16))
                HStack(spacing: 8) {
                    chip(0, "table.today"); chip(1, "table.week"); chip(2, "table.season")
                    Spacer()
                }
                if scope == 0 { friends } else { world }
                Button("table.howScoring") { showScoring = true }.font(.system(size: 15, weight: .semibold)).tint(GS.Palette.turf)
                    .frame(maxWidth: .infinity).padding(.top, 4)
                    .accessibilityIdentifier("table.howScoring")
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { app.feedback.currentScreen = "table" }
        .task(id: "\(scope)-\(period)-\(app.clockTick)-\(app.isPro)") { await load() }
        .refreshable { await load() }
        .alert(Text("table.addFriend"), isPresented: $addingFriend) {
            TextField("table.addFriend.placeholder", text: $codeInput).textInputAutocapitalization(.characters).autocorrectionDisabled()
            Button("common.done") { Task { await addFriend() } }
            Button("common.cancel", role: .cancel) { codeInput = "" }
        }
        .sheet(isPresented: $showScoring) { HowScoringView().presentationDetents([.large]).presentationCornerRadius(GS.Radius.sheet) }
    }

    private func segment(_ i: Int, _ key: LocalizedStringKey, pro: Bool) -> some View {
        Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { scope = i } } label: {
            HStack(spacing: 6) {
                Text(key).font(.system(size: 16, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                if pro { ProChip() }
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(scope == i ? Color.white : Color.clear, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(scope == i ? .isSelected : [])
        .accessibilityIdentifier("table.scope.\(i)")
    }

    private func chip(_ i: Int, _ key: LocalizedStringKey) -> some View {
        Button { period = i } label: {
            Text(key).font(.system(size: 15, weight: .semibold)).foregroundStyle(period == i ? Color.white : GS.Palette.ink)
                .padding(.horizontal, 14).frame(height: 36)
                .background(period == i ? GS.Palette.ink : Color.white, in: Capsule())
                .overlay(Capsule().stroke(period == i ? Color.clear : GS.Palette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(period == i ? .isSelected : [])
    }

    // MARK: your numbers

    private var points: Int {
        let results = app.store.onTimeResults
        switch period {
        case 0: return app.todayResult?.onTime == true ? (app.todayResult?.total ?? 0) : 0
        case 1:
            let cal = DayClock.calendar
            let week = cal.dateInterval(of: .weekOfYear, for: DayClock.date(for: app.today))
            return results.filter { r in week.map { $0.contains(DayClock.date(for: r.day)) } ?? false }.map(\.total).reduce(0, +)
        default: return results.map(\.total).reduce(0, +)
        }
    }
    private var played: Int {
        let results = app.store.onTimeResults
        switch period {
        case 0: return app.todayResult == nil ? 0 : 1
        case 1:
            let week = DayClock.calendar.dateInterval(of: .weekOfYear, for: DayClock.date(for: app.today))
            return results.filter { r in week.map { $0.contains(DayClock.date(for: r.day)) } ?? false }.count
        default: return results.count
        }
    }

    // MARK: online

    private func load() async {
        if Self.demo {                                    // store screenshots: a filled table without a server
            loadedTable.accept(Self.demoRows(you: app.displayName, today: period == 0, yourPoints: app.todayResult?.total ?? 0), for: tableKey, showing: tableKey)
            return
        }
        guard let online = app.online, scope == 0 || app.isPro else { return }
        loadFailed = false
        let key = tableKey
        do {
            let r = try await online.leaderboard(scope: scope == 0 ? "friends" : "world", period: periodKey)
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { loadedTable.accept(r, for: key, showing: tableKey) }
        } catch {
            guard !Task.isCancelled, key == tableKey else { return }
            loadFailed = true
        }
    }

    private func addFriend() async {
        let code = codeInput.trimmingCharacters(in: .whitespaces)
        codeInput = ""
        guard let online = app.online, !code.isEmpty else { return }
        do {
            let name = try await online.addFriend(code: code)
            app.showToast(L("table.addFriend.done", name))
            await load()
        } catch { app.showToast(L("table.addFriend.failed")) }
    }

    private var header: some View {
        HStack {
            GSLabel(text: "table.pos", color: GS.Palette.mute).frame(width: 44, alignment: .leading)
            GSLabel(text: "table.player", color: GS.Palette.mute)
            Spacer()
            GSLabel(text: "table.days", color: GS.Palette.mute).frame(width: 44, alignment: .trailing)
            GSLabel(text: "table.pts", color: GS.Palette.mute).frame(width: 80, alignment: .trailing)
        }
        .padding(.horizontal, 14).frame(height: 38)
    }

    private func onlineRows(_ list: [LeaderRow]) -> some View {
        VStack(spacing: 0) {
            header.riseIn(0.05, distance: 10, duration: 0.35)
            Divider()
            ForEach(Array(list.enumerated()), id: \.element.id) { i, r in
                HStack {
                    Text(verbatim: "\(r.pos)").font(GS.Font.display(24)).frame(width: 44, alignment: .leading)
                    Avatar(name: r.isYou ? app.displayName : r.name, size: 32)
                    Text(verbatim: r.isYou ? L("table.you", app.displayName) : r.name).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Text(verbatim: "\(r.days)").font(GS.Font.data).foregroundStyle(GS.Palette.mute).frame(width: 30, alignment: .trailing)
                    Text(verbatim: r.days == 0 ? "–" : r.points.grouped).font(GS.Font.display(26)).frame(width: 84, alignment: .trailing)
                }
                .foregroundStyle(GS.Palette.ink)
                .padding(.horizontal, 14).frame(height: 56)
                .background { if r.isYou { YourRowPulse() } }
                .overlay(alignment: .leading) { if r.isYou { Rectangle().fill(GS.Palette.floodlight).frame(width: 4) } }
                .accessibilityElement(children: .combine)
                .riseIn(0.08 + Double(min(i, 10)) * 0.03, distance: 10, duration: 0.35)
                if i < list.count - 1 { Divider().padding(.leading, 14) }
            }
        }
        .id("\(scope)-\(period)")
        .gsCard()
        .clipShape(RoundedRectangle(cornerRadius: GS.Radius.card))
    }

    private var statusLine: some View {
        Group {
            if loadFailed { Text("table.offline") } else if shownRows == nil { Text("table.loading") }
        }
        .font(.system(size: 14)).foregroundStyle(GS.Palette.mute).frame(maxWidth: .infinity)
    }

    private var friendCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let code = app.online?.friendCode {
                Text(verbatim: L("table.yourCode", code)).font(GS.Font.data).foregroundStyle(GS.Palette.ink)
                    .textSelection(.enabled)
            }
            if shownRows.map({ $0.count <= 1 }) ?? false {
                Text("table.empty.friends").font(.system(size: 15)).foregroundStyle(GS.Palette.mute)
            }
            Button { addingFriend = true } label: {
                Text("table.addFriend").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48).background(GS.Palette.ink, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("table.addFriend")
        }
        .padding(18).frame(maxWidth: .infinity, alignment: .leading).gsCard()
    }

    @ViewBuilder private var friends: some View {
        if live {
            VStack(alignment: .leading, spacing: 14) {
                if let shownRows { onlineRows(shownRows) } else { localFriends.opacity(0.6) }
                statusLine
                friendCard
            }
        } else {
            localFriends
        }
    }

    private var localFriends: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(spacing: 0) {
                HStack {
                    GSLabel(text: "table.pos", color: GS.Palette.mute).frame(width: 44, alignment: .leading)
                    GSLabel(text: "table.player", color: GS.Palette.mute)
                    Spacer()
                    GSLabel(text: "table.days", color: GS.Palette.mute).frame(width: 44, alignment: .trailing)
                    GSLabel(text: "table.pts", color: GS.Palette.mute).frame(width: 80, alignment: .trailing)
                }
                .padding(.horizontal, 14).frame(height: 38)
                .riseIn(0.05, distance: 10, duration: 0.35)
                Divider()
                HStack {
                    Text(verbatim: "1").font(GS.Font.display(24)).frame(width: 44, alignment: .leading)
                    Avatar(name: app.displayName, size: 32)
                    Text(verbatim: L("table.you", app.displayName)).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Text(verbatim: "\(played)").font(GS.Font.data).foregroundStyle(GS.Palette.mute).frame(width: 30, alignment: .trailing)
                    Text(verbatim: period == 0 && app.todayResult == nil ? "–" : points.grouped).font(GS.Font.display(26)).frame(width: 84, alignment: .trailing)
                }
                .foregroundStyle(GS.Palette.ink)
                .padding(.horizontal, 14).frame(height: 56)
                .background(YourRowPulse())
                .overlay(alignment: .leading) { Rectangle().fill(GS.Palette.floodlight).frame(width: 4) }
                .accessibilityElement(children: .combine)
                .riseIn(0.08, distance: 10, duration: 0.35)
                .id("\(scope)-\(period)")
            }
            .gsCard()
            .clipShape(RoundedRectangle(cornerRadius: GS.Radius.card))
            if !live {
                VStack(alignment: .leading, spacing: 6) {
                    Text("table.friends.soon.title").font(GS.Font.display(26)).textCase(.uppercase)
                    Text("table.friends.soon.body").font(.system(size: 15)).foregroundStyle(GS.Palette.mute)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading).gsCard()
            }
        }
    }

    @ViewBuilder private var world: some View {
        if live && !app.isPro {
            VStack(spacing: 12) {
                Text("table.world.lockTitle").font(GS.Font.display(30)).textCase(.uppercase).foregroundStyle(.white)
                Text("table.world.locked").font(.system(size: 15)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                Button { app.paywallSource = "table" } label: {
                    Text("table.world.cta").font(.system(size: 16, weight: .bold)).foregroundStyle(GS.Palette.ink)
                        .padding(.horizontal, 22).frame(height: 46).background(GS.Palette.floodlight, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(24).frame(maxWidth: .infinity)
            .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: GS.Radius.card))
        } else if live {
            VStack(spacing: 14) {
                if let shownRows { onlineRows(shownRows) }
                statusLine
            }
        } else {
            worldSoon
        }
    }

    private var worldSoon: some View {
        VStack(spacing: 10) {
            Text("table.world.lockTitle").font(GS.Font.display(30)).textCase(.uppercase).foregroundStyle(.white)
            Text("table.world.soon").font(.system(size: 15)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
        }
        .padding(24).frame(maxWidth: .infinity)
        .background(GS.Palette.ink, in: RoundedRectangle(cornerRadius: GS.Radius.card))
    }
}

/// Your row's lime fill, which pulses once when the table appears or the period changes.
private struct YourRowPulse: View {
    @State private var flash = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        GS.Palette.floodlight.opacity(flash ? 0.75 : 0.28)
            .onAppear {
                guard !reduce else { return }
                withAnimation(.easeOut(duration: 0.3).delay(0.35)) { flash = true }
                withAnimation(.easeInOut(duration: 0.6).delay(0.7)) { flash = false }
            }
    }
}

struct ProChip: View {
    var body: some View {
        Text(verbatim: "PRO").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(0.8).foregroundStyle(GS.Palette.ink)
            .padding(.horizontal, 6).frame(height: 18).background(GS.Palette.floodlight, in: RoundedRectangle(cornerRadius: 5))
    }
}

struct Avatar: View {
    let name: String
    var size: CGFloat = 36
    var lime = true
    var body: some View {
        Text(verbatim: String(name.prefix(2)).uppercased()).font(.system(size: size * 0.36, weight: .bold, design: .monospaced))
            .foregroundStyle(GS.Palette.ink).frame(width: size, height: size)
            .background(lime ? GS.Palette.floodlight : GS.Palette.mint, in: Circle())
            .overlay(Circle().stroke(GS.Palette.ink, lineWidth: lime ? 1.5 : 0))
            .accessibilityHidden(true)
    }
}

/// "How scoring works": the formula in plain words and the five tiers.
struct HowScoringView: View {
    @Environment(\.dismiss) private var dismiss
    private let tiers: [(ScoreTier, String)] = [(.topBins, "950–1,000"), (.onTarget, "700–949"), (.offThePost, "400–699"), (.wide, "150–399"), (.rowZ, "0–149")]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("scoring.title").font(GS.Font.display(40)).textCase(.uppercase)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(GS.Palette.ink)
                            .frame(width: 36, height: 36).background(.white, in: Circle())
                    }
                    .accessibilityLabel(Text("common.close"))
                    .accessibilityIdentifier("scoring.close")
                }
                Text("scoring.body1").font(.system(size: 16))
                Text("scoring.body2").font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
                VStack(spacing: 0) {
                    ForEach(Array(tiers.enumerated()), id: \.offset) { i, t in
                        HStack {
                            Text(verbatim: t.0.name.uppercased()).font(GS.Font.tier).tracking(0.8).foregroundStyle(t.0.text)
                                .padding(.horizontal, 12).frame(height: 30).background(t.0.fill, in: RoundedRectangle(cornerRadius: 6))
                            Spacer()
                            Text(verbatim: t.1).font(GS.Font.data.weight(.bold))
                            Text(verbatim: t.0.shareGlyph)
                        }
                        .padding(.horizontal, 14).frame(height: 50)
                        if i < tiers.count - 1 { Divider() }
                    }
                }
                .gsCard(radius: 18)
                Text("scoring.body3").font(.system(size: 16))
                Text("scoring.body4").font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
            }
            .padding(20)
        }
        .background(GS.Palette.chalk)
    }
}
