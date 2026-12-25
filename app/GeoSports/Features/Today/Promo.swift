//  Promo.swift — the pop-up on the front page (Today). Two kinds, never both at once:
//    update     the App Store has a newer version than this one: its own "What's New" text and an Update button
//    christmas  the Christmas Specials are open: once per season, until all three stamps are collected
//  The update check asks Apple's public app lookup; nothing about the player is sent.

import SwiftUI

enum Promo: Equatable {
    case update(version: String, notes: String)
    case christmas
}

enum AppUpdate {
    static let appID = "6845632962"
    struct Latest: Decodable, Equatable {
        let version: String
        let releaseNotes: String?
        let minimumOsVersion: String?
    }
    private struct Lookup: Decodable { let results: [Latest] }

    static var installed: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }

    /// "1.0.10" is newer than "1.0.9"; "1.1" and "1.1.0" are the same.
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    static func decode(_ data: Data) -> Latest? { (try? JSONDecoder().decode(Lookup.self, from: data))?.results.first }

    /// The version on the App Store, or nil when offline or slow.
    static func latest() async -> Latest? {
        guard let url = URL(string: "https://itunes.apple.com/lookup?id=\(appID)") else { return nil }
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 4)
        guard let (data, _) = try? await URLSession.shared.data(for: request) else { return nil }
        return decode(data)
    }
}

extension AppState {
    private static let updateAskedKey = "popupUpdateAskedAt"
    private static let updateVersionKey = "popupUpdateVersion"
    /// After "Later", the same version is offered again no sooner than this.
    private static let updatePause: TimeInterval = 3 * 24 * 3600

    /// One key per season: 1 Dec 2026 – 6 Jan 2027 is "2026".
    static func christmasSeenKey(_ day: String) -> String {
        let p = day.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return "popupChristmas" }
        return "popupChristmas-\(p[1] == 1 ? p[0] - 1 : p[0])"
    }

    /// In season, and at least one Christmas stamp is still missing.
    var christmasOpen: Bool { seasonal.contains { store.db.stamps[$0.id] == nil } }

    /// A Christmas pop-up left open when the season ended (or the last stamp was collected) has nothing to show.
    func dropStalePromo() {
        if promo == .christmas && !christmasOpen { promo = nil }
    }

    /// Called whenever the app comes to the front. Players still in onboarding see nothing.
    func checkPromo() async {
        if LaunchConfig.isUITest {
            switch LaunchConfig.value("-promo") {
            case "christmas": promo = .christmas
            case "update": promo = .update(version: "9.9", notes: L("promo.update.body"))
            default: break
            }
            return
        }
        dropStalePromo()
        guard !LaunchConfig.isUnitTest, promo == nil, !promoChecking, UserDefaults.standard.bool(forKey: "onboarded") else { return }
        promoChecking = true
        defer { promoChecking = false }
        let defaults = UserDefaults.standard
        if let new = await AppUpdate.latest(), AppUpdate.isNewer(new.version, than: AppUpdate.installed),
           !AppUpdate.isNewer(new.minimumOsVersion ?? "0", than: UIDevice.current.systemVersion) {
            let asked = defaults.string(forKey: Self.updateVersionKey) == new.version ? defaults.double(forKey: Self.updateAskedKey) : 0
            if Date().timeIntervalSince1970 - asked > Self.updatePause {
                let notes = (new.releaseNotes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                promo = .update(version: new.version, notes: notes.isEmpty ? L("promo.update.body") : notes)
                return
            }
        }
        if christmasOpen, !defaults.bool(forKey: Self.christmasSeenKey(today)) { promo = .christmas }
    }

    func closePromo() {
        switch promo {
        case .update(let version, _):
            UserDefaults.standard.set(version, forKey: Self.updateVersionKey)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.updateAskedKey)
        case .christmas:
            UserDefaults.standard.set(true, forKey: Self.christmasSeenKey(today))
        case nil: break
        }
        promo = nil
    }
}

