import XCTest
import SpriteKit
import UIKit
import BeatLabCore
@testable import BeatLab

@MainActor
final class DrummerRigTests: XCTestCase {
    private func texture(_ part: DrummerRigPart) -> SKTexture? {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill(); context.cgContext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return SKTexture(image: image)
    }

    func testMissingPartFallsBackAndPartsShareCanvas() throws {
        XCTAssertNil(DrummerRig.make(height: 100, texture: { $0 == .headOops ? nil : self.texture($0) }))
        let rig = try XCTUnwrap(DrummerRig.make(height: 100, texture: texture))
        let body = try XCTUnwrap(rig.childNode(withName: "drummer.rig.body") as? SKSpriteNode)
        let head = try XCTUnwrap(rig.childNode(withName: "drummer.rig.head") as? SKSpriteNode)
        let left = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armLeft") as? SKSpriteNode)
        XCTAssertEqual(body.size, CGSize(width: 100, height: 100))
        XCTAssertEqual(body.anchorPoint.x, 0.5, accuracy: 0.0001); XCTAssertEqual(body.anchorPoint.y, 0.10, accuracy: 0.0001)
        XCTAssertEqual(head.anchorPoint.x, 0.504, accuracy: 0.0001); XCTAssertEqual(head.anchorPoint.y, 0.497, accuracy: 0.0001)
        XCTAssertEqual(left.anchorPoint.x, 0.396, accuracy: 0.0001); XCTAssertEqual(left.anchorPoint.y, 0.413, accuracy: 0.0001)
        XCTAssertEqual(left.position.x, -10.4, accuracy: 0.001)
    }

