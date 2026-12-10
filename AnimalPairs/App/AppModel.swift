import AnimalPairsCore
import Foundation
import Observation
import SwiftUI

enum Route: Equatable {
    /// The opening video, once per app launch.
    case opening
    case home
    case setup
    case game
    case results(RoundSummary)
    case parentGate
    case parents
}

/// Root state and navigation. Owns long-lived services and the current game.
@MainActor
@Observable
final class AppModel {
    private(set) var route: Route = .home {
        didSet {
            // A seasonal change held back during a round shows on the way out.
            let themeChanged = applyThemeIfAllowed(updatesMusic: false)
            // One background track per screen; the same screen again (e.g. a
            // restarted round) keeps the music playing without a new player.
            let scene = Self.musicScene(for: route)
            if scene != Self.musicScene(for: oldValue) || themeChanged {
                audio.music.setScene(scene, theme: theme)
            }
            // An icon change held back during the opening video or a round.
            reconcileAppIcon()
        }
    }
    /// The look on screen (see `refreshTheme`).
    private(set) var theme: AppTheme = .classic {
        didSet { if theme != oldValue { forgetSeasonalChoices() } }
    }
    /// The device clock (a fixed date in tests).
    let now: () -> Date
    /// The yearly Christmas window (the look and the app icon follow it).
    let season: ChristmasSeason
    /// Keeps the Home Screen icon in line with the look (see
    /// `reconcileAppIcon`).
    let appIcon: AppIconReconciler
    /// `start()` has run. The icon is never touched before then (so a
    /// model built by a unit test never changes the simulator's icon).
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var seasonTask: Task<Void, Never>?
    @ObservationIgnored private var clockObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var musicObservers: [NSObjectProtocol] = []
    let settings: SettingsStore
    let localizer: Localizer
    let purchases: PurchaseManager
    let configuration: AppConfiguration
    private(set) var catalog: ContentCatalog
    private(set) var contentError: String?

    let history: CompletionHistoryStore
    private(set) var historyWarning: String?
    let snapshots: RoundSnapshotStore
    let audio: AudioManager

    private(set) var session: GameSession?
    /// A validated unfinished round that can be resumed from Home.
    private(set) var resumableRound: RoundState?
    private(set) var snapshotNotice: String?
    /// Incremented when history changes so the Parents screen refreshes.
    private(set) var historyRevision = 0
    private var parentAccess = ParentAccessSession()
    @ObservationIgnored private var resultsTask: Task<Void, Never>?

    /// `settings` defaults to `nil` and is created inside this @MainActor body
    /// (SettingsStore is main-actor isolated; see GameSession.init).
    init(settings: SettingsStore? = nil,
         configuration: AppConfiguration = .current,
         history: CompletionHistoryStore? = nil,
         historyWarning: String? = nil,
         snapshots: RoundSnapshotStore? = nil,
         contentBundle: Bundle = .main,
         playsOpeningVideo: Bool = true,
         audioSession: AudioSessionController? = nil,
         purchases: PurchaseManager? = nil,
         now: @escaping () -> Date = { Date() },
         season: ChristmasSeason = .standard,
         iconController: AlternateIconControlling? = nil) {
        let settings = settings ?? SettingsStore()
        self.settings = settings
        self.configuration = configuration
        self.now = now
        self.season = season
        appIcon = AppIconReconciler(controller: iconController ?? SystemAppIcon())
        // Worked out into a local first: under @Observable, `theme` is a
        // computed property, so it cannot be read until every stored
        // property is set (the music below needs it earlier than that).
        let initialTheme = ThemeResolver.theme(date: now(), season: season,
                                               christmasAvailable: configuration.christmasLookAvailable)
        theme = initialTheme
        // The opening video plays once per launch (never when returning from a
        // board); without the file, the app goes straight on.
        // Every launch (first launch included) then goes straight to Home.
        if playsOpeningVideo && OpeningVideo.url(in: contentBundle) != nil {
            route = .opening
        } else {
            route = .home
        }
        localizer = Localizer()
        self.purchases = purchases ?? PurchaseManager(productID: configuration.fullUnlockProductID)
        audio = AudioManager(isEnabled: settings.soundEnabled, voiceEnabled: settings.voiceEnabled,
                             musicEnabled: settings.musicEnabled, sessionController: audioSession)
        audio.isMuted = settings.allSoundMuted
        audio.music.setTheme(initialTheme)

        if let history {
            self.history = history
            self.historyWarning = historyWarning
        } else {
            let (store, warning) = SwiftDataCompletionStore.makeDefault()
            self.history = store
            self.historyWarning = warning
        }
        self.snapshots = snapshots ?? RoundSnapshotStore(
            directory: URL.applicationSupportDirectory.appending(path: "Rounds", directoryHint: .isDirectory))

        let repository = BundledContentRepository(bundle: contentBundle)
        do {
            let manifest = try repository.loadManifestSync()
            catalog = ContentCatalog(manifest: manifest, installedAssets: repository.installedAssetsSync(for: manifest))
        } catch {
            catalog = ContentCatalog(manifest: ArtworkManifest(manifestVersion: "missing", characters: [], artworks: []),
                                     installedAssets: [])
            contentError = String(describing: error)
        }
        audio.loadAnimalClips(for: catalog.manifest.characters.map(\.id))
        // A saved Full Game Unlock round can be found before StoreKit has
        // confirmed the purchase. It is kept on disk (`.locked`) and offered
        // again as soon as the access level changes.
        self.purchases.onAccessLevelChange = { [weak self] _ in self?.refreshResumableRound() }
        // A launch after the season forgets a remembered Christmas board
        // before anything is shown.
        forgetSeasonalChoices()
    }

