import XCTest
import SpriteKit
import UIKit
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
        XCTAssertEqual(body.anchorPoint.x, 0.5, accuracy: 0.0001); XCTAssertEqual(body.anchorPoint.y, 0.08, accuracy: 0.0001)
        XCTAssertEqual(head.anchorPoint.x, 0.5, accuracy: 0.0001); XCTAssertEqual(head.anchorPoint.y, 0.6, accuracy: 0.0001)
        XCTAssertEqual(left.anchorPoint.x, 0.36, accuracy: 0.0001); XCTAssertEqual(left.anchorPoint.y, 0.5, accuracy: 0.0001)
        XCTAssertEqual(left.position.x, -14, accuracy: 0.001)
    }

    func testPoseClampsAndReducedMotionAndMood() throws {
        let rig = try XCTUnwrap(DrummerRig.make(height: 100, texture: texture))
        let left = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armLeft"))
        let right = try XCTUnwrap(rig.childNode(withName: "drummer.rig.armRight"))
        let body = try XCTUnwrap(rig.childNode(withName: "drummer.rig.body"))
        let happy = try XCTUnwrap(rig.childNode(withName: "drummer.rig.headHappy"))
        rig.apply(DrummerRigPose(leftStrike: 2, rightStrike: 1, bounce: 1, mood: .happy), reduced: false)
        XCTAssertEqual(left.zRotation, -0.9, accuracy: 0.001)
        XCTAssertEqual(right.zRotation, 0.9, accuracy: 0.001)
        XCTAssertEqual(body.yScale, 0.95, accuracy: 0.001)
        XCTAssertEqual(body.position.y, -42, accuracy: 0.001)
        XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "drummer.rig.head")).position.y, 15, accuracy: 0.001)
        XCTAssertFalse(happy.isHidden)
        rig.apply(DrummerRigPose(leftStrike: 1, rightStrike: 1, bounce: 1, mood: .oops), reduced: true)
        XCTAssertEqual(left.zRotation, 0); XCTAssertEqual(right.zRotation, 0)
        XCTAssertEqual(body.yScale, 1); XCTAssertEqual(body.position.y, -42, accuracy: 0.001)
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
        XCTAssertNotNil(fallback.childNode(withName: "stick.left"))
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture; scene.didMove(to: SKView())
        XCTAssertNotNil(scene.childNode(withName: "drummer"))
        XCTAssertTrue(scene.childNode(withName: "drummer/drummer.rig") is DrummerRig)
        XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "stick.left")).isHidden)
        XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "stick.right")).isHidden)
    }
}
