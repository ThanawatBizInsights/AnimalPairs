import AnimalPairsCore
import StoreKit
import StoreKitTest
import UIKit
import XCTest
@testable import AnimalPairs

/// Exercises the one-time "Full Game Unlock" (non-consumable) — purchase,
/// Ask to Buy, cancel, failure, refund, restore, relaunch, reinstall — and
/// offer codes against the local StoreKit configuration
/// (Config/Products.storekit). Runs in the iOS Simulator (run it on an
/// iPhone and an iPad simulator). These are *simulated* StoreKit tests: real
/// App Store behaviour is checked with a sandbox account / TestFlight.
@MainActor
final class PurchaseTests: XCTestCase {
    private var session: SKTestSession!
    private var defaults: UserDefaults!
    /// The Full Game Unlock in Config/Products.storekit (must equal
    /// AP_FULL_UNLOCK_PRODUCT_ID).
    private var productID = AppConfiguration.defaultFullUnlockProductID

    override func setUp() async throws {
        // Config/Products.storekit is copied into the test bundle (the
        // AnimalPairsTests target's Copy Bundle Resources), because tests may
        // run on a machine without the source tree: Xcode Cloud builds for
        // testing on one machine and runs the tests on another, so a path
        // built from #filePath does not exist there.
        let url = try XCTUnwrap(StoreKitTestEnvironment.configurationURL,
                                "Products.storekit must be in the AnimalPairsTests bundle resources")
        // The one session for the whole test process, created before its
        // first StoreKit call (see StoreKitTestEnvironment); reset per test below.
        session = try StoreKitTestEnvironment.activate()
        let config = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let products = config?["products"] as? [[String: Any]] ?? []
        XCTAssertEqual(products.count, 1, "exactly one product")
        XCTAssertEqual(products.first?["type"] as? String, "NonConsumable")
        XCTAssertEqual((config?["subscriptionGroups"] as? [Any])?.count ?? 0, 0, "no subscriptions")
        productID = try XCTUnwrap(products.first?["productID"] as? String)
        XCTAssertEqual(productID, AppConfiguration.current.fullUnlockProductID,
                       "Products.storekit and AP_FULL_UNLOCK_PRODUCT_ID must name the same product")
        // A StoreKit call that never answers fails this test after a minute
        // or two instead of holding the whole run for the 10-minute default.
        executionTimeAllowance = 120
        Self.testsRunInProcess += 1
        // A StoreKit call an earlier test gave up on must finish before this
        // test clears StoreKit, or its result could land in this test.
        await settleAbandonedCalls()
        session.resetToDefaultState()
        session.disableDialogs = true
        session.askToBuyEnabled = false      // only testAskToBuyIsPendingAndStaysLocked turns it on
        session.clearTransactions()
        defaults = AppTestSupport.isolatedDefaults()
        try await waitForStoreKit()
        // Every test starts from StoreKit itself showing no purchase.
        let empty = try await step("waiting for StoreKit to show no purchase") {
            await StoreKitState.waitUntil(within: 10) { await !StoreKitState.ownsUnlock(self.productID) }
        }
        XCTAssertTrue(empty, "clearTransactions() left a purchase in StoreKit's current entitlements")
    }

    override func tearDown() async throws {
        // Optional: if setUp failed before the session existed, tearDown must
        // not crash the test host (that crash was reported as a second failure).
        if let session {
            try? await session.setSimulatedError(nil, forAPI: .purchase)   // no test sets one now; kept as a reset
            session.askToBuyEnabled = false
            session.clearTransactions()
        }
        session = nil                 // the shared session stays alive for the next test
    }

    private func makeManager(defaults custom: UserDefaults? = nil,
                             file: StaticString = #filePath, line: UInt = #line) async throws -> PurchaseManager {
        let manager = PurchaseManager(productID: productID,
                                      cacheStore: EntitlementCacheStore(defaults: custom ?? defaults))
        #if DEBUG
        manager.debugMockUnlocked = false
        #endif
        try await step("loading the product (price)", file: file, line: line) { await manager.loadProduct() }
        return manager
    }

    // MARK: Bounded StoreKit steps
    //
    // Each StoreKit step has its own limit and names itself when it does not
    // finish, instead of the whole test hanging silently until the execution
    // time allowance. (That is how build 20 showed that only the test
    // process's first run failed: see StoreKitTestEnvironment.)

    /// Thrown, not also XCTFail'd: XCTest records a thrown error as the
    /// test's failure, so each timeout is reported once, with this message.
    struct StepTimedOut: Error, CustomStringConvertible {
        let description: String
    }
    /// A StoreKit precondition (e.g. "StoreKit lists the purchase") was not
    /// met; the test stops there rather than asserting on a wrong premise.
    /// Reported once, like StepTimedOut.
    struct StoreKitPreconditionNotMet: Error, CustomStringConvertible {
        let description: String
    }

    /// "PurchaseTests.swift:372", for messages of thrown errors (XCTest
    /// reports those where they were thrown, not where the step was called).
    private static func callSite(_ file: StaticString, _ line: UInt) -> String {
        "\(("\(file)" as NSString).lastPathComponent):\(line)"
    }

