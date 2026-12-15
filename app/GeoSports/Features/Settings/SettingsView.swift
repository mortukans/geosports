//  SettingsView.swift — board 14. Game · Account · Help and feedback · Legal.

import SwiftUI
import StoreKit

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("haptics") private var haptics = true
    @AppStorage("shakeToReport") private var shakeToReport = true
    @AppStorage("mapStyle") private var mapStyle = MapStyle.atlas.rawValue
    @State private var editName = false
    @State private var name = ""
    @State private var confirmDelete = false
    @State private var showScoring = false
    @State private var manageSubscription = false
    @State private var reminderTime = Date()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold)).foregroundStyle(GS.Palette.turf).frame(width: 36, height: 44)
                    }
                    .accessibilityLabel(Text("common.back"))
                    .accessibilityIdentifier("settings.back")
                    ScreenTitle(key: "settings.title")
                }
                group("settings.game") {
                    row {
                        Text("settings.reminder")
                        Spacer()
                        if app.store.db.reminderOn {
                            DatePicker("settings.reminder", selection: $reminderTime, displayedComponents: .hourAndMinute).labelsHidden()
                                .onChange(of: reminderTime) { _, t in setReminder(on: true, at: t) }
                        }
                        Toggle("settings.reminder", isOn: Binding(get: { app.store.db.reminderOn }, set: { on in
                            if on { Task { if await Reminders.requestPermission() { setReminder(on: true, at: reminderTime) } else { app.showToast(L("reminder.denied")) } } }
                            else { setReminder(on: false, at: reminderTime) }
                        })).labelsHidden().tint(GS.Palette.turf)
                    }
                    Divider().padding(.leading, 16)
                    row { Toggle("settings.haptics", isOn: $haptics).tint(GS.Palette.turf) }
                    Divider().padding(.leading, 16)
                    NavigationLink { MapStylePicker() } label: {
                        HStack(spacing: 12) {
                            Text("settings.mapStyle"); Spacer()
                            Text(verbatim: L(MapStyle(rawValue: mapStyle)?.titleKey ?? "mapStyle.atlas")).foregroundStyle(GS.Palette.mute)
                            chevron
                        }
                        .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("settings.mapStyle")
                }
                group("settings.account") {
                    button { name = app.store.db.profile.username; editName = true } label: {
                        Text("settings.username"); Spacer()
                        Text(verbatim: app.store.db.profile.username.isEmpty ? L("settings.username.none") : app.store.db.profile.username).foregroundStyle(GS.Palette.mute)
                        chevron
                    }
                    .accessibilityIdentifier("settings.username")
                    Divider().padding(.leading, 16)
                    if app.isGuest {
                        button { app.showLogin = true } label: {
                            Text("settings.guest"); Spacer(); chevron
                        }
                        .accessibilityIdentifier("settings.signIn")
                    } else {
                        row { Text("settings.apple"); Spacer(); Text("settings.apple.linked").foregroundStyle(GS.Palette.mute) }
                        Divider().padding(.leading, 16)
                        button { app.signOut() } label: { Text("settings.signOut"); Spacer() }
                    }
                    Divider().padding(.leading, 16)
                    button { if app.shop.isPro { manageSubscription = true } else { app.paywallSource = "settings" } } label: {
                        Text("settings.ticket"); Spacer()
                        Text(verbatim: ticketStatus).foregroundStyle(GS.Palette.mute)
                        chevron
                    }
                    .accessibilityIdentifier("settings.ticket")
                }
                group("settings.help") {
                    button { app.feedback.open(.bug) } label: { icon("ladybug.fill", GS.Palette.red); Text("settings.reportBug"); Spacer(); chevron }
                        .accessibilityIdentifier("settings.reportBug")
                    Divider().padding(.leading, 16)
                    button { app.feedback.open(.feature) } label: { icon("lightbulb.fill", GS.Palette.gold); Text("settings.requestFeature"); Spacer(); chevron }
                        .accessibilityIdentifier("settings.requestFeature")
                    Divider().padding(.leading, 16)
                    row { icon("iphone.radiowaves.left.and.right", GS.Palette.turf); Toggle("settings.shakeToReport", isOn: $shakeToReport).tint(GS.Palette.turf) }
                    Divider().padding(.leading, 16)
                    button { showScoring = true } label: { Text("settings.howScoring"); Spacer(); chevron }
                    AdPrivacyChoicesRow {
                        VStack(spacing: 0) {
                            Divider().padding(.leading, 16)
                            HStack(spacing: 12) { icon("hand.raised.fill", GS.Palette.ink); Text("settings.adPrivacy"); Spacer(); chevron }
                                .padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain).foregroundStyle(GS.Palette.ink)
                }
                group("settings.legal") {
                    button { if let u = URL(string: Links.terms) { openURL(u) } } label: { Text("settings.terms"); Spacer(); chevron }
                    Divider().padding(.leading, 16)
                    button { if let u = URL(string: Links.privacy) { openURL(u) } } label: { Text("settings.privacy"); Spacer(); chevron }
                    Divider().padding(.leading, 16)
                    button { confirmDelete = true } label: { Text("settings.delete").foregroundStyle(GS.Palette.danger); Spacer() }
                        .accessibilityIdentifier("settings.delete")
                }
                Text("settings.shakeNote").font(.system(size: 13)).foregroundStyle(GS.Palette.mute).padding(.top, 6).padding(.horizontal, 4)
                Text(verbatim: DeviceInfo.summary + " · " + L("settings.credits")).font(.system(size: 12)).foregroundStyle(GS.Palette.mute).padding(.horizontal, 4)
                if AdsConfig.isTestFlight {
                    Text(verbatim: AdsManager.shared.statusLine).font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(GS.Palette.mute).padding(.horizontal, 4).textSelection(.enabled)
                        .accessibilityIdentifier("settings.adsStatus")
                }
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .tabBarClearance()
        }
        .background(GS.Palette.chalk)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            app.feedback.currentScreen = "settings"
            reminderTime = Calendar.current.date(from: DateComponents(hour: app.store.db.reminderHour, minute: app.store.db.reminderMinute)) ?? Date()
        }
        .alert(Text("settings.username"), isPresented: $editName) {
            TextField("save.username.placeholder", text: $name).textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("common.done") { if AppState.validUsername(name) { app.setUsername(name) } else { app.showToast(L("save.rule")) } }
            Button("common.cancel", role: .cancel) { }
        } message: { Text("save.rule") }
        .alert(Text("settings.delete"), isPresented: $confirmDelete) {
            Button("settings.delete", role: .destructive) { Task { await app.deleteAccount() } }
            Button("common.cancel", role: .cancel) { }
        } message: { Text("settings.delete.confirm") }
        .sheet(isPresented: $showScoring) { HowScoringView().presentationDetents([.large]).presentationCornerRadius(GS.Radius.sheet) }
        .manageSubscriptionsSheet(isPresented: $manageSubscription)
    }

    private var ticketStatus: String {
        if app.isPro {
            if let d = app.shop.expires { return L("settings.ticket.on", d.formatted(date: .abbreviated, time: .omitted)) }
            return L("settings.ticket.active")
        }
        return L("settings.ticket.off")
    }

    private func setReminder(on: Bool, at time: Date) {
        let c = Calendar.current.dateComponents([.hour, .minute], from: time)
        app.store.mutate { db in db.reminderOn = on; db.reminderHour = c.hour ?? 9; db.reminderMinute = c.minute ?? 0 }
        if on { Reminders.schedule(hour: c.hour ?? 9, minute: c.minute ?? 0) } else { Reminders.cancel() }
    }

    // MARK: list pieces

    private var chevron: some View { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(GS.Palette.mute) }

    private func icon(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(color)
            .frame(width: 30, height: 30).background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
    }

    private func group<C: View>(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            GSLabel(text: title, color: GS.Palette.mute).padding(.leading, 4).padding(.top, 14)
            VStack(spacing: 0) { content() }
                .font(.system(size: 17))
                .foregroundStyle(GS.Palette.ink)
                .gsCard(radius: 20)
        }
    }

    private func row<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        HStack(spacing: 12) { content() }.padding(.horizontal, 16).frame(minHeight: 52)
    }

    private func button<C: View>(_ action: @escaping () -> Void, @ViewBuilder label: () -> C) -> some View {
        Button(action: action) {
            HStack(spacing: 12) { label() }.padding(.horizontal, 16).frame(minHeight: 52).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
