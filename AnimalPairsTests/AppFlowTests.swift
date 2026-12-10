import AVFoundation
import AnimalPairsCore
import SwiftUI
import UIKit
import XCTest
@testable import AnimalPairs

@MainActor
final class AppFlowTests: XCTestCase {
    func testBundledContentIsCompleteAndLoaded() {
        let model = AppTestSupport.makeModel()
        XCTAssertNil(model.contentError)
        XCTAssertEqual(model.catalog.manifest.artworks.count, 100, "80 everyday pictures + 10 Santa + 10 violin")
        XCTAssertFalse(model.catalog.manifest.artworks.contains { $0.poseID == "stretch" }, "Stretch is retired")
        XCTAssertTrue(model.catalog.missingArtworks.isEmpty, "every manifest resource is in the asset catalog")
        XCTAssertTrue(model.catalog.manifest.placeholderArtworks.isEmpty, "no development placeholders")
    }

    func testEveryPoseImageLoadsAsATransparentSquare() throws {
        let model = AppTestSupport.makeModel()
        for art in model.catalog.manifest.artworks {
            let image = try XCTUnwrap(UIImage(named: art.resourceName), "\(art.resourceName) is not in the asset catalog")
            XCTAssertEqual(image.size.width, image.size.height, "\(art.resourceName) must be square (never stretched)")
            let alpha = image.cgImage?.alphaInfo
            XCTAssertTrue(alpha != CGImageAlphaInfo.none && alpha != .noneSkipLast && alpha != .noneSkipFirst,
                          "\(art.resourceName) keeps its transparency")
        }
    }

    func testSpeakerButtonMutesEverythingAndRestoresParentsChoices() {
        let defaults = AppTestSupport.isolatedDefaults()
        let model = AppTestSupport.makeModel(defaults: defaults)
        // Parents: music off, effects and voice on.
        model.setMusicEnabled(false)
        XCTAssertTrue(model.isAnySoundOn)

        model.toggleAllSound()                          // mute
        XCTAssertFalse(model.isAnySoundOn)
        XCTAssertTrue(model.settings.allSoundMuted)
        XCTAssertTrue(model.audio.isMuted)
        XCTAssertFalse(model.audio.music.enabled, "no music while muted")
        XCTAssertFalse(model.audio.narrate(.roundStarted, after: 0), "no narration while muted")
        XCTAssertNil(model.audio.playMatchClip(for: model.catalog.manifest.characters.first?.id),
                     "no animal clip while muted")
        XCTAssertFalse(model.openingVideoAudible)
        // The Parents switches are untouched underneath.
        XCTAssertTrue(model.settings.soundEnabled)
        XCTAssertTrue(model.settings.voiceEnabled)
        XCTAssertFalse(model.settings.musicEnabled)

        // Mute survives a relaunch.
        XCTAssertFalse(AppTestSupport.makeModel(defaults: defaults).isAnySoundOn)

        model.toggleAllSound()                          // unmute restores exactly
        XCTAssertTrue(model.isAnySoundOn)
        XCTAssertFalse(model.audio.isMuted)
        XCTAssertTrue(model.settings.soundEnabled && model.settings.voiceEnabled)
        XCTAssertFalse(model.settings.musicEnabled, "music stays off as chosen in Parents")
        XCTAssertFalse(model.audio.music.enabled)
    }

    func testSpeakerButtonShowsOnWhenOnlyNarrationIsEnabled() {
        let model = AppTestSupport.makeModel()
        model.setMusicEnabled(false)
        model.setSoundEnabled(false)
        XCTAssertTrue(model.settings.voiceEnabled)
        XCTAssertTrue(model.isAnySoundOn, "narration alone is audible, so the icon shows sound on")
        model.toggleAllSound()
        XCTAssertFalse(model.isAnySoundOn)
        XCTAssertTrue(model.audio.isMuted)
    }

    func testSpeakerButtonWithEverySwitchOffTurnsThemOn() {
        let model = AppTestSupport.makeModel()
        model.setMusicEnabled(false)
        model.setSoundEnabled(false)
        model.setVoiceEnabled(false)
        XCTAssertFalse(model.isAnySoundOn)
        model.toggleAllSound()
        XCTAssertTrue(model.isAnySoundOn)
        XCTAssertTrue(model.settings.musicEnabled && model.settings.soundEnabled && model.settings.voiceEnabled)
    }

    func testTurningASwitchOnInParentsLiftsTheMute() {
        let model = AppTestSupport.makeModel()
        model.toggleAllSound()
        XCTAssertTrue(model.audio.isMuted)
        model.setMusicEnabled(true)
        XCTAssertFalse(model.audio.isMuted)
        XCTAssertTrue(model.isAnySoundOn)
    }

    func testInterfaceGraphicsAndIconAreBundled() {
        for name in BrandGraphic.all {
            XCTAssertNotNil(UIImage(named: name), "missing UI graphic \(name)")
        }
    }

    func testSoundEffectsSettingIsSavedAndApplied() {
        let defaults = AppTestSupport.isolatedDefaults()
        let model = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertTrue(model.settings.soundEnabled, "on by default")
        XCTAssertTrue(model.audio.isEnabled)
        model.setSoundEnabled(false)
        XCTAssertFalse(model.audio.isEnabled)
        let relaunched = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertFalse(relaunched.settings.soundEnabled, "the choice survives a relaunch")
        XCTAssertFalse(relaunched.audio.isEnabled)
    }