    var policy: ContentAccessPolicy { ContentAccessPolicy(level: purchases.accessLevel) }

    func start() {
        hasStarted = true
        purchases.start()
        refreshResumableRound()
        if musicObservers.isEmpty { musicObservers = audio.music.observeAudioSession() }
        audio.music.setScene(Self.musicScene(for: route))
        audio.start()            // the one launch-time session activation (off the main thread)
        watchTheClock()
    }

    /// Background music for each screen (`MusicPolicy` picks the track).
    static func musicScene(for route: Route) -> MusicScene {
        switch route {
        case .opening: .silent                       // the video has its own soundtrack
        case .home: .menus
        case .setup: .setup                         // same loop as Home in the Normal look
        case .game: .game
        case .results: .results
        case .parentGate, .parents: .parents
        }
    }

    // MARK: Settings

    // Look (Normal or Christmas) and the app icon
    //
    // * The calendar decides, nothing else: Christmas from 1 December to
    //   6 January inclusive, Bangkok time (`ChristmasSeason.standard`),
    //   Normal the rest of the year. Worked out on the device from its
    //   clock; nothing is downloaded. There is no manual choice (a choice
    //   saved by an earlier 1.0.1 test build is deleted at launch).
    // * Checked at launch, whenever the app becomes active, at the Bangkok
    //   midnight when the season starts or ends (while the app is open),
    //   and after a clock, time-zone or day change.
    // * A change of season is held back while a round or its trophy is on
    //   screen and shows at the next screen, so a game is never disturbed.
    // * The Home Screen icon follows the look on screen: the Christmas
    //   alternate icon with Christmas, the primary everyday icon (`nil`)
    //   with Normal. See `reconcileAppIcon`.
    // * `AP_CHRISTMAS_LOOK = NO` builds always show Normal and the everyday
    //   icon.

    /// The build offers the Christmas look (`AP_CHRISTMAS_LOOK`).
    var isChristmasLookAvailable: Bool { configuration.christmasLookAvailable }

    /// The look the calendar asks for right now.
    private var resolvedTheme: AppTheme {
        ThemeResolver.theme(date: now(), season: season, christmasAvailable: isChristmasLookAvailable)
    }

    /// Re-checks the season (launch, foreground, midnight, clock change).
    func refreshTheme() {
        applyThemeIfAllowed(updatesMusic: true)
        scheduleSeasonChange()
        reconcileAppIcon()
    }

