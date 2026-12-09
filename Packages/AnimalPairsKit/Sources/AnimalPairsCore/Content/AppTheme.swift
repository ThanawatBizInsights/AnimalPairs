import Foundation

/// The look of the menus and game board, chosen by the player (Home's
/// snowflake button or Parents › Settings) and remembered between launches.
/// There is no automatic seasonal switch: the Christmas look stays available
/// until the player turns it off.
public enum AppTheme: String, Codable, Sendable, CaseIterable {
    /// The everyday cream-and-lavender look of version 1.0.
    case classic
    /// Snowy backgrounds, the friends in Santa costumes on Home and
    /// Christmas music.
    case christmas
}