    func testEffectsPlayTheirFileAFallbackOrStaySilentUntilApproved() {
        let audio = AudioManager(isEnabled: false, voiceEnabled: false)
        for effect in SoundEffect.allCases where !effect.fallbackFiles.isEmpty {
            XCTAssertTrue(audio.loadedEffects.contains(effect), "\(effect) should have its file or a fallback")
        }
        // Batch 1 is approved: these play their own generated files.
        for effect: SoundEffect in [.cardFlip, .cardClose, .pairMatch, .pairMiss, .boardComplete,
                                    .buttonTap, .gameStart, .completionJingle] {
            XCTAssertEqual(audio.resolvedFiles[effect], "\(effect.rawValue).wav")
        }
    }

    func testVoiceSwitchIsSavedSeparatelyFromSoundEffects() {
        let defaults = AppTestSupport.isolatedDefaults()
        let model = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertTrue(model.settings.voiceEnabled)
        model.setVoiceEnabled(false)
        XCTAssertFalse(model.audio.voiceEnabled)
        XCTAssertTrue(model.audio.isEnabled, "sound effects are unaffected")
        let relaunched = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertFalse(relaunched.settings.voiceEnabled)
        XCTAssertTrue(relaunched.settings.soundEnabled)
    }


    func testOpeningVideoIsBundledAndPlaysOncePerLaunch() throws {
        let url = try XCTUnwrap(OpeningVideo.url(), "opening_video.mp4 must be in the app target")
        XCTAssertGreaterThan(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0, 1_000_000)

        let defaults = AppTestSupport.isolatedDefaults()
        let model = AppTestSupport.makeModel(defaults: defaults, playsOpeningVideo: true)
        XCTAssertEqual(model.route, .opening)
        model.finishOpening()
        XCTAssertEqual(model.route, .home, "first launch goes straight to Home after the video")
        model.finishOpening()
        XCTAssertEqual(model.route, .home, "finishing twice is harmless")

        try model.startNewGame(GameConfiguration(mode: .classic, boardSize: .six))
        model.goHome()
        XCTAssertEqual(model.route, .home, "returning from a board never replays the video")

        let nextLaunch = AppTestSupport.makeModel(defaults: defaults, playsOpeningVideo: true)
        XCTAssertEqual(nextLaunch.route, .opening)
        nextLaunch.finishOpening()
        XCTAssertEqual(nextLaunch.route, .home, "later launches go to Home after the video")
    }

    func testBundledOpeningVideoIsTheHighResolutionVersion() async throws {
        let url = try XCTUnwrap(OpeningVideo.url())
        let asset = AVURLAsset(url: url)
        // XCTest's assertion arguments are synchronous autoclosures, so each
        // async result is awaited first and the finished value is asserted.
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let video = try XCTUnwrap(videoTracks.first)
        let size = try await video.load(.naturalSize)
        XCTAssertEqual(size.width, 1080)
        XCTAssertEqual(size.height, 1920, "portrait 9:16, shown aspect-fit (never stretched or cropped)")
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertFalse(audioTracks.isEmpty, "the video keeps its soundtrack")
        let seconds = try await asset.load(.duration).seconds
        XCTAssertEqual(seconds, 7.93, accuracy: 0.1)
        XCTAssertLessThan(seconds, OpeningVideo.maximumDuration)
    }

    func testBackgroundingDuringTheVideoContinuesToHome() {
        let model = AppTestSupport.makeModel(playsOpeningVideo: true)
        model.scenePhaseChanged(.background)
        XCTAssertEqual(model.route, .home)
        model.scenePhaseChanged(.active)
        XCTAssertEqual(model.route, .home, "returning from the background stays on Home")
    }

    func testOpeningVideoAudioFollowsSoundAndMusicSettings() {
        let model = AppTestSupport.makeModel()
        XCTAssertTrue(model.settings.musicEnabled, "Music is on for a fresh install")
        XCTAssertTrue(model.hasMusic)
        XCTAssertTrue(model.openingVideoAudible)
        model.setSoundEnabled(false)
        XCTAssertTrue(model.openingVideoAudible, "Music is still on")
        model.setMusicEnabled(false)
        XCTAssertFalse(model.openingVideoAudible, "muted when both switches are off")
        model.setMusicEnabled(true)
        model.toggleAllSound()
        XCTAssertFalse(model.openingVideoAudible, "the speaker button's mute silences the video too")
    }

    func testMusicAndSoundEffectsAreSavedIndependently() {
        let defaults = AppTestSupport.isolatedDefaults()
        let model = AppTestSupport.makeModel(defaults: defaults)
        model.setMusicEnabled(false)
        XCTAssertFalse(model.audio.musicEnabled)
        XCTAssertTrue(model.audio.isEnabled, "Sound Effects unchanged")
        var relaunched = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertFalse(relaunched.settings.musicEnabled)
        XCTAssertFalse(relaunched.audio.musicEnabled)
        XCTAssertTrue(relaunched.settings.soundEnabled)
        relaunched.setSoundEnabled(false)
        relaunched.setMusicEnabled(true)
        relaunched = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertTrue(relaunched.settings.musicEnabled)
        XCTAssertFalse(relaunched.settings.soundEnabled)
        XCTAssertTrue(relaunched.settings.voiceEnabled)
    }

