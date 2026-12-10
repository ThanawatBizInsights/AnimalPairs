import XCTest
@testable import AnimalPairsCore

/// Picture categories (Animal Friends, Christmas, Music, Sports) against the
/// real bundled manifest: every board in every category, mode and size keeps
/// the matching rules and can be played to the end.
final class CategoryTests: XCTestCase {
    private let animals: [CharacterID] = ["momo", "iris", "nori", "sprout", "mochi",
                                          "sunny", "maple", "clover", "rusty", "pebble"]

    private func bundledCatalog() throws -> ContentCatalog {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("AnimalPairs/Resources/ArtworkManifest.json")
        let manifest = try ArtworkManifest.decode(Data(contentsOf: url))
        return ContentCatalog(manifest: manifest, installedAssets: Set(manifest.artworks.map(\.assetID)))
    }

    func testEveryCategoryHasAPictureForEveryAnimal() throws {
        let catalog = try bundledCatalog()
        let full = ContentAccessPolicy(level: .fullGame)
        for category in ArtworkCategory.allCases {
            let arts = catalog.categoryArtworks(category, for: full)
            XCTAssertEqual(Set(arts.map(\.characterID)), Set(animals), "\(category)")
            for animal in animals {
                XCTAssertNotNil(catalog.artwork(AssetID(rawValue: "\(animal.rawValue).\(category.examplePose.rawValue)")),
                                "\(category) example for \(animal)")
            }
        }
        XCTAssertEqual(catalog.categoryArtworks(.animals, for: full).count, 80, "version 1.0 pictures, unchanged")
        XCTAssertEqual(catalog.categoryArtworks(.christmas, for: full).count, 10)
        XCTAssertEqual(catalog.categoryArtworks(.music, for: full).count, 10)
        XCTAssertEqual(catalog.categoryArtworks(.sports, for: full).count, 20, "football and golf")
    }

    /// Every Santa card belongs to the animal it is named after, and on an
    /// Exact Pose Christmas board Santa Momo never pairs with everyday Momo:
    /// only the two identical pictures match.
    func testSantaCardsKeepTheirAnimalAndNeverPairWithAnotherPose() throws {
        let catalog = try bundledCatalog()
        let santa = catalog.manifest.artworks.filter { $0.poseID == "santa" }
        XCTAssertEqual(santa.count, 10)
        for art in santa {
            XCTAssertEqual(art.assetID.rawValue, "\(art.characterID.rawValue).santa")
            XCTAssertEqual(art.resourceName, "\(art.characterID.rawValue)_santa")
            XCTAssertEqual(art.accessibilityKey, "art.\(art.characterID.rawValue).santa")
        }
        let full = ContentAccessPolicy(level: .fullGame)
        var sawBothPoses = false
        for seed in 0..<40 {
            var rng = SeededGenerator(seed: UInt64(seed))
            let config = GameConfiguration(mode: .exactPose, boardSize: .twelve, category: .christmas)
            let tiles = try DeckBuilder.makeBoard(configuration: config, catalog: catalog, policy: full, using: &rng)
            for a in tiles {
                for b in tiles where a.id != b.id {
                    guard let artA = catalog.artwork(a.pairKey), let artB = catalog.artwork(b.pairKey),
                          artA.characterID == artB.characterID else { continue }
                    if artA.poseID != artB.poseID {
                        sawBothPoses = true
                        XCTAssertNotEqual(a.pairKey, b.pairKey, "different poses never match (seed \(seed))")
                    } else {
                        XCTAssertEqual(a.pairKey, b.pairKey, "the same picture always matches (seed \(seed))")
                    }
                }
            }
        }
        XCTAssertTrue(sawBothPoses, "Exact Pose Christmas boards show some animals in Santa and everyday poses")
    }

    /// Animal Friends must deal exactly what version 1.0 dealt: Christmas and
    /// violin pictures never appear on an Animal Friends board.
    func testAnimalFriendsBoardsNeverShowTheNewPictures() throws {
        let catalog = try bundledCatalog()
        let full = ContentAccessPolicy(level: .fullGame)
        for mode in GameMode.allCases {
            for seed in 0..<40 {
                var rng = SeededGenerator(seed: UInt64(seed))
                let tiles = try DeckBuilder.makeBoard(configuration: GameConfiguration(mode: mode, boardSize: .twenty),
                                                      catalog: catalog, policy: full, using: &rng)
                let poses = Set(tiles.compactMap { catalog.artwork($0.pairKey)?.poseID })
                XCTAssertTrue(poses.isDisjoint(with: ["santa", "violin"]), "\(mode) seed \(seed): \(poses)")
            }
        }
    }

