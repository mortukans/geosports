//  FullTimeView.swift — board 07 (day summary), 08 (share), 15 (save your run) and 16 (daily reminder).

import SwiftUI
import AuthenticationServices

struct FullTimeView: View {
    let model: RoundModel
    var close: () -> Void
    @Environment(AppState.self) private var app
    @State private var story: GuessResult?
    /// The day's best before this one, read once when Full time opens (for NEW BEST).
    @State private var previousBest: Int?
    @State private var showSaveRun = false
    @State private var showReminder = false
    @State private var appeared = false

    private var isToday: Bool { model.context == .daily(app.today) }
    private var isDailyLike: Bool { if case .daily = model.context { return true }; if case .archive = model.context { return true }; return false }
    private var dayNumber: Int? {
        switch model.context {
        case .daily(let d), .archive(let d): return DayClock.number(for: d)
        default: return nil
        }
    }

    private var shareData: ShareData {
        switch model.context {
        case .daily(let d), .archive(let d):
            return .matchday(DayClock.number(for: d), day: d, scores: model.finished.map(\.score), run: isToday ? app.run : 0)
        default:
            return ShareData(title: model.title, dateLabel: DayClock.shortLabel(app.today), scores: model.finished.map(\.score), run: 0,
                             special: model.context.isSpecial)
        }
    }
    private var isNewBest: Bool {
        guard isToday, let prev = previousBest else { return false }
        return model.total > prev
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    GSLabel(isDailyLike ? L("fullTime.label", dayNumber ?? 0) : L("fullTime.labelOther", model.title), color: GS.Palette.ink)
                    Spacer()
                    if isToday { RunChipView(days: app.run, lime: true, from: max(0, app.run - 1), flipDelay: 1.6) }
                    Button(action: close) {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(GS.Palette.ink)
                            .frame(width: 40, height: 40).background(.white, in: Circle())
                    }
                    .accessibilityLabel(Text("common.close"))
                    .accessibilityIdentifier("fulltime.close")
                }
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    FlapNumber(text: model.total.grouped, font: GS.Font.display(124), startDelay: 0.25)
                        .accessibilityIdentifier("fulltime.total")
                    Text(verbatim: "/" + model.maxTotal.grouped).font(GS.Font.display(30, .bold)).foregroundStyle(GS.Palette.mute)
                        .riseIn(0.7)
                }
                .padding(.vertical, -18)
                .overlay(alignment: .topTrailing) {
                    if isNewBest {
                        Text("fullTime.newBest").font(GS.Font.display(20)).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                            .padding(.horizontal, 10).frame(height: 32)
                            .background(GS.Palette.floodlight, in: RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(GS.Palette.ink, lineWidth: 2))
                            .rotationEffect(.degrees(-8))
                            .popIn(1.2, from: 1.6)
                            .sensoryFeedback(.success, trigger: isNewBest) { _, _ in Haptics.enabled }
                    }
                }
                if let best = model.finished.max(by: { $0.score < $1.score }) {
                    Text(verbatim: best.shownKm == 0 ? L("fullTime.bestSpotOn", best.answerName) : L("fullTime.best", best.answerName, best.shownKm.grouped))
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                }
                if model.context.isSpecial { stampCard }
                VStack(spacing: 8) {
                    ForEach(Array(model.finished.enumerated()), id: \.element.id) { i, r in
                        Button { story = r } label: { ResultRow(result: r) }
                            .buttonStyle(.plain)
                            .slideIn(0.55 + Double(i) * 0.07)
                    }
                }
                if isToday {
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        GSLabel(L("today.next", DayClock.countdown(from: DayClock.nowOverride ?? t.date)), color: GS.Palette.mute)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    Text(verbatim: L(model.context.isSpecial ? "specials.footnote" : "archive.footnote")).font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                Button("fullTime.back", action: close).font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf)
                    .frame(maxWidth: .infinity).padding(.top, 2)
            }
            .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 24)
        }
        .background(GS.Palette.chalk.ignoresSafeArea())
        .overlay(alignment: .top) { FloodlightSweep(duration: 2.2, delay: 0.2).frame(height: 420).allowsHitTesting(false) }
        // Share score: always in reach, never below the fold.
        .safeAreaInset(edge: .bottom) {
            ShareScoreButton(data: shareData) {
                HStack(spacing: 10) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 20, weight: .bold))
                    Text("fullTime.share")
                }
                .font(GS.Font.display(24)).tracking(1.2).textCase(.uppercase).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 58)
                .background(GS.Palette.turf, in: Capsule())
                .shine(delay: 2.4, period: 3.2)
            }
            .accessibilityIdentifier("fulltime.share")
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 6)
            .background(GS.Palette.chalk.opacity(0.96))
            .riseIn(1.4)
        }
        .onAppear {
            if previousBest == nil {
                previousBest = app.store.onTimeResults.filter { $0.day != app.today }.map(\.total).max() ?? 0
            }
            appeared = true
            app.feedback.currentScreen = "fullTime"
            promptIfNeeded()
        }
        .sensoryFeedback(.success, trigger: appeared) { _, new in new && Haptics.enabled }
        .sheet(item: $story) { r in
            StoryView(result: r, index: 0, count: 1, isLast: true, report: nil, next: { story = nil }, nextTitle: L("common.done"))
                .padding(.top, -56)
                .presentationDetents([.large]).presentationCornerRadius(GS.Radius.sheet)
        }
        .sheet(isPresented: $showSaveRun) { SaveRunSheet(score: model.total).environment(app).presentationDetents([.height(560)]).presentationCornerRadius(GS.Radius.sheet) }
        .sheet(isPresented: $showReminder) { ReminderSheet().environment(app).presentationDetents([.height(520)]).presentationCornerRadius(GS.Radius.sheet) }
    }

    private var stampCard: some View {
        let earned = app.store.db.stamps[model.context.key.replacingOccurrences(of: "special:", with: "")] != nil
        return HStack(spacing: 14) {
            // The stamp slams on: scale 1.6 → 1 with a −8° turn, a dust ring, a heavy haptic.
            ZStack {
                RingPulse(size: 56, color: GS.Palette.ink.opacity(0.4), delay: 0.75, scale: 1.8)
                StampBadge(earned: earned, onLight: true).frame(width: 56, height: 56)
                    .scaleEffect(appeared ? 1 : 1.6).rotationEffect(.degrees(appeared ? -8 : 0)).opacity(appeared ? 1 : 0)
                    .animation(.spring(response: 0.32, dampingFraction: 0.5).delay(0.5), value: appeared)
            }
            .sensoryFeedback(.impact(weight: .heavy), trigger: appeared) { _, new in new && Haptics.enabled }
            VStack(alignment: .leading, spacing: 2) {
                Text("specials.complete").font(GS.Font.display(26)).textCase(.uppercase)
                Text("specials.stamp.earned").font(.system(size: 14)).foregroundStyle(GS.Palette.mute)
            }
            Spacer()
        }
        .padding(14).gsCard()
    }

    /// First finished Matchday → "Save your run" (guests), else the daily reminder; guests get the reminder on the second. Never both at once.
    private func promptIfNeeded() {
        guard isToday, !LaunchConfig.isUITest || LaunchConfig.value("-prompts") == "YES" else { return }
        let db = app.store.db
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if app.isGuest && !db.askedSaveRun && db.dailyFinishes >= 1 {
                app.store.mutate { $0.askedSaveRun = true }
                showSaveRun = true
            } else if !db.askedReminder && !db.reminderOn && db.dailyFinishes >= 1 {
                app.store.mutate { $0.askedReminder = true }
                showReminder = true
            }
        }
    }
}

