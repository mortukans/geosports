//  Ads.swift — AdMob banner for free players, only on the clue screen (aiming + planted).
//  From the designer's hand-off (handoff/banner-ads), adapted to this app: the Season Ticket (`AppState.isPro`)
//  turns ads off, consent (UMP) runs after onboarding, and UI tests never load the SDK (`-adsDemo` shows a
//  placeholder banner of real size so the layout can be checked on screenshots).

import SwiftUI
import Network
import GoogleMobileAds
import UserMessagingPlatform

// MARK: - Config

enum AdsConfig {
    /// Google's sample adaptive-banner unit: Debug and TestFlight builds, so no tester ever taps a real ad.
    static let testRoundBannerUnitID = "ca-app-pub-3940256099942544/2435281174"
    /// AdMob › Apps › GeoSports › Ad units › "Round banner": App Store builds only.
    static let realRoundBannerUnitID = "ca-app-pub-8093231342012061/6366650999"
    static var roundBannerUnitID: String {
        #if DEBUG
        return testRoundBannerUnitID
        #else
        return isTestFlight ? testRoundBannerUnitID : realRoundBannerUnitID
        #endif
    }
    /// TestFlight (and Xcode) installs carry a sandbox receipt; App Store installs don't.
    static var isTestFlight: Bool { Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt" }
    static let bayTopPadding: CGFloat = 8
    /// Minimum clear space between the LOCK IT IN card (or the aim pill) and the ad bay.
    static let clearance: CGFloat = 18

    /// Tests never touch the SDK; `-adsDemo YES` draws a placeholder of banner size instead.
    static var isTesting: Bool { LaunchConfig.isUITest || LaunchConfig.isUnitTest }
    static var demo: Bool { LaunchConfig.isUITest && LaunchConfig.value("-adsDemo") == "YES" }
}

// MARK: - Manager

/// Owns consent, SDK start and the "show ads at all" decision.
@MainActor @Observable
final class AdsManager {
    static let shared = AdsManager()

    /// Mirrors the Season Ticket: set from RootView whenever `app.isPro` changes.
    var isAdFree = false
    /// True once consent is gathered (or not needed) and the SDK has started.
    private(set) var isReady = false
    /// Settings shows "Ad privacy choices" when this is true (EEA/UK/CH).
    private(set) var privacyOptionsRequired = false
    @ObservationIgnored private var started = false
    @ObservationIgnored private var gathering = false

    var canShowBanners: Bool { !isAdFree && (isReady || AdsConfig.demo) }

    /// Call after onboarding (never during it), for free players only. UMP shows the GDPR form where required,
    /// then the IDFA explainer and Apple's tracking prompt (both set up in AdMob › Privacy & messaging).
    func gatherConsentAndStart() async {
        guard !isAdFree, !AdsConfig.isTesting, !gathering, !started else { return }
        gathering = true
        defer { gathering = false }
        let params = RequestParameters()
        #if DEBUG
        // EEA form from anywhere: uncomment and add the device hash printed in the console.
        // let debug = DebugSettings(); debug.geography = .EEA; debug.testDeviceIdentifiers = ["<hash>"]; params.debugSettings = debug
        #endif
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: params)
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            // keep going: canRequestAds may still be true from an earlier session
        }
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        startIfAllowed()
    }

    func presentPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
        startIfAllowed()
    }

    private func startIfAllowed() {
        guard ConsentInformation.shared.canRequestAds else { return }
        guard !started else { isReady = true; return }
        started = true
        MobileAds.shared.start { [weak self] _ in
            Task { @MainActor in self?.isReady = true }
        }
    }
}

// MARK: - Connectivity

/// Online/offline from the system path monitor; the bay is not shown offline.
@MainActor @Observable
final class Connectivity {
    static let shared = Connectivity()
    private(set) var isOnline = true
    @ObservationIgnored private let monitor = NWPathMonitor()

    private init() {
        monitor.pathUpdateHandler = { path in
            let online = path.status == .satisfied
            Task { @MainActor in Connectivity.shared.isOnline = online }
        }
        monitor.start(queue: DispatchQueue(label: "geosports.connectivity"))
    }
}

// MARK: - Banner (UIKit bridge)

