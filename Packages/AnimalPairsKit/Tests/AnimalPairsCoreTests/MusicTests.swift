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
        XCTAssertEqual(MusicPolicy.track(for: .menus, theme: .christmas), .christmasMenu)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas), .christmasPlay)
        XCTAssertEqual(MusicPolicy.track(for: .results, theme: .christmas), .celebration)
        XCTAssertEqual(MusicPolicy.track(for: .parents, theme: .christmas), .meadow)
        XCTAssertNil(MusicPolicy.track(for: .silent, theme: .christmas))
        // The everyday look is exactly version 1.0.
        for scene in [MusicScene.menus, .game, .results, .parents, .silent] {
            XCTAssertEqual(MusicPolicy.track(for: scene, theme: .classic), MusicPolicy.track(for: scene))
        }
    }

    func testMissingChristmasTrackFallsBackToTheEverydayLoop() {
        let all = Set(AnimalPairsMusicTrack.allCases)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas, available: all), .christmasPlay)
        let everydayOnly = all.subtracting([.christmasMenu, .christmasPlay])
        XCTAssertEqual(MusicPolicy.track(for: .menus, theme: .christmas, available: everydayOnly), .playground)
        XCTAssertEqual(MusicPolicy.track(for: .game, theme: .christmas, available: everydayOnly), .playground)
        XCTAssertNil(MusicPolicy.track(for: .menus, theme: .christmas, available: []))
    }
}