/// A number whose characters land one by one like split-flap tiles (canvas FullTime "flap"), medium haptic on the last.
struct FlapNumber: View {
    let text: String
    let font: Font
    var color: Color = GS.Palette.ink
    var startDelay: Double = 0.2
    var step: Double = 0.09
    @State private var landed = false
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(text.enumerated()), id: \.offset) { i, ch in
                Text(String(ch)).font(font).foregroundStyle(color).flapIn(startDelay + Double(i) * step)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.5)
        .accessibilityElement().accessibilityLabel(Text(verbatim: text))
        .sensoryFeedback(.impact(weight: .medium), trigger: landed) { _, new in new && Haptics.enabled }
        .task {
            try? await Task.sleep(for: .seconds(startDelay + Double(text.count) * step + 0.3))
            landed = true
        }
    }
}

/// A big number that counts up once.
struct CountUpText: View {
    let target: Int
    let font: Font
    var color: Color = GS.Palette.ink
    @State private var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(verbatim: shown.grouped).font(font).foregroundStyle(color).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.5)
            .accessibilityLabel(Text(verbatim: target.grouped))
            .task(id: target) {
                if reduceMotion || LaunchConfig.isUITest { shown = target; return }
                let start = Date()
                while true {
                    let t = min(1, Date().timeIntervalSince(start) / 1.2)
                    shown = Int((Double(target) * (1 - pow(1 - t, 3))).rounded())
                    if t >= 1 { break }
                    try? await Task.sleep(for: .milliseconds(33))
                }
                shown = target
            }
    }
}

