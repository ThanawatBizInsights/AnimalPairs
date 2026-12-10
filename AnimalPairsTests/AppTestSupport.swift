import AnimalPairsCore
import Foundation
@testable import AnimalPairs

@MainActor
enum AppTestSupport {
    static func temporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("AnimalPairsTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func isolatedDefaults() -> UserDefaults {
        let name = "AnimalPairsTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    /// An AppModel wired to temporary, isolated storage.
    static func makeModel(snapshotDirectory: URL? = nil,
                          history: CompletionHistoryStore? = nil,
                          defaults: UserDefaults? = nil,
                          playsOpeningVideo: Bool = false,
                          purchases: PurchaseManager? = nil,
                          christmasLookAvailable: Bool = true,
                          now: @escaping () -> Date = { AppTestSupport.outOfSeason },
                          icon: FakeAppIcon? = nil) -> AppModel {
        AppModel(settings: SettingsStore(defaults: defaults ?? isolatedDefaults()),
                 configuration: AppConfiguration(fullUnlockProductID: AppConfiguration.defaultFullUnlockProductID,
                                                 privacyPolicyURL: nil, supportURL: nil,
                                                 christmasLookAvailable: christmasLookAvailable),
                 history: history ?? SwiftDataCompletionStore.inMemory(),
                 snapshots: RoundSnapshotStore(directory: snapshotDirectory ?? temporaryDirectory()),
                 playsOpeningVideo: playsOpeningVideo,
                 audioSession: activeSession(),
                 purchases: purchases ?? freeTierPurchases(),
                 now: now,
                 iconController: icon ?? FakeAppIcon())
    }

    /// A purchase manager for tests that are not about purchases: its own
    /// empty entitlement cache (never the simulator's UserDefaults.standard,
    /// which a purchase in another test or the app could have filled) and no
    /// App Store price lookup. It still reads StoreKit's verified
    /// entitlements, as the app does.
    static func freeTierPurchases() -> PurchaseManager {
        // Before anything in this process touches StoreKit (start() reads
        // Transaction.updates): see StoreKitTestEnvironment.
        StoreKitTestEnvironment.activateOrFail()
        let manager = PurchaseManager(productID: AppConfiguration.defaultFullUnlockProductID,
                                      cacheStore: EntitlementCacheStore(defaults: isolatedDefaults()),
                                      lookupProduct: { _ in nil })
        #if DEBUG
        if manager.debugMockUnlocked { manager.debugMockUnlocked = false }
        #endif
        return manager
    }

    /// A fixed date outside the Christmas season (15 June 2027, noon in
    /// Bangkok), so tests see the Normal look whatever day they run.
    nonisolated static let outOfSeason = bangkok(2027, 6, 15, 12)
    /// A fixed date inside the season (10 December 2026, noon in Bangkok).
    nonisolated static let inSeason = bangkok(2026, 12, 10, 12)

    nonisolated static func bangkok(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Bangkok")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// An audio session controller that activates synchronously, so tests can
    /// play sounds immediately (the app activates off the main thread).
    static func activeSession() -> AudioSessionController {
        let session = AudioSessionController(runner: AudioSessionController.immediateRunner)
        session.activate()
        return session
    }

    static func summary(_ i: Int, id: UUID = UUID()) -> RoundSummary {
        RoundSummary(roundID: id, configuration: GameConfiguration(mode: .classic, boardSize: .six),
                     attempts: 4, hintsUsed: 1, pairCount: 3,
                     startedAt: Date(timeIntervalSince1970: Double(i) * 100),
                     completedAt: Date(timeIntervalSince1970: Double(i) * 100 + 50))
    }
}

/// Stands in for UIApplication's alternate icon API, so no test ever changes
/// the simulator's real Home Screen icon (or shows Apple's alert). Answers
/// at once, like iOS on success, unless told to fail.
@MainActor
final class FakeAppIcon: AlternateIconControlling {
    var supportsAlternateIcons = true
    var alternateIconName: String?
    var canChangeIconNow = true
    var failure: Error?
    /// Every icon iOS was asked for, in order (`nil` = the primary icon).
    private(set) var requests: [String?] = []

    init(showing name: String? = nil) {
        alternateIconName = name
    }

    func setAlternateIconName(_ name: String?, completion: @escaping @MainActor (Error?) -> Void) {
        requests.append(name)
        if failure == nil { alternateIconName = name }
        completion(failure)
    }
}

/// A clock tests can move forward.
final class TestClock: @unchecked Sendable {
    var date: Date
    init(_ date: Date) { self.date = date }
    var now: () -> Date { { [unowned self] in self.date } }
}
