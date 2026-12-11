import XCTest
import SpriteKit
import UIKit
@testable import BeatLab

// Small predicates are deliberately independent of XCTest so injected defects
// can prove the same checks used against the live scene.
@MainActor
private func neckAttachmentGap(rig: DrummerRig, height: CGFloat, head: SKSpriteNode, body: SKSpriteNode) -> CGFloat {
    let neck = CGPoint(x: (DrummerRigLayout.head.x - DrummerRigLayout.body.x) * height,
                       y: (DrummerRigLayout.head.y - DrummerRigLayout.body.y) * height)
    let a = rig.convert(neck, from: body), b = rig.convert(CGPoint.zero, from: head)
    return hypot(a.x - b.x, a.y - b.y)
}

@MainActor
private func headBodyScaleRatio(head: SKNode, body: SKNode) -> CGPoint {
    CGPoint(x: head.xScale / body.xScale, y: head.yScale / body.yScale)
}

private func rectOccludes(control: CGRect, by bar: CGRect) -> Bool {
    !control.isEmpty && !bar.isEmpty && control.intersects(bar)
}

private func waitingStateMatches(hudJoined: Int, memberAlphas: [CGFloat]) -> Bool {
    hudJoined >= 0 && hudJoined <= memberAlphas.count &&
        memberAlphas.filter { $0 >= 1 }.count == hudJoined
}

@MainActor
final class DRUM08NegativeFixtureTests: XCTestCase {
    private func texture(_ part: DrummerRigPart) -> SKTexture? {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill(); context.cgContext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
        return SKTexture(image: image)
    }

    func testNeckAndScaleDetectInjectedMisalignment() throws {
        let height: CGFloat = 140
        let rig = try XCTUnwrap(DrummerRig.make(height: height, texture: texture))
        let body = try XCTUnwrap(rig.childNode(withName: "drummer.rig.body") as? SKSpriteNode)
        let head = try XCTUnwrap(rig.childNode(withName: "drummer.rig.head") as? SKSpriteNode)
        rig.apply(DrummerRigPose(bounce: 1), reduced: false)
        XCTAssertLessThanOrEqual(neckAttachmentGap(rig: rig, height: height, head: head, body: body), 1)
        let ratio = headBodyScaleRatio(head: head, body: body)
        XCTAssertEqual(ratio.x, 1, accuracy: 0.03)
        XCTAssertEqual(ratio.y, 1, accuracy: 0.03)
        head.position.y += 6
        XCTAssertGreaterThan(neckAttachmentGap(rig: rig, height: height, head: head, body: body), 1)
        head.yScale *= 1.2
        XCTAssertGreaterThan(abs(headBodyScaleRatio(head: head, body: body).y - 1), 0.03)
    }

    func testOcclusionCheckerDetectsOverlap() {
        let control = CGRect(x: 20, y: 100, width: 100, height: 44)
        XCTAssertFalse(rectOccludes(control: control, by: CGRect(x: 0, y: 144, width: 200, height: 49)))
        XCTAssertTrue(rectOccludes(control: control, by: CGRect(x: 0, y: 140, width: 200, height: 49)))
    }

    func testWaitingSceneDetectsFullyVisibleUnjoinedMember() throws {
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.concertState = { (joinedMask: 0, energy: 0) }
        scene.didMove(to: SKView())
        scene.update(0)
        let progress = DrummerConcertProgress(snapshot: nil, elapsed: 0)
        let members = try (0..<4).map { try XCTUnwrap(scene.childNode(withName: "friend.\($0)")) }
        XCTAssertTrue(waitingStateMatches(hudJoined: progress.friendsJoined, memberAlphas: members.map(\.alpha)))
        members[0].alpha = 1
        XCTAssertFalse(waitingStateMatches(hudJoined: progress.friendsJoined, memberAlphas: members.map(\.alpha)))
    }
}