/// One clue's result: score tile in the tier colour, the answer, sport and distance.
struct ResultRow: View {
    let result: GuessResult
    var body: some View {
        HStack(spacing: 14) {
            Text(verbatim: "\(result.score)").font(GS.Font.display(30)).foregroundStyle(result.tier.text)
                .frame(width: 66, height: 48).background(result.tier.fill, in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: result.answerName).font(.system(size: 17, weight: .bold)).foregroundStyle(GS.Palette.ink).lineLimit(1)
                Text(verbatim: "\(result.sport) · " + (result.shownKm == 0 ? L("round.spotOn") : L("round.kmTag", result.shownKm.grouped)))
                    .font(GS.Font.label).tracking(1.1).textCase(.uppercase).foregroundStyle(GS.Palette.mute).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(GS.Palette.ink)
        }
        .padding(8).padding(.trailing, 8)
        .gsCard(radius: 18)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - 08 · Share

/// What a shared score shows. No username and no place names, so it spoils nobody's game.
struct ShareData: Identifiable {
    let id = UUID()
    var title: String              // "Matchday 15" or a Special's title
    var dateLabel: String          // "THU 24 DEC"
    var scores: [Int]
    var run: Int                   // 0 = not shown
    var special = false
    var total: Int { scores.reduce(0, +) }
    var maxTotal: Int { scores.count * 1000 }

    static func matchday(_ number: Int, day: String, scores: [Int], run: Int) -> ShareData {
        ShareData(title: L("round.title.matchday", number), dateLabel: DayClock.shortLabel(day), scores: scores, run: run)
    }

    /// Text that goes with the image.
    var text: String {
        let tiles = scores.map { ScoreTier(score: $0).shareGlyph }.joined()
        let runPart = run > 0 ? "  " + L("today.run", run) : ""
        var lines = [L("share.challenge"), "GeoSports \(title) · \(total.grouped)/\(maxTotal.grouped)", tiles + runPart]
        if let link = Links.appStore { lines.append(link) }
        return lines.joined(separator: "\n")
    }
}

/// The shared picture: a 9:16 card (1080 × 1920 at 3×), so it fits Instagram and WhatsApp stories as it is.
struct ShareCard: View {
    let data: ShareData
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image("mark-white").resizable().frame(width: 34, height: 34)
                Text(verbatim: "GEOSPORTS").font(GS.Font.display(30)).tracking(1).foregroundStyle(.white)
                Spacer()
            }
            Spacer(minLength: 30)
            Text(verbatim: "\(data.title) · \(data.dateLabel)".uppercased()).font(GS.Font.label).tracking(1.4).foregroundStyle(GS.Palette.floodlight)
            Text(verbatim: data.total.grouped).font(GS.Font.display(132)).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5).padding(.top, 2)
            Text(verbatim: L("share.outOf", data.maxTotal.grouped).uppercased()).font(GS.Font.label).tracking(1.4).foregroundStyle(.white.opacity(0.8))
                .padding(.top, 2)
            HStack(spacing: 8) {
                ForEach(Array(data.scores.prefix(10).enumerated()), id: \.offset) { _, s in TierTile(tier: ScoreTier(score: s), size: data.scores.count > 5 ? 28 : 40) }
            }
            .padding(.top, 22)
            Spacer(minLength: 24)
            HStack(alignment: .center) {
                if data.run > 0 {
                    HStack(spacing: 8) {
                        TallyMark(draw: false)
                        Text(verbatim: L("today.run", data.run).uppercased()).font(GS.Font.display(24))
                    }
                    .foregroundStyle(GS.Palette.ink)
                    .padding(.horizontal, 14).frame(height: 40).background(GS.Palette.floodlight, in: Capsule())
                }
                Spacer()
                CompletionStamp(text: data.special ? L("specials.complete") : L("share.stamp"))
                    .frame(width: 104, height: 104).rotationEffect(.degrees(-10))
            }
            Spacer(minLength: 24)
            Text(verbatim: L("share.challenge")).font(GS.Font.display(34)).textCase(.uppercase).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: L("share.cta")).font(.system(size: 15, weight: .semibold)).foregroundStyle(GS.Palette.floodlight).padding(.top, 8)
        }
        .padding(30)
        .frame(width: 360, height: 640)
        .background(TurfStripes())
        .overlay { Floodlights().opacity(0.55).allowsHitTesting(false) }
        .clipped()
    }
}

