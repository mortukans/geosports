//  FullTimeView.swift — board 07 (day summary), 08 (share), 15 (save your run) and 16 (daily reminder).

import SwiftUI
import AuthenticationServices

struct FullTimeView: View {
    let model: RoundModel
    var close: () -> Void
    @Environment(AppState.self) private var app
    @State private var share: ShareData?
    @State private var story: GuessResult?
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    GSLabel(isDailyLike ? L("fullTime.label", dayNumber ?? 0) : L("fullTime.labelOther", model.title), color: GS.Palette.ink)
                    Spacer()
                    if isToday { RunChipView(days: app.run, lime: true) }
                    Button(action: close) {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(GS.Palette.ink)
                            .frame(width: 40, height: 40).background(.white, in: Circle())
                    }
                    .accessibilityLabel(Text("common.close"))
                    .accessibilityIdentifier("fulltime.close")
                }
                HStack(alignment: .lastTextBaseline, spacing: 8) {
                    CountUpText(target: model.total, font: GS.Font.display(124))
                        .accessibilityIdentifier("fulltime.total")
                    Text(verbatim: "/" + model.maxTotal.grouped).font(GS.Font.display(30, .bold)).foregroundStyle(GS.Palette.mute)
                }
                .padding(.vertical, -18)
                if let best = model.finished.max(by: { $0.score < $1.score }) {
                    Text(verbatim: best.shownKm == 0 ? L("fullTime.bestSpotOn", best.answerName) : L("fullTime.best", best.answerName, best.shownKm.grouped))
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                }
                if model.context.isSpecial { stampCard }
                VStack(spacing: 8) {
                    ForEach(Array(model.finished.enumerated()), id: \.element.id) { i, r in
                        Button { story = r } label: { ResultRow(result: r) }
                            .buttonStyle(.plain)
                            .offset(y: appeared ? 0 : 24).opacity(appeared ? 1 : 0)
                            .animation(.spring(response: 0.45, dampingFraction: 0.8).delay(0.25 + Double(i) * 0.07), value: appeared)
                    }
                }
                if isDailyLike {
                    Button { share = ShareData(number: dayNumber ?? 0, scores: model.finished.map(\.score), run: isToday ? app.run : 0) } label: {
                        Label("fullTime.share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(GSButtonStyle())
                    .accessibilityIdentifier("fulltime.share")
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
        .onAppear {
            appeared = true
            app.feedback.currentScreen = "fullTime"
            promptIfNeeded()
        }
        .sensoryFeedback(.success, trigger: appeared) { _, new in new && Haptics.enabled }
        .sheet(item: $share) { ShareSheet(data: $0).presentationDetents([.large]).presentationCornerRadius(GS.Radius.sheet) }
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
            StampBadge(earned: earned, onLight: true).frame(width: 56, height: 56)
                .scaleEffect(appeared ? 1 : 1.6).rotationEffect(.degrees(appeared ? -8 : 0))
                .animation(.spring(response: 0.4, dampingFraction: 0.55).delay(0.5), value: appeared)
            VStack(alignment: .leading, spacing: 2) {
                Text("specials.complete").font(GS.Font.display(26)).textCase(.uppercase)
                Text("specials.stamp.earned").font(.system(size: 14)).foregroundStyle(GS.Palette.mute)
            }
            Spacer()
        }
        .padding(14).gsCard()
    }

    /// First finished Matchday → "Save your run" (guests). Third → the daily reminder. Never both at once.
    private func promptIfNeeded() {
        guard isToday, !LaunchConfig.isUITest || LaunchConfig.value("-prompts") == "YES" else { return }
        let db = app.store.db
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if app.isGuest && !db.askedSaveRun && db.dailyFinishes >= 1 {
                app.store.mutate { $0.askedSaveRun = true }
                showSaveRun = true
            } else if !db.askedReminder && !db.reminderOn && db.dailyFinishes >= 3 {
                app.store.mutate { $0.askedReminder = true }
                showReminder = true
            }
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

struct ShareData: Identifiable {
    let id = UUID()
    let number: Int
    let scores: [Int]
    let run: Int
    var total: Int { scores.reduce(0, +) }
    /// Spoiler-free: no place names.
    var text: String {
        let tiles = scores.map { ScoreTier(score: $0).shareGlyph }.joined()
        let runPart = run > 0 ? "  " + L("today.run", run) : ""
        return "GeoSports Matchday \(number) · \(total.grouped)/5,000\n\(tiles)\(runPart)\ngeosports.app"
    }
}

/// The ticket that is shared as an image (1080 × 1350 when rendered at scale 3 from 360 × 450).
struct ShareCard: View {
    let data: ShareData
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image("mark-white").resizable().frame(width: 30, height: 30)
                Text(verbatim: "GEOSPORTS").font(GS.Font.display(24)).foregroundStyle(.white)
                Spacer()
                Text(verbatim: "MATCHDAY \(data.number)").font(GS.Font.label).tracking(1.3).foregroundStyle(GS.Palette.floodlight)
            }
            Spacer()
            Text(verbatim: data.total.grouped).font(GS.Font.display(128)).foregroundStyle(.white).padding(.bottom, -22)
            Text(verbatim: "OUT OF 5,000").font(GS.Font.label).tracking(1.3).foregroundStyle(GS.Palette.floodlight)
            HStack(spacing: 8) { ForEach(Array(data.scores.enumerated()), id: \.offset) { _, s in TierTile(tier: ScoreTier(score: s), size: 40) } }
                .padding(.top, 18)
            Spacer()
            HStack {
                if data.run > 0 {
                    Text(verbatim: L("today.run", data.run).uppercased()).font(GS.Font.display(22)).foregroundStyle(GS.Palette.ink)
                        .padding(.horizontal, 12).frame(height: 34).background(GS.Palette.floodlight, in: Capsule())
                }
                Spacer()
                Text(verbatim: "geosports.app").font(GS.Font.data).foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(26)
        .frame(width: 360, height: 450)
        .background(TurfStripes())
    }
}

struct ShareSheet: View {
    let data: ShareData
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    @MainActor private var image: Image {
        let renderer = ImageRenderer(content: ShareCard(data: data))
        renderer.scale = 3
        if let ui = renderer.uiImage { return Image(uiImage: ui) }
        return Image(systemName: "flag.fill")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(verbatim: L("share.title", data.number)).font(GS.Font.display(30)).textCase(.uppercase)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundStyle(GS.Palette.ink)
                        .frame(width: 36, height: 36).background(.white, in: Circle())
                }
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier("share.close")
            }
            ShareCard(data: data).clipShape(RoundedRectangle(cornerRadius: 22)).scaleEffect(0.62).frame(width: 360 * 0.62, height: 450 * 0.62)
                .rotationEffect(.degrees(-2)).frame(maxWidth: .infinity)
                .gsFloat()
            Text(verbatim: data.text).font(GS.Font.data).foregroundStyle(GS.Palette.ink)
                .padding(16).frame(maxWidth: .infinity, alignment: .leading).gsCard(radius: 18)
                .accessibilityIdentifier("share.text")
            Text("share.note").font(.system(size: 13)).foregroundStyle(GS.Palette.mute)
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = data.text
                    copied = true
                } label: {
                    Text(verbatim: L(copied ? "share.copied" : "share.copy")).font(.system(size: 17, weight: .semibold)).foregroundStyle(GS.Palette.ink)
                        .frame(maxWidth: .infinity, minHeight: 56).background(.white, in: Capsule()).overlay(Capsule().stroke(GS.Palette.ink, lineWidth: 1.5))
                }
                .accessibilityIdentifier("share.copy")
                ShareLink(item: image, message: Text(verbatim: data.text), preview: SharePreview(Text(verbatim: L("share.title", data.number)), image: image)) {
                    Text("share.image").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56).background(GS.Palette.turf, in: Capsule())
                }
            }
        }
        .padding(20)
        .background(GS.Palette.chalk)
        .sensoryFeedback(.success, trigger: copied) { _, new in new && Haptics.enabled }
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
                ForEach(0..<5, id: \.self) { _ in Capsule().fill(GS.Palette.turf).frame(width: 5, height: 40) }
                ForEach(0..<3, id: \.self) { _ in Capsule().fill(GS.Palette.floodlight).frame(width: 5, height: 40).padding(.leading, 2) }
            }
            .accessibilityHidden(true)
            Text("save.title").font(GS.Font.display(44)).textCase(.uppercase)
            Text("save.body").font(.system(size: 16)).foregroundStyle(GS.Palette.mute)
            GSLabel(text: "save.username", color: GS.Palette.ink).padding(.top, 6)
            UsernameField(name: $name)
            SignInWithAppleButton(.signIn) { $0.requestedScopes = [.email] } onCompletion: { result in
                if AppleSignIn.handle(result, app: app) { save(); dismiss() }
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
                    Text("reminder.push").font(.system(size: 14.5))
                }
            }
            .padding(14).gsCard(radius: 20)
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
            Reminders.schedule(hour: time.0, minute: time.1)
            app.store.mutate { db in db.reminderOn = true; db.reminderHour = time.0; db.reminderMinute = time.1 }
        } else {
            app.showToast(L("reminder.denied"))
        }
        dismiss()
    }
}