    func testAnExistingExplicitMusicChoiceIsKept() {
        let defaults = AppTestSupport.isolatedDefaults()
        defaults.set(false, forKey: "settings.musicEnabled")      // chosen before this version
        XCTAssertFalse(AppTestSupport.makeModel(defaults: defaults).settings.musicEnabled)
        XCTAssertTrue(AppTestSupport.makeModel().settings.musicEnabled, "fresh install: on")
    }

    func testApprovedInterfaceAndRewardSoundsAreBundled() {
        let audio = AudioManager(isEnabled: false, voiceEnabled: false)
        for effect: SoundEffect in [.modeSelect, .back, .pause, .resume, .starEarn, .badgeReveal,
                                    .perfectRound, .confetti, .hint, .tryAgain, .newBest] {
            XCTAssertEqual(audio.resolvedFiles[effect], "\(effect.rawValue).wav", "\(effect) should play its own file")
        }
        XCTAssertTrue(audio.loadedVoiceLines.isEmpty, "no voice recordings are bundled")
    }

    func testEveryLaunchOpensHomeWithoutAnIntroductionPage() {
        // Fresh install (empty settings), ordinary relaunch, and an install
        // that still carries the old "seen the introduction" flag.
        let defaults = AppTestSupport.isolatedDefaults()
        let fresh = AppTestSupport.makeModel(defaults: defaults)
        XCTAssertEqual(fresh.route, .home)
        XCTAssertEqual(AppTestSupport.makeModel(defaults: defaults).route, .home)
        let upgraded = AppTestSupport.isolatedDefaults()
        upgraded.set(false, forKey: "settings.hasSeenWelcome")
        XCTAssertEqual(AppTestSupport.makeModel(defaults: upgraded).route, .home)
        XCTAssertNil(upgraded.object(forKey: "settings.hasSeenWelcome"), "the retired flag is cleaned up")
        let afterVideo = AppTestSupport.makeModel(defaults: AppTestSupport.isolatedDefaults(), playsOpeningVideo: true)
        afterVideo.finishOpening()
        XCTAssertEqual(afterVideo.route, .home)
    }

    func testFreePlayersCanPlayClassicSixAndTwelveButNothingElse() throws {
        let model = AppTestSupport.makeModel()
        XCTAssertFalse(model.purchases.isUnlocked, "tests start on the free tier (isolated purchase cache)")
        // Free and unlimited: Classic with 6 or 12 cards, as many times as
        // a child likes, with no purchase step in between.
        for _ in 0..<3 {
            for size in [BoardSize.six, .twelve] {
                XCTAssertNoThrow(try model.startNewGame(GameConfiguration(mode: .classic, boardSize: size)))
                XCTAssertEqual(model.route, .game)
                XCTAssertEqual(model.session?.state.tiles.count, size.rawValue)
            }
        }
        XCTAssertEqual(model.purchases.flowState, .idle, "playing never starts a purchase")
        // Locked options never start a game (and never open a purchase sheet:
        // Setup shows the "ask a grown-up" message instead).
        var locked = [GameConfiguration(mode: .classic, boardSize: .sixteen),
                      GameConfiguration(mode: .classic, boardSize: .twenty)]
        locked += BoardSize.allCases.map { GameConfiguration(mode: .exactPose, boardSize: $0) }
        for config in locked {
            XCTAssertThrowsError(try model.startNewGame(config), "\(config)") { error in
                XCTAssertEqual(error as? AppModel.StartError, .locked)
            }
        }
        XCTAssertEqual(model.purchases.flowState, .idle)
    }

    func testBackgroundPausesSavesAndResumesWithoutReshuffle() throws {
        let directory = AppTestSupport.temporaryDirectory()
        let model = AppTestSupport.makeModel(snapshotDirectory: directory)
        try model.startNewGame(GameConfiguration(mode: .classic, boardSize: .six))
        let session = try XCTUnwrap(model.session)
        let firstTile = session.state.tiles[0].id
        session.tap(firstTile)

        model.scenePhaseChanged(.background)
        XCTAssertTrue(session.state.isPaused)
        XCTAssertTrue(session.isPauseMenuVisible)

        // A fresh launch restores the same round, same order, same open card.
        let relaunched = AppTestSupport.makeModel(snapshotDirectory: directory)
        relaunched.refreshResumableRound()
        let restored = try XCTUnwrap(relaunched.resumableRound)
        XCTAssertEqual(restored.roundID, session.state.roundID)
        XCTAssertEqual(restored.tiles.map(\.id), session.state.tiles.map(\.id))
        XCTAssertEqual(restored.phase, .oneRevealed(firstTile))
        relaunched.resumeSavedGame()
        XCTAssertEqual(relaunched.route, .game)
        XCTAssertEqual(relaunched.session?.state.tiles.map(\.pairKey), session.state.tiles.map(\.pairKey))
    }

    func testCorruptSnapshotDoesNotTouchHistory() throws {
        let directory = AppTestSupport.temporaryDirectory()
        let history = SwiftDataCompletionStore.inMemory()
        try history.record(AppTestSupport.summary(1))
        try Data("garbage".utf8).write(to: directory.appendingPathComponent(RoundSnapshotStore.fileName))
        let model = AppTestSupport.makeModel(snapshotDirectory: directory, history: history)
        model.refreshResumableRound()
        XCTAssertNil(model.resumableRound)
        XCTAssertNotNil(model.snapshotNotice)
        XCTAssertEqual(try history.recentRecords().count, 1, "completed history is never deleted")
    }

