import XCTest
import StoreKit
import StoreKitTest
@testable import GeoSports

/// The Season Ticket against Apple's local test store: buying, expiry, refund, restore on a new install, Ask to Buy.
@MainActor
final class SeasonTicketTests: XCTestCase {
    private var session: SKTestSession!

    override func setUp() async throws {
        session = try SKTestSession(configurationFileNamed: "SeasonTicket")
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
    }
    override func tearDown() async throws { session?.clearTransactions(); session = nil }

    private func until(_ what: String, file: StaticString = #filePath, line: UInt = #line, _ ok: () async -> Bool) async {
        for _ in 0..<60 { if await ok() { return }; try? await Task.sleep(for: .milliseconds(250)) }
        XCTFail("never happened: " + what, file: file, line: line)
    }

    /// Some simulators have no certificate for Xcode's test store (iOS 27.3 from the command line): every purchase there is
    /// "unverified", and the app is right to refuse those. Nothing about buying can be tested on them.
    private func needsTrustedStore(_ product: Product) async throws {
        if case .success(.unverified(_, let why)) = try await product.purchase() { throw XCTSkip("test purchases are not signed here: \(why)") }
        session.clearTransactions()
    }

    func testBuyExpireAndRestore() async throws {
        let shop = Shop()
        await shop.load()
        let yearly = try XCTUnwrap(shop.yearly, "the test store has no products")
        XCTAssertNotNil(shop.monthly)
        XCTAssertTrue(shop.trialEligible)
        await shop.refresh()
        XCTAssertFalse(shop.isPro)
        try await needsTrustedStore(yearly)
        let outcome = await shop.purchase(yearly)
        XCTAssertEqual(outcome, .bought)
        XCTAssertTrue(shop.isPro)
        XCTAssertNotNil(shop.expires)

        let newInstall = Shop()
        await newInstall.refresh()
        XCTAssertTrue(newInstall.isPro, "the ticket is found again")

        try session.expireSubscription(productIdentifier: Shop.yearlyID)
        await until("expiry noticed on return to the app") { await shop.refresh(); return !shop.isPro }
        XCTAssertNil(shop.expires)
    }

    func testRefundTakesTheTicketBack() async throws {
        let shop = Shop()
        await shop.load()
        let monthly = try XCTUnwrap(shop.monthly)
        try await needsTrustedStore(monthly)
        shop.start()
        let outcome = await shop.purchase(monthly)
        XCTAssertEqual(outcome, .bought)
        let t = try XCTUnwrap(session.allTransactions().last)
        try session.refundTransaction(identifier: t.identifier)
        await until("refund noticed while the app is open") { !shop.isPro }
    }

    func testAskToBuyIsNoErrorAndArrivesLater() async throws {
        let shop = Shop()
        await shop.load()
        let yearly = try XCTUnwrap(shop.yearly)
        session.askToBuyEnabled = true
        let outcome = await shop.purchase(yearly)
        XCTAssertEqual(outcome, .notFinished)
        XCTAssertFalse(shop.isPro)
        session.askToBuyEnabled = false
        session.clearTransactions()
        try await needsTrustedStore(try XCTUnwrap(shop.monthly))
        session.askToBuyEnabled = true
        shop.start()
        _ = await shop.purchase(yearly)
        let t = try XCTUnwrap(session.allTransactions().last)
        try session.approveAskToBuyTransaction(identifier: t.identifier)
        await until("approval noticed while the app is open") { shop.isPro }
    }

    func testAFailedPurchaseSaysSo() async throws {
        let shop = Shop()
        await shop.load()
        let yearly = try XCTUnwrap(shop.yearly)
        session.failTransactionsEnabled = true
        session.failureError = .cloudServiceNetworkConnectionFailed
        let outcome = await shop.purchase(yearly)
        XCTAssertEqual(outcome, .failed)
        XCTAssertFalse(shop.isPro)
    }

    func testAnExpiredTicketIsNoticedAtTheNextCheck() async {
        let shop = Shop()
        var end: Date? = Date().addingTimeInterval(60)
        shop.readEntitlement = { .init(active: end != nil, until: end) }
        await shop.refresh()
        XCTAssertTrue(shop.isPro)
        end = nil
        await shop.refresh()
        XCTAssertFalse(shop.isPro)
        XCTAssertNil(shop.expires)
    }

    func testAnOldSlowCheckDoesNotUndoANewerOne() async {
        let shop = Shop()
        var n = 0
        shop.readEntitlement = {
            n += 1
            if n == 1 { try? await Task.sleep(for: .milliseconds(500)); return .init() }      // asked before the restore, answered after it
            return .init(active: true, until: nil)
        }
        let slow = Task { await shop.refresh() }
        await until("first check started") { n == 1 }
        await shop.refresh()
        XCTAssertTrue(shop.isPro)
        await slow.value
        XCTAssertTrue(shop.isPro)
    }
}
