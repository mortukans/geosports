//  ArchiveView.swift — board 11. A month of Matchdays, then Extra time (packs and random rounds).

import SwiftUI

struct ArchiveView: View {
    @Environment(AppState.self) private var app
    @State private var month = DayClock.calendar.dateInterval(of: .month, for: DayClock.now)?.start ?? DayClock.now
    @State private var shake: String?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScreenTitle(key: "archive.title")
                HStack {
                    Text(verbatim: DayClock.monthLabel(month)).font(GS.Font.display(26, .extraBold)).tracking(1)
                    Spacer()
                    arrow("chevron.left", -1, enabled: canGoBack)
                    arrow("chevron.right", 1, enabled: canGoForward)
                }
                calendar
                legend
                VStack(alignment: .leading, spacing: 4) {
                    GSLabel(text: "archive.extraTime")
                    Text("archive.extraTime.sub").font(.system(size: 14)).foregroundStyle(GS.Palette.mute)
                }
                .padding(.top, 14)
                extraTime
                Text("archive.footnote").font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { app.feedback.currentScreen = "archive" }
    }

    // MARK: month

    private var cal: Calendar { DayClock.calendar }
    private var epochMonth: Date { cal.dateInterval(of: .month, for: DayClock.date(for: DayClock.epochKey))?.start ?? month }
    private var thisMonth: Date { cal.dateInterval(of: .month, for: DayClock.date(for: app.today))?.start ?? month }
    private var canGoBack: Bool { month > epochMonth }
    private var canGoForward: Bool { month < thisMonth }

    private func arrow(_ symbol: String, _ step: Int, enabled: Bool) -> some View {
        Button {
            if let m = cal.date(byAdding: .month, value: step, to: month) { month = m }
        } label: {
            Image(systemName: symbol).font(.system(size: 14, weight: .bold)).foregroundStyle(enabled ? GS.Palette.ink : GS.Palette.line)
                .frame(width: 38, height: 38).background(.white, in: Circle())
        }
        .disabled(!enabled)
        .accessibilityLabel(Text(verbatim: L(step < 0 ? "archive.prevMonth" : "archive.nextMonth")))
    }

    /// Day keys of the month, padded with nils so the 1st lands under its weekday (Monday first).
    private var cells: [String?] {
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = cal.component(.weekday, from: month)             // 1 = Sunday
        let lead = (weekday + 5) % 7
        var out: [String?] = Array(repeating: nil, count: lead)
        for d in range {
            if let date = cal.date(byAdding: .day, value: d - 1, to: month) { out.append(DayClock.key(for: date)) }
        }
        return out
    }

    private var calendar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                    Text(verbatim: ["M", "T", "W", "T", "F", "S", "S"][i]).font(GS.Font.label).foregroundStyle(GS.Palette.mute).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { i, key in
                    if let key { dayCell(key).popIn(0.1 + Double(i / 7) * 0.06 + Double(i % 7) * 0.015, from: 0.6) } else { Color.clear.frame(height: 44) }
                }
            }
        }
    }

    private enum DayState { case future, before, today, played(Int), missedFree, missedLocked }

    private func state(_ key: String) -> DayState {
        if key > app.today { return .future }
        if DayClock.number(for: key) < 1 { return .before }
        if let r = app.store.db.dayResults[key] { return .played(r.total) }
        if key == app.today { return .today }
        return key == app.yesterday || app.isPro ? .missedFree : .missedLocked
    }

    @ViewBuilder
    private func dayCell(_ key: String) -> some View {
        let s = state(key)
        let day = Int(key.suffix(2)) ?? 0
        Button {
            switch s {
            case .future, .before: break
            case .missedLocked:
                shake = key
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { shake = nil; app.openDay(key) }
            default: app.openDay(key)
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Text(verbatim: "\(day)").font(GS.Font.display(22)).frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(textColor(s))
                    .background(fill(s), in: RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        switch s {
                        case .today: RoundedRectangle(cornerRadius: 12).stroke(GS.Palette.ink, lineWidth: 2)
                        case .missedFree, .missedLocked: RoundedRectangle(cornerRadius: 12).stroke(GS.Palette.mute.opacity(0.6), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                        default: EmptyView()
                        }
                    }
                if case .missedLocked = s { Image(systemName: "lock.fill").font(.system(size: 8)).foregroundStyle(GS.Palette.mute).padding(4) }
            }
        }
        .buttonStyle(.plain)
        .offset(x: shake == key ? -4 : 0)
        .animation(.spring(response: 0.1, dampingFraction: 0.2), value: shake)
        .accessibilityLabel(Text(verbatim: label(key, s)))
        .accessibilityIdentifier("archive.day.\(key)")
    }

    private func fill(_ s: DayState) -> Color {
        switch s {
        case .played(let total): total >= 4000 ? GS.Palette.turf : total >= 2500 ? GS.Palette.floodlight : GS.Palette.orange
        case .today, .missedFree, .missedLocked: Color.white
        default: Color.clear
        }
    }
    private func textColor(_ s: DayState) -> Color {
        switch s {
        case .played(let total): total >= 4000 ? Color.white : GS.Palette.ink
        case .future, .before: GS.Palette.mute.opacity(0.45)
        default: GS.Palette.ink
        }
    }
    private func label(_ key: String, _ s: DayState) -> String {
        let base = DayClock.shortLabel(key)
        switch s {
        case .played(let total): return "\(base), \(total.grouped)"
        case .missedLocked: return "\(base), " + L("archive.a11y.locked")
        case .missedFree: return "\(base), " + L("archive.a11y.missed")
        default: return base
        }
    }

    private var legend: some View {
        HStack(spacing: 12) {
            legendItem(GS.Palette.turf, "4,000+"); legendItem(GS.Palette.floodlight, "2,500+")
            legendItem(GS.Palette.orange, L("archive.below"))
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 3).stroke(GS.Palette.mute, style: StrokeStyle(lineWidth: 1, dash: [2, 2])).frame(width: 11, height: 11)
                Text("archive.missed").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute)
            }
        }
        .accessibilityHidden(true)
    }
    private func legendItem(_ c: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 3).fill(c).frame(width: 11, height: 11)
            Text(verbatim: text).font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute)
        }
    }

    // MARK: extra time

    private var extraTime: some View {
        VStack(spacing: 12) {
            ForEach(app.content.packs.filter { !$0.isSample }) { pack in
                Button { app.openPack(pack) } label: {
                    HStack(spacing: 14) {
                        Text(verbatim: String(pack.title.split(separator: " ").compactMap(\.first).prefix(2)).uppercased())
                            .font(GS.Font.display(24)).foregroundStyle(GS.Palette.ink).frame(width: 52, height: 52)
                            .background(GS.Palette.floodlight, in: RoundedRectangle(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: L("archive.featured", pack.title)).font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                            Text(verbatim: pack.sub).font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.8))
                        }
                        Spacer()
                        ProChip()
                    }
                    .padding(14).background(TurfStripes()).clipShape(RoundedRectangle(cornerRadius: 22))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("archive.pack.\(pack.id)")
            }
            HStack(alignment: .top, spacing: 12) {
                if let sample = app.content.packs.first(where: { $0.isSample }) {
                    Button { app.openPack(sample) } label: {
                        smallCard(label: L("archive.sample"), title: sample.title, sub: sample.sub)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("archive.sample")
                }
                Button { app.openRandom() } label: {
                    smallCard(label: L("archive.random.label"), title: L("archive.random"), sub: L("archive.random.sub"))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("archive.random")
            }
        }
    }

    private func smallCard(label: String, title: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            GSLabel(label, color: GS.Palette.turf)
            Text(verbatim: title).font(.system(size: 16, weight: .bold)).foregroundStyle(GS.Palette.ink)
            Text(verbatim: sub).font(.system(size: 13.5)).foregroundStyle(GS.Palette.mute)
        }
        .padding(14).frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .gsCard(radius: 20)
    }
}