    /// Runs `operation`; if it has not finished within `seconds`, throws
    /// StepTimedOut naming `what`, where it was called and the test app's state.
    ///
    /// A timed-out operation is cancelled, but StoreKit's `purchase()` and
    /// `AppStore.sync()` are not documented to stop when their task is
    /// cancelled, so it is treated as still running: it is recorded in
    /// `abandonedCalls`, and the next test's setUp waits for it before
    /// clearing StoreKit (see `settleAbandonedCalls`).
    private func step<T>(_ what: String, within seconds: Double = 30,
                         file: StaticString = #filePath, line: UInt = #line,
                         _ operation: @escaping @MainActor () async throws -> T) async throws -> T {
        let done = CallFinished()
        var work: Task<Void, Never>?
        let outcome: Result<T, Error>? = await withCheckedContinuation { continuation in
            let once = ResumeOnce(continuation)
            let timer = Task {
                try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
                once.resume(nil)
            }
            work = Task { @MainActor in
                defer { done.value = true; timer.cancel() }
                do { once.resume(.success(try await operation())) } catch { once.resume(.failure(error)) }
            }
        }
        guard let outcome else {
            work?.cancel()
            Self.abandonedCalls.append(AbandonedCall(label: "\(name): \(what)", finished: done))
            throw StepTimedOut(description: "StoreKit step did not finish within \(Int(seconds)) s: \(what) "
                               + "(called at \(Self.callSite(file, line))). It was cancelled but may still be "
                               + "running in StoreKit. \(Self.hostState())")
        }
        return try outcome.get()
    }

    /// StoreKit calls that timed-out steps left running, across the process.
    private static var abandonedCalls: [AbandonedCall] = []

    /// Before a test clears StoreKit: waits (once, at most 30 s) for calls
    /// earlier tests abandoned. A call that finishes in that time is cleared
    /// away with its result. One that is still running cannot be stopped; the
    /// test that abandoned it has already failed saying so, and this test is
    /// not failed for it (build 23 blamed unrelated tests). If it does
    /// interfere, setUp's "StoreKit shows no purchase" check or this test's
    /// own assertions report that.
    private func settleAbandonedCalls() async {
        Self.abandonedCalls.removeAll { $0.finished.value }
        let unreported = Self.abandonedCalls.filter { !$0.reported }
        guard !unreported.isEmpty else { return }
        _ = await StoreKitState.waitUntil(within: 30) { unreported.allSatisfy { $0.finished.value } }
        for call in unreported where !call.finished.value {
            call.reported = true
            print("PurchaseTests: \(name) starts while a StoreKit call an earlier test abandoned is still running: \(call.label)")
        }
        Self.abandonedCalls.removeAll { $0.finished.value }
    }

    /// The test app's state for failure messages: application state, every
    /// connected scene's activation state and window count, the process and
    /// how many tests it has run (a new process means XCTest relaunched it).
    static func hostState() -> String {
        let app = UIApplication.shared
        let appState: String
        switch app.applicationState {
        case .active: appState = "active"
        case .inactive: appState = "inactive"
        case .background: appState = "background"
        @unknown default: appState = "unknown"
        }
        let scenes = app.connectedScenes.map { scene -> String in
            let state: String
            switch scene.activationState {
            case .foregroundActive: state = "foregroundActive"
            case .foregroundInactive: state = "foregroundInactive"
            case .background: state = "background"
            case .unattached: state = "unattached"
            @unknown default: state = "unknown"
            }
            return "\(state) (\((scene as? UIWindowScene)?.windows.count ?? 0) windows)"
        }
        return "app \(appState); scenes [\(scenes.joined(separator: ", "))]; "
            + "process \(ProcessInfo.processInfo.processIdentifier), test \(testsRunInProcess) in it"
    }

    /// Counts PurchaseTests set-ups in this process (see `hostState`).
    private static var testsRunInProcess = 0

    /// After a purchase made outside the app's flow (`session.buyProduct`),
    /// waits at most 10 s for StoreKit itself to list it in
    /// `currentEntitlements`, so what follows is not racing StoreKit.
    private func waitUntilStoreKitListsThePurchase(file: StaticString = #filePath, line: UInt = #line) async throws {
        let listed = try await step("waiting for StoreKit to list the purchase", file: file, line: line) {
            await StoreKitState.waitUntil(within: 10) { await StoreKitState.ownsUnlock(self.productID) }
        }
        guard listed else {
            // Only to explain the failure, so bounded too: if StoreKit does not
            // answer, the original failure is still reported.
            let newest: String
            do {
                newest = try await step("describing StoreKit's newest transaction", within: 5) { () async -> String in
                    switch await StoreKit.Transaction.latest(for: self.productID) {
                    case .verified(let t)?: return "verified, revoked: \(t.revocationDate != nil)"
                    case .unverified?: return "unverified"
                    case nil: return "none"
                    }
                }
            } catch {
                newest = "unknown, StoreKit did not answer within 5 s"
            }
            throw StoreKitPreconditionNotMet(description:
                "StoreKit did not list the purchase in its current entitlements within 10 s "
                + "(newest transaction for the product: \(newest); called at \(Self.callSite(file, line))). "
                + Self.hostState())
        }
    }

