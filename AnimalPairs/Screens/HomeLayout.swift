import AnimalPairsCore
import SwiftUI

/// Decoded `Resources/HomeLayout.json`. The same file drives
/// `Tools/home/home_layout.py`, which renders previews and checks that no two
/// animals (including their full wobble) touch each other, the title, the Play
/// button or the top controls, and that everything stays inside the safe area.
struct HomeLayoutSpec: Decodable {
    struct Title: Decodable { let cx, cy, widthFraction, maxHeightFraction: CGFloat }
    struct Play: Decodable { let cx, cy, width, height: CGFloat }
    struct Placement: Decodable { let cx, bottom, height: CGFloat }
    struct Motion: Decodable { let period, phase, rotation: Double; let bob, scale: CGFloat }
    struct TopBar: Decodable { let height, controlSize, padding: CGFloat }
    struct Pulse: Decodable { let period: Double; let scale: CGFloat }
    /// A short burst of quick little wiggles, one friend at a time: every
    /// `cycle` seconds each friend in `order` takes its turn, `cycle / order.count`
    /// seconds after the one before, so bursts (`length` long) never overlap.
    /// `share` is the part of the friend's rotation limit the burst may use;
    /// the slow sway keeps the rest, so the total never exceeds `Motion.rotation`.
    struct Wiggle: Decodable {
        let cycle, length, share: Double
        let wiggles: Int
        let order: [String]

        /// Seconds into each cycle at which `friend` starts its burst
        /// (nil = not in `order`, so no burst).
        func start(for friend: String) -> Double? {
            order.firstIndex(of: friend).map { cycle * Double($0) / Double(order.count) }
        }
    }
    struct Decor: Decodable {
        let kind: String
        let cx, cy, w, h, top, x1, y1, x2, y2, sag, size, drift, bottom, height: CGFloat?
        let period: Double?
        let color, frame, seat: String?
        let colors: [String]?
        let flags: Int?
    }
    /// Centre of the Look / Sound / Settings row when it sits on the stage
    /// (Christmas portrait) instead of the top-right corner.
    struct Controls: Decodable { let cx, cy: CGFloat }
    struct Layout: Decodable {
        let title: Title
        let play: Play
        let characters: [String: Placement]
        let decor: [Decor]
        let controls: Controls?
    }

    let wordmarkAspect: CGFloat
    let topBar: TopBar
    let layouts: [String: Layout]
    /// 1.0.1 Christmas look: its own Home arrangement and snowy wordmark.
    let christmasLayouts: [String: Layout]?
    let christmasWordmarkAspect: CGFloat?
    /// "leading", "center" or "trailing" per orientation ("tall"/"wide"):
    /// the side of the Christmas menu painting the aspect-fill crop keeps.
    let christmasBackdropAlignment: [String: String]?
    /// Optional playful wiggle added to the idle wobble in the Christmas look.
    let christmasWiggle: Wiggle?
    let motion: [String: Motion]
    let playPulse: Pulse
    let colors: [String: String]

    /// The ten friends, in the order they are drawn when two rows meet.
    static let characterIDs = ["momo", "iris", "nori", "sprout", "mochi", "sunny", "maple", "clover", "rusty", "pebble"]