    func testEveryCategoryModeAndSizeKeepsTheMatchingRulesAndCompletes() throws {
        let catalog = try bundledCatalog()
        let full = ContentAccessPolicy(level: .fullGame)
        for category in ArtworkCategory.allCases {
            for mode in GameMode.allCases {
                for size in BoardSize.allCases {
                    for seed in 0..<12 {
                        let config = GameConfiguration(mode: mode, boardSize: size, category: category)
                        var rng = SeededGenerator(seed: UInt64(seed))
                        let tiles = try DeckBuilder.makeBoard(configuration: config, catalog: catalog, policy: full, using: &rng)
                        let label = "\(category) \(mode) \(size.cardCount) seed \(seed)"
                        XCTAssertEqual(tiles.count, size.cardCount, label)
                        let keys = Dictionary(grouping: tiles, by: \.pairKey)
                        XCTAssertEqual(keys.count, size.pairCount, label)
                        XCTAssertTrue(keys.values.allSatisfy { $0.count == 2 }, "every picture appears exactly twice: \(label)")
                        let arts = keys.keys.compactMap { catalog.artwork($0) }
                        XCTAssertEqual(arts.count, size.pairCount, label)
                        XCTAssertTrue(arts.allSatisfy { category.poses(for: mode).contains($0.poseID) }, label)
                        let perAnimal = Dictionary(grouping: arts, by: \.characterID)
                        switch mode {
                        case .classic:
                            // One picture per animal, so a pair is always the same animal.
                            XCTAssertTrue(perAnimal.values.allSatisfy { $0.count == 1 }, label)
                            XCTAssertTrue(arts.allSatisfy { category.poses.contains($0.poseID) }, "category pictures only: \(label)")
                        case .exactPose:
                            // Some animals in two different pictures; never two look-alikes.
                            let multi = perAnimal.values.filter { $0.count == 2 }
                            XCTAssertGreaterThanOrEqual(multi.count, DeckBuilder.requiredMultiPoseAnimals(pairs: size.pairCount), label)
                            XCTAssertTrue(perAnimal.values.allSatisfy { $0.count <= 2 }, label)
                            for pair in multi {
                                let def = catalog.manifest.character(pair[0].characterID)!
                                XCTAssertTrue(def.canShareBoard(pair[0].poseID, pair[1].poseID), label)
                            }
                            // The category's own pictures are on every board.
                            XCTAssertTrue(arts.contains { category.poses.contains($0.poseID) }, label)
                        }
                        try playToEnd(RoundState(configuration: config, tiles: tiles), label: label)
                    }
                }
            }
        }
    }

    /// Plays a board: every pair is two identical pictures, and two
    /// different pictures (even of the same animal) never match.
    private func playToEnd(_ start: RoundState, label: String) throws {
        var state = start
        // A different-picture attempt never matches.
        let first = state.tiles[0]
        if let other = state.tiles.first(where: { $0.pairKey != first.pairKey }) {
            _ = state.tap(first.id)
            guard case .revealedSecond(let r) = state.tap(other.id) else { return XCTFail(label) }
            XCTAssertFalse(r.isMatch, label)
            XCTAssertEqual(state.finishResolution(token: r.token), .coveredMismatch, label)
        }
        while !state.isCompleted {
            let open = state.tiles.filter { $0.face == .covered }
            let a = open[0]
            guard let b = open.first(where: { $0.pairKey == a.pairKey && $0.id != a.id }) else { return XCTFail(label) }
            _ = state.tap(a.id)
            guard case .revealedSecond(let r) = state.tap(b.id) else { return XCTFail(label) }
            XCTAssertTrue(r.isMatch, label)
            _ = state.finishResolution(token: r.token)
        }
        XCTAssertTrue(state.tiles.allSatisfy { $0.face == .matched }, label)
    }

    func testFreeTierCategories() throws {
        let catalog = try bundledCatalog()
        let starter = ContentAccessPolicy(level: .starter)
        // Christmas and Music pictures are free; Sports uses the existing
        // Full Game Unlock pictures, so it stays part of the unlock.
        XCTAssertTrue(catalog.isPlayable(.animals, for: starter))
        XCTAssertTrue(catalog.isPlayable(.christmas, for: starter))
        XCTAssertTrue(catalog.isPlayable(.music, for: starter))
        XCTAssertFalse(catalog.isPlayable(.sports, for: starter))
        XCTAssertEqual(catalog.categoryArtworks(.animals, for: starter).count, 10, "free: the default pictures")
        for category in [ArtworkCategory.animals, .christmas, .music] {
            for size in [BoardSize.six, .twelve] {
                var rng = SeededGenerator(seed: 3)
                let tiles = try DeckBuilder.makeBoard(configuration: GameConfiguration(mode: .classic, boardSize: size, category: category),
                                                      catalog: catalog, policy: starter, using: &rng)
                XCTAssertEqual(tiles.count, size.cardCount)
            }
        }
        // The paid boards and Exact Pose stay locked for every category.
        for category in ArtworkCategory.allCases {
            for config in [GameConfiguration(mode: .classic, boardSize: .sixteen, category: category),
                           GameConfiguration(mode: .exactPose, boardSize: .six, category: category)] {
                var rng = SeededGenerator(seed: 1)
                XCTAssertThrowsError(try DeckBuilder.makeBoard(configuration: config, catalog: catalog, policy: starter, using: &rng))
            }
        }
    }