    /// Once per test run: StoreKit's test environment answers a product
    /// request. A first request that gets no answer is retried once; that
    /// is printed in the log, and only two unanswered requests fail.
    private static var storeKitAnswered = false
    private func waitForStoreKit() async throws {
        guard !Self.storeKitAnswered else { return }
        let productID = productID
        for attempt in 1...2 {
            do {
                _ = try await step("StoreKit's first product request (attempt \(attempt))", within: 30) {
                    try await Product.products(for: [productID])
                }
                Self.storeKitAnswered = true
                if attempt == 2 { print("PurchaseTests: StoreKit did not answer its first product request within 30 s; the second answered.") }
                return
            } catch is StepTimedOut where attempt == 1 {
                continue
            }
        }
    }

    /// A completed purchase, delivered to the app exactly as `purchase()`
    /// delivers one: the StoreKit test session buys the product
    /// (`buyProduct`), and the app's `handle(result:)` gets StoreKit's own
    /// verified transaction for it.
    ///
    /// For tests about what the app does with a purchase (unlock, relaunch,
    /// reinstall, offline launch, refund). On Xcode Cloud, `product.purchase()`
    /// never returned in the test app (builds 20-23, even with a simulated
    /// error), while `buyProduct` always did. Ask to Buy and a failed
    /// purchase are tested through the app's own handling of StoreKit's
    /// result and error (see those tests).
    private func buyThroughTestSession(_ manager: PurchaseManager,
                                       file: StaticString = #filePath, line: UInt = #line) async throws {
        let bought = try await step("the test session's purchase", file: file, line: line) {
            try await self.session.buyProduct(identifier: self.productID)
        }
        // StoreKit's verified record of that same transaction (max 10 s).
        let verified = try await step("StoreKit's verified transaction for the purchase", file: file, line: line) {
            () async -> VerificationResult<StoreKit.Transaction>? in
            let deadline = Date().addingTimeInterval(10)
            while true {
                let latest = await StoreKit.Transaction.latest(for: self.productID)
                if case .verified(let transaction)? = latest, transaction.id == bought.id { return latest }
                if Date() >= deadline { return nil }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
        }
        guard let verified else {
            throw StoreKitPreconditionNotMet(description:
                "StoreKit had no verified transaction \(bought.id) for the purchase within 10 s "
                + "(called at \(Self.callSite(file, line))). " + Self.hostState())
        }
        try await step("handling the purchase result", file: file, line: line) {
            await manager.handle(result: .success(verified))
        }
    }

    private func policy(_ manager: PurchaseManager) -> ContentAccessPolicy {
        ContentAccessPolicy(level: manager.accessLevel)
    }

    /// 6 and 12 Classic free; Classic 16/20 and every Exact Pose board locked.
    private func assertFreeTier(_ manager: PurchaseManager, file: StaticString = #filePath, line: UInt = #line) {
        let p = policy(manager)
        for size in BoardSize.allCases {
            XCTAssertEqual(p.isAvailable(GameConfiguration(mode: .classic, boardSize: size)),
                           size == .six || size == .twelve, "Classic \(size.rawValue)", file: file, line: line)
            XCTAssertFalse(p.isAvailable(GameConfiguration(mode: .exactPose, boardSize: size)),
                           "Exact Pose \(size.rawValue)", file: file, line: line)
        }
    }

    private func assertEverythingUnlocked(_ manager: PurchaseManager, file: StaticString = #filePath, line: UInt = #line) {
        let p = policy(manager)
        for mode in GameMode.allCases {
            for size in BoardSize.allCases {
                XCTAssertTrue(p.isAvailable(GameConfiguration(mode: mode, boardSize: size)), file: file, line: line)
            }
        }
    }

    func testProductIsAOneTimeNonConsumableWithAStoreKitPrice() async throws {
        let manager = try await makeManager()
        let product = try XCTUnwrap(manager.product)
        XCTAssertEqual(product.type, .nonConsumable)
        XCTAssertNil(product.subscription, "not a subscription")
        XCTAssertFalse(product.displayPrice.isEmpty, "the app shows StoreKit's localized price")
        // The local test configuration mirrors the App Store Connect price
        // (US$3.99, US storefront). The app never hard-codes it.
        XCTAssertEqual(product.price, Decimal(string: "3.99"))
        XCTAssertTrue(product.displayPrice.contains("3.99"), product.displayPrice)
        XCTAssertEqual(manager.accessLevel, .starter)
    }

    func testFreeTierIsClassicSixAndTwelve() async throws {
        let manager = try await makeManager()
        await manager.refreshEntitlements()
        assertFreeTier(manager)
    }

    func testPurchaseUnlocksEverythingAndSurvivesARelaunch() async throws {
        let manager = try await makeManager()
        try await buyThroughTestSession(manager)
        XCTAssertEqual(manager.flowState, .purchased)
        assertEverythingUnlocked(manager)

        // A new launch honours the verified purchase even before StoreKit answers…
        let relaunched = PurchaseManager(productID: productID, cacheStore: EntitlementCacheStore(defaults: defaults))
        XCTAssertEqual(relaunched.verifiedLevel, .fullGame)
        // …and StoreKit confirms it.
        await relaunched.refreshEntitlements()
        XCTAssertEqual(relaunched.verifiedLevel, .fullGame)
    }

    func testAnotherDeviceOrReinstallWithTheSameAppleAccountIsUnlockedWithoutRestore() async throws {
        let manager = try await makeManager()
        try await buyThroughTestSession(manager)
        // StoreKit records the purchase asynchronously. Wait for StoreKit
        // itself (not the app) to list it, so the next read is not racing it.
        try await waitUntilStoreKitListsThePurchase()
        // The same Apple Account on another iPhone/iPad, or a reinstall: no
        // local cache; launch re-reads verified entitlements, no prompt.
        let otherDevice = PurchaseManager(productID: productID,
                                          cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        XCTAssertEqual(otherDevice.verifiedLevel, .starter)
        try await step("reading entitlements on the other device") { await otherDevice.refreshEntitlements() }
        XCTAssertEqual(otherDevice.verifiedLevel, .fullGame)
        XCTAssertEqual(otherDevice.flowState, .idle, "nothing was shown or asked")
    }

    /// StoreKit's answer to a purchase awaiting a parent's Ask to Buy
    /// approval, handled as the Buy button handles it: pending, still locked.
    func testAskToBuyIsPendingAndStaysLocked() async throws {
        let manager = try await makeManager()
        await manager.handle(result: .pending)
        XCTAssertEqual(manager.flowState, .pendingApproval)
        assertFreeTier(manager)
        // Re-reading (e.g. returning to the app) finds nothing verified yet.
        try await step("re-reading entitlements while approval is pending") { await manager.refreshEntitlements() }
        XCTAssertEqual(manager.flowState, .pendingApproval)
        assertFreeTier(manager)
    }

    /// NOT an Ask to Buy approval test: the StoreKit test session cannot be
    /// relied on here to create and approve a real pending Ask to Buy
    /// transaction. This checks what the app does when, while a purchase is
    /// pending, a verified transaction for the unlock is delivered later
    /// through Transaction.updates (the test session buys it): it unlocks and
    /// reports the purchase.
    func testVerifiedTransactionDeliveredLaterUnlocksAPendingPurchase() async throws {
        let manager = try await makeManager()
        manager.start()                                   // the app listens for Transaction.updates from launch
        await manager.handle(result: .pending)
        XCTAssertEqual(manager.flowState, .pendingApproval)
        try await step("the test session's purchase, delivered later") {
            _ = try await self.session.buyProduct(identifier: self.productID)
        }
        let delivered = try await step("the app receiving it through Transaction.updates") {
            await StoreKitState.waitUntil(within: 10) { manager.flowState == .purchased }
        }
        XCTAssertTrue(delivered, "the verified transaction delivered later unlocks the pending purchase (state: \(manager.flowState))")
        assertEverythingUnlocked(manager)
    }

    func testCancelledPurchaseStaysLocked() async throws {
        let manager = try await makeManager()
        await manager.handle(result: .userCancelled)
        XCTAssertEqual(manager.flowState, .cancelled)
        assertFreeTier(manager)
    }

    /// A purchase StoreKit fails (what the old failTransactionsEnabled and a
    /// simulated `.generic(.unknown)` purchase error produce), through the
    /// Buy button's own error handling: reported as failed, still locked.
    func testFailedTransactionStaysLocked() async throws {
        let manager = try await makeManager()
        manager.handlePurchaseError(StoreKitError.unknown)
        guard case .failed = manager.flowState else {
            return XCTFail("a failed purchase is reported as failed, not \(manager.flowState)")
        }
        XCTAssertNotEqual(manager.verifiedLevel, .fullGame)
        assertFreeTier(manager)
        let owned = try await step("reading StoreKit's current entitlements") {
            await StoreKitState.ownsUnlock(self.productID)
        }
        XCTAssertFalse(owned, "nothing was bought")
    }

    func testRefundRevokesAccess() async throws {
        let manager = try await makeManager()
        manager.start()                          // listens for Transaction.updates, as the app does from launch
        let updates = RevocationRecorder(productID: productID)   // did StoreKit emit the refund as an update?
        try await buyThroughTestSession(manager)
        assertEverythingUnlocked(manager)
        let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == productID })
        try session.refundTransaction(identifier: transaction.identifier)

        // 1. StoreKit applies the refund a moment after refundTransaction
        //    returns. Wait (at most 10 s) for StoreKit's own state, not the app's.
        let refunded = try await step("waiting for StoreKit to show the refund") {
            await StoreKitState.waitUntil(within: 10) { await StoreKitState.showsRefund(self.productID) }
        }
        XCTAssertTrue(refunded, "StoreKit shows the refund (newest transaction revoked, not in current entitlements)")

        // 2. If StoreKit reported the refund through Transaction.updates, the
        //    app's own listener must lock the game with no other help.
        let emitted = try await step("waiting for a refund update") {
            await StoreKitState.waitUntil(within: 2) { updates.sawRevocation }
        }
        if emitted {
            let locked = try await step("the app handling the refund update") {
                await StoreKitState.waitUntil(within: 2) { manager.verifiedLevel == .starter }
            }
            XCTAssertTrue(locked, "the app locks the game when StoreKit reports the refund")
            XCTAssertTrue(manager.wasRefunded, "Parents explains why the game is locked again")
        } else {
            print("PurchaseTests: StoreKit's test session did not emit the refund through Transaction.updates; only the re-read path is checked.")
        }

        // 3. Returning to the app (or a launch) re-reads: locked at once,
        //    Classic 6 and 12 still free, and Parents explains why.
        try await step("re-reading entitlements after the refund") { await manager.refreshEntitlements() }
        assertFreeTier(manager)
        XCTAssertTrue(manager.wasRefunded, "Parents explains why the game is locked again")
        // A relaunch after the refund stays locked.
        let relaunched = PurchaseManager(productID: productID, cacheStore: EntitlementCacheStore(defaults: defaults))
        try await step("reading entitlements after a relaunch") { await relaunched.refreshEntitlements() }
        XCTAssertEqual(relaunched.verifiedLevel, .starter)
        XCTAssertTrue(relaunched.wasRefunded)
    }