    func testPoseClampsAndReducedMotionAndMood() throws {
        let rig = try XCTUnwrap(DrummerRig.make(height: 100, texture: texture))
        let left = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armLeft"))
        let right = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armRight"))
        let body = try XCTUnwrap(rig.childNode(withName: "drummer.rig.body"))
        let happy = try XCTUnwrap(rig.childNode(withName: "drummer.rig.headHappy"))
        rig.apply(DrummerRigPose(leftStrike: 2, rightStrike: 1, bounce: 1, mood: .happy), reduced: false)
        XCTAssertEqual(left.zRotation, 1.10, accuracy: 0.001)
        XCTAssertEqual(right.zRotation, -1.10, accuracy: 0.001)
        XCTAssertEqual(body.yScale, 0.95, accuracy: 0.001)
        XCTAssertEqual(body.position.y, -40, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "drummer.rig.head")).position.y, 4.7, accuracy: 0.001)
        XCTAssertFalse(happy.isHidden)
        rig.apply(DrummerRigPose(leftStrike: 1, rightStrike: 1, bounce: 1, mood: .oops), reduced: true)
        XCTAssertEqual(left.zRotation, 0); XCTAssertEqual(right.zRotation, 0)
        XCTAssertEqual(body.yScale, 1); XCTAssertEqual(body.position.y, -40, accuracy: 0.001)
        XCTAssertTrue(happy.isHidden)
        XCTAssertFalse(try XCTUnwrap(rig.childNode(withName: "drummer.rig.headOops")).isHidden)
    }


    func testPoseIsDeterministicAndExactlyOneHeadIsVisible() throws {
        let rig = try XCTUnwrap(DrummerRig.make(height: 100, texture: texture))
        let names = ["drummer.rig.head", "drummer.rig.headHappy", "drummer.rig.headOops"]
        let heads = try names.map { try XCTUnwrap(rig.childNode(withName: $0)) }
        for mood in [DrummerRigPose.Mood.neutral, .happy, .oops] {
            let pose = DrummerRigPose(leftStrike: 0.7, rightStrike: 0.3, bounce: 0.5, mood: mood)
            rig.apply(pose, reduced: false)
            let positions = heads.map(\.position)
            let visibility = heads.map(\.isHidden)
            XCTAssertEqual(visibility.filter { !$0 }.count, 1)
            rig.apply(DrummerRigPose(), reduced: true)
            rig.apply(pose, reduced: false)
            XCTAssertEqual(heads.map(\.position), positions)
            XCTAssertEqual(heads.map(\.isHidden), visibility)
        }
    }

    func testSceneFallsBackOrUsesInjectedRig() throws {
        let fallback = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        fallback.rigTexture = { _ in nil }; fallback.didMove(to: SKView())
        XCTAssertTrue(fallback.childNode(withName: "drummer") is SKSpriteNode)
        XCTAssertFalse(try XCTUnwrap(fallback.childNode(withName: "stick.left")).isHidden)
        XCTAssertFalse(try XCTUnwrap(fallback.childNode(withName: "stick.right")).isHidden)
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture; scene.didMove(to: SKView())
        XCTAssertNotNil(scene.childNode(withName: "drummer"))
        XCTAssertTrue(scene.childNode(withName: "drummer/drummer.rig") is DrummerRig)
        XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "stick.left")).isHidden)
        XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "stick.right")).isHidden)
    }
    func testBundlePartsAndInvalidInputs() throws {
        for part in DrummerRigPart.allCases {
            let image = try XCTUnwrap(UIImage(named: part.rawValue), part.rawValue)
            let pixels = try XCTUnwrap(image.cgImage)
            XCTAssertEqual(pixels.width, 1024)
            XCTAssertEqual(pixels.height, 1024)
            XCTAssertNil(DrummerRig.make(height: 140, texture: { $0 == part ? nil : self.texture($0) }))
        }
        XCTAssertNotNil(DrummerRig.make(height: 140))
        for height: CGFloat in [0, -1, .nan, .infinity] {
            XCTAssertNil(DrummerRig.make(height: height, texture: texture))
        }
        let rig = try XCTUnwrap(DrummerRig.make(height: 100, texture: texture))
        let right = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armRight") as? SKSpriteNode)
        XCTAssertEqual(right.anchorPoint.x, 0.622, accuracy: 0.0001)
        XCTAssertEqual(right.anchorPoint.y, 0.413, accuracy: 0.0001)
        rig.apply(DrummerRigPose(leftStrike: .nan, rightStrike: -1, bounce: .infinity), reduced: false)
        XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "drummer.rig.armLeft")).zRotation, 0)
        XCTAssertEqual(right.zRotation, 0)
        XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "drummer.rig.body")).yScale, 1)
    }

    func testFrontKitPlacementAndLayering() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let height = min(176, max(144, min(size.width * 0.48, size.height * 0.34)))
            let scale = (height * 0.85) / 140
            let center = CGPoint(x: size.width / 2, y: size.height - height * 0.54)
            for hasRig in [false, true] {
                let scene = DrummerRhythmScene(size: size)
                scene.rigTexture = { hasRig ? self.texture($0) : nil }
                scene.didMove(to: SKView())
                for (side, offset) in [("left", CGFloat(-58)), ("right", CGFloat(60))] {
                    let x = center.x + (hasRig ? offset * scale : (side == "left" ? -24 : 28))
                    let head = try XCTUnwrap(scene.childNode(withName: "kit.head.\(side)") as? SKShapeNode)
                    let shell = try XCTUnwrap(scene.childNode(withName: "kit.shell.\(side)") as? SKShapeNode)
                    let headRect = try XCTUnwrap(head.path).boundingBox
                    let shellRect = try XCTUnwrap(shell.path).boundingBox
                    XCTAssertEqual(headRect.midX, x, accuracy: 0.001)
                    XCTAssertEqual(headRect.width, hasRig ? 54 * scale : 50, accuracy: 0.001)
                    XCTAssertEqual(headRect.midY, center.y - (hasRig ? 22 * scale : 19.5), accuracy: 0.001)
                    XCTAssertEqual(shellRect.width, hasRig ? 52 * scale : 48, accuracy: 0.001)
                    XCTAssertEqual(shellRect.maxY, center.y - (hasRig ? 22 * scale : 20), accuracy: 0.001)
                    XCTAssertEqual(head.zPosition, 4); XCTAssertEqual(shell.zPosition, 3)
                    if hasRig {
                        let wrapper = try XCTUnwrap(scene.childNode(withName: "drummer"))
                        let armName = side == "left" ? "armLeft" : "armRight"
                        let arm = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.\(armName)"))
                        XCTAssertGreaterThan(wrapper.zPosition + arm.zPosition, head.zPosition)
                    }
                }
            }
        }
    }

    func testIdlePauseResetReduceMotionAndExtra() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left)]
        var session = try TimingSession(targets: targets)
        var now = 1.0
        var enabled = true
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture
        scene.snapshot = { enabled ? RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) : nil }
        scene.elapsed = { now }; scene.didMove(to: SKView()); scene.update(0)
        let body = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.body"))
        let left = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.armLeft"))
        let happy = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.headHappy"))
        XCTAssertEqual(body.yScale, 1, accuracy: 0.0001)
        now = 1.5; scene.update(1)
        XCTAssertEqual(body.yScale, 0.989, accuracy: 0.0001)
        let frozen = body.yScale; scene.update(1000); XCTAssertEqual(body.yScale, frozen)
        session.tap(at: 101.5); scene.update(2)
        XCTAssertEqual(left.zRotation, 0); XCTAssertTrue(happy.isHidden)
        scene.reduced = true; scene.update(3); XCTAssertEqual(body.yScale, 1)
        scene.reduced = false; enabled = false; scene.update(4)
        XCTAssertEqual(body.yScale, 1); XCTAssertEqual(left.zRotation, 0)
        XCTAssertFalse(try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.head")).isHidden)
    }

    func testHitsSwitchHandsStrengthAndMissRecovery() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left), TimingTarget(id: 1, time: 104.5, stroke: .right), TimingTarget(id: 2, time: 105, stroke: .left), TimingTarget(id: 3, time: 105.5, stroke: .right)]
        var session = try TimingSession(targets: targets)
        var now = 4.09
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.elapsed = { now }; scene.didMove(to: SKView())
        let left = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.armLeft"))
        let right = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.armRight"))
        let body = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.body"))
        let happy = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.headHappy"))
        let oops = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.headOops"))
        session.tap(at: 104); scene.update(0)
        let perfectScale = body.yScale
        XCTAssertEqual(left.zRotation, 1.1, accuracy: 0.001); XCTAssertEqual(right.zRotation, 0)
        XCTAssertFalse(happy.isHidden)
        session.tap(at: 104.6); now = 4.69; scene.update(1)
        XCTAssertEqual(left.zRotation, 0); XCTAssertEqual(right.zRotation, -1.1, accuracy: 0.001)
        XCTAssertGreaterThan(body.yScale, perfectScale); XCTAssertFalse(happy.isHidden)
        now = 5 + TimingSession.matchingWindow + 0.05; scene.update(2)
        XCTAssertFalse(oops.isHidden)
        session.tap(at: 105.5); now = 5.55; scene.update(3)
        XCTAssertTrue(oops.isHidden); XCTAssertFalse(happy.isHidden)
        now = 6.2; scene.update(4); XCTAssertTrue(oops.isHidden); XCTAssertTrue(happy.isHidden)
    }

    func testDemoSmoothReboundAndRest() throws {
        let timing = DrummerDemoTiming(start: 0, steps: [.left, .rest], stepDuration: 0.5)
        var now = 0.0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture; scene.isDemo = { true }; scene.demo = { timing }; scene.demoTime = { now }
        scene.didMove(to: SKView()); scene.update(0)
        let left = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.armLeft"))
        XCTAssertEqual(left.zRotation, 0, accuracy: 0.001)
        now = 0.035; scene.update(1); let rising = left.zRotation
        now = 0.07; scene.update(2); XCTAssertGreaterThan(left.zRotation, rising)
        XCTAssertEqual(left.zRotation, 1.1, accuracy: 0.001)
        now = 0.175; scene.update(3); XCTAssertGreaterThan(left.zRotation, 0); XCTAssertLessThan(left.zRotation, 1.1)
        now = 0.3; scene.update(4); XCTAssertEqual(left.zRotation, 0, accuracy: 0.001)
        now = 0.57; scene.update(5); XCTAssertEqual(left.zRotation, 0, accuracy: 0.001)
    }

}
