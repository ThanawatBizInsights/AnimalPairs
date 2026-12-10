import SwiftUI

/// Starts the game, or an empty window when XCTest hosts the app for unit
/// tests. The tests build their own models; the app's own model would
/// otherwise run alongside them (StoreKit listener and price lookup, audio
/// session, opening video) and share their process, its StoreKit test
/// session, audio session and UserDefaults. Only XCTest sets
/// `XCTestConfigurationFilePath`, so an installed app always runs the game.
@main
enum AppLauncher {
    static func main() {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            UnitTestHost.main()
        } else {
            AnimalPairsApp.main()
        }
    }
}

/// The window shown while unit tests run (nothing starts).
struct UnitTestHost: App {
    var body: some Scene {
        WindowGroup { Color.clear }
    }
}

struct AnimalPairsApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, model.localizer.locale)
                .task { model.start() }
                .onChange(of: scenePhase) { _, phase in model.scenePhaseChanged(phase) }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            background
            switch model.route {
            case .opening:
                OpeningVideoView().transition(.opacity)
            case .home:
                HomeView().transition(.opacity)
            case .setup:
                SetupView().transition(.opacity)
            case .game:
                if let session = model.session {
                    GameBoardView(session: session).transition(.opacity)
                }
            case .results(let summary):
                ResultsView(summary: summary).transition(.opacity)
            case .parentGate:
                ParentalGateView().transition(.opacity)
            case .parents:
                ParentsView().transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: model.route)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: model.theme)
        .foregroundStyle(Palette.brown)
        .fontDesign(.rounded)
        .tint(model.theme == .christmas ? Palette.berryDeep : Palette.peachDeep)
        .environment(\.appTheme, model.theme)
    }

    /// The everyday warm background, or the snowy painting for this screen in
    /// the Christmas look. The painting cross-fades when the screen changes.
    @ViewBuilder private var background: some View {
        switch model.theme {
        case .classic:
            WarmBackground()
        case .christmas:
            let place = christmasPlace
            ZStack {
                ChristmasBackdrop(place: place)
                // Holly in two corners of the setup screen, behind its
                // controls (Results has its own; the board stays clear).
                if model.route == .setup { HollyCorners().opacity(0.9) }
            }
            .id(place)
            .transition(.opacity)
        }
    }

    private var christmasPlace: ChristmasBackdrop.Place {
        switch model.route {
        case .game: .board
        case .results: .results
        case .opening, .home, .setup, .parentGate, .parents: .menu
        }
    }
}
