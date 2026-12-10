import Foundation

/// A themed set of pictures to play with, chosen on the setup screen.
///
/// Membership is by pose, so the matching rules never change: a pair is
/// always two cards with the exact same artwork (`PairKey`).
/// * Classic deals each animal once (one picture per animal), so a pair is
///   always the same animal.
/// * Exact Pose shows some animals in two different pictures; only the two
///   identical pictures make a pair.
public enum ArtworkCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    /// "Animal Friends": the pictures of version 1.0 (the default).
    case animals
    /// Every friend in a Santa costume.
    case christmas
    /// Every friend playing the violin.
    case music
    /// Every friend playing football and golf.
    case sports

    public var id: String { rawValue }

    /// Seasonal sets are offered only in their look: Christmas pictures only
    /// in the Christmas look. Their artwork stays in the app for next season.
    public var isSeasonal: Bool { self == .christmas }

    /// The sets the setup screen offers in `theme`, in display order. Normal
    /// offers Animal Friends, Music and Sports; Christmas adds Christmas.
    /// Music and Sports are not seasonal and stay in both looks.
    public static func available(in theme: AppTheme) -> [ArtworkCategory] {
        allCases.filter { $0.isAvailable(in: theme) }
    }

    public func isAvailable(in theme: AppTheme) -> Bool {
        !isSeasonal || theme == .christmas
    }

    /// This set if `theme` offers it, otherwise Animal Friends (e.g. a
    /// remembered Christmas choice once the look is Normal again).
    public func resolved(for theme: AppTheme) -> ArtworkCategory {
        isAvailable(in: theme) ? self : .animals
    }

    /// The poses that belong to this category.
    public var poses: Set<PoseID> {
        switch self {
        case .animals: ["signature", "play", "nap", "wave", "celebrate", "football", "golf", "cooking"]
        case .christmas: ["santa"]
        case .music: ["violin"]
        case .sports: ["football", "golf"]
        }
    }

    /// Christmas and Music have one picture per animal, so Exact Pose (which
    /// needs an animal in two different pictures) adds each friend's everyday
    /// picture: e.g. Santa Momo and everyday Momo on one board, and only the
    /// two identical pictures pair up.
    public var exactPoseCompanions: Set<PoseID> {
        switch self {
        case .christmas, .music: ["signature"]
        case .animals, .sports: []
        }
    }

    /// Poses a board of this category may deal in `mode`.
    public func poses(for mode: GameMode) -> Set<PoseID> {
        mode == .exactPose ? poses.union(exactPoseCompanions) : poses
    }

    /// The pose shown for this category on the setup screen and in its
    /// instructional examples.
    public var examplePose: PoseID {
        switch self {
        case .animals: "signature"
        case .christmas: "santa"
        case .music: "violin"
        case .sports: "football"
        }
    }

    /// The "not a pair" picture in the Exact Pose example: the same animal in
    /// another picture this category deals in Exact Pose.
    public var exampleOtherPose: PoseID {
        switch self {
        case .animals: "play"
        case .christmas, .music: "signature"
        case .sports: "golf"
        }
    }
}
