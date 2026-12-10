import Foundation

/// The bundled background loops (`<rawValue>.caf`).
public enum AnimalPairsMusicTrack: String, CaseIterable, Codable, Sendable {
    case playground = "music_playground"
    case meadow = "music_meadow"
    case focus = "music_focus"
    case celebration = "music_celebration"
    /// Christmas look: calm loop for Home and choosing a board (the first
    /// 1.0.1 loop; stand-in while `christmasHome`/`christmasSetup` are missing).
    case christmasMenu = "music_christmas_menu"
    /// Christmas look: slightly more playful loop while matching cards (the
    /// first 1.0.1 loop; stand-in while `christmasGame` is missing).
    case christmasPlay = "music_christmas_play"
    /// Christmas look, Home: welcoming music box, soft bells, warm strings.
    case christmasHome = "music_christmas_home"
    /// Christmas look, choosing a board: light plucked strings, sleigh bells.
    case christmasSetup = "music_christmas_setup"
    /// Christmas look, playing: quiet, steady, low distraction (long loop).
    case christmasGame = "music_christmas_game"
    /// Christmas look, results: warm and gently celebratory, after the
    /// results jingle.
    case christmasTrophy = "music_christmas_trophy"
}

/// Where the child is, as far as music is concerned.
public enum MusicScene: Equatable, Sendable {
    /// Home (and Welcome).
    case menus
    /// Choosing a board. Same loop as Home in the everyday look, so moving
    /// between them never restarts the music.
    case setup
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
    /// music. The Christmas look has its own loop for Home, choosing a board,
    /// playing and the results; Parents keeps its everyday track.
    public static func track(for scene: MusicScene, theme: AppTheme = .classic) -> AnimalPairsMusicTrack? {
        candidates(for: scene, theme: theme).first
    }

    /// Tracks to try, best first. A Christmas screen whose own loop is not
    /// bundled (yet) uses the first 1.0.1 Christmas loop, then the everyday
    /// track, so a missing file never silences the game.
    public static func candidates(for scene: MusicScene, theme: AppTheme) -> [AnimalPairsMusicTrack] {
        let everyday: [AnimalPairsMusicTrack]
        switch scene {
        case .menus, .setup, .game: everyday = [.playground]
        case .results: everyday = [.celebration]
        case .parents: everyday = [.meadow]
        case .silent: return []
        }
        guard theme == .christmas else { return everyday }
        switch scene {
        case .menus: return [.christmasHome, .christmasMenu] + everyday
        case .setup: return [.christmasSetup, .christmasMenu] + everyday
        case .game: return [.christmasGame, .christmasPlay] + everyday
        case .results: return [.christmasTrophy] + everyday
        case .parents, .silent: return everyday
        }
    }

    /// The track to play: the first candidate that is bundled (and loaded).
    public static func track(for scene: MusicScene, theme: AppTheme,
                             available: Set<AnimalPairsMusicTrack>) -> AnimalPairsMusicTrack? {
        candidates(for: scene, theme: theme).first { available.contains($0) }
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
