//  Shop.swift — Season Ticket with StoreKit 2. Two auto-renewing products in one subscription group.
//  Prices always come from the store (`displayPrice`), never from the app.

import Foundation
import StoreKit
import Observation

@MainActor @Observable
final class Shop {
    static let yearlyID = "lv.geosports.app.pro.yearly"
    static let monthlyID = "lv.geosports.app.pro.monthly"
    static let ids: Set<String> = [yearlyID, monthlyID]

    private(set) var products: [Product] = []
    private(set) var isPro = false
    private(set) var expires: Date?
    private(set) var loaded = false
    /// True after the first entitlement check, so ads never start for a Season Ticket holder at launch.
    private(set) var entitlementsChecked = false
    private(set) var trialEligible = false
    private(set) var purchasing = false
    @ObservationIgnored private var updates: Task<Void, Never>?

    var yearly: Product? { products.first { $0.id == Self.yearlyID } }
    var monthly: Product? { products.first { $0.id == Self.monthlyID } }
    /// False until both products exist in App Store Connect and reach this build.
    var onSale: Bool { yearly != nil || monthly != nil }

    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {        // renewals, refunds, Ask to Buy approvals
                if case .verified(let t) = update { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await load(); await refresh() }
    }

    func load() async {
        let found = (try? await Product.products(for: Self.ids)) ?? []
        products = found
        if let sub = found.first(where: { $0.id == Self.yearlyID })?.subscription {
            trialEligible = await sub.isEligibleForIntroOffer && sub.introductoryOffer != nil
        }
        loaded = true
    }

    struct Entitlement { var active = false; var until: Date? }

    /// What the App Store says right now (tests put their own answer here).
    @ObservationIgnored var readEntitlement: @MainActor () async -> Entitlement = {
        var e = Entitlement()
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let t) = entitlement, Shop.ids.contains(t.productID), t.revocationDate == nil {
                e = Entitlement(active: true, until: t.expirationDate)
            }
        }
        return e
    }

    @ObservationIgnored private var asked = 0
    @ObservationIgnored private var applied = 0

    /// Runs from several places at once (return to the app, restore, purchase): an older check never overrules a newer one.
    func refresh() async {
        asked += 1
        let mine = asked
        let e = await readEntitlement()
        guard mine > applied else { return }
        applied = mine
        isPro = e.active
        expires = e.until
        entitlementsChecked = true
    }

    enum PurchaseOutcome { case bought, notFinished, failed }

    /// `notFinished`: cancelled by the player or waiting for approval (Ask to Buy) — nothing to report as an error.
    func purchase(_ product: Product) async -> PurchaseOutcome {
        purchasing = true
        defer { purchasing = false }
        do {
            let result = try await product.purchase()
            if case .success(let verification) = result, case .verified(let t) = verification {
                await t.finish()
                await refresh()
                return isPro ? .bought : .notFinished
            }
            return .notFinished
        } catch StoreKitError.userCancelled {
            return .notFinished
        } catch {
            return .failed
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }
}
