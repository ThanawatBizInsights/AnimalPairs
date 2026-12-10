import AnimalPairsCore
import XCTest

/// Stands in for UIApplication's icon API.
@MainActor
private final class FakeIconController: AlternateIconControlling {
    var supportsAlternateIcons = true
    var alternateIconName: String?
    var canChangeIconNow = true
    /// Answer requests straight away (like a quick iOS) or hold them.
    var answersImmediately = true
    var failWith: Error?
    private(set) var requests: [String?] = []
    private var pending: [(String?, @MainActor (Error?) -> Void)] = []

    func setAlternateIconName(_ name: String?, completion: @escaping @MainActor (Error?) -> Void) {
        requests.append(name)
        pending.append((name, completion))
        if answersImmediately { answerNext() }
    }

    func answerNext() {
        guard !pending.isEmpty else { return }
        let (name, completion) = pending.removeFirst()
        if let failWith {
            completion(failWith)
        } else {
            alternateIconName = name
            completion(nil)
        }
    }
}

private struct IconError: Error {}

/// XCTest runs tests on the main thread. (A `@MainActor` test class cannot
/// be loaded by Linux XCTest, so each test steps onto the main actor.)
final class AppIconReconcilerTests: XCTestCase {
    private let christmas = "AppIcon-Christmas"

    private func onMain(_ body: @MainActor () throws -> Void) rethrows {
        try MainActor.assumeIsolated(body)
    }

    func testAsksOnceAndNeverRepeatsTheSameRequest() {
        onMain {
            let icon = FakeIconController()
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .requested)
            XCTAssertEqual(icon.alternateIconName, christmas)
            // Launch, foreground, midnight timer, route changes: all ask again.
            for _ in 0..<5 { XCTAssertEqual(reconciler.reconcile(to: christmas), .alreadyShowing) }
            XCTAssertEqual(icon.requests, [christmas], "one request, so Apple's alert shows once")
            XCTAssertEqual(reconciler.requestCount, 1)
        }
    }

    func testThePrimaryIconIsNilAndIsNotRequestedWhenAlreadyShowing() {
        onMain {
            let icon = FakeIconController()             // a fresh install shows the primary icon
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: nil), .alreadyShowing)
            XCTAssertTrue(icon.requests.isEmpty, "no alert outside the season on a fresh install")
            icon.alternateIconName = christmas          // still showing last season's icon
            XCTAssertEqual(reconciler.reconcile(to: nil), .requested)
            XCTAssertEqual(icon.requests, [nil], "nil restores the everyday icon")
            XCTAssertNil(icon.alternateIconName)
            XCTAssertEqual(reconciler.reconcile(to: nil), .alreadyShowing)
        }
    }

    func testUnsupportedDevicesAreLeftAlone() {
        onMain {
            let icon = FakeIconController()
            icon.supportsAlternateIcons = false
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .unsupported)
            XCTAssertTrue(icon.requests.isEmpty)
        }
    }

    func testWaitsUntilTheAppIsActive() {
        onMain {
            let icon = FakeIconController()
            icon.canChangeIconNow = false               // launching, or in the background
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .waitingUntilActive)
            XCTAssertTrue(icon.requests.isEmpty)
            icon.canChangeIconNow = true                // scene phase became active
            XCTAssertEqual(reconciler.reconcile(to: christmas), .requested)
            XCTAssertEqual(icon.requests, [christmas])
        }
    }

    func testAnErrorIsReportedNotThrownAndRetriedOnlyAfterReturningToTheForeground() {
        onMain {
            let icon = FakeIconController()
            icon.failWith = IconError()
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .requested)
            XCTAssertNotNil(reconciler.lastError)
            XCTAssertNil(icon.alternateIconName, "icon unchanged")
            XCTAssertEqual(icon.requests.count, 1, "no immediate retry loop")
            icon.failWith = nil
            XCTAssertEqual(reconciler.reconcile(to: christmas), .waitingAfterError, "not on every screen change")
            XCTAssertEqual(icon.requests.count, 1)
            XCTAssertEqual(reconciler.reconcile(to: nil), .alreadyShowing, "a different wish is not blocked")
            reconciler.allowRetry()                         // back in the foreground
            XCTAssertEqual(reconciler.reconcile(to: christmas), .requested, "next foreground tries again")
            XCTAssertNil(reconciler.lastError)
            XCTAssertEqual(icon.alternateIconName, christmas)
        }
    }

    func testOneRequestAtATimeThenTheLatestWish() {
        onMain {
            let icon = FakeIconController()
            icon.answersImmediately = false
            let reconciler = AppIconReconciler(controller: icon)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .requested)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .waitingForEarlierRequest, "not asked twice")
            XCTAssertEqual(icon.requests, [christmas])
            icon.answerNext()
            XCTAssertEqual(icon.requests, [christmas], "the wish was met: nothing more")

            // The season turns while iOS is still busy: the latest wish follows.
            XCTAssertEqual(reconciler.reconcile(to: nil), .requested)
            XCTAssertEqual(reconciler.reconcile(to: christmas), .waitingForEarlierRequest)
            icon.answerNext()                            // the nil request finishes
            XCTAssertEqual(icon.requests, [christmas, nil, christmas])
            icon.answerNext()
            XCTAssertEqual(icon.alternateIconName, christmas)
            XCTAssertFalse(reconciler.isRequestRunning)
        }
    }
}