    func testNoPurchaseMeansFree() async throws {
        let manager = try await makeManager()
        await manager.refreshEntitlements()
        XCTAssertEqual(manager.accessLevel, .starter)
        XCTAssertFalse(manager.wasRefunded)
    }

    func testRetiredSubscriptionCacheIsRemovedAndIgnored() async throws {
        // Development builds kept a test-subscription record under this key.
        defaults.set(Data("{\"transactionID\":1,\"verifiedAt\":0}".utf8), forKey: "purchases.verifiedEntitlement")
        let manager = PurchaseManager(productID: productID, cacheStore: EntitlementCacheStore(defaults: defaults))
        XCTAssertEqual(manager.verifiedLevel, .starter)
        XCTAssertNil(defaults.object(forKey: "purchases.verifiedEntitlement"))
    }

    // MARK: Gift codes

    func testClosingTheRedeemSheetWithoutACodeNeverUnlocks() async throws {
        let manager = try await makeManager()
        manager.redemptionWait = 0.5
        manager.beginRedemption()
        XCTAssertEqual(manager.flowState, .redeeming)
        XCTAssertTrue(manager.isRedeemSheetPresented)
        await manager.redemptionSheetClosed(.success(()))       // cancelled, or Apple rejected the code
        XCTAssertEqual(manager.flowState, .redeemFoundNothing)
        XCTAssertEqual(manager.verifiedLevel, .starter)
        XCTAssertFalse(manager.isRedeemSheetPresented)
    }