    func testResetProgressKeepsPurchases() throws {
        let model = AppTestSupport.makeModel()
        try model.history.record(AppTestSupport.summary(1))
        let before = model.purchases.accessLevel
        model.resetProgress()
        XCTAssertTrue(try model.history.recentRecords().isEmpty)
        XCTAssertEqual(model.purchases.accessLevel, before)
    }

    func testParentAccessExpiresWhenLeavingOrBackgrounding() {
        let model = AppTestSupport.makeModel()
        model.openParentGate()
        XCTAssertEqual(model.route, .parentGate)
        model.parentGatePassed()
        XCTAssertEqual(model.route, .parents)
        model.scenePhaseChanged(.background)
        XCTAssertEqual(model.route, .home)
        model.parentGatePassed()
        model.leaveParents()
        model.validateParentAccess()
        XCTAssertEqual(model.route, .home)
    }

    func testCoveredCardLabelsNeverRevealTheAnimal() throws {
        let model = AppTestSupport.makeModel()
        let names = model.catalog.manifest.characters.map { model.localizer["character.\($0.id.rawValue).name"] }
        let poseWords = ["playing", "napping", "waving"]
        for art in model.catalog.manifest.artworks {
            let covered = CardAccessibility.label(face: .covered, artwork: art, position: CardPosition(index: 0, row: 0, column: 0),
                                                  highlighted: true, localizer: model.localizer)
            XCTAssertFalse(names.contains { covered.contains($0) }, covered)
            XCTAssertFalse(poseWords.contains { covered.contains($0) }, covered)

            let revealed = CardAccessibility.label(face: .revealed, artwork: art, position: CardPosition(index: 0, row: 0, column: 0),
                                                   highlighted: false, localizer: model.localizer)
            XCTAssertTrue(revealed.contains(model.localizer[art.accessibilityKey]), "revealed names animal and pose")
        }
    }

    func testTextIsEnglish() {
        let localizer = Localizer()
        XCTAssertEqual(localizer["home.play"], "Play")
        XCTAssertEqual(localizer("board.progress", 2, 6), "2 of 6 pairs")
        XCTAssertEqual(localizer["character.iris.name"], "Iris")
        XCTAssertEqual(localizer.locale.language.languageCode, .english)
    }

    func testBundleShipsEnglishOnly() {
        XCTAssertEqual(Bundle.main.localizations.filter { $0 != "Base" }, ["en"])
    }

    // MARK: 1.0.1 Christmas look and picture categories

    func testTheLookFollowsTheDateEitherSideOfEachBoundary() {
        // Bangkok wall-clock times (AppTestSupport.bangkok) and the look.
        let cases: [(Date, AppTheme, String)] = [
            (AppTestSupport.bangkok(2026, 11, 30, 23, 59), .classic, "30 November 23:59"),
            (AppTestSupport.bangkok(2026, 12, 1, 0, 0), .christmas, "1 December 00:00"),
            (AppTestSupport.bangkok(2026, 12, 31, 23, 59), .christmas, "New Year's Eve"),
            (AppTestSupport.bangkok(2027, 1, 1, 0, 0), .christmas, "New Year's Day"),
            (AppTestSupport.bangkok(2027, 1, 6, 23, 59), .christmas, "6 January 23:59"),
            (AppTestSupport.bangkok(2027, 1, 7, 0, 0), .classic, "7 January 00:00"),
            (AppTestSupport.outOfSeason, .classic, "June"),
        ]
        for (date, look, label) in cases {
            let model = AppTestSupport.makeModel(now: { date })
            XCTAssertEqual(model.theme, look, label)
            XCTAssertEqual(model.audio.music.theme, look, "\(label): music too")
        }
    }

    func testSavedManualLooksFromEarlierTestBuildsAreDeletedAndNeverForceALook() throws {
        let directory = AppTestSupport.temporaryDirectory()
        let defaults = AppTestSupport.isolatedDefaults()
        // Progress and purchase cache from before the update.
        let before = AppTestSupport.makeModel(snapshotDirectory: directory, defaults: defaults)
        before.setSoundEnabled(false)
        try before.startNewGame(GameConfiguration(mode: .classic, boardSize: .twelve))
        before.scenePhaseChanged(.background)
        XCTAssertTrue(RoundSnapshotStore(directory: directory).hasSnapshot)
        let purchaseCacheKey = "purchases.fullGameUnlock.verified"
        defaults.set(Data("cached".utf8), forKey: purchaseCacheKey)

        // (saved choice, date, look the calendar gives)
        let cases: [(String, Date, AppTheme, String)] = [
            ("christmas", AppTestSupport.outOfSeason, .classic, "Christmas cannot be forced in June"),
            ("christmas", AppTestSupport.bangkok(2027, 1, 7, 0, 0), .classic, "nor kept after 6 January"),
            ("classic", AppTestSupport.inSeason, .christmas, "Normal cannot hide the season either"),
            ("automatic", AppTestSupport.inSeason, .christmas, "Automatic was the default"),
            ("nonsense", AppTestSupport.outOfSeason, .classic, "an unknown value"),
        ]
        for (saved, date, look, label) in cases {
            defaults.set(saved, forKey: "settings.themePreference")
            defaults.set("christmas", forKey: "settings.theme")       // the oldest test builds
            let model = AppTestSupport.makeModel(snapshotDirectory: directory, defaults: defaults, now: { date })
            XCTAssertEqual(model.theme, look, label)
            XCTAssertNil(defaults.object(forKey: "settings.themePreference"), "\(label): deleted at launch")
            XCTAssertNil(defaults.object(forKey: "settings.theme"))
        }

        let after = AppTestSupport.makeModel(snapshotDirectory: directory, defaults: defaults)
        after.refreshResumableRound()
        XCTAssertNotNil(after.resumableRound, "the saved round is still offered")
        XCTAssertFalse(after.settings.soundEnabled, "other settings kept")
        XCTAssertEqual(after.settings.lastConfiguration.boardSize, .twelve)
        XCTAssertEqual(defaults.data(forKey: purchaseCacheKey), Data("cached".utf8), "purchase cache untouched")
    }

