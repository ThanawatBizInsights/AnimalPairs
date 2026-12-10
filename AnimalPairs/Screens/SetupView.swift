import AnimalPairsCore
import SwiftUI

struct SetupView: View {
    @Environment(AppModel.self) private var model
    @State private var category: ArtworkCategory = .animals
    @State private var mode: GameMode = .classic
    @State private var board: BoardSize = .six
    @State private var lockedMessageVisible = false
    @State private var startError: String?
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let t = model.localizer
        let policy = model.policy
        VStack(spacing: 0) {
            HStack {
                RoundIconButton(systemImage: "house.fill", label: t["common.home"]) { model.goHome() }
                Spacer()
                Text(t["setup.title"])
                    .font(.rounded(.largeTitle, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Color.clear.frame(width: Metrics.touchTarget, height: Metrics.touchTarget)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section(t["setup.category"]) {
                        // Only the sets this look offers: no Christmas
                        // pictures in the Normal look.
                        let options = ArtworkCategory.available(in: model.theme)
                        if options.count <= 3 && sizeClass == .regular {
                            // Three sets share the row evenly (no empty slot).
                            HStack(spacing: 16) {
                                ForEach(options) { categoryOption($0, policy: policy) }
                            }
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                                ForEach(options) { categoryOption($0, policy: policy) }
                            }
                        }
                    }

                    section(t["setup.mode"]) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 16) { modeCards(policy) }
                            VStack(spacing: 16) { modeCards(policy) }
                        }
                    }