    func testRedeemSheetNetworkFailureIsReportedAndDoesNotUnlock() async throws {
        let manager = try await makeManager()
        manager.redemptionWait = 0.5
        manager.beginRedemption()
        await manager.redemptionSheetClosed(.failure(URLError(.notConnectedToInternet)))
        XCTAssertEqual(manager.flowState, .networkUnavailable)
        XCTAssertEqual(manager.verifiedLevel, .starter)
    }

    func testRedemptionUnlocksOnlyOnceStoreKitHasAVerifiedTransaction() async throws {
        let manager = try await makeManager()
        manager.redemptionWait = 3
        manager.beginRedemption()
        // What a successful redemption delivers: a transaction for the unlock product.
        try await session.buyProduct(identifier: productID)
        await manager.redemptionSheetClosed(.success(()))
        XCTAssertEqual(manager.flowState, .redeemed)
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
    }

    func testSheetClosedTwiceIsCheckedOnce() async throws {
        let manager = try await makeManager()
        manager.redemptionWait = 0.2
        manager.beginRedemption()
        await manager.redemptionSheetClosed(.success(()))
        let state = manager.flowState
        await manager.redemptionSheetClosed(.failure(URLError(.notConnectedToInternet)))
        XCTAssertEqual(manager.flowState, state, "a second close report is ignored")
    }