/// A round "passport" stamp with the flag and a word on a ring.
struct CompletionStamp: View {
    let text: String
    var body: some View {
        ZStack {
            Circle().fill(GS.Palette.floodlight)
            Circle().strokeBorder(GS.Palette.ink, style: StrokeStyle(lineWidth: 2, dash: [4, 4])).padding(5)
            VStack(spacing: 2) {
                Image(systemName: "flag.fill").font(.system(size: 24, weight: .bold))
                Text(verbatim: text.uppercased()).font(GS.Font.display(15)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
            }
            .foregroundStyle(GS.Palette.ink).padding(14)
        }
        .accessibilityHidden(true)
    }
}

/// Renders the card once and hands it, with the challenge text, to the native share sheet.
struct ShareScoreButton<Label: View>: View {
    let data: ShareData
    @ViewBuilder var label: () -> Label
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, subject: Text(verbatim: "GeoSports"), message: Text(verbatim: data.text),
                          preview: SharePreview(Text(verbatim: "GeoSports \(data.title)"), image: image)) { label() }
            } else {
                label().opacity(0.6)
            }
        }
        .task(id: data.text) { image = Self.render(data) }
    }

    @MainActor static func render(_ data: ShareData) -> Image? {
        let renderer = ImageRenderer(content: ShareCard(data: data))
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) }
    }
}

// MARK: - 15 · Save your run (guests, after the first finished Matchday)

struct SaveRunSheet: View {
    let score: Int
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 5) {
                ForEach(0..<5, id: \.self) { i in Capsule().fill(GS.Palette.turf).frame(width: 5, height: 40).popIn(0.3 + Double(i) * 0.05, from: 0.4) }
                ForEach(0..<3, id: \.self) { i in Capsule().fill(GS.Palette.floodlight).frame(width: 5, height: 40).padding(.leading, 2).popIn(0.6 + Double(i) * 0.05, from: 0.4) }
            }
            .accessibilityHidden(true)
            Text("save.title").font(GS.Font.display(44)).textCase(.uppercase)
            Text("save.body").font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
            GSLabel(text: "save.username", color: GS.Palette.ink).padding(.top, 6)
            UsernameField(name: $name)
            SignInWithAppleButton(.signIn) { AppleSignIn.configure($0) } onCompletion: { result in
                Task { if await AppleSignIn.handle(result, app: app) { save(); dismiss() } else { app.showToast(L("login.error.apple")) } }
            }
            .signInWithAppleButtonStyle(.black).frame(height: 56).clipShape(Capsule())
            Button("common.notNow") { save(); dismiss() }.font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf)
                .frame(maxWidth: .infinity).padding(.top, 2)
                .accessibilityIdentifier("save.notNow")
            Text("save.footnote").font(.system(size: 12.5)).foregroundStyle(GS.Palette.mute).frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(22).padding(.top, 10)
        .background(.white)
        .onAppear { name = app.store.db.profile.username }
    }

    private func save() { if AppState.validUsername(name) { app.setUsername(name) } }
}