    /// Applies the resolved look unless a round or its trophy is on screen.
    @discardableResult
    private func applyThemeIfAllowed(updatesMusic: Bool) -> Bool {
        switch route {
        case .game, .results: return false
        default: break
        }
        let wanted = resolvedTheme
        guard wanted != theme else { return false }
        if updatesMusic { applyTheme(wanted) } else { theme = wanted }
        return true
    }

    private func applyTheme(_ newTheme: AppTheme) {
        guard newTheme != theme else { return }
        theme = newTheme
        audio.music.setTheme(newTheme)
    }

    /// Seasonal pictures belong to their look. When the look is Normal, a
    /// remembered Christmas board becomes Animal Friends (same mode and
    /// size) and a saved Christmas round is not offered. Music and Sports are
    /// kept. The Christmas artwork itself stays in the app for next season.
    private func forgetSeasonalChoices() {
        let remembered = settings.lastConfiguration
        let resolved = remembered.resolved(for: theme)
        if resolved != remembered { settings.lastConfiguration = resolved }
        if let round = resumableRound, !round.configuration.category.isAvailable(in: theme) {
            resumableRound = nil
        }
    }

    /// Wakes the app at the next season boundary while it stays open, and
    /// re-checks after the clock or time zone changes.
    private func watchTheClock() {
        if clockObservers.isEmpty {
            let names: [Notification.Name] = [.NSSystemClockDidChange, .NSSystemTimeZoneDidChange,
                                              .NSCalendarDayChanged]
            clockObservers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.refreshTheme() }
                }
            }
        }
        refreshTheme()
    }

    /// Asks iOS for the icon that goes with the look on screen, only when it
    /// differs from the icon showing (`AppIconReconciler`), so Apple's alert
    /// appears once per change of season, not on every launch. Waits until
    /// `start()` has run and the app is active, and while the opening video,
    /// a round or its trophy is on screen (the alert would cover it). Never
    /// fails the game: an unsupported device or an error leaves the icon as
    /// it is until the next check. A closed app cannot change its icon; it
    /// catches up the next time it is opened.
    private func reconcileAppIcon() {
        guard hasStarted else { return }
        switch route {
        case .opening, .game, .results: return
        default: break
        }
        appIcon.reconcile(to: SeasonalAppIcon.iconName(for: theme))
    }

    private func scheduleSeasonChange() {
        seasonTask?.cancel()
        guard isChristmasLookAvailable else { return }
        let wait = season.nextChange(after: now()).timeIntervalSince(now()) + 1
        seasonTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(wait, 1)))
            guard !Task.isCancelled else { return }
            self?.refreshTheme()
        }
    }

    /// The saved "Sound effects" setting (persisted by SettingsStore).
    /// Turning a switch on in Parents also lifts the speaker-button mute, so
    /// the grown-up hears what they just chose.
    func setSoundEnabled(_ enabled: Bool) {
        settings.soundEnabled = enabled
        audio.isEnabled = enabled
        if enabled {
            setMuted(false)
            audio.play(.buttonTap)
        }
    }

    /// True when any channel (music, sound effects with the animal clips, or
    /// narration) is switched on in Parents.
    var hasAnySoundChannelOn: Bool { settings.soundEnabled || settings.musicEnabled || settings.voiceEnabled }

    /// The speaker button on Home and the board: shows "on" only while
    /// something can actually be heard (not muted, and at least one channel
    /// on — narration alone counts).
    var isAnySoundOn: Bool { !settings.allSoundMuted && hasAnySoundChannelOn }

    /// The speaker button. Sound on → mute everything (music, effects, animal
    /// clips, narration; queued and playing audio stops). Muted → unmute,
    /// which restores the Parents switches exactly as they were. If every
    /// switch is off in Parents there is nothing to restore, so the button
    /// turns them all on (otherwise it would do nothing a child could hear).
    func toggleAllSound() {
        if isAnySoundOn {
            setMuted(true)
        } else if settings.allSoundMuted && hasAnySoundChannelOn {
            setMuted(false)
        } else {
            setMuted(false)
            setMusicEnabled(true)
            setVoiceEnabled(true)
            setSoundEnabled(true)
        }
    }

    private func setMuted(_ muted: Bool) {
        settings.allSoundMuted = muted
        audio.isMuted = muted
    }

    /// The saved "Music" setting: background tracks only (persisted by SettingsStore).
    func setMusicEnabled(_ enabled: Bool) {
        settings.musicEnabled = enabled
        audio.musicEnabled = enabled
        if enabled { setMuted(false) }
    }

    /// True when the background tracks are bundled.
    var hasMusic: Bool { !audio.music.availableTracks.isEmpty }

    /// The opening video's audio plays only if Sound Effects or Music is on
    /// and the speaker button has not muted everything.
    var openingVideoAudible: Bool { !settings.allSoundMuted && (settings.soundEnabled || settings.musicEnabled) }

    /// Leaves the opening video for Home.
    func finishOpening() {
        guard route == .opening else { return }
        route = .home
        refreshResumableRound()
    }

    /// The saved "Voice" setting, independent of sound effects.
    func setVoiceEnabled(_ enabled: Bool) {
        settings.voiceEnabled = enabled
        audio.voiceEnabled = enabled
        if enabled { setMuted(false) }
    }

    // MARK: Navigation

    func goHome() {
        audio.cancelPending()
        audio.play(.back)
        leaveGameIfNeeded()
        parentAccess.revoke()
        route = .home
        refreshResumableRound()
    }

    /// Opens the board setup. Does nothing if it is already open, so a
    /// second tap can never open it twice.
    /// - Parameter playsTap: false when the caller already gave the tap
    ///   feedback (the Christmas Home Play button plays it on touch).
    func goToSetup(playsTap: Bool = true) {
        guard route != .setup else { return }
        audio.cancelPending()
        if playsTap { audio.play(.buttonTap) }
        leaveGameIfNeeded()
        route = .setup
    }

    /// The app's standard tap sound (silent when sound effects are off or
    /// all sound is muted, like every other tap).
    func playTapFeedback() {
        audio.play(.buttonTap)
    }

    // MARK: Game lifecycle

    enum StartError: Error { case locked, notEnoughContent }

    func startNewGame(_ requested: GameConfiguration, startCueDelay: TimeInterval = 0) throws {
        // Only sets the current look offers: a Christmas board asked for in
        // the Normal look (Play again after the season ended, a stale setup
        // screen) starts as Animal Friends with the same mode and size.
        let configuration = requested.resolved(for: theme)
        guard policy.isAvailable(configuration) else { throw StartError.locked }
        // Sports pictures are part of Full Game Unlock: a free player can't
        // start (or "play again") a Sports board.
        guard catalog.isPlayable(configuration.category, for: policy) else { throw StartError.locked }
        audio.cancelPending()   // e.g. the Results jingle when tapping Play again
        var generator = SystemRandomNumberGenerator()
        let tiles: [Tile]
        do {
            tiles = try DeckBuilder.makeBoard(configuration: configuration, catalog: catalog, policy: policy, using: &generator)
        } catch {
            throw StartError.notEnoughContent
        }
        settings.lastConfiguration = configuration
        let state = RoundState(configuration: configuration, tiles: tiles)
        if let session {
            session.restart(with: state)
        } else {
            attachSession(GameSession(state: state, catalog: catalog, audio: audio, localizer: localizer))
        }
        persist(state)
        route = .game
        if startCueDelay > 0 { audio.play(.gameStart, after: startCueDelay) } else { audio.play(.gameStart) }
        audio.narrate(.roundStarted, after: 1.3)
    }

    func resumeSavedGame() {
        // Access is checked again at the moment of resuming: the save is
        // re-read and re-validated against the current entitlement.
        refreshResumableRound()
        guard let round = resumableRound else { return }
        attachSession(GameSession(state: round, catalog: catalog, audio: audio, localizer: localizer))
        resumableRound = nil
        route = .game
        audio.play(.gameStart)
        audio.narrate(.roundStarted, after: 1.3)
    }

    /// "Play again" after a completed round: the kind try_again cue, then the
    /// new round's game_start once it has finished (never overlapping).
    func playAgain(_ configuration: GameConfiguration) {
        // The trophy is done: a change of look held back during the round
        // (e.g. the season ended) applies before the next board is dealt.
        applyTheme(resolvedTheme)
        do {
            try startNewGame(configuration, startCueDelay: 0.8)
            audio.play(.tryAgain)
        } catch {
            goToSetup()
        }
    }

    func restartCurrentGame() {
        guard let configuration = session?.configuration else { return }
        try? startNewGame(configuration)
    }

    private func attachSession(_ newSession: GameSession) {
        session?.end()
        resultsTask?.cancel()
        newSession.onSettled = { [weak self] state in self?.persist(state) }
        newSession.onCompleted = { [weak self, weak newSession] summary in
            guard let self, let newSession else { return }
            self.complete(summary, from: newSession)
        }
        session = newSession
    }

    private func leaveGameIfNeeded() {
        resultsTask?.cancel()
        guard let session else { return }
        if !session.state.isCompleted { persist(session.controller.normalizedState()) }
        session.end()
        self.session = nil
    }

    private func complete(_ summary: RoundSummary, from finished: GameSession) {
        do {
            try history.record(summary)
        } catch {
            historyWarning = String(describing: error)
        }
        historyRevision += 1
        try? snapshots.clear()
        resultsTask?.cancel()
        resultsTask = Task { [weak self] in
            // Let the last pair's celebration play before the results screen.
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            guard let self, !Task.isCancelled, self.session === finished else { return }
            finished.end()
            self.session = nil
            self.route = .results(summary)
        }
    }

    private func persist(_ state: RoundState) {
        do {
            try snapshots.save(state: state, manifestVersion: catalog.manifest.manifestVersion)
        } catch {
            snapshotNotice = String(describing: error)
        }
    }

    func refreshResumableRound() {
        guard session == nil else { return }
        switch snapshots.load(catalog: catalog, policy: policy) {
        case .none:
            resumableRound = nil
        case .restored(let round):
            // A Christmas round saved in season is not offered in the Normal
            // look (the file stays until the next round replaces it).
            resumableRound = round.configuration.category.isAvailable(in: theme) ? round : nil
        case .locked:
            // Valid, but needs Full Game Unlock, which is not confirmed (yet).
            // The file stays on disk; nothing is reported as broken.
            resumableRound = nil
        case .rejected(let error):
            resumableRound = nil
            snapshotNotice = String(describing: error)
        }
    }

    // MARK: Scene phase

    func scenePhaseChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            if let session, !session.state.isCompleted {
                session.pauseForBackground()
                persist(session.controller.normalizedState())
            }
            parentAccess.revoke()
            if route == .parents || route == .parentGate { route = .home }
            if route == .opening { finishOpening() }   // never replay it on return
            audio.appDidEnterBackground()
        case .inactive:
            if let session, !session.state.isCompleted { persist(session.controller.normalizedState()) }
        case .active:
            if route == .home { refreshResumableRound() }
            appIcon.allowRetry()           // an icon change iOS refused earlier
            refreshTheme()                 // the season may have turned while away
            // Codes redeemed or purchases approved outside the app.
            purchases.appBecameActive()
            audio.appDidBecomeActive()
        @unknown default:
            break
        }
    }

    // MARK: Parents area

    func openParentGate() {
        audio.play(.buttonTap)
        leaveGameIfNeeded()
        parentAccess.revoke()
        route = .parentGate
    }

    func parentGatePassed() {
        parentAccess.grant()
        route = .parents
    }

    /// Re-checks the timeout; sends the adult back to the gate when expired.
    func validateParentAccess() {
        // Never pull the Parents area away while Apple's sheet is open or a
        // store action is finishing.
        guard !purchases.flowState.isBusy else { return }
        if route == .parents && !parentAccess.isActive() { route = .parentGate }
    }

    func leaveParents() {
        audio.play(.back)
        parentAccess.revoke()
        route = .home
        refreshResumableRound()
    }

    func resetProgress() {
        try? history.resetProgress()
        try? snapshots.clear()
        resumableRound = nil
        historyRevision += 1
        // Purchases are deliberately untouched.
    }
}
