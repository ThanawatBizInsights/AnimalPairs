import Foundation

/// The bundled background loops (`<rawValue>.caf`).
public enum AnimalPairsMusicTrack: String, CaseIterable, Codable, Sendable {
    case playground = "music_playground"
    case meadow = "music_meadow"
    case focus = "music_focus"
    case celebration = "music_celebration"
    /// Christmas look: calm loop for Home and choosing a board.
    case christmasMenu = "music_christmas_menu"
    /// Christmas look: slightly more playful loop while matching cards.
    case christmasPlay = "music_christmas_play"
}

/// Where the child is, as far as music is concerned.
public enum MusicScene: Equatable, Sendable {
    /// Home, Welcome and choosing a board.
    case menus
    /// Matching cards (including the pause menu).
    case game
    /// The results screen after a round.
    case results
    /// The grown-ups' area and its gate.
    case parents
    /// No music (the opening video plays its own sound).
    case silent
}

/// Which loop belongs where, and when music may be heard. Pure, so it is
/// tested on its own; `BackgroundMusicPlayer` (app) does the playing.
public enum MusicPolicy {
    /// Track for each scene. In the everyday look, Home, choosing a board and
    /// playing share one loop, so moving between them never restarts the
    /// music. The Christmas look has a calm menu loop and a more playful game
    /// loop; results and Parents keep their everyday tracks.
    public static func track(for scene: MusicScene, theme: AppTheme = .classic) -> AnimalPairsMusicTrack? {
        switch (scene, theme) {
        case (.menus, .classic): .playground
        case (.game, .classic): .playground
        case (.menus, .christmas): .christmasMenu
        case (.game, .christmas): .christmasPlay
        case (.results, _): .celebration
        case (.parents, _): .meadow
        case (.silent, _): nil
        }
    }

    /// The track to play, falling back to the everyday track when the
    /// themed one is not bundled (or failed to load), so a missing file never
    /// silences the game.
    public static func track(for scene: MusicScene, theme: AppTheme,
                             available: Set<AnimalPairsMusicTrack>) -> AnimalPairsMusicTrack? {
        if let themed = track(for: scene, theme: theme), available.contains(themed) { return themed }
        guard let everyday = track(for: scene, theme: .classic), available.contains(everyday) else { return nil }
        return everyday
    }

    /// Seconds to wait before a scene's track fades in (the results jingle
    /// plays first; elsewhere music starts at once).
    public static func startDelay(for scene: MusicScene) -> TimeInterval {
        scene == .results ? 3.0 : 0
    }

    /// Music is heard only when every condition allows it.
    /// * `otherAudioPlaying`: another app (a parent's podcast or music) is
    ///   playing; background music stays silent rather than layering on it.
    /// * `heldAfterRouteLoss`: headphones were just unplugged; music waits
    ///   for the next screen or for the app to become active again.
    public static func isAudible(enabled: Bool, appActive: Bool, interrupted: Bool,
                                 otherAudioPlaying: Bool, heldAfterRouteLoss: Bool) -> Bool {
        enabled && appActive && !interrupted && !otherAudioPlaying && !heldAfterRouteLoss
    }
}