/// Username field with the 3–16 characters rule shown live.
struct UsernameField: View {
    @Binding var name: String
    var body: some View {
        HStack {
            TextField("save.username.placeholder", text: $name)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .font(.system(size: 18, weight: .semibold))
                .accessibilityIdentifier("username.field")
            if !name.isEmpty {
                let ok = AppState.validUsername(name)
                Label { Text(verbatim: L(ok ? "save.available" : "save.invalid")) } icon: { Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill") }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(ok ? GS.Palette.turf : GS.Palette.danger)
            }
        }
        .padding(.horizontal, 16).frame(height: 58)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(GS.Palette.turf, lineWidth: 2))
    }
}

/// The lock-screen notification preview drops in (canvas "note": −40 pt, 0.9 → 1, 0.7 s at 0.4 s).
private struct NoteDrop: ViewModifier {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    func body(content: Content) -> some View {
        content.offset(y: on || reduce ? 0 : -40).scaleEffect(on || reduce ? 1 : 0.9).opacity(on || reduce ? 1 : 0)
            .onAppear { withAnimation(.spring(response: 0.55, dampingFraction: 0.7).delay(0.4)) { on = true } }
    }
}

// MARK: - 16 · Daily reminder (after the third finished Matchday)

struct ReminderSheet: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @State private var choice = 1
    @State private var custom = Calendar.current.date(from: DateComponents(hour: 18, minute: 0)) ?? Date()
    private let presets: [(Int, Int)] = [(7, 30), (9, 0), (12, 30)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image("mark-white").resizable().frame(width: 26, height: 26).padding(6).background(GS.Palette.turf, in: RoundedRectangle(cornerRadius: 9))
                VStack(alignment: .leading, spacing: 2) {
                    HStack { Text(verbatim: "GeoSports").font(.system(size: 14, weight: .bold)); Spacer(); Text(verbatim: timeLabel).font(.system(size: 13)).foregroundStyle(GS.Palette.mute) }
                    Text(verbatim: String(format: L("reminder.push"), DayClock.todayNumber + 1)).font(.system(size: 14.5))
                }
            }
            .padding(14).gsCard(radius: 20)
            .modifier(NoteDrop())
            Text("reminder.title").font(GS.Font.display(42)).textCase(.uppercase).padding(.top, 6)
            Text("reminder.body").font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { i in
                    let on = choice == i
                    Button { choice = i } label: {
                        Text(verbatim: i < 3 ? String(format: "%02d:%02d", presets[i].0, presets[i].1) : L("reminder.other"))
                            .font(GS.Font.display(22)).foregroundStyle(GS.Palette.ink)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(on ? GS.Palette.floodlight : .white, in: RoundedRectangle(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? GS.Palette.ink : GS.Palette.line, lineWidth: on ? 2 : 1))
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            if choice == 3 {
                DatePicker("reminder.other", selection: $custom, displayedComponents: .hourAndMinute).datePickerStyle(.compact)
            }
            Button("reminder.cta") { Task { await turnOn() } }.buttonStyle(GSButtonStyle()).padding(.top, 4)
            Button("common.later") { dismiss() }.font(.system(size: 16, weight: .semibold)).tint(GS.Palette.turf).frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(22).padding(.top, 10)
        .background(GS.Palette.chalk)
    }

    private var time: (Int, Int) {
        if choice < 3 { return presets[choice] }
        let c = Calendar.current.dateComponents([.hour, .minute], from: custom)
        return (c.hour ?? 18, c.minute ?? 0)
    }
    private var timeLabel: String { String(format: "%d:%02d", time.0, time.1) }

    private func turnOn() async {
        let granted = await Reminders.requestPermission()
        if granted {
            app.store.mutate { db in db.reminderOn = true; db.reminderHour = time.0; db.reminderMinute = time.1 }
            app.syncReminders()
        } else {
            app.showToast(L("reminder.denied"))
        }
        dismiss()
    }
}
