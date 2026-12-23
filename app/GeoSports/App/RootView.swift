//  RootView.swift — onboarding gate, the four tabs with the floating tab bar, and the app-wide covers.

import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var app
    @AppStorage("onboarded") private var onboarded = false
    @State private var testSaveRun = false
    @State private var testReminder = false
    @State private var testShareCard = false

    var body: some View {
        @Bindable var app = app
        ZStack {
            if onboarded {
                MainTabs()
                    .transition(.opacity)
            } else {
                OnboardingFlow { onboarded = true }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: onboarded)
        .fullScreenCover(item: $app.activeRound) { context in
            RoundScreen(context: context, api: app.api)
                .environment(app)
        }
        .fullScreenCover(isPresented: Binding(get: { app.paywallSource != nil }, set: { if !$0 { app.paywallSource = nil } })) {
            PaywallView().environment(app)
        }
        .fullScreenCover(isPresented: $app.showLogin) {
            LoginView(showsClose: true) { app.showLogin = false }.environment(app)
        }
        .sheet(item: $app.openSpecial) { special in
            SpecialDetail(special: special, progress: app.progress(special)) { app.playSpecial(special.id) }
                .presentationCornerRadius(GS.Radius.sheet)
        }
        .sheet(isPresented: $testSaveRun) { SaveRunSheet(score: 4215).environment(app).presentationDetents([.height(560)]).presentationCornerRadius(GS.Radius.sheet) }
        .sheet(isPresented: $testReminder) { ReminderSheet().environment(app).presentationDetents([.height(520)]).presentationCornerRadius(GS.Radius.sheet) }
        .fullScreenCover(isPresented: $testShareCard) {
            ShareCard(data: .matchday(15, day: "2026-12-24", scores: [903, 985, 812, 610, 905], run: 14))
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(GS.Palette.ink.ignoresSafeArea())
        }
        .feedbackHost(app.feedback, level: 0)
        .overlay(alignment: .bottom) { ToastView(text: app.toast).padding(.bottom, 110) }
        .onAppear { handleLaunchOpen() }
        // ads: the Season Ticket switches them off; consent + SDK start only after onboarding, free players only
        .onChange(of: app.isPro, initial: true) { _, pro in AdsManager.shared.isAdFree = pro }
        .task(id: onboarded) {
            guard onboarded, !AdsConfig.isTesting else { return }
            for _ in 0..<25 where !app.shop.entitlementsChecked { try? await Task.sleep(for: .milliseconds(200)) }   // ≤ 5 s
            if !app.isPro { await AdsManager.shared.gatherConsentAndStart() }
        }
    }

    /// Screenshot hooks (see LaunchConfig).
    private func handleLaunchOpen() {
        guard LaunchConfig.isUITest, let open = LaunchConfig.open else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            switch open {
            case "paywall": app.paywallSource = "test"
            case "login": app.showLogin = true
            case "special": app.openSpecial = app.shelf.first
            case "bug": app.feedback.open(.bug)
            case "feature": app.feedback.open(.feature)
            case "shake": app.feedback.testPrompt()
            case "round": app.playToday()
            case "savearun": testSaveRun = true
            case "reminder": testReminder = true
            case "sharecard": testShareCard = true
            default: break
            }
        }
    }
}

struct MainTabs: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch app.tab {
                case .today: NavigationStack { TodayView() }
                case .table: NavigationStack { TableView() }
                case .archive: NavigationStack { ArchiveView() }
                case .me: NavigationStack { MeView() }
                }
            }
            .id(app.tab)
            .transition(.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(GS.Palette.chalk)
            .animation(.easeInOut(duration: 0.15), value: app.tab)
            GSTabBar()
        }
        .overlay(alignment: .top) { GS.Palette.chalk.frame(height: 0).background(GS.Palette.chalk.ignoresSafeArea(edges: .top)) }
        .overlay { PromoOverlay() }   // above the status bar strip, so the whole screen dims
        .ignoresSafeArea(.keyboard)
    }
}

/// Floating capsule tab bar: Today · Table · Archive · Me.
struct GSTabBar: View {
    @Environment(AppState.self) private var app
    @Namespace private var pill

    private func icon(_ tab: AppState.Tab) -> String {
        switch tab {
        case .today: "flag"
        case .table: "chart.bar"
        case .archive: "calendar"
        case .me: "person"
        }
    }
    private func title(_ tab: AppState.Tab) -> LocalizedStringKey {
        switch tab {
        case .today: "tab.today"
        case .table: "tab.table"
        case .archive: "tab.archive"
        case .me: "tab.me"
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppState.Tab.allCases, id: \.self) { tab in
                let on = app.tab == tab
                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { app.tab = tab }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: icon(tab)).font(.system(size: 19, weight: .medium)).frame(height: 22)
                        Text(title(tab)).font(.system(size: 11, weight: on ? .bold : .medium))
                    }
                    .foregroundStyle(on ? GS.Palette.turf : GS.Palette.ink)
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .background {
                        if on { Capsule().fill(GS.Palette.mint).matchedGeometryEffect(id: "pill", in: pill) }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("tab.\(tab.rawValue)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(6)
        .background(.white.opacity(0.94), in: Capsule())
        .overlay(Capsule().stroke(GS.Palette.line.opacity(0.7), lineWidth: 1))
        .gsFloat()
        .padding(.horizontal, 22)
        .padding(.bottom, 6)
        .sensoryFeedback(.selection, trigger: app.tab) { _, _ in Haptics.enabled }
    }
}

struct ToastView: View {
    let text: String?
    var body: some View {
        Group {
            if let text {
                Text(verbatim: text).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(GS.Palette.ink, in: Capsule())
                    .padding(.horizontal, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: text)
    }
}

/// Space for the floating tab bar at the bottom of every tab's scroll view.
extension View {
    func tabBarClearance() -> some View { padding(.bottom, 112) }
}

/// A screen title in the display face: TABLE, ARCHIVE, SETTINGS.
struct ScreenTitle: View {
    let key: LocalizedStringKey
    var body: some View {
        Text(key).font(GS.Font.hero).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
            .accessibilityAddTraits(.isHeader)
    }
}
