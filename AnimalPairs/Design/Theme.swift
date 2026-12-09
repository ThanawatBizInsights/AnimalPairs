import AnimalPairsCore
import SwiftUI

/// Warm, soft palette taken from the reference sheet. Text colours keep
/// at least 4.5:1 contrast against the backgrounds they are used on.
enum Palette {
    static let ivory = Color(red: 1.000, green: 0.973, blue: 0.925)        // #FFF8EC
    static let ivoryDeep = Color(red: 0.984, green: 0.922, blue: 0.827)    // #FBEBD3
    static let cream = Color(red: 1.000, green: 0.992, blue: 0.973)        // #FFFDF8 card face
    static let lavender = Color(red: 0.788, green: 0.722, blue: 0.910)     // #C9B8E8 card back
    static let lavenderDeep = Color(red: 0.616, green: 0.537, blue: 0.808) // #9D89CE
    static let lavenderMist = Color(red: 0.902, green: 0.871, blue: 0.965) // #E6DEF6
    static let mint = Color(red: 0.659, green: 0.878, blue: 0.773)         // #A8E0C5
    static let mintDeep = Color(red: 0.169, green: 0.522, blue: 0.369)     // #2B855E outline/check
    static let peach = Color(red: 1.000, green: 0.706, blue: 0.549)        // #FFB48C buttons
    static let peachDeep = Color(red: 0.890, green: 0.502, blue: 0.333)    // #E38055 button edge
    static let brown = Color(red: 0.290, green: 0.180, blue: 0.129)        // #4A2E21 text
    static let brownSoft = Color(red: 0.420, green: 0.282, blue: 0.212)    // #6B4836 secondary text
    static let honey = Color(red: 0.949, green: 0.702, blue: 0.239)        // #F2B33D hint glow
    static let shadow = Color(red: 0.494, green: 0.341, blue: 0.231).opacity(0.18)

    // Christmas look (1.0.1): pale blue sky, sage and muted red, matched to
    // the supplied snowy backgrounds. Brown text stays on light fills only:
    // brown on berry is 6.4:1, on frost 11:1, on sage 8.2:1, on snow 12:1; the
    // darkest sky in the backgrounds (#BAD5F2) still gives brown text 8:1 and brownSoft 5.3:1.
    static let frost = Color(red: 0.918, green: 0.953, blue: 0.980)        // #EAF3FA sky
    static let frostDeep = Color(red: 0.839, green: 0.902, blue: 0.949)    // #D6E6F2
    static let snow = Color(red: 0.984, green: 0.992, blue: 1.000)         // #FBFDFF panels
    static let sage = Color(red: 0.765, green: 0.851, blue: 0.753)         // #C3D9C0
    static let sageDeep = Color(red: 0.369, green: 0.498, blue: 0.353)     // #5E7F5A edges
    static let berry = Color(red: 0.937, green: 0.663, blue: 0.639)        // #EFA9A3 buttons
    static let berryDeep = Color(red: 0.710, green: 0.322, blue: 0.310)    // #B5524F button edge
}

/// The look chosen in the app (classic or Christmas). Set once at the root
/// from `AppModel.theme`; only colours and backgrounds read it — never the
/// cards' faces, matching or access rules.
private struct AppThemeKey: EnvironmentKey {
    static let defaultValue: AppTheme = .classic
}

extension EnvironmentValues {
    var appTheme: AppTheme {
        get { self[AppThemeKey.self] }
        set { self[AppThemeKey.self] = newValue }
    }
}

enum Metrics {
    /// Preferred minimum touch target; never below 44.
    static let touchTarget: CGFloat = 60
    static let cornerRadius: CGFloat = 22
}

extension Font {
    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        .system(style, design: .rounded, weight: weight)
    }
}

