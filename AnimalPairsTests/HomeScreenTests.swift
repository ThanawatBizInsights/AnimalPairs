import AnimalPairsCore
import SwiftUI
import UIKit
import XCTest
@testable import AnimalPairs

@MainActor
final class HomeScreenTests: XCTestCase {
    private func spec() throws -> HomeLayoutSpec {
        try XCTUnwrap(HomeLayoutSpec.shared, "HomeLayout.json must be bundled and valid")
    }

    func testEachFriendAppearsExactlyOnceInBothLayouts() throws {
        let spec = try spec()
        for name in ["wide", "tall"] {
            let layout = try XCTUnwrap(spec.layouts[name])
            XCTAssertEqual(Set(layout.characters.keys), Set(HomeLayoutSpec.characterIDs), name)
            XCTAssertEqual(layout.characters.count, 10, name)
        }
        XCTAssertEqual(HomeLayoutSpec.characterIDs.filter { $0 == "iris" }.count, 1)
    }

    func testIrisIsTheCentralHost() throws {
        let spec = try spec()
        for (name, layout) in spec.layouts {
            let iris = try XCTUnwrap(layout.characters["iris"])
            XCTAssertEqual(iris.cx, 0.5, accuracy: 0.001, name)
            for (id, other) in layout.characters where id != "iris" {
                XCTAssertGreaterThan(iris.height, other.height, "Iris is the largest in \(name)")
            }
        }
    }

    func testLayoutChoiceForIPadAndIPhone() throws {
        let spec = try spec()
        XCTAssertTrue(spec.layout(for: CGSize(width: 1180, height: 776))?.characters.count == 10)
        XCTAssertEqual(spec.layout(for: CGSize(width: 1180, height: 776))?.play.width, spec.layouts["wide"]?.play.width)
        XCTAssertEqual(spec.layout(for: CGSize(width: 393, height: 759))?.play.width, spec.layouts["tall"]?.play.width)
    }

    func testChristmasHomeHasItsOwnLayoutsWithEveryFriend() throws {
        let spec = try spec()
        let christmas = try XCTUnwrap(spec.christmasLayouts)
        for name in ["wide", "tall", "tallTablet"] {
            let layout = try XCTUnwrap(christmas[name], name)
            XCTAssertEqual(Set(layout.characters.keys), Set(HomeLayoutSpec.characterIDs), name)
            let iris = try XCTUnwrap(layout.characters["iris"])
            XCTAssertEqual(iris.cx, 0.5, accuracy: 0.001, name)
            for (id, other) in layout.characters where id != "iris" {
                XCTAssertGreaterThan(iris.height, other.height, "Iris is the largest in Christmas \(name)")
            }
        }
        let wide = CGSize(width: 1180, height: 776), tall = CGSize(width: 393, height: 759)
        XCTAssertEqual(spec.layout(for: tall, theme: .christmas)?.play.cy, christmas["tall"]?.play.cy)
        XCTAssertNotNil(spec.layout(for: tall, theme: .christmas)?.controls, "portrait: buttons under the wordmark")
        let wideControls = try XCTUnwrap(spec.layout(for: wide, theme: .christmas)?.controls)
        XCTAssertLessThan(wideControls.cx, 0.5, "landscape: buttons top-left, clear of the tree")
        XCTAssertLessThan(wideControls.cy, 0.1)
        XCTAssertNil(spec.layout(for: tall)?.controls, "the everyday look keeps its top-right buttons")
        XCTAssertEqual(spec.wordmarkAspect(for: .christmas), try XCTUnwrap(spec.christmasWordmarkAspect))
        XCTAssertEqual(spec.wordmarkAspect(for: .classic), spec.wordmarkAspect)
    }

    func testIPadPortraitGetsBiggerChristmasFriendsAndTheNormalLookIsUnchanged() throws {
        let spec = try spec()
        let christmas = try XCTUnwrap(spec.christmasLayouts)
        let iPadPortrait = CGSize(width: 820, height: 1136), iPhone = CGSize(width: 393, height: 759)
        let slideOver = CGSize(width: 320, height: 1136)
        XCTAssertEqual(HomeLayoutSpec.layoutKey(for: iPadPortrait, available: christmas.keys), "tallTablet")
        XCTAssertEqual(HomeLayoutSpec.layoutKey(for: iPhone, available: christmas.keys), "tall")
        XCTAssertEqual(HomeLayoutSpec.layoutKey(for: slideOver, available: christmas.keys), "tall")
        XCTAssertEqual(HomeLayoutSpec.layoutKey(for: iPadPortrait, available: spec.layouts.keys), "tall",
                       "the Normal look has no tablet layout and keeps its approved one")
        XCTAssertNil(spec.layouts["tallTablet"])
        let tablet = try XCTUnwrap(spec.layout(for: iPadPortrait, theme: .christmas))
        XCTAssertEqual(tablet.play.cy, christmas["tallTablet"]?.play.cy)
        // Supporting friends are noticeably bigger than in the first
        // Christmas build (0.09-0.095 of the safe height).
        for (id, friend) in tablet.characters where id != "iris" {
            XCTAssertGreaterThanOrEqual(friend.height, 0.135, id)
        }
        for (id, friend) in try XCTUnwrap(christmas["tall"]).characters where id != "iris" {
            XCTAssertGreaterThanOrEqual(friend.height, 0.11, id)
        }
    }

