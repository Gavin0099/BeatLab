import XCTest
import SpriteKit
import UIKit
@testable import BeatLab

@MainActor
final class DRUM08StageContractTests: XCTestCase {
    private func texture() -> SKTexture {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill()
            context.cgContext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        })
    }

    func testStickContactsMatchingHeadAcrossBounce() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let layout = DrummerStageLayout(size: size, showActor: true)
            let rig = try XCTUnwrap(DrummerRig.make(height: layout.heroHeight, texture: { _ in self.texture() }))
            for bounce: CGFloat in [0, 0.25, 0.5, 0.75, 1] {
                for left in [true, false] {
                    rig.apply(DrummerRigPose(bounce: bounce), reduced: false)
                    let rest = rig.stickTip(leftHand: left)
                    rig.apply(DrummerRigPose(leftStrike: left ? 1 : 0, rightStrike: left ? 0 : 1, bounce: bounce), reduced: false)
                    let tip = rig.stickTip(leftHand: left)
                    let target = layout.kitContact(leftHand: left)
                    XCTAssertEqual(tip.x + layout.heroCenter.x, target.x, accuracy: 0.1)
                    XCTAssertEqual(tip.y + layout.heroCenter.y, target.y, accuracy: 0.1)
                    XCTAssertLessThan(abs(tip.x - rest.x), abs(tip.y - rest.y))
                }
            }
        }
    }

    func testBandStatesAndVisibleCount() throws {
        let scene = DrummerRhythmScene(size: CGSize(width: 390, height: 600))
        scene.rigTexture = { _ in self.texture() }
        scene.bandRigTexture = { _, _ in self.texture() }
        var mask: UInt8 = 0
        scene.concertState = { (mask, 0) }
        scene.didMove(to: SKView())
        scene.update(0)
        for member in ForestBandMember.allCases {
            let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(member.rawValue)"))
            XCTAssertEqual(Double(friend.alpha), Double(DrummerRhythmScene.unjoinedFriendAlpha), accuracy: 0.001)
            XCTAssertFalse(try XCTUnwrap(friend.childNode(withName: "friend.waiting")).isHidden)
            let instrument = try XCTUnwrap(friend.childNode(withName: "//band.rig.instrument"))
            XCTAssertTrue(instrument.isHidden)
        }
        mask = 15
        scene.update(1)
        let visible = ForestBandMember.allCases.filter { member in
            scene.childNode(withName: "friend.\(member.rawValue)/friend.waiting")?.isHidden == true
        }.count
        XCTAssertEqual(visible, 4)
        XCTAssertEqual(DrummerHUD.collectionLabel(joinedCount: visible), "森林樂團 4/4")
        for member in ForestBandMember.allCases {
            let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(member.rawValue)"))
            XCTAssertEqual(friend.alpha, 1)
            XCTAssertFalse(try XCTUnwrap(friend.childNode(withName: "//band.rig.instrument")).isHidden)
            XCTAssertEqual(ForestBandMemberPose().presentationState, .waiting)
            XCTAssertEqual(ForestBandMemberPose(joined: true, entrance: 1).presentationState, .joining)
            XCTAssertEqual(ForestBandMemberPose(joined: true).presentationState, .playing)
            XCTAssertEqual(ForestBandMemberPose(joined: true, result: true).presentationState, .result)
        }
    }

    func testBrachiosaurusCanvasStaysInsideStage() throws {
        for reduced in [false, true] {
            let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
            scene.reduced = reduced
            scene.bandRigTexture = { _, _ in self.texture() }
            var mask: UInt8 = 0
            scene.concertState = { (mask, 0) }
            scene.didMove(to: SKView())
            for current: UInt8 in [0, 8] {
                mask = current
                scene.update(Double(current))
                let sprite = try XCTUnwrap(scene.childNode(withName: "//friend.3//band.rig.base") as? SKSpriteNode)
                let x = -sprite.anchorPoint.x * sprite.size.width
                let y = -sprite.anchorPoint.y * sprite.size.height
                for point in [CGPoint(x: x, y: y), CGPoint(x: x + sprite.size.width, y: y),
                              CGPoint(x: x, y: y + sprite.size.height), CGPoint(x: x + sprite.size.width, y: y + sprite.size.height)] {
                    let actual = scene.convert(point, from: sprite)
                    XCTAssertGreaterThanOrEqual(actual.x, -0.5); XCTAssertLessThanOrEqual(actual.x, scene.size.width + 0.5)
                    XCTAssertGreaterThanOrEqual(actual.y, -0.5); XCTAssertLessThanOrEqual(actual.y, scene.size.height + 0.5)
                }
            }
        }
    }
}