                    section(t["setup.board"]) {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 16)], spacing: 16) {
                            ForEach(BoardSize.allCases) { size in
                                BoardOption(size: size, selected: board == size, locked: !policy.isAvailable(size),
                                            title: t("setup.cards", size.cardCount)) {
                                    select(board: size, policy: policy)
                                }
                            }
                        }
                    }

                    section(t["setup.animals"]) {
                        // The friends as they look in the chosen category
                        // (always playable: a locked category can't be chosen).
                        let pictures = model.catalog.categoryArtworks(category, for: policy)
                        let characters = model.catalog.manifest.characters.filter { character in
                            pictures.contains { $0.characterID == character.id }
                        }
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(characters, id: \.id) { character in
                                    VStack(spacing: 4) {
                                        ArtworkImage(artwork: stripArtwork(character, pictures: pictures))
                                            .frame(width: 84, height: 84)
                                            .background(Circle().fill(Palette.cream))
                                        Text(ArtworkText.characterName(character.id, t))
                                            .font(.rounded(.subheadline, weight: .semibold))
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        // Counted from the bundled catalog, never hard-coded.
                        Text(t("setup.artCount", pictures.count))
                            .font(.rounded(.subheadline))
                            .foregroundStyle(Palette.brownSoft)
                        if mode == .exactPose && !category.exactPoseCompanions.isEmpty {
                            Text(t["setup.exactPose.companions"])
                                .font(.rounded(.subheadline))
                                .foregroundStyle(Palette.brownSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if lockedMessageVisible {
                        Panel {
                            VStack(alignment: .leading, spacing: 12) {
                                Label(t["setup.locked.title"], systemImage: "lock.fill")
                                    .font(.rounded(.title3, weight: .bold))
                                Text(t["setup.locked.body"])
                                    .font(.rounded(.body))
                                Button(t["setup.locked.askGrownUp"]) { model.openParentGate() }
                                    .buttonStyle(PillowButtonStyle(kind: .secondary))
                            }
                        }
                        .transition(.opacity)
                    }

                    if let startError {
                        Text(startError).font(.rounded(.body)).foregroundStyle(Palette.brown)
                    }
                }
                .padding(24)
                .frame(maxWidth: 900)
                .frame(maxWidth: .infinity)
            }
            // Start sits in an inset bar: the list scrolls behind it and gets
            // matching bottom space, so the friends row always scrolls fully
            // into view above the button.
            .safeAreaInset(edge: .bottom, spacing: 0) { startBar(t) }
        }
        .onAppear {
            // A remembered Christmas board shows as Animal Friends in the
            // Normal look (mode and size are kept).
            let last = model.settings.lastConfiguration.resolved(for: model.theme)
            category = model.catalog.isPlayable(last.category, for: policy) ? last.category : .animals
            mode = policy.isAvailable(last.mode) ? last.mode : .classic
            board = policy.isAvailable(last.boardSize) ? last.boardSize : .six
        }
        .onChange(of: model.theme) { _, newTheme in
            // The season can end while this screen is open.
            category = category.resolved(for: newTheme)
        }
    }

    private func categoryOption(_ option: ArtworkCategory, policy: ContentAccessPolicy) -> some View {
        let t = model.localizer
        return CategoryOption(title: t["category.\(option.rawValue)"],
                              detail: t["category.\(option.rawValue).detail"],
                              artwork: exampleArtwork(option.examplePose),
                              selected: category == option,
                              locked: !model.catalog.isPlayable(option, for: policy)) {
            select(category: option, policy: policy)
        }
    }

    private func startBar(_ t: Localizer) -> some View {
        let fade = model.theme == .christmas ? Palette.snow : Palette.cream
        return Button {
            start()
        } label: {
            Label(t["setup.start"], systemImage: "play.fill").frame(minWidth: 220)
        }
        .buttonStyle(PillowButtonStyle(kind: .primary))
        .padding(.top, 16)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(stops: [.init(color: fade.opacity(0), location: 0),
                                   .init(color: fade.opacity(0.9), location: 0.4),
                                   .init(color: fade.opacity(0.9), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// Mode cards with examples that follow the rules: a pair is always two
    /// identical pictures. Classic shows two matching Momo cards; Exact Pose
    /// shows that matching pair and, crossed out, Momo in another picture
    /// (same animal, different picture: not a pair). Pictures follow the
    /// chosen category.
    @ViewBuilder
    private func modeCards(_ policy: ContentAccessPolicy) -> some View {
        let t = model.localizer
        let momo = ArtworkText.characterName(Self.exampleCharacter, t)
        let pair = exampleArtwork(category.examplePose)
        ModeOption(mode: .classic, title: t["mode.classic"], detail: t["mode.classic.detail"],
                   exampleHint: t("setup.example.a11y.classic", momo),
                   selected: mode == .classic, locked: !policy.isAvailable(.classic),
                   pair: pair, notPair: nil) {
            select(mode: .classic, policy: policy)
        }
        ModeOption(mode: .exactPose, title: t["mode.exactPose"], detail: t["mode.exactPose.detail"],
                   exampleHint: t("setup.example.a11y.exactPose", momo),
                   selected: mode == .exactPose, locked: !policy.isAvailable(.exactPose),
                   pair: pair, notPair: exampleArtwork(category.exampleOtherPose)) {
            select(mode: .exactPose, policy: policy)
        }
    }

    private static let exampleCharacter: CharacterID = "momo"

    private func exampleArtwork(_ pose: PoseID) -> ArtworkDefinition? {
        model.catalog.artwork(AssetID(rawValue: "\(Self.exampleCharacter.rawValue).\(pose.rawValue)"))
    }

    /// One picture per friend for the strip: the category's example pose, or
    /// the first of the category's pictures for that friend.
    private func stripArtwork(_ character: CharacterDefinition, pictures: [ArtworkDefinition]) -> ArtworkDefinition? {
        let own = pictures.filter { $0.characterID == character.id }
        let preferred = category == .animals ? character.defaultPoseID : category.examplePose
        return own.first { $0.poseID == preferred } ?? own.first
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.rounded(.title2, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func select(category newCategory: ArtworkCategory, policy: ContentAccessPolicy) {
        model.audio.play(.modeSelect)
        if model.catalog.isPlayable(newCategory, for: policy) {
            category = newCategory
            lockedMessageVisible = false
        } else {
            lockedMessageVisible = true
        }
    }

    private func select(mode newMode: GameMode, policy: ContentAccessPolicy) {
        model.audio.play(.modeSelect)
        if policy.isAvailable(newMode) {
            mode = newMode
            lockedMessageVisible = false
        } else {
            lockedMessageVisible = true
        }
    }

    private func select(board newBoard: BoardSize, policy: ContentAccessPolicy) {
        model.audio.play(.modeSelect)
        if policy.isAvailable(newBoard) {
            board = newBoard
            lockedMessageVisible = false
        } else {
            lockedMessageVisible = true
        }
    }

    private func start() {
        do {
            try model.startNewGame(GameConfiguration(mode: mode, boardSize: board,
                                                     category: category.resolved(for: model.theme)))
        } catch AppModel.StartError.locked {
            lockedMessageVisible = true
        } catch {
            startError = model.localizer["setup.error.content"]
        }
    }
}

private struct ModeOption: View {
    let mode: GameMode
    let title: String
    let detail: String
    let exampleHint: String
    let selected: Bool
    let locked: Bool
    let pair: ArtworkDefinition?
    let notPair: ArtworkDefinition?
    let action: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Button(action: action) {
            HStack(spacing: 16) {
                if let pair {
                    ExamplePairs(pair: pair, notPair: notPair)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(title).font(.rounded(.title3, weight: .bold))
                        if locked { Image(systemName: "lock.fill").accessibilityHidden(true) }
                    }
                    Text(detail).font(.rounded(.body)).foregroundStyle(Palette.brownSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Metrics.cornerRadius).fill(selected ? Palette.lavenderMist : Palette.cream))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cornerRadius)
                .strokeBorder(selected ? Palette.lavenderDeep : Palette.lavender.opacity(0.6), lineWidth: selected ? 4 : 2))
            .opacity(locked ? 0.7 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cornerRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(locked ? model.localizer("setup.lockedItem", title) : title))
        .accessibilityHint(Text(detail + " " + exampleHint))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// Instructional example cards: two identical pictures marked "A pair" and,
/// when given, the same animal in a different picture marked "Not a pair".
private struct ExamplePairs: View {
    let pair: ArtworkDefinition
    let notPair: ArtworkDefinition?
    @Environment(AppModel.self) private var model

    var body: some View {
        let side: CGFloat = notPair == nil ? 64 : 52
        VStack(alignment: .leading, spacing: 6) {
            row(pair, pair, matched: true, side: side)
            if let notPair {
                row(pair, notPair, matched: false, side: side)
            }
        }
        .accessibilityHidden(true)   // described by the mode card's hint
    }

    private func row(_ a: ArtworkDefinition, _ b: ArtworkDefinition, matched: Bool, side: CGFloat) -> some View {
        HStack(spacing: 4) {
            card(a, side: side)
            card(b, side: side)
            VStack(spacing: 2) {
                Image(systemName: matched ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(matched ? Palette.mintDeep : Palette.brownSoft)
                Text(model.localizer[matched ? "setup.example.pair" : "setup.example.notPair"])
                    .font(.rounded(.caption2, weight: .bold))
                    .foregroundStyle(Palette.brownSoft)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 50)
        }
    }

    private func card(_ art: ArtworkDefinition, side: CGFloat) -> some View {
        ArtworkImage(artwork: art)
            .frame(width: side, height: side)
            .background(RoundedRectangle(cornerRadius: 12).fill(Palette.cream))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.lavender, lineWidth: 2))
    }
}

/// One picture set ("Which pictures?"): Animal Friends, Christmas, Music or
/// Sports. A locked set opens the usual "ask a grown-up" message.
private struct CategoryOption: View {
    let title: String
    let detail: String
    let artwork: ArtworkDefinition?
    let selected: Bool
    let locked: Bool
    let action: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ArtworkImage(artwork: artwork)
                    .frame(width: 72, height: 72)
                    .background(Circle().fill(Palette.cream))
                HStack(spacing: 6) {
                    Text(title).font(.rounded(.headline, weight: .bold))
                    if locked { Image(systemName: "lock.fill").accessibilityHidden(true) }
                }
                Text(detail)
                    .font(.rounded(.subheadline))
                    .foregroundStyle(Palette.brownSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(RoundedRectangle(cornerRadius: Metrics.cornerRadius).fill(selected ? Palette.lavenderMist : Palette.cream))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cornerRadius)
                .strokeBorder(selected ? Palette.lavenderDeep : Palette.lavender.opacity(0.6), lineWidth: selected ? 4 : 2))
            .opacity(locked ? 0.7 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cornerRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(locked ? model.localizer("setup.lockedItem", title) : title))
        .accessibilityHint(Text(detail))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

private struct BoardOption: View {
    let size: BoardSize
    let selected: Bool
    let locked: Bool
    let title: String
    let action: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                    ForEach(0..<size.rows, id: \.self) { _ in
                        GridRow {
                            ForEach(0..<size.columns, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 3).fill(Palette.lavender).frame(width: 14, height: 18)
                            }
                        }
                    }
                }
                HStack(spacing: 6) {
                    Text(title).font(.rounded(.headline, weight: .bold))
                    if locked { Image(systemName: "lock.fill").accessibilityHidden(true) }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 130)
            .background(RoundedRectangle(cornerRadius: Metrics.cornerRadius).fill(selected ? Palette.lavenderMist : Palette.cream))
            .overlay(RoundedRectangle(cornerRadius: Metrics.cornerRadius)
                .strokeBorder(selected ? Palette.lavenderDeep : Palette.lavender.opacity(0.6), lineWidth: selected ? 4 : 2))
            .opacity(locked ? 0.7 : 1)
            .contentShape(RoundedRectangle(cornerRadius: Metrics.cornerRadius))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(locked ? model.localizer("setup.lockedItem", title) : title))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
