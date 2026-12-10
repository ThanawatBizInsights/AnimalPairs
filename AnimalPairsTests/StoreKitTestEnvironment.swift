import Foundation
import StoreKitTest
import XCTest

/// One local StoreKit test session for the whole test process, created
/// before the process makes its first StoreKit call.
///
/// Why: on Xcode Cloud (builds 19 and 20) every StoreKit purchase test failed
/// until XCTest restarted the test app, and none failed after it. AppFlow,
/// AudioSession and Music tests run first and call `AppModel.start()`, which
/// reads `Transaction.updates` / `currentEntitlements`. In that first process
/// StoreKit was used before any `SKTestSession` existed, and later sessions
/// did not take over: `product.purchase()` never returned, transactions made
/// with `buyProduct` were not in the app's entitlements, and `AppStore.sync()`
/// hung. After the restart PurchaseTests created its session before any
/// StoreKit call, and every purchase, refund and restore test passed.
///
/// Every test path that can reach StoreKit calls `activate()` first:
/// `AppTestSupport.freeTierPurchases()` (all non-purchase suites) and
/// `PurchaseTests.setUp()`. A new suite that creates a `PurchaseManager`
/// some other way must do the same.
@MainActor
enum StoreKitTestEnvironment {
    private static var shared: SKTestSession?

    struct MissingConfiguration: Error, CustomStringConvertible {
        var description: String { "Products.storekit must be in the AnimalPairsTests bundle resources" }
    }

    /// The process-wide session (created on first use, from the
    /// Products.storekit copied into the test bundle). Safe to call repeatedly.
    @discardableResult
    static func activate() throws -> SKTestSession {
        if let shared { return shared }
        guard let url = configurationURL else { throw MissingConfiguration() }
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        shared = session
        return session
    }

    /// Config/Products.storekit, copied into the test bundle (Xcode Cloud runs
    /// tests on a machine without the source tree).
    static var configurationURL: URL? {
        Bundle(for: BundleToken.self).url(forResource: "Products", withExtension: "storekit")
    }

    /// `activate()` for helpers that cannot throw: records a test failure
    /// instead, so a missing configuration is never silent.
    static func activateOrFail(file: StaticString = #filePath, line: UInt = #line) {
        do { try activate() } catch { XCTFail("Local StoreKit test session: \(error)", file: file, line: line) }
    }
}

private final class BundleToken {}