    func testTheSeasonTurnsOnTimeButNeverDuringARound() throws {
        let clock = TestClock(AppTestSupport.bangkok(2027, 1, 6, 23, 50))
        let icon = FakeAppIcon(showing: SeasonalAppIcon.christmasIconName)
        let model = AppTestSupport.makeModel(now: clock.now, icon: icon)
        model.start()
        XCTAssertEqual(model.theme, .christmas)
        try model.startNewGame(GameConfiguration(mode: .classic, boardSize: .six))
        XCTAssertEqual(model.audio.music.wantedTrack, .christmasGame)
        clock.date = AppTestSupport.bangkok(2027, 1, 7, 0, 1)
        model.refreshTheme()                                 // midnight timer or foreground
        XCTAssertEqual(model.theme, .christmas, "the round keeps its look")
        XCTAssertEqual(model.audio.music.wantedTrack, .christmasGame, "and its music")
        XCTAssertTrue(icon.requests.isEmpty, "no icon alert over a round")
        model.goHome()
        XCTAssertEqual(model.theme, .classic, "the new season shows on the next screen")
        XCTAssertEqual(model.audio.music.theme, .classic)
        XCTAssertEqual(model.audio.music.wantedTrack, .playground)
        XCTAssertEqual(icon.requests, [nil], "and the everyday icon is asked for")

        clock.date = AppTestSupport.bangkok(2027, 12, 1, 0, 0)
        model.scenePhaseChanged(.active)                     // back from the background
        XCTAssertEqual(model.theme, .christmas, "next year it comes back by itself")
        XCTAssertEqual(icon.requests, [nil, SeasonalAppIcon.christmasIconName])
    }