    func testChristmasWiggleStaysWithinTheLimitsAndIsStaggered() throws {
        let spec = try spec()
        let wiggle = try XCTUnwrap(spec.christmasWiggle)
        var firstBurst: [String: Double] = [:]
        for (id, motion) in spec.motion {
            var maxDifference = 0.0
            for step in 0..<1200 {                 // 30 s at 25 steps a second
                let time = Double(step) * 0.04
                let w = Wobble.at(time: time, motion: motion, wiggle: wiggle)
                let plain = Wobble.at(time: time, motion: motion)
                XCTAssertLessThanOrEqual(abs(w.rotation), motion.rotation + 1e-9, "\(id) stays within its rotation limit")
                XCTAssertEqual(w.rise, plain.rise, accuracy: 1e-9, "\(id): no extra bounce")
                XCTAssertEqual(w.scale, plain.scale, accuracy: 1e-9, "\(id): no extra growth")
                let difference = abs(w.rotation - (1 - wiggle.share) * plain.rotation)
                if difference > 0.2, firstBurst[id] == nil { firstBurst[id] = time }
                maxDifference = max(maxDifference, difference)
            }
            XCTAssertGreaterThan(maxDifference, 0.2, "\(id) wiggles in the Christmas look")
        }
        XCTAssertEqual(firstBurst.count, 10)
        XCTAssertEqual(Set(firstBurst.values.map { ($0 * 10).rounded() }).count, 10, "the friends never all wiggle together")
        XCTAssertEqual(Wobble.at(time: 12.3, motion: try XCTUnwrap(spec.motion["iris"])),
                       Wobble.at(time: 12.3, motion: try XCTUnwrap(spec.motion["iris"]), wiggle: nil),
                       "the everyday look keeps its plain sway")
    }

    func testChristmasMenuPaintingKeepsTheTreeSideWhenCropped() throws {
        let spec = try spec()
        XCTAssertEqual(spec.christmasBackdropAlignment?["wide"], "trailing")
        XCTAssertEqual(spec.christmasBackdropAlignment?["tall"], "center")
    }

    func testEveryHomeLayerAndTheWordmarkAreBundled() {
        for id in HomeLayoutSpec.characterIDs {
            XCTAssertNotNil(UIImage(named: "home_\(id)"), "missing home_\(id)")
        }
        XCTAssertNotNil(UIImage(named: BrandGraphic.wordmark))
    }

    func testWobbleStaysWithinItsLimits() throws {
        let spec = try spec()
        for (id, motion) in spec.motion {
            for step in 0..<400 {
                let w = Wobble.at(time: Double(step) * 0.05, motion: motion)
                XCTAssertLessThanOrEqual(abs(w.rotation), motion.rotation + 1e-9, id)
                XCTAssertGreaterThanOrEqual(w.rise, -1e-9, "\(id) never sinks below its feet")
                XCTAssertLessThanOrEqual(w.rise, motion.bob + 1e-9, id)
                XCTAssertGreaterThanOrEqual(w.scale, 1 - 1e-9, id)
                XCTAssertLessThanOrEqual(w.scale, 1 + motion.scale + 1e-9, id)
            }
            XCTAssertLessThanOrEqual(motion.rotation, id == "iris" ? 3 : 2)
        }
    }

    func testStillPoseIsNeutral() {
        XCTAssertEqual(Wobble.still, Wobble(rotation: 0, rise: 0, scale: 1))
    }

    func testFriendsMoveOutOfStep() throws {
        let spec = try spec()
        let poses = HomeLayoutSpec.characterIDs.compactMap { id in spec.motion[id].map { Wobble.at(time: 10, motion: $0) } }
        XCTAssertEqual(poses.count, 10)
        XCTAssertGreaterThan(Set(poses.map { ($0.rotation * 100).rounded() }).count, 6, "staggered, not in unison")
    }
}
