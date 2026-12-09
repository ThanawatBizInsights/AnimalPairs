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
                          christmasLookAvailable: Bool = true) -> AppModel {
        AppModel(settings: SettingsStore(defaults: defaults ?? isolatedDefaults()),
                 configuration: AppConfiguration(fullUnlockProductID: AppConfiguration.defaultFullUnlockProductID,
                                                 privacyPolicyURL: nil, supportURL: nil,
                                                 christmasLookAvailable: christmasLookAvailable),
                 history: history ?? SwiftDataCompletionStore.inMemory(),
                 snapshots: RoundSnapshotStore(directory: snapshotDirectory ?? temporaryDirectory()),
                 playsOpeningVideo: playsOpeningVideo,
                 audioSession: activeSession(),
                 purchases: purchases)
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