/// Anchored adaptive banner, full width. Reports its real height, or 0 when nothing filled.
struct AdaptiveBanner: UIViewRepresentable {
    let width: CGFloat
    @Binding var height: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(height: $height) }

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: currentOrientationAnchoredAdaptiveBanner(width: width))
        banner.adUnitID = AdsConfig.roundBannerUnitID
        banner.delegate = context.coordinator
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        banner.load(Request())             // UMP decides personalised vs non-personalised
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {}

    final class Coordinator: NSObject, BannerViewDelegate {
        @Binding var height: CGFloat
        init(height: Binding<CGFloat>) { _height = height }
        func bannerViewDidReceiveAd(_ bannerView: BannerView) {
            withAnimation(.easeOut(duration: 0.25)) { height = bannerView.adSize.size.height }
        }
        func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
            withAnimation(.easeOut(duration: 0.25)) { height = 0 }
        }
    }
}

/// UI tests: a grey stand-in of the banner's real size (62 pt on large phones), so screenshots show the layout.
private struct DemoBanner: View {
    @Binding var height: CGFloat
    var body: some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0x6366F1)).frame(width: 40, height: 40)
                .overlay(Text(verbatim: "T").font(.system(size: 18, weight: .bold)).foregroundStyle(.white))
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Test ad · Sample advertiser").font(.system(size: 14, weight: .semibold))
                Text(verbatim: "Creative supplied by AdMob").font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Spacer()
            Text(verbatim: "Install").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 30).background(Color.blue, in: Capsule())
        }
        .padding(.horizontal, 12)
        .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { withAnimation(.easeOut(duration: 0.25)) { height = 62 } } }
    }
}

// MARK: - The bay under the round controls

/// Chalk strip with a hairline on top, the banner 8 pt below it, the home indicator under it, and 18 pt of
/// clear space above. Takes no space until an ad fills; never appears if none does.
struct RoundAdBay: View {
    let width: CGFloat
    @State private var bannerHeight: CGFloat = 0
    private var filled: Bool { bannerHeight > 0 }

    var body: some View {
        Group {
            if AdsConfig.demo { DemoBanner(height: $bannerHeight) } else { AdaptiveBanner(width: width, height: $bannerHeight) }
        }
        .frame(width: width, height: filled ? bannerHeight : 1)          // 1 pt while loading keeps it alive
        .opacity(filled ? 1 : 0)
        .padding(.top, filled ? AdsConfig.bayTopPadding : 0)
        .frame(maxWidth: .infinity)
        .background {
            if filled {
                GS.Palette.chalk
                    .overlay(alignment: .top) { Rectangle().fill(GS.Palette.ink.opacity(0.10)).frame(height: 1) }
                    .ignoresSafeArea(edges: .bottom)
            }
        }
        .padding(.top, filled ? AdsConfig.clearance : 0)                  // the 18 pt clear space (transparent)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("ads.a11y.label"))
        .accessibilityIdentifier("round.adBay")
    }
}

// MARK: - How the round uses it

extension View {
    /// The bay stays mounted for the whole round (one banner for all five clues); it is hidden, not destroyed,
    /// on reveal, story and Full time.
    func roundBanner(isClue: Bool) -> some View { modifier(RoundBannerModifier(isClue: isClue)) }
}

private struct RoundBannerModifier: ViewModifier {
    let isClue: Bool
    @State private var ads = AdsManager.shared
    @State private var net = Connectivity.shared
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if ads.canShowBanners && net.isOnline && width > 0 {
                    RoundAdBay(width: width)
                        .frame(height: isClue ? nil : 0, alignment: .top)
                        .opacity(isClue ? 1 : 0)
                        .clipped()
                        .allowsHitTesting(isClue)
                }
            }
    }
}

// MARK: - Settings row

/// Shown in Settings for free players where consent rules require a way to change choices.
struct AdPrivacyChoicesRow<Label: View>: View {
    @State private var ads = AdsManager.shared
    @ViewBuilder var label: () -> Label
    var body: some View {
        if !ads.isAdFree && ads.privacyOptionsRequired {
            Button { Task { await ads.presentPrivacyOptions() } } label: { label() }
                .accessibilityIdentifier("settings.adPrivacy")
        }
    }
}