    func testRedemptionOutsideTheAppUnlocksOnReturn() async throws {
        let manager = try await makeManager()
        manager.start()
        XCTAssertEqual(manager.verifiedLevel, .starter)
        // Redeemed in the App Store app (or approved elsewhere) while the game was in the background.
        try await session.buyProduct(identifier: productID)
        manager.appBecameActive()
        for _ in 0..<30 where manager.verifiedLevel != .fullGame {
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
    }

    func testOfflineLaunchKeepsAVerifiedUnlockUntilStoreKitAnswers() async throws {
        let manager = try await makeManager()
        try await buyThroughTestSession(manager)
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
        // Before (or without) a StoreKit answer, only a previously verified unlock is honoured.
        let offline = PurchaseManager(productID: productID, cacheStore: EntitlementCacheStore(defaults: defaults))
        XCTAssertEqual(offline.verifiedLevel, .fullGame)
        let neverVerified = PurchaseManager(productID: productID,
                                            cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        XCTAssertEqual(neverVerified.verifiedLevel, .starter)
    }

    func testAPlainUserDefaultsFlagNeverUnlocks() async throws {
        defaults.set(true, forKey: "purchases.fullGameUnlock.verified")   // not a verified record
        defaults.set(true, forKey: "fullGameUnlocked")
        let manager = PurchaseManager(productID: productID, cacheStore: EntitlementCacheStore(defaults: defaults))
        XCTAssertEqual(manager.verifiedLevel, .starter)
    }

    // MARK: Restore Purchases

    func testRestoreAfterReinstallFindsThePurchase() async throws {
        try await session.buyProduct(identifier: productID)
        // Restore (AppStore.sync) is what brings the purchase in: no wait on currentEntitlements here.
        // A reinstall: no local cache at all.
        let manager = PurchaseManager(productID: productID,
                                      cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        XCTAssertEqual(manager.verifiedLevel, .starter)
        try await step("Restore (AppStore.sync)") { await manager.restore() }
        XCTAssertEqual(manager.flowState, .restored)
        assertEverythingUnlocked(manager)
    }

    func testRestoreWithNothingToRestore() async throws {
        let manager = try await makeManager()
        try await step("Restore (AppStore.sync)") { await manager.restore() }
        XCTAssertEqual(manager.flowState, .restoreFoundNothing)
        assertFreeTier(manager)
    }

    func testRestoreAfterARefundSaysSo() async throws {
        let manager = try await makeManager()
        try await buyThroughTestSession(manager)
        let transaction = try XCTUnwrap(session.allTransactions().first { $0.productIdentifier == productID })
        try session.refundTransaction(identifier: transaction.identifier)
        try await step("Restore (AppStore.sync)") { await manager.restore() }
        XCTAssertEqual(manager.flowState, .restoreFoundRefunded)
        assertFreeTier(manager)
    }

    func testRestoreTappedTwiceRunsOnce() async throws {
        try await session.buyProduct(identifier: productID)
        // Restore (AppStore.sync) is what brings the purchase in: no wait on currentEntitlements here.
        let manager = PurchaseManager(productID: productID,
                                      cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        try await step("two Restore taps (AppStore.sync)") {
            async let first: Void = manager.restore()
            async let second: Void = manager.restore()     // ignored: a restore is already running
            _ = await (first, second)
        }
        XCTAssertEqual(manager.flowState, .restored)
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
    }

    // MARK: Slow or failing price lookup during Restore and Redeem

    /// A lookup held until the test releases it: a slow network.
    private func makeSlowManager(gate: LookupGate, failure: (any Error & Sendable)? = nil,
                                 defaults custom: UserDefaults? = nil) -> PurchaseManager {
        let counter = gate.counter
        let manager = PurchaseManager(productID: productID,
                                      cacheStore: EntitlementCacheStore(defaults: custom ?? defaults),
                                      lookupProduct: { id in
                                          counter.increment()
                                          await gate.wait()
                                          if let failure { throw failure }
                                          return try await Product.products(for: [id]).first
                                      })
        #if DEBUG
        manager.debugMockUnlocked = false
        #endif
        return manager
    }

    /// Starts the price lookup and returns once it is waiting on the gate.
    private func startLookup(_ manager: PurchaseManager) async -> Task<Void, Never> {
        let load = Task { await manager.loadProduct() }
        for _ in 0..<200 where manager.productLoadState != .loading { await Task.yield() }
        XCTAssertEqual(manager.productLoadState, .loading)
        XCTAssertNil(manager.product)
        XCTAssertEqual(manager.flowState, .idle, "loading the price is not a parent action")
        return load
    }

    func testPriceArrivingAfterRestoreKeepsTheRestoreMessage() async throws {
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate)
        let load = await startLookup(manager)
        try await step("Restore (AppStore.sync)") { await manager.restore() }
        XCTAssertEqual(manager.flowState, .restoreFoundNothing)
        gate.release()                                           // the price comes in late
        await load.value
        XCTAssertEqual(manager.productLoadState, .loaded)
        XCTAssertNotNil(manager.product)
        XCTAssertEqual(manager.flowState, .restoreFoundNothing, "the late lookup must not clear Restore's outcome")
        assertFreeTier(manager)
    }

    func testPriceArrivingDuringRestoreKeepsTheRestoredPurchase() async throws {
        try await session.buyProduct(identifier: productID)
        // Restore (AppStore.sync) is what brings the purchase in: no wait on currentEntitlements here.
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate, defaults: AppTestSupport.isolatedDefaults())
        let load = await startLookup(manager)
        try await step("Restore (AppStore.sync) while the price arrives") {
            async let restoring: Void = manager.restore()
            gate.release()
            await load.value
            await restoring
        }
        XCTAssertEqual(manager.flowState, .restored)
        XCTAssertEqual(manager.productLoadState, .loaded)
        assertEverythingUnlocked(manager)
    }

    func testPriceArrivingWhileTheRedeemSheetIsOpenKeepsTheRedemption() async throws {
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate)
        manager.redemptionWait = 0.5
        let load = await startLookup(manager)
        manager.beginRedemption()
        gate.release()
        await load.value
        XCTAssertEqual(manager.productLoadState, .loaded)
        XCTAssertEqual(manager.flowState, .redeeming, "the sheet is still open")
        XCTAssertTrue(manager.isRedeemSheetPresented)
        await manager.redemptionSheetClosed(.success(()))
        XCTAssertEqual(manager.flowState, .redeemFoundNothing, "closing still rechecks and reports")
        XCTAssertFalse(manager.isRedeemSheetPresented)
        assertFreeTier(manager)
    }

    func testRedemptionIsRecheckedWhenThePriceArrivesAsTheSheetCloses() async throws {
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate)
        manager.redemptionWait = 3
        let load = await startLookup(manager)
        manager.beginRedemption()
        try await session.buyProduct(identifier: productID)    // the code was accepted
        async let closing: Void = manager.redemptionSheetClosed(.success(()))
        gate.release()                                           // and the price lands at the same moment
        await load.value
        await closing
        XCTAssertEqual(manager.flowState, .redeemed)
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
        XCTAssertEqual(manager.productLoadState, .loaded)
    }