    static let shared: HomeLayoutSpec? = {
        guard let url = Bundle.main.url(forResource: "HomeLayout", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(HomeLayoutSpec.self, from: data)
    }()

    /// A portrait safe area at least this wide for its height is a tablet
    /// (iPad portrait ≈ 0.7; iPhones ≤ 0.58).
    static let tabletPortraitRatio: CGFloat = 0.62

    /// "wide" when the safe area is wider than tall (landscape);
    /// "tallTablet" for iPad portrait when the look has one (Christmas: room
    /// for bigger friends); otherwise "tall". Same rule as home_layout.py.
    static func layoutKey(for size: CGSize, available keys: some Collection<String>) -> String {
        if size.width > size.height { return "wide" }
        if size.height > 0, size.width / size.height >= tabletPortraitRatio, keys.contains("tallTablet") {
            return "tallTablet"
        }
        return "tall"
    }

    func layout(for size: CGSize, theme: AppTheme = .classic) -> Layout? {
        if theme == .christmas, let christmas = christmasLayouts,
           let layout = christmas[Self.layoutKey(for: size, available: christmas.keys)] {
            return layout
        }
        return layouts[Self.layoutKey(for: size, available: layouts.keys)]
    }

    func wordmarkAspect(for theme: AppTheme) -> CGFloat {
        theme == .christmas ? (christmasWordmarkAspect ?? wordmarkAspect) : wordmarkAspect
    }

    func color(_ name: String?, opacity: Double = 1) -> Color {
        guard let name, let hex = colors[name], let value = UInt32(hex, radix: 16) else { return .clear }
        return Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
                     blue: Double(value & 0xFF) / 255).opacity(opacity)
    }
}

/// Pure layout maths (mirrors `Layout` in Tools/home/home_layout.py).
struct HomeGeometry {
    let size: CGSize          // safe-area size
    let layout: HomeLayoutSpec.Layout
    let spec: HomeLayoutSpec
    var theme: AppTheme = .classic

    func characterFrame(_ id: String) -> (center: CGPoint, height: CGFloat)? {
        guard let p = layout.characters[id] else { return nil }
        let height = p.height * size.height
        return (CGPoint(x: p.cx * size.width, y: p.bottom * size.height - height / 2), height)
    }

    var titleSize: CGSize {
        let t = layout.title
        let aspect = spec.wordmarkAspect(for: theme)
        let width = min(t.widthFraction * size.width, t.maxHeightFraction * size.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }

    var titleCenter: CGPoint { CGPoint(x: layout.title.cx * size.width, y: layout.title.cy * size.height) }

    var playSize: CGSize { CGSize(width: min(layout.play.width, 0.8 * size.width), height: layout.play.height) }

    var playCenter: CGPoint { CGPoint(x: layout.play.cx * size.width, y: layout.play.cy * size.height) }

    /// Back rows first, so nearer animals overlap correctly.
    var drawOrder: [String] {
        HomeLayoutSpec.characterIDs.sorted { (layout.characters[$0]?.bottom ?? 0) < (layout.characters[$1]?.bottom ?? 0) }
    }
}

/// One frame of an animal's gentle wobble. All values are zero when still.
struct Wobble: Equatable {
    var rotation: Double = 0   // degrees, about the feet
    var rise: CGFloat = 0      // points upward, never below the ground line
    var scale: CGFloat = 1     // grows from the feet

    static let still = Wobble()

    /// - Parameters:
    ///   - wiggle: the Christmas look's playful burst (nil = the everyday
    ///     slow sway only). The rotation never exceeds `m.rotation`.
    ///   - friend: whose turn in `wiggle.order` this is.
    static func at(time: TimeInterval, motion m: HomeLayoutSpec.Motion,
                   wiggle w: HomeLayoutSpec.Wiggle? = nil, friend: String? = nil) -> Wobble {
        let angle = 2 * Double.pi * (time / m.period + m.phase)
        var sway = sin(angle)
        if let w, w.cycle > 0, w.length > 0, w.wiggles > 0, let friend, let start = w.start(for: friend) {
            let share = min(max(w.share, 0), 1)
            // Friends take turns on one shared cycle, so no two wiggle together.
            let local = (time - start).truncatingRemainder(dividingBy: w.cycle)
            let t = local < 0 ? local + w.cycle : local
            var burst = 0.0
            if t < w.length {
                let u = t / w.length
                // Eases in and out (zero at both ends), a few quick little wiggles.
                burst = sin(Double.pi * u) * sin(2 * Double.pi * Double(w.wiggles) * u)
            }
            sway = (1 - share) * sway + share * burst
        }
        return Wobble(rotation: m.rotation * sway,
                      rise: m.bob * CGFloat((1 - cos(2 * angle)) / 2),
                      scale: 1 + m.scale * CGFloat((1 + sin(angle + .pi / 2)) / 2))
    }
}
