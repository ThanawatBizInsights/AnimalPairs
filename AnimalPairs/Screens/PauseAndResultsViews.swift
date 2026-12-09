import AnimalPairsCore
import SwiftUI

struct PauseOverlay: View {
    let session: GameSession
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            Palette.brown.opacity(0.35).ignoresSafeArea()
                .accessibilityHidden(true)
            // At large text sizes on a compact screen the panel can be taller
            // than the window: it then scrolls, so every button stays reachable.
            ViewThatFits(in: .vertical) {
                panel
                ScrollView(.vertical) { panel.padding(.vertical, 24) }
                    .scrollIndicators(.visible)
            }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var panel: some View {
        let t = model.localizer
        return Panel {
            VStack(spacing: 18) {
                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 48))
                    .foregroundStyle(Palette.lavenderDeep)
                    .accessibilityHidden(true)
                Text(t["pause.title"])
                    .font(.rounded(.largeTitle, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Button {
                    session.resumeFromPauseMenu()
                } label: {
                    Label(t["pause.resume"], systemImage: "play.fill").frame(minWidth: 220)
                }
                .buttonStyle(PillowButtonStyle(kind: .mint))
                Button {
                    model.restartCurrentGame()
                } label: {
                    Label(t["pause.restart"], systemImage: "arrow.counterclockwise").frame(minWidth: 220)
                }
                .buttonStyle(PillowButtonStyle(kind: .secondary))
                Button {
                    model.goHome()
                } label: {
                    Label(t["common.home"], systemImage: "house.fill").frame(minWidth: 220)
                }
                .buttonStyle(PillowButtonStyle(kind: .secondary))
            }
        }
        .frame(maxWidth: 440)
        .padding(24)
    }
}

struct ResultsView: View {
    let summary: RoundSummary
    @Environment(AppModel.self) private var model
    @Environment(\.appTheme) private var theme

    var body: some View {
        let t = model.localizer
        ZStack {
            if theme == .christmas { HollyCorners() } else { FloralCorners() }
            Confetti(christmas: theme == .christmas)
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 24)
                    TrophyBadge(ribbonText: t["results.ribbon"])
                        .frame(maxWidth: 420, maxHeight: 360)
                    Text(t["results.title"])
                        .font(.rounded(.largeTitle, weight: .heavy))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(t("results.subtitle", summary.pairCount))
                        .font(.rounded(.title3, weight: .medium))
                        .foregroundStyle(Palette.brownSoft)
                        .multilineTextAlignment(.center)

                    HStack(spacing: 16) {
                        StatBubble(systemImage: "hand.tap.fill", text: t("results.tries", summary.attempts))
                        StatBubble(systemImage: "lightbulb.fill", text: t("results.hints", summary.hintsUsed))
                    }

                    VStack(spacing: 14) {
                        Button {
                            model.playAgain(summary.configuration)
                        } label: {
                            Label(t["results.playAgain"], systemImage: "arrow.counterclockwise").frame(minWidth: 260)
                        }
                        .buttonStyle(PillowButtonStyle(kind: .primary))
                        Button {
                            model.goToSetup()
                        } label: {
                            Label(t["results.chooseBoard"], systemImage: "square.grid.2x2.fill").frame(minWidth: 260)
                        }
                        .buttonStyle(PillowButtonStyle(kind: .secondary))
                        Button {
                            model.goHome()
                        } label: {
                            Label(t["common.home"], systemImage: "house.fill").frame(minWidth: 260)
                        }
                        .buttonStyle(PillowButtonStyle(kind: .secondary))
                    }
                    Spacer(minLength: 24)
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            // The ending jingle with soft confetti under it. star_earn,
            // badge_reveal and new_best stay unused: the game has no stars,
            // badges or best scores.
            model.audio.play(.completionJingle)
            model.audio.play(.confetti, after: 0.4)
            model.audio.narrate(.completed, after: 3.1)
        }
    }
}

private struct StatBubble: View {
    let systemImage: String
    let text: String
    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.rounded(.title3, weight: .semibold))
            .padding(.horizontal, 20)
            .frame(minHeight: Metrics.touchTarget)
            .background(Capsule().fill(Palette.cream).shadow(color: Palette.shadow, radius: 4, y: 2))
    }
}

/// Soft falling shapes. Static when Reduce Motion is on.
private struct Confetti: View {
    /// Christmas look: snowflakes and stars in sage, berry and sky colours.
    var christmas = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fall = false
    private var pieces: [(x: CGFloat, delay: Double, symbol: String, color: Color, size: CGFloat)] {
        (0..<26).map { i in
            let symbols = christmas ? ["snowflake", "star.fill", "heart.fill", "snowflake"]
                                    : ["heart.fill", "star.fill", "pawprint.fill", "circle.fill"]
            let colors = christmas ? [Palette.sageDeep, Palette.berry, Palette.honey, Palette.lavenderDeep]
                                   : [Palette.peach, Palette.mint, Palette.lavender, Palette.honey]
            return (CGFloat((i * 37) % 100) / 100, Double(i % 7) * 0.35, symbols[i % 4], colors[(i / 2) % 4], CGFloat(16 + (i * 7) % 18))
        }
    }

    var body: some View {
        GeometryReader { proxy in
            ForEach(pieces.indices, id: \.self) { i in
                let piece = pieces[i]
                Image(systemName: piece.symbol)
                    .font(.system(size: piece.size))
                    .foregroundStyle(piece.color)
                    .position(x: piece.x * proxy.size.width,
                              y: reduceMotion ? CGFloat((i * 53) % 100) / 100 * proxy.size.height
                                              : (fall ? proxy.size.height + 40 : -40))
                    .animation(reduceMotion ? nil : .linear(duration: 5).delay(piece.delay).repeatForever(autoreverses: false), value: fall)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { fall = true }
    }
}