    func testFailedLookupDuringRestoreKeepsTheRestoreOutcome() async throws {
        try await session.buyProduct(identifier: productID)
        // Restore (AppStore.sync) is what brings the purchase in: no wait on currentEntitlements here.
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate, failure: URLError(.notConnectedToInternet),
                                      defaults: AppTestSupport.isolatedDefaults())
        let load = await startLookup(manager)
        try await step("Restore (AppStore.sync) while the price lookup fails") {
            async let restoring: Void = manager.restore()
            gate.release()
            await load.value
            await restoring
        }
        XCTAssertEqual(manager.productLoadState, .networkUnavailable)
        XCTAssertNil(manager.product)
        XCTAssertEqual(manager.flowState, .restored, "Restore does not need the price")
        assertEverythingUnlocked(manager)
    }

    func testFailedLookupDuringRedeemStillRechecksWhenTheSheetCloses() async throws {
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate, failure: StoreKitError.notAvailableInStorefront)
        manager.redemptionWait = 3
        let load = await startLookup(manager)
        manager.beginRedemption()
        gate.release()
        await load.value
        XCTAssertEqual(manager.productLoadState, .unavailable)
        XCTAssertEqual(manager.flowState, .redeeming, "a failed lookup does not end the redemption")
        try await session.buyProduct(identifier: productID)
        // This test is about the failed lookup, not about how long the
        // transaction takes to arrive (testRedemptionUnlocksOnlyOnceStoreKit…
        // covers the wait): the code was accepted before the sheet closes.
        try await waitUntilStoreKitListsThePurchase()
        await manager.redemptionSheetClosed(.success(()))
        XCTAssertEqual(manager.flowState, .redeemed)
        XCTAssertEqual(manager.verifiedLevel, .fullGame)
    }

    func testOverlappingPriceLookupsShareOneRequest() async throws {
        let gate = LookupGate()
        let manager = makeSlowManager(gate: gate)
        let first = await startLookup(manager)
        let retry = Task { await manager.loadProduct() }         // "Try again" while it is still loading
        await Task.yield()
        gate.release()
        await first.value
        await retry.value
        XCTAssertEqual(gate.counter.value, 1)
        XCTAssertEqual(manager.productLoadState, .loaded)
    }

    func testStoreErrorsBecomeParentMessages() {
        XCTAssertEqual(PurchaseManager.flowState(for: StoreKitError.userCancelled), .cancelled)
        XCTAssertEqual(PurchaseManager.flowState(for: StoreKitError.networkError(URLError(.notConnectedToInternet))),
                       .networkUnavailable)
        XCTAssertEqual(PurchaseManager.flowState(for: URLError(.timedOut)), .networkUnavailable)
        XCTAssertEqual(PurchaseManager.productLoadState(for: URLError(.timedOut)), .networkUnavailable)
        XCTAssertEqual(PurchaseManager.productLoadState(for: StoreKitError.notAvailableInStorefront), .unavailable)
    }

    // MARK: Saved Full Game Unlock rounds during StoreKit startup

    /// A paid round saved on disk must survive a launch where the saved
    /// round is checked before StoreKit has confirmed the purchase, and
    /// become resumable once it has.
    func testPaidSaveSurvivesStartupAndResumesWhenEntitlementArrives() async throws {
        try await session.buyProduct(identifier: productID)
        try await waitUntilStoreKitListsThePurchase()
        let directory = AppTestSupport.temporaryDirectory()

        // First launch: owned and verified; a 20-card round is in progress.
        let owner = PurchaseManager(productID: productID,
                                    cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        await owner.refreshEntitlements()
        XCTAssertEqual(owner.verifiedLevel, .fullGame, "the owner's purchase is confirmed before the paid round starts")
        guard owner.verifiedLevel == .fullGame else { return }
        let first = AppTestSupport.makeModel(snapshotDirectory: directory, purchases: owner)
        try first.startNewGame(GameConfiguration(mode: .classic, boardSize: .twenty))
        let saved = try XCTUnwrap(first.session?.state)
        first.scenePhaseChanged(.background)

        // Relaunch with no cached entitlement: StoreKit has not answered yet.
        let launching = PurchaseManager(productID: productID,
                                        cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        let relaunched = AppTestSupport.makeModel(snapshotDirectory: directory, purchases: launching)
        XCTAssertEqual(launching.verifiedLevel, .starter)
        relaunched.refreshResumableRound()                    // what start() does before StoreKit answers
        XCTAssertNil(relaunched.resumableRound)
        let store = RoundSnapshotStore(directory: directory)
        XCTAssertTrue(store.hasSnapshot, "the paid save is kept on disk")
        XCTAssertTrue(store.quarantinedFiles.isEmpty, "and not quarantined")
        XCTAssertNil(relaunched.snapshotNotice)

        // StoreKit confirms the purchase: the round becomes resumable by itself.
        await launching.refreshEntitlements()
        let restored = try XCTUnwrap(relaunched.resumableRound)
        XCTAssertEqual(restored.roundID, saved.roundID)
        XCTAssertEqual(restored.tiles.map(\.id), saved.tiles.map(\.id), "same card order")
        relaunched.resumeSavedGame()
        XCTAssertEqual(relaunched.route, .game)
        XCTAssertEqual(relaunched.session?.state.roundID, saved.roundID)
    }

    func testConfirmedNonOwnerCannotResumeAPaidSaveButTheFileIsKept() async throws {
        try await session.buyProduct(identifier: productID)
        try await waitUntilStoreKitListsThePurchase()
        let directory = AppTestSupport.temporaryDirectory()
        let owner = PurchaseManager(productID: productID,
                                    cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        await owner.refreshEntitlements()
        // Only a confirmed owner can start the paid Exact Pose round.
        XCTAssertEqual(owner.verifiedLevel, .fullGame, "the owner's purchase is confirmed before the paid round starts")
        guard owner.verifiedLevel == .fullGame else { return }
        let first = AppTestSupport.makeModel(snapshotDirectory: directory, purchases: owner)
        try first.startNewGame(GameConfiguration(mode: .exactPose, boardSize: .six))
        first.scenePhaseChanged(.background)
        XCTAssertTrue(RoundSnapshotStore(directory: directory).hasSnapshot, "the paid round was saved")

        session.clearTransactions()                            // e.g. another Apple Account
        let gone = try await step("waiting for StoreKit to show no purchase") {
            await StoreKitState.waitUntil(within: 10) { await !StoreKitState.ownsUnlock(self.productID) }
        }
        XCTAssertTrue(gone, "StoreKit no longer lists the purchase")
        let other = PurchaseManager(productID: productID,
                                    cacheStore: EntitlementCacheStore(defaults: AppTestSupport.isolatedDefaults()))
        let model = AppTestSupport.makeModel(snapshotDirectory: directory, purchases: other)
        await other.refreshEntitlements()
        XCTAssertEqual(other.verifiedLevel, .starter, "StoreKit confirms this account does not own the game")
        model.refreshResumableRound()
        XCTAssertNil(model.resumableRound)
        model.resumeSavedGame()                                 // Resume rechecks access
        XCTAssertNil(model.session)
        XCTAssertEqual(model.route, .home)
        XCTAssertTrue(RoundSnapshotStore(directory: directory).hasSnapshot)
    }
}

/// Holds a product lookup until the test releases it, and counts lookups.
private final class LookupGate: Sendable {
    let counter = LookupCounter()
    private let stream: AsyncStream<Void>
    private let continuation: AsyncStream<Void>.Continuation

    init() {
        let pair = AsyncStream.makeStream(of: Void.self)
        stream = pair.stream
        continuation = pair.continuation
    }

    func wait() async {
        for await _ in stream { return }
    }

    func release() {
        continuation.yield()
        continuation.finish()
    }
}

private final class LookupCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    var value: Int { lock.withLock { count } }
    func increment() { lock.withLock { count += 1 } }
}

/// Resumes a continuation once, from whichever task finishes first.
private final class ResumeOnce<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<T, Never>?
    init(_ continuation: CheckedContinuation<T, Never>) { self.continuation = continuation }
    func resume(_ value: T) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}

