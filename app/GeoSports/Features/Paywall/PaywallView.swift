//  PaywallView.swift — board 12. Season Ticket. Opens only from a locked feature or the Season Ticket row/banner.

import SwiftUI
import StoreKit

struct PaywallView: View {
    @Environment(AppState.self) private var app
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var yearly = true
    @State private var failed = false

    private var shop: Shop { app.shop }
    private var product: Product? { yearly ? shop.yearly : shop.monthly }
    private var trial: Bool { yearly && shop.trialEligible }

    var body: some View {
        GeometryReader { geo in page(height: geo.size.height) }
    }

    private func page(height: CGFloat) -> some View {
        let small = height < 700                 // iPhone SE: tighter, and it scrolls if it still doesn't fit
        return ZStack(alignment: .topTrailing) {
            TurfStripes().ignoresSafeArea()
            FloodlightSweep(duration: 2.4, delay: 0.1, from: 30, to: -14, endOpacity: 0.35, tint: .white)
            Image("land-white").resizable().scaledToFit().opacity(0.07).padding(.top, 60).frame(maxHeight: .infinity, alignment: .top)
                .accessibilityHidden(true)
            ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: small ? 10 : 14) {
                Text("paywall.title").font(GS.Font.label).tracking(1.3).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                    .padding(.horizontal, 10).frame(height: 24).background(GS.Palette.floodlight, in: RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: small ? -10 : -14) {
                    ForEach(L("paywall.headline").split(separator: ". ").map(String.init), id: \.self) { line in
                        Text(verbatim: line.hasSuffix(".") ? line : line + ".").font(GS.Font.display(small ? 50 : 60)).textCase(.uppercase).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.6)
                    }
                }
                .accessibilityElement(children: .combine)
                VStack(alignment: .leading, spacing: 10) {
                    benefit("paywall.b1").riseIn(0.3, distance: 16); benefit("paywall.b2").riseIn(0.5, distance: 16); benefit("paywall.b3").riseIn(0.7, distance: 16)
                    benefit("paywall.benefit.noAds").riseIn(0.9, distance: 16)
                }
                Spacer(minLength: 8)
                planCard(isYearly: true, small: small)
                planCard(isYearly: false, small: small)
                Spacer(minLength: 8)
                if app.isPro {
                    Text("paywall.active").font(GS.Font.display(24)).textCase(.uppercase).foregroundStyle(GS.Palette.floodlight).frame(maxWidth: .infinity)
                } else {
                    Button { Task { await buy() } } label: {
                        if shop.purchasing { DotLoader(color: GS.Palette.ink).frame(height: 24) }
                        else { Text(verbatim: L(trial ? "paywall.ctaTrial" : "paywall.cta")) }
                    }
                    .buttonStyle(GSButtonStyle(fill: GS.Palette.floodlight, text: GS.Palette.ink))
                    .disabled(product == nil || shop.purchasing).opacity(product == nil ? 0.5 : 1)
                    .accessibilityIdentifier("paywall.cta")
                }
                Text(verbatim: terms).font(.system(size: 13)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                HStack(spacing: 18) {
                    Button("paywall.restore") { Task { await shop.restore() } }
                    Button("paywall.termsLink") { if let u = URL(string: Links.terms) { openURL(u) } }
                    Button("paywall.privacy") { if let u = URL(string: Links.privacy) { openURL(u) } }
                }
                .font(.system(size: 14, weight: .semibold)).tint(.white).underline()
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20).padding(.top, small ? 24 : 60).padding(.bottom, 12)
            .frame(minHeight: height)
            }
            .scrollBounceBehavior(.basedOnSize)
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 40, height: 40).background(.white.opacity(0.18), in: Circle())
            }
            .accessibilityLabel(Text("common.close"))
            .accessibilityIdentifier("paywall.close")
            .padding(.trailing, 16).padding(.top, 8)
        }
        .onAppear { app.feedback.currentScreen = "pro" }
        .task { if shop.loaded && !shop.onSale { await shop.load() } }        // the app was opened offline: ask for the prices again
        .sensoryFeedback(.selection, trigger: yearly) { _, _ in Haptics.enabled }
    }

    private func benefit(_ key: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(GS.Palette.floodlight)
            Text(key).font(.system(size: 17)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private func planCard(isYearly: Bool, small: Bool) -> some View {
        let on = yearly == isYearly
        let p = isYearly ? shop.yearly : shop.monthly
        let price: String = {
            guard let p else { return L("paywall.priceSoon") }
            if isYearly {
                let perMonth = (p.price / 12).formatted(p.priceFormatStyle)
                return L("paywall.yearly.price", p.displayPrice, perMonth)
            }
            return L("paywall.monthly.price", p.displayPrice)
        }()
        return Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) { yearly = isYearly } } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: L(isYearly ? "paywall.yearly" : "paywall.monthly")).font(GS.Font.display(28)).textCase(.uppercase).lineLimit(1).minimumScaleFactor(0.7)
                    Text(verbatim: price).font(.system(size: 15)).opacity(0.75)
                }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 26))
                    .foregroundStyle(on ? GS.Palette.turf : Color.white.opacity(0.6))
            }
            .foregroundStyle(on ? GS.Palette.ink : Color.white)
            .padding(.horizontal, 18).frame(height: small ? 66 : 78)
            .background(on ? Color.white : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(on ? GS.Palette.floodlight : Color.white.opacity(0.35), lineWidth: on ? 3 : 1))
            .overlay(alignment: .topTrailing) {
                if isYearly {
                    Text("paywall.save").font(GS.Font.label).tracking(1).textCase(.uppercase).foregroundStyle(GS.Palette.ink)
                        .padding(.horizontal, 8).frame(height: 20).background(GS.Palette.gold, in: RoundedRectangle(cornerRadius: 5))
                        .offset(x: -14, y: -10)
                }
            }
            .scaleEffect(on ? 1.01 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var terms: String {
        guard let p = product else { return L(shop.loaded ? "paywall.notOnSale" : "paywall.loading") }
        if failed { return L("paywall.failed") }
        if yearly { return trial ? L("paywall.terms.trial", p.displayPrice) : L("paywall.terms.yearly", p.displayPrice) }
        return L("paywall.terms", p.displayPrice)
    }

    private func buy() async {
        guard let p = product else { return }
        failed = false
        switch await shop.purchase(p) {
        case .bought: dismiss()
        case .notFinished: break
        case .failed: failed = true
        }
    }
}

enum Links {
    static let terms = "https://mortukans.github.io/geosports/terms.html"
    static let privacy = "https://mortukans.github.io/geosports/privacy.html"
    /// The public App Store link (app id 6845632962). Ships from 1.0.1, after 1.0.0 is live.
    static let appStore: String? = "https://apps.apple.com/app/id6845632962"
}