    func testTheSeasonChangesWhileTheAppStaysOpen() {
        let clock = TestClock(AppTestSupport.bangkok(2026, 11, 30, 23, 59))
        let icon = FakeAppIcon()
        let model = AppTestSupport.makeModel(now: clock.now, icon: icon)
        model.start()
        XCTAssertEqual(model.theme, .classic)
        clock.date = AppTestSupport.bangkok(2026, 12, 1, 0, 0)
        // What iOS posts at midnight (the app's own timer does the same).
        NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil)
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
        XCTAssertEqual(model.theme, .christmas)
        XCTAssertEqual(icon.requests, [SeasonalAppIcon.christmasIconName])
    }

    // MARK: Christmas alternate app icon

    func testTheIconIsAskedForOnlyWhenItMustChange() {
        let christmasIcon = SeasonalAppIcon.christmasIconName
        let icon = FakeAppIcon()                                     // primary icon showing
        let december = AppTestSupport.makeModel(now: { AppTestSupport.inSeason }, icon: icon)
        XCTAssertTrue(icon.requests.isEmpty, "nothing before start()")
        december.start()
        XCTAssertEqual(icon.requests, [christmasIcon], "launch in season: one request")
        for _ in 0..<3 { december.scenePhaseChanged(.active) }
        december.refreshTheme()
        december.goToSetup()
        december.goHome()
        XCTAssertEqual(icon.requests, [christmasIcon], "never repeated, so Apple's alert shows once")

        let relaunch = AppTestSupport.makeModel(now: { AppTestSupport.inSeason }, icon: FakeAppIcon(showing: christmasIcon))
        relaunch.start()
        relaunch.scenePhaseChanged(.active)
        XCTAssertEqual(relaunch.appIcon.requestCount, 0, "already the Christmas icon")

        let june = FakeAppIcon()
        AppTestSupport.makeModel(icon: june).start()
        XCTAssertTrue(june.requests.isEmpty, "outside the season a fresh install never sees an alert")

        let january = FakeAppIcon(showing: christmasIcon)
        AppTestSupport.makeModel(now: { AppTestSupport.bangkok(2027, 1, 7, 8) }, icon: january).start()
        XCTAssertEqual(january.requests, [nil], "after the season: nil asks for the everyday icon")
    }

    func testTheIconWaitsUntilTheOpeningVideoHasFinished() {
        let icon = FakeAppIcon()
        let model = AppTestSupport.makeModel(playsOpeningVideo: true, now: { AppTestSupport.inSeason }, icon: icon)
        model.start()
        XCTAssertEqual(model.route, .opening)
        model.scenePhaseChanged(.active)
        XCTAssertTrue(icon.requests.isEmpty, "Apple's alert never covers the opening video")
        model.finishOpening()
        XCTAssertEqual(icon.requests, [SeasonalAppIcon.christmasIconName], "asked for on Home")
    }

    /// Reads the built app's Info.plist as written by Xcode from the icon
    /// build settings (`ASSETCATALOG_COMPILER_APPICON_NAME`,
    /// `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`), with its raw iPhone
    /// and iPad keys.
    func testTheBuiltAppListsTheChristmasIconAsAnAlternateForIPhoneAndIPad() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "Info", withExtension: "plist"))
        let data = try Data(contentsOf: url)
        let raw = try PropertyListSerialization.propertyList(from: data, format: nil)
        let plist = try XCTUnwrap(raw as? [String: Any])
        for key in ["CFBundleIcons", "CFBundleIcons~ipad"] {
            let icons = try XCTUnwrap(plist[key] as? [String: Any], "\(key) generated by Xcode")
            let primary = try XCTUnwrap(icons["CFBundlePrimaryIcon"] as? [String: Any], key)
            XCTAssertEqual(primary["CFBundleIconName"] as? String, "AppIcon", "\(key): the everyday icon is primary")
            let alternates = try XCTUnwrap(icons["CFBundleAlternateIcons"] as? [String: Any], key)
            XCTAssertEqual(Array(alternates.keys), [SeasonalAppIcon.christmasIconName], "\(key): only the Christmas icon")
            let christmas = try XCTUnwrap(alternates[SeasonalAppIcon.christmasIconName] as? [String: Any], key)
            XCTAssertEqual(christmas["CFBundleIconName"] as? String, SeasonalAppIcon.christmasIconName, key)
        }
    }

    func testIconProblemsNeverDisturbTheGame() throws {
        // Not active yet (e.g. still launching): wait for the foreground.
        let waiting = FakeAppIcon()
        waiting.canChangeIconNow = false
        let model = AppTestSupport.makeModel(now: { AppTestSupport.inSeason }, icon: waiting)
        model.start()
        XCTAssertTrue(waiting.requests.isEmpty)
        waiting.canChangeIconNow = true
        model.scenePhaseChanged(.active)
        XCTAssertEqual(waiting.requests, [SeasonalAppIcon.christmasIconName])

        // A device without alternate icons: the look still changes.
        let unsupported = FakeAppIcon()
        unsupported.supportsAlternateIcons = false
        let plain = AppTestSupport.makeModel(now: { AppTestSupport.inSeason }, icon: unsupported)
        plain.start()
        XCTAssertTrue(unsupported.requests.isEmpty)
        XCTAssertEqual(plain.theme, .christmas)
        try plain.startNewGame(christmasTwelve)

        // iOS reports an error: nothing shown, the game goes on, the next
        // foreground tries once more.
        struct IconRefused: Error {}
        let failing = FakeAppIcon()
        failing.failure = IconRefused()
        let unlucky = AppTestSupport.makeModel(now: { AppTestSupport.inSeason }, icon: failing)
        unlucky.start()
        XCTAssertEqual(failing.requests.count, 1, "no retry loop")
        XCTAssertNotNil(unlucky.appIcon.lastError)
        XCTAssertEqual(unlucky.theme, .christmas)
        try unlucky.startNewGame(christmasTwelve)
        XCTAssertEqual(unlucky.route, .game)
        unlucky.goHome()
        XCTAssertEqual(failing.requests.count, 1, "not retried on every screen change")
        failing.failure = nil
        unlucky.scenePhaseChanged(.active)
        XCTAssertEqual(failing.requests.count, 2)
        XCTAssertEqual(failing.alternateIconName, SeasonalAppIcon.christmasIconName)
    }

    func testPlayOpensTheSetupScreenOnlyOnce() {
        let model = AppTestSupport.makeModel()
        XCTAssertEqual(model.route, .home)
        model.goToSetup(playsTap: false)      // the Christmas Play button (tap sound already given)
        XCTAssertEqual(model.route, .setup)
        model.goToSetup()                      // a second, late tap
        XCTAssertEqual(model.route, .setup, "still the one setup screen")
        model.goHome()
        model.goToSetup()
        XCTAssertEqual(model.route, .setup, "the everyday button still opens it straight away")
    }

    func testTurningTheChristmasLookOffInTheBuildShowsTheEverydayLookAndIcon() {
        let defaults = AppTestSupport.isolatedDefaults()
        defaults.set("christmas", forKey: "settings.themePreference")
        let icon = FakeAppIcon(showing: SeasonalAppIcon.christmasIconName)   // left over from an earlier build
        let offBuild = AppTestSupport.makeModel(defaults: defaults, christmasLookAvailable: false,
                                                now: { AppTestSupport.inSeason }, icon: icon)
        XCTAssertFalse(offBuild.isChristmasLookAvailable)
        XCTAssertEqual(offBuild.theme, .classic, "a saved choice and the season are both ignored")
        XCTAssertEqual(offBuild.audio.music.theme, .classic, "everyday music")
        offBuild.start()
        XCTAssertEqual(icon.requests, [nil], "and the everyday icon")
    }

    func testChristmasLookBuildSettingValues() {
        XCTAssertTrue(AppConfiguration.flag("YES", default: false))
        XCTAssertFalse(AppConfiguration.flag("NO", default: true))
        XCTAssertTrue(AppConfiguration.flag("", default: true), "unset means the shipped default")
        XCTAssertTrue(AppConfiguration.current.christmasLookAvailable, "1.0.1 ships with the Christmas look on offer")
    }

    func testEveryChristmasImageIsInTheAssetCatalog() throws {
        var names = ["xmas_bg_menu_tall", "xmas_bg_menu_wide", "xmas_wordmark", "xmas_bg_board", "xmas_bg_results", "xmas_tree", "xmas_holly_corner", "xmas_card_back"]
        names += ["momo", "iris", "nori", "sprout", "mochi", "sunny", "maple", "clover", "rusty", "pebble"].map { "xmas_home_\($0)" }
        for name in names {
            let image = try XCTUnwrap(UIImage(named: name), "\(name) is missing")
            XCTAssertGreaterThan(image.size.width, 100, name)
        }
        for name in ["xmas_tree", "xmas_holly_corner", "xmas_home_iris", "xmas_wordmark", "xmas_card_back"] {
            let alpha = UIImage(named: name)?.cgImage?.alphaInfo
            XCTAssertTrue(alpha != CGImageAlphaInfo.none && alpha != .noneSkipLast && alpha != .noneSkipFirst,
                          "\(name) keeps its transparency")
        }
    }

    func testEachLookHasOneCardBackForEveryCard() throws {
        XCTAssertEqual(BrandGraphic.cardBack(for: .classic), "card_back", "the 1.0 back in the Normal look")
        XCTAssertEqual(BrandGraphic.cardBack(for: .christmas), "xmas_card_back")
        let back = try XCTUnwrap(UIImage(named: BrandGraphic.cardBack(for: .christmas)))
        // Fitted inside the card frame: close to its proportions, so the
        // face and back line up when a card flips.
        XCTAssertEqual(back.size.width / back.size.height, CardGeometry.aspect, accuracy: 0.04)
    }

    func testCategoriesOnTheFreeTier() throws {
        // In season, so the Christmas set is on offer.
        let model = AppTestSupport.makeModel(now: { AppTestSupport.inSeason })
        XCTAssertFalse(model.purchases.isUnlocked, "tests start on the free tier (isolated purchase cache)")
        for category in [ArtworkCategory.animals, .christmas, .music] {
            for size in [BoardSize.six, .twelve] {
                XCTAssertNoThrow(try model.startNewGame(GameConfiguration(mode: .classic, boardSize: size, category: category)))
                let poses = Set(model.session?.state.tiles.compactMap { model.catalog.artwork($0.pairKey)?.poseID } ?? [])
                XCTAssertTrue(poses.isSubset(of: category.poses), "\(category): \(poses)")
                XCTAssertEqual(model.settings.lastConfiguration.category, category, "the category is remembered")
            }
        }
        // Sports uses Full Game Unlock pictures: it shows the usual locked message.
        XCTAssertThrowsError(try model.startNewGame(GameConfiguration(mode: .classic, boardSize: .six, category: .sports))) {
            XCTAssertEqual($0 as? AppModel.StartError, .locked)
        }
        XCTAssertEqual(model.purchases.flowState, .idle, "no purchase sheet")
    }

    // MARK: Christmas pictures only in the Christmas look

    private func poses(_ model: AppModel) -> [PoseID?] {
        model.session?.state.tiles.map { model.catalog.artwork($0.pairKey)?.poseID } ?? []
    }

    private func assertNoSantaCards(_ model: AppModel, _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let dealt = poses(model)
        XCTAssertFalse(dealt.isEmpty, label, file: file, line: line)
        XCTAssertFalse(dealt.contains(nil), "\(label): every card has its picture", file: file, line: line)
        XCTAssertFalse(dealt.contains("santa"), "\(label): no Santa cards", file: file, line: line)
    }

    private let christmasTwelve = GameConfiguration(mode: .classic, boardSize: .twelve, category: .christmas)

    func testTheSeasonChangingBothWaysChangesTheSetsAndTheDeck() throws {
        let clock = TestClock(AppTestSupport.inSeason)
        let model = AppTestSupport.makeModel(now: clock.now)
        model.start()
        XCTAssertEqual(model.theme, .christmas)
        try model.startNewGame(christmasTwelve)
        XCTAssertTrue(poses(model).allSatisfy { $0 == "santa" }, "Christmas look: Santa cards")
        model.goHome()

        clock.date = AppTestSupport.bangkok(2027, 1, 7, 9)              // → Normal
        model.refreshTheme()
        XCTAssertEqual(model.theme, .classic)
        XCTAssertEqual(model.settings.lastConfiguration,
                       GameConfiguration(mode: .classic, boardSize: .twelve, category: .animals),
                       "the remembered Christmas board becomes Animal Friends, same mode and size")
        try model.startNewGame(christmasTwelve)                        // e.g. a stale request
        XCTAssertEqual(model.session?.configuration.category, .animals)
        assertNoSantaCards(model, "Normal look")
        XCTAssertEqual(model.audio.music.theme, .classic, "everyday music")
        model.goHome()

        clock.date = AppTestSupport.bangkok(2027, 12, 1, 9)             // → Christmas again
        model.refreshTheme()
        XCTAssertEqual(model.theme, .christmas)
        try model.startNewGame(christmasTwelve)
        XCTAssertEqual(model.session?.configuration.category, .christmas, "offered again in the Christmas look")
        XCTAssertTrue(poses(model).allSatisfy { $0 == "santa" })
        XCTAssertEqual(model.audio.music.wantedTrack, .christmasGame)
    }

    func testMusicAndSportsStayInBothLooks() throws {
        let clock = TestClock(AppTestSupport.inSeason)
        let model = AppTestSupport.makeModel(now: clock.now)
        for (look, date) in [(AppTheme.christmas, AppTestSupport.inSeason), (.classic, AppTestSupport.outOfSeason)] {
            clock.date = date
            model.refreshTheme()
            XCTAssertEqual(model.theme, look)
            XCTAssertTrue(ArtworkCategory.available(in: look).contains(.music))
            XCTAssertTrue(ArtworkCategory.available(in: look).contains(.sports))
            try model.startNewGame(GameConfiguration(mode: .classic, boardSize: .six, category: .music))
            XCTAssertEqual(model.session?.configuration.category, .music, "\(look)")
            XCTAssertTrue(poses(model).allSatisfy { $0 == "violin" }, "\(look)")
            model.goHome()
        }
        XCTAssertEqual(model.settings.lastConfiguration.category, .music, "Music is remembered after Christmas")
    }

    func testRelaunchAfterTheSeasonForgetsTheChristmasBoard() throws {
        let defaults = AppTestSupport.isolatedDefaults()
        let december = AppTestSupport.makeModel(defaults: defaults, now: { AppTestSupport.inSeason })
        try december.startNewGame(christmasTwelve)
        XCTAssertEqual(december.settings.lastConfiguration.category, .christmas)

        let january = AppTestSupport.makeModel(defaults: defaults, now: { AppTestSupport.bangkok(2027, 1, 7, 9) })
        XCTAssertEqual(january.theme, .classic)
        XCTAssertEqual(january.settings.lastConfiguration.category, .animals, "replaced at launch")
        XCTAssertEqual(SettingsStore(defaults: defaults).lastConfiguration.category, .animals, "and saved")
        january.goToSetup()
        try january.startNewGame(january.settings.lastConfiguration)
        assertNoSantaCards(january, "first board after the season")
    }

    func testReturningToTheAppAfterTheSeasonEndedForgetsTheChristmasBoard() throws {
        let clock = TestClock(AppTestSupport.bangkok(2027, 1, 6, 22))
        let model = AppTestSupport.makeModel(now: clock.now)
        model.start()
        try model.startNewGame(christmasTwelve)
        model.goToSetup()
        model.scenePhaseChanged(.background)
        clock.date = AppTestSupport.bangkok(2027, 1, 7, 8)              // overnight in the background
        model.scenePhaseChanged(.active)
        XCTAssertEqual(model.theme, .classic)
        XCTAssertEqual(model.settings.lastConfiguration.category, .animals)
        XCTAssertEqual(model.audio.music.theme, .classic)
        try model.startNewGame(christmasTwelve)
        assertNoSantaCards(model, "after returning on 7 January")
    }

    func testPlayAgainAfterTheSeasonEndedMidRoundDealsNoSantaCards() throws {
        let clock = TestClock(AppTestSupport.bangkok(2027, 1, 6, 23, 55))
        let model = AppTestSupport.makeModel(now: clock.now)
        model.start()
        try model.startNewGame(christmasTwelve)
        clock.date = AppTestSupport.bangkok(2027, 1, 7, 0, 5)
        model.refreshTheme()
        XCTAssertEqual(model.theme, .christmas, "the round in progress keeps its look")
        XCTAssertTrue(poses(model).allSatisfy { $0 == "santa" }, "and its cards")
        model.playAgain(christmasTwelve)                                 // the trophy's Play again
        XCTAssertEqual(model.theme, .classic, "the held-back change applies before the next board")
        XCTAssertEqual(model.route, .game)
        XCTAssertEqual(model.session?.configuration, GameConfiguration(mode: .classic, boardSize: .twelve, category: .animals))
        assertNoSantaCards(model, "Play again on 7 January")
        XCTAssertEqual(model.audio.music.theme, .classic)
    }

    func testASavedChristmasRoundIsNotOfferedInTheNormalLook() throws {
        let directory = AppTestSupport.temporaryDirectory()
        let december = AppTestSupport.makeModel(snapshotDirectory: directory, now: { AppTestSupport.inSeason })
        try december.startNewGame(christmasTwelve)
        december.scenePhaseChanged(.background)
        XCTAssertTrue(RoundSnapshotStore(directory: directory).hasSnapshot)

        let june = AppTestSupport.makeModel(snapshotDirectory: directory)
        june.refreshResumableRound()
        XCTAssertNil(june.resumableRound, "no Santa cards in the Normal look")
        june.resumeSavedGame()
        XCTAssertNil(june.session)
        XCTAssertTrue(RoundSnapshotStore(directory: directory).hasSnapshot, "kept, not reported as broken")
        XCTAssertNil(june.snapshotNotice)

        let nextDecember = AppTestSupport.makeModel(snapshotDirectory: directory, now: { AppTestSupport.inSeason })
        nextDecember.refreshResumableRound()
        XCTAssertNotNil(nextDecember.resumableRound, "still valid in the Christmas look")
    }
}