/// What StoreKit itself currently reports for the unlock (not the app's view).
/// Tests wait on these observable StoreKit outcomes before asserting the app.
@MainActor
enum StoreKitState {
    /// A verified, non-revoked unlock is in the current entitlements.
    static func ownsUnlock(_ productID: String) async -> Bool {
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let t) = result, t.productID == productID, t.revocationDate == nil { return true }
        }
        return false
    }

    /// The newest verified transaction is revoked and nothing active is left.
    static func showsRefund(_ productID: String) async -> Bool {
        guard case .verified(let latest)? = await StoreKit.Transaction.latest(for: productID),
              latest.revocationDate != nil else { return false }
        return await !ownsUnlock(productID)
    }

    /// Re-checks `condition` every 100 ms; false if still unmet after `within` s.
    static func waitUntil(within seconds: Double, _ condition: () async -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while true {
            if await condition() { return true }
            if Date() >= deadline { return false }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
    }
}

/// The test's own `Transaction.updates` listener: records whether StoreKit
/// emitted a revoked transaction for the unlock. Stops when released.
final class RevocationRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var seen = false
    private var task: Task<Void, Never>?

    init(productID: String) {
        task = Task.detached { [weak self] in
            for await update in StoreKit.Transaction.updates {
                guard let self else { return }
                if case .verified(let t) = update, t.productID == productID, t.revocationDate != nil {
                    self.markSeen()
                }
            }
        }
    }

    deinit { task?.cancel() }

    private func markSeen() {
        lock.lock(); seen = true; lock.unlock()
    }

    var sawRevocation: Bool {
        lock.lock(); defer { lock.unlock() }
        return seen
    }
}

/// Set once a step's operation has returned (or thrown).
@MainActor
final class CallFinished {
    var value = false
}

/// A StoreKit call a timed-out step left running.
@MainActor
final class AbandonedCall {
    let label: String
    let finished: CallFinished
    var reported = false

    init(label: String, finished: CallFinished) {
        self.label = label
        self.finished = finished
    }
}