/// Dimmed front page with a card that pops out of it. An overlay, not a sheet, so it never fights the ad-consent form.
struct PromoOverlay: View {
    @Environment(AppState.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduce

    /// Waits (no haptic either) while a round, a sheet or another tab is in front.
    private var visible: Promo? {
        app.tab == .today && app.activeRound == nil && app.openSpecial == nil && app.paywallSource == nil && !app.showLogin ? app.promo : nil
    }

    var body: some View {
        ZStack {
            if let promo = visible {
                GS.Palette.ink.opacity(0.55).ignoresSafeArea()
                    .onTapGesture { app.closePromo() }
                    .accessibilityHidden(true)
                    .transition(.opacity)
                PromoCard(promo: promo)
                    .padding(.horizontal, 24)
                    .transition(reduce ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                    .accessibilityAddTraits(.isModal)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.7), value: visible)
        .sensoryFeedback(.impact(weight: .medium), trigger: visible) { _, new in new != nil && Haptics.enabled }
    }
}

private struct PromoCard: View {
    let promo: Promo
    @Environment(AppState.self) private var app
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 14) {
            switch promo {
            case .update(let version, let notes): update(version, notes)
            case .christmas: christmas
            }
        }
        .foregroundStyle(GS.Palette.ink)
        .padding(20)
        .frame(maxWidth: 360)
        .background(GS.Palette.chalk, in: RoundedRectangle(cornerRadius: GS.Radius.sheet))
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .gsFloat()
    }

    @ViewBuilder private var christmas: some View {
        Image(systemName: "snowflake").font(.system(size: 30, weight: .bold)).foregroundStyle(GS.Palette.floodlight)
            .frame(width: 60, height: 60).background(GS.Palette.turf, in: Circle()).accessibilityHidden(true)
        Text("promo.christmas.title").font(GS.Font.display(38)).textCase(.uppercase).multilineTextAlignment(.center)
            .lineLimit(2).minimumScaleFactor(0.7)
        Text("specials.christmas.sub").font(.system(size: 15)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center)
        VStack(spacing: 8) {
            ForEach(app.seasonal) { s in
                Button { open(s) } label: { row(s) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("promo.special.\(s.id)")
            }
        }
        Button("promo.christmas.cta") {
            if let s = app.seasonal.first(where: { app.store.db.stamps[$0.id] == nil }) ?? app.seasonal.first { open(s) } else { app.closePromo() }
        }
        .buttonStyle(GSButtonStyle())
        .accessibilityIdentifier("promo.cta")
        later
    }

    private func row(_ s: SpecialDef) -> some View {
        HStack(spacing: 12) {
            SpecialArt(special: s).frame(width: 52, height: 52).clipShape(RoundedRectangle(cornerRadius: 12))
            Text(verbatim: s.title).font(GS.Font.display(22)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.6)
            Spacer(minLength: 0)
            Image(systemName: app.store.db.stamps[s.id] != nil ? "checkmark.seal.fill" : "chevron.right")
                .font(.system(size: 14, weight: .bold)).foregroundStyle(GS.Palette.turf).accessibilityHidden(true)
        }
        .padding(8).padding(.trailing, 6)
        .contentShape(Rectangle())
        .gsCard(radius: 18)
    }

    @ViewBuilder private func update(_ version: String, _ notes: String) -> some View {
        Image("mark-white").resizable().scaledToFit().padding(14)
            .frame(width: 64, height: 64).background(GS.Palette.turf, in: RoundedRectangle(cornerRadius: 18)).accessibilityHidden(true)
        GSLabel(L("promo.update.version", version))
        Text("promo.update.title").font(GS.Font.display(38)).textCase(.uppercase).multilineTextAlignment(.center)
            .lineLimit(2).minimumScaleFactor(0.7)
        Text(verbatim: notes).font(.system(size: 15)).foregroundStyle(GS.Palette.mute).multilineTextAlignment(.center).lineLimit(8)
        Button("promo.update.cta") {
            if let link = Links.appStore, let url = URL(string: link) { openURL(url) }
            app.closePromo()
        }
        .buttonStyle(GSButtonStyle())
        .accessibilityIdentifier("promo.cta")
        later
    }

    private var later: some View {
        Button("common.later") { app.closePromo() }
            .font(.system(size: 16, weight: .semibold)).foregroundStyle(GS.Palette.turf)
            .frame(maxWidth: .infinity, minHeight: 32)
            .accessibilityIdentifier("promo.later")
    }

    private func open(_ s: SpecialDef) {
        app.closePromo()
        app.openSpecial = s
    }
}
