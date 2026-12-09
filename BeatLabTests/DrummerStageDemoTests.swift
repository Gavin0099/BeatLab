import XCTest
import SpriteKit
@testable import BeatLab
import BeatLabCore

@MainActor
final class DrummerStageDemoTests: XCTestCase {
    func testDemoStrikesNotesGapAndNoJudgement() throws {
        let timing = DrummerDemoTiming(start: 0, steps: [.left, .rest, .right, .left], stepDuration: 0.5)
        var now = 0.05
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demo = { timing }; scene.demoTime = { now }
        scene.didMove(to: SKView()); scene.update(0)
        let left = try XCTUnwrap(scene.childNode(withName: "strike.left"))
        let right = try XCTUnwrap(scene.childNode(withName: "strike.right"))
        let banner = try XCTUnwrap(scene.childNode(withName: "demo.banner") as? SKLabelNode)
        XCTAssertGreaterThan(left.alpha, right.alpha)
        XCTAssertEqual(banner.text, "聽恐龍打")
        XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "demo.note.1")).isHidden)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "judge.left")).alpha, 0)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "spark.left.0")).alpha, 0)
        now = 0.55; scene.update(1); XCTAssertEqual(left.alpha, right.alpha)
        now = 1.05; scene.update(2); XCTAssertGreaterThan(right.alpha, left.alpha)
        now = timing.duration; scene.update(3); XCTAssertEqual(banner.text, "換你！")
    }

    func testEnergyFriendsFreezeAndReducedMotion() throws {
        var now = 1.0, energy = 0.0
        var joined = 0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demoTime = { now }
        scene.demo = { DrummerDemoTiming(start: 0, steps: [.right], stepDuration: 2) }
        scene.concert = { (joined, energy) }
        scene.didMove(to: SKView()); scene.update(0)
        let dimmer = try XCTUnwrap(scene.childNode(withName: "concert.dimmer"))
        let dark = dimmer.alpha
        energy = 1; joined = 2; scene.update(1)
        XCTAssertLessThan(dimmer.alpha, dark)
        for index in 0..<4 {
            XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, index < 2 ? 1 : DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.001)
        }
        now = 1.2; scene.update(2)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.1"))
        let position = friend.position
        let star = try XCTUnwrap(scene.childNode(withName: "concert.star.0"))
        let starAlpha = star.alpha
        scene.update(999); XCTAssertEqual(friend.position, position); XCTAssertEqual(star.alpha, starAlpha)
        scene.reduced = true; scene.update(3)
        let staticPosition = friend.position, staticAlpha = star.alpha
        now = 1.4; scene.update(4)
        XCTAssertEqual(friend.position, staticPosition); XCTAssertEqual(star.alpha, staticAlpha)
    }
}