    // MARK: Categories per look

    func testNormalLookOffersNoSeasonalPictures() {
        XCTAssertEqual(ArtworkCategory.available(in: .classic), [.animals, .music, .sports])
        XCTAssertEqual(ArtworkCategory.available(in: .christmas), [.animals, .christmas, .music, .sports])
        XCTAssertEqual(ArtworkCategory.allCases.filter(\.isSeasonal), [.christmas])
    }

    func testAChristmasChoiceBecomesAnimalFriendsInTheNormalLook() {
        XCTAssertEqual(ArtworkCategory.christmas.resolved(for: .classic), .animals)
        XCTAssertEqual(ArtworkCategory.christmas.resolved(for: .christmas), .christmas)
        // Music and Sports are not seasonal: kept in both looks.
        for category in [ArtworkCategory.animals, .music, .sports] {
            XCTAssertEqual(category.resolved(for: .classic), category)
            XCTAssertEqual(category.resolved(for: .christmas), category)
        }
        let board = GameConfiguration(mode: .exactPose, boardSize: .sixteen, category: .christmas)
        XCTAssertEqual(board.resolved(for: .classic),
                       GameConfiguration(mode: .exactPose, boardSize: .sixteen, category: .animals),
                       "mode and size are kept")
        XCTAssertEqual(board.resolved(for: .christmas), board)
    }

    /// Every board the Normal look can start, in every mode and size: never a
    /// Santa card, and every picture is a real bundled artwork (no placeholder).
    func testNormalLookBoardsNeverDealSantaCards() throws {
        let catalog = try bundledCatalog()
        let full = ContentAccessPolicy(level: .fullGame)
        for remembered in ArtworkCategory.allCases {
            for mode in GameMode.allCases {
                for size in BoardSize.allCases {
                    let config = GameConfiguration(mode: mode, boardSize: size, category: remembered).resolved(for: .classic)
                    XCTAssertFalse(config.category.isSeasonal)
                    for seed in 0..<10 {
                        var rng = SeededGenerator(seed: UInt64(seed))
                        let tiles = try DeckBuilder.makeBoard(configuration: config, catalog: catalog, policy: full, using: &rng)
                        let art = tiles.map { catalog.artwork($0.pairKey) }
                        XCTAssertFalse(art.contains { $0 == nil }, "\(config): every card has its picture")
                        XCTAssertFalse(art.contains { $0?.poseID == "santa" }, "\(config) seed \(seed)")
                    }
                }
            }
        }
    }

    func testVersion1SavedConfigurationDecodesAsAnimalFriends() throws {
        let old = #"{"mode":"exactPose","boardSize":12}"#.data(using: .utf8)!
        let config = try JSONDecoder().decode(GameConfiguration.self, from: old)
        XCTAssertEqual(config, GameConfiguration(mode: .exactPose, boardSize: .twelve, category: .animals))
        let roundTrip = try JSONDecoder().decode(GameConfiguration.self,
                                                 from: JSONEncoder().encode(GameConfiguration(mode: .classic, boardSize: .six, category: .music)))
        XCTAssertEqual(roundTrip.category, .music)
    }

    /// The setup-screen examples follow the rules in every category: the
    /// pair is two identical pictures, and the Exact Pose "not a pair" is the
    /// same animal in a different picture that the mode really deals.
    func testSetupExamplesMatchTheRules() throws {
        let catalog = try bundledCatalog()
        for category in ArtworkCategory.allCases {
            XCTAssertTrue(category.poses.contains(category.examplePose), "\(category)")
            XCTAssertTrue(category.poses(for: .exactPose).contains(category.exampleOtherPose), "\(category)")
            XCTAssertNotEqual(category.examplePose, category.exampleOtherPose, "\(category)")
            let pair = try XCTUnwrap(catalog.artwork(AssetID(rawValue: "momo.\(category.examplePose.rawValue)")))
            let other = try XCTUnwrap(catalog.artwork(AssetID(rawValue: "momo.\(category.exampleOtherPose.rawValue)")))
            XCTAssertEqual(pair.characterID, other.characterID)
            XCTAssertNotEqual(pair.assetID, other.assetID, "different pictures never pair")
            let momo = try XCTUnwrap(catalog.manifest.character("momo"))
            XCTAssertTrue(momo.canShareBoard(pair.poseID, other.poseID), "\(category): not a look-alike")
        }
    }
}