/// Large, soft "pillow" button used throughout.
struct PillowButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, mint }
    var kind: Kind = .primary
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.appTheme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let fill = fillColor
        let edge = edgeColor
        return configuration.label
            .font(.rounded(.title2, weight: .bold))
            .foregroundStyle(Palette.brown)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .frame(minWidth: 140, minHeight: Metrics.touchTarget)
            .background {
                Capsule()
                    .fill(fill)
                    .overlay(Capsule().strokeBorder(edge.opacity(contrast == .increased ? 1 : 0.55), lineWidth: contrast == .increased ? 3 : 2))
                    .shadow(color: Palette.shadow, radius: configuration.isPressed ? 2 : 6, y: configuration.isPressed ? 1 : 4)
            }
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.55)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }

    private var fillColor: Color {
        switch (kind, theme) {
        case (.primary, .classic): Palette.peach
        case (.primary, .christmas): Palette.berry
        case (.secondary, .classic): Palette.cream
        case (.secondary, .christmas): Palette.snow
        case (.mint, .classic): Palette.mint
        case (.mint, .christmas): Palette.sage
        }
    }

    private var edgeColor: Color {
        switch (kind, theme) {
        case (.primary, .classic): Palette.peachDeep
        case (.primary, .christmas): Palette.berryDeep
        case (.secondary, .classic): Palette.lavenderDeep
        case (.secondary, .christmas): Palette.sageDeep
        case (.mint, _): Palette.mintDeep
        }
    }
}

/// Round icon button (pause, sound, close…) that is at least 60×60.
struct RoundIconButton: View {
    let systemImage: String
    let label: String
    var tint: Color = Palette.cream
    let action: () -> Void
    @Environment(\.appTheme) private var theme

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Palette.brown)
                .frame(width: Metrics.touchTarget, height: Metrics.touchTarget)
                .background(Circle().fill(tint).shadow(color: Palette.shadow, radius: 5, y: 3))
                // Lavender edge in both looks (as in the Christmas Home mockups).
                .overlay(Circle().strokeBorder(Palette.lavenderDeep.opacity(0.4), lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
    }
}

/// Soft ivory background with gentle shapes. Drawn in SwiftUI, never a bitmap.
struct WarmBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.ivory, Palette.ivoryDeep], startPoint: .top, endPoint: .bottom)
            GeometryReader { proxy in
                let size = proxy.size
                Circle().fill(Palette.lavenderMist.opacity(0.55))
                    .frame(width: size.width * 0.5).position(x: size.width * 0.05, y: size.height * 0.1)
                Circle().fill(Palette.mint.opacity(0.22))
                    .frame(width: size.width * 0.45).position(x: size.width * 0.98, y: size.height * 0.92)
                Circle().fill(Palette.peach.opacity(0.16))
                    .frame(width: size.width * 0.3).position(x: size.width * 0.92, y: size.height * 0.12)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// The snowy painted backgrounds of the Christmas look. Each is a supplied
/// opaque 3:4 painting, aspect-filled (never stretched) over a pale-sky
/// gradient. On the game board the supplied plush tree stands in the lower
/// corner at 50 % opacity: it sits behind the board, and the cards are opaque,
/// so their contrast is unchanged.
struct ChristmasBackdrop: View {
    enum Place: Equatable { case menu, board, results }
    let place: Place

    /// The menu painting comes in a portrait and a landscape version.
    private func imageName(for size: CGSize) -> String {
        switch place {
        case .menu: size.width > size.height ? "xmas_bg_menu_wide" : "xmas_bg_menu_tall"
        case .board: "xmas_bg_board"
        case .results: "xmas_bg_results"
        }
    }

    private func cropAlignment(for size: CGSize) -> Alignment {
        guard place == .menu else { return .center }
        let key = size.width > size.height ? "wide" : "tall"
        switch HomeLayoutSpec.shared?.christmasBackdropAlignment?[key] ?? "center" {
        case "leading": return .leading
        case "trailing": return .trailing
        default: return .center
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                LinearGradient(colors: [Palette.frost, Palette.snow], startPoint: .top, endPoint: .bottom)
                Image(imageName(for: proxy.size))
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    // Which side the aspect-fill crop keeps. The menu painting
                    // keeps its right edge in landscape so the snowy tree is never
                    // cut in half (christmasBackdropAlignment in HomeLayout.json).
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: cropAlignment(for: proxy.size))
                    .clipped()
                if place == .board {
                    Image("xmas_tree")
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(height: min(proxy.size.height * 0.6, proxy.size.width * 0.75))
                        .opacity(0.5)
                        .padding(.trailing, proxy.size.width * 0.03)
                        .padding(.bottom, proxy.size.height * 0.02)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// Rounded panel used for dialogs and sections.
struct Panel<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.appTheme) private var theme
    var body: some View {
        content
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 32, style: .continuous)
                    .fill(theme == .christmas ? Palette.snow : Palette.cream)
                    .shadow(color: Palette.shadow, radius: 16, y: 8)
            )
    }
}
