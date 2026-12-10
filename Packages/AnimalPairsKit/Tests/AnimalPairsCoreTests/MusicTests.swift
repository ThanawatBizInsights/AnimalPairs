@testable import AnimalPairsCore
import XCTest

final class MusicPolicyTests: XCTestCase {
    func testHomeSetupAndGameplayShareOneContinuousTrack() {
        XCTAssertEqual(MusicPolicy.track(for: .menus), .playground)
        XCTAssertEqual(MusicPolicy.track(for: .game), MusicPolicy.track(for: .menus),
                       "the same loop, so Home → board → game never restarts it")
        XCTAssertEqual(MusicPolicy.track(for: .results), .celebration)
        XCTAssertEqual(MusicPolicy.track(for: .parents), .meadow)
        XCTAssertNil(MusicPolicy.track(for: .silent))
        XCTAssertEqual(MusicPolicy.startDelay(for: .game), 0, "gameplay music never waits")
        XCTAssertGreaterThan(MusicPolicy.startDelay(for: .results), 0, "the results jingle plays first")
    }

    func testMusicIsHeardOnlyWhenEverythingAllowsIt() {
        XCTAssertTrue(MusicPolicy.isAudible(enabled: true, appActive: true, interrupted: false,
                                            otherAudioPlaying: false, heldAfterRouteLoss: false))
        let blockers: [(Bool, Bool, Bool, Bool, Bool)] = [
            (false, true, false, false, false), (true, false, false, false, false),
            (true, true, true, false, false), (true, true, false, true, false), (true, true, false, false, true),
        ]
        for b in blockers {
            XCTAssertFalse(MusicPolicy.isAudible(enabled: b.0, appActive: b.1, interrupted: b.2,
                                                 otherAudioPlaying: b.3, heldAfterRouteLoss: b.4), "\(b)")
        }
    }

    func testChristmasLookTracks() {
        XCTAssertEqual(MusicPolicy.track(for: .menus, theme: .christmas), .christmasHome)
        XCTAssertEqual(MusicPolicy.track(for: .setup, theme: .christmas), .christmasSetup)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas), .christmasGame)
        XCTAssertEqual(MusicPolicy.track(for: .results, theme: .christmas), .christmasTrophy)
        XCTAssertEqual(MusicPolicy.track(for: .parents, theme: .christmas), .meadow)
        XCTAssertNil(MusicPolicy.track(for: .silent, theme: .christmas))
        // The everyday look is exactly version 1.0: choosing a board keeps
        // Home's loop, so it never restarts.
        for scene in [MusicScene.menus, .setup, .game, .results, .parents, .silent] {
            XCTAssertEqual(MusicPolicy.candidates(for: scene, theme: .classic).count, scene == .silent ? 0 : 1)
        }
        XCTAssertEqual(MusicPolicy.track(for: .setup), .playground)
        XCTAssertEqual(MusicPolicy.track(for: .menus), .playground)
        let distinct = Set([MusicScene.menus, .setup, .game, .results].compactMap { MusicPolicy.track(for: $0, theme: .christmas) })
        XCTAssertEqual(distinct.count, 4, "four distinct Christmas loops")
    }

    func testMissingChristmasTrackFallsBackStepByStep() {
        let all = Set(AnimalPairsMusicTrack.allCases)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas, available: all), .christmasGame)
        // Today's bundle: the first two Christmas loops only.
        let firstLoops = all.subtracting([.christmasHome, .christmasSetup, .christmasGame, .christmasTrophy])
        XCTAssertEqual(MusicPolicy.track(for: .menus, theme: .christmas, available: firstLoops), .christmasMenu)
        XCTAssertEqual(MusicPolicy.track(for: .setup, theme: .christmas, available: firstLoops), .christmasMenu,
                       "Home and Setup share it, so the music does not restart")
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas, available: firstLoops), .christmasPlay)
        XCTAssertEqual(MusicPolicy.track(for: .results, theme: .christmas, available: firstLoops), .celebration)
        let everydayOnly = firstLoops.subtracting([.christmasMenu, .christmasPlay])
        XCTAssertEqual(MusicPolicy.track(for: .menus, theme: .christmas, available: everydayOnly), .playground)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas, available: everydayOnly), .playground)
        XCTAssertNil(MusicPolicy.track(for: .menus, theme: .christmas, available: []))
    }
}
