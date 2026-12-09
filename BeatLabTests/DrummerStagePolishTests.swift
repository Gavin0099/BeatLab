import XCTest
import SpriteKit
import UIKit
import BeatLabCore
@testable import BeatLab

@MainActor
final class DrummerStagePolishTests: XCTestCase {
    func testConcertProgressRemainingPlaceholder() {
        let empty = DrummerConcertProgress(snapshot: nil, elapsed: 0)
        XCTAssertNil(empty.currentBarIndex)
        XCTAssertEqual(empty.currentBarRemaining, 0)
    }

    private func texture(_ part: DrummerRigPart) -> SKTexture? {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill(); context.cgContext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        })
    }

    func testResponsiveRigAndKit() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let scene = DrummerRhythmScene(size: size); scene.rigTexture = texture; scene.didMove(to: SKView())
            let height = min(176, max(144, min(size.width * 0.48, size.height * 0.34)))
            let body = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.body") as? SKSpriteNode)
            XCTAssertEqual(body.size.height, height, accuracy: 0.001)
            let center = try XCTUnwrap(scene.childNode(withName: "drummer")).position
            XCTAssertEqual(center.y, size.height - height * 0.52, accuracy: 0.001)
            for (side, offset) in [("left", CGFloat(-58)), ("right", CGFloat(60))] {
                let head = try XCTUnwrap(scene.childNode(withName: "kit.head.\(side)") as? SKShapeNode)
                let rect = try XCTUnwrap(head.path).boundingBox
                XCTAssertEqual(rect.midX, center.x + offset * height / 140, accuracy: 0.001)
                XCTAssertEqual(rect.midY, center.y - 22 * height / 140, accuracy: 0.001)
            }
        }
    }

    func testMatchedAndDemoHeadReactionAndExtra() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left)]
        var session = try TimingSession(targets: targets)
        var now = 1.0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420)); scene.rigTexture = texture
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.elapsed = { now }; scene.didMove(to: SKView())
        let left = try XCTUnwrap(scene.childNode(withName: "kit.head.left") as? SKShapeNode)
        let right = try XCTUnwrap(scene.childNode(withName: "kit.head.right") as? SKShapeNode)
        scene.update(0); let normalColor = left.fillColor
        session.tap(at: 101); now = 1.09; scene.update(1)
        XCTAssertEqual(left.position.y, 0); XCTAssertEqual(right.position.y, 0)
        session.tap(at: 104); now = 4.09; scene.update(2)
        XCTAssertEqual(left.position.y, -2.5, accuracy: 0.001); XCTAssertEqual(right.position.y, 0)
        XCTAssertNotEqual(left.fillColor, normalColor)
        scene.reduced = true; scene.update(3); XCTAssertEqual(left.position.y, 0)
        scene.reduced = false; scene.isDemo = { true }; scene.demo = { DrummerDemoTiming(start: 0, steps: [.right], stepDuration: 0.5) }
        scene.demoTime = { now }; now = 0.07; scene.update(4)
        XCTAssertEqual(right.position.y, -2.5, accuracy: 0.001); XCTAssertEqual(left.position.y, 0)
        scene.reduced = true; scene.update(5); XCTAssertEqual(right.position.y, 0)
    }

    func testFriendsFollowBeatAndFreeze() throws {
        var now = 0.0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demoTime = { now }; scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
        scene.concert = { (2, 0.5) }; scene.didMove(to: SKView()); scene.update(0)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.0")); let base = friend.position.y
        for index in 0..<4 { XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, index < 2 ? 1 : 0.22, accuracy: 0.0001) }
        now = 0.5; scene.update(1); XCTAssertGreaterThan(friend.position.y, base)
        let paused = friend.position; scene.update(999); XCTAssertEqual(friend.position, paused)
        scene.reduced = true; scene.update(2); XCTAssertEqual(friend.position.y, base, accuracy: 0.0001)
        now = 0.75; scene.update(3); XCTAssertEqual(friend.position.y, base, accuracy: 0.0001)
    }

    func testProgressProjectionsAndInvalidInputs() throws {
        let targets = (0..<32).map { TimingTarget(id: $0, time: 104 + Double($0) * 0.5, stroke: .right) }
        var session = try TimingSession(targets: targets)
        for id in 0..<6 { session.tap(at: targets[id].time) }
        let snapshot = RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 21, alignment: 0, bpm: 60, subdivisions: 2)
        let first = DrummerConcertProgress(snapshot: snapshot, elapsed: 5)
        XCTAssertEqual(first.currentBarIndex, 0); XCTAssertEqual(first.currentBarRemaining, 0); XCTAssertEqual(first.nextFriendName, DrummerConcertProgress.friends[0])
        let second = DrummerConcertProgress(snapshot: snapshot, elapsed: 7.7)
        XCTAssertEqual(second.joinedBars, [0]); XCTAssertEqual(second.currentBarIndex, 1); XCTAssertEqual(second.currentBarRemaining, 6); XCTAssertEqual(second.nextFriendName, DrummerConcertProgress.friends[1])
        let last = DrummerConcertProgress(snapshot: snapshot, elapsed: 20)
        XCTAssertNil(last.currentBarIndex); XCTAssertNil(last.nextFriendName); XCTAssertEqual(last.currentBarRemaining, 0)
        for elapsed in [Double.nan, .infinity, -.infinity] {
            let invalid = DrummerConcertProgress(snapshot: snapshot, elapsed: elapsed)
            XCTAssertNil(invalid.currentBarIndex); XCTAssertNil(invalid.nextFriendName); XCTAssertEqual(invalid.currentBarRemaining, 0)
        }
        XCTAssertNil(DrummerConcertProgress(snapshot: nil, elapsed: 0).nextFriendName)
    }
    func testForestFriendsSitInUpperPerformanceStageWithoutOccludingLanes() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let scene = DrummerRhythmScene(size: size)
            scene.showActor = true; scene.didMove(to: SKView())
            let rigHeight = min(176, max(144, min(size.width * 0.48, size.height * 0.34)))
            let topY = max(66 + 110, size.height - (rigHeight + 18))
            for index in 0..<4 {
                let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                XCTAssertGreaterThan(friend.position.y, topY)
                XCTAssertLessThanOrEqual(friend.position.y, size.height - 60)
                if index < 2 { XCTAssertLessThan(friend.position.x, size.width / 2) }
                else { XCTAssertGreaterThan(friend.position.x, size.width / 2) }
                if index == 0 || index == 2 {
                    XCTAssertGreaterThan(abs(friend.position.x - size.width / 2), rigHeight * 0.30)
                }
            }
        }
    }

    func testForestBandMemberJoinEntranceAndFallback() throws {
        var now = 4.0
        var joined = 0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.bandRigTexture = { _, _ in nil }
        scene.isDemo = { true }; scene.demoTime = { now }
        scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
        scene.concert = { (joined, 0.5) }
        scene.didMove(to: SKView()); scene.update(0)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.0"))
        let halo = try XCTUnwrap(friend.childNode(withName: "friend.halo"))
        let base = friend.position.y
        for index in 0..<4 {
            XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, 0.22, accuracy: 0.001)
        }
        joined = 1; scene.update(1)
        XCTAssertEqual(friend.alpha, 1, accuracy: 0.001); XCTAssertFalse(halo.isHidden)
        now = 4.2; scene.update(2)
        XCTAssertGreaterThan(halo.xScale, 1); XCTAssertGreaterThan(friend.position.y, base)
        now = 5.0; scene.update(3); XCTAssertEqual(halo.xScale, 1, accuracy: 0.001)
        scene.reduced = true; now = 4.2; scene.update(4)
        XCTAssertEqual(halo.xScale, 1, accuracy: 0.001); XCTAssertEqual(friend.position.y, base, accuracy: 0.001)
        joined = 0; scene.update(5)
        XCTAssertEqual(friend.alpha, 0.22, accuracy: 0.001); XCTAssertTrue(halo.isHidden)
    }

    func testDrummerMissCueIsConciseSinglePhrase() {
        XCTAssertEqual(DrummerStageView.missCueText, "接下一拍")
    }

}
