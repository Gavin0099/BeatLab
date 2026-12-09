import XCTest
import SpriteKit
@testable import BeatLab

@MainActor
final class ForestBandMemberRigTests: XCTestCase {
    private func make(_ member: ForestBandMember = .triceratops) -> ForestBandMemberRig {
        ForestBandMemberRig.make(member: member, size: 100) { _, _ in SKTexture() }!
    }

    private func nodes(_ rig: ForestBandMemberRig) -> (SKNode, SKNode, SKNode, SKNode) {
        let group = rig.childNode(withName: "band.rig.group")!
        return (group, group.childNode(withName: "band.rig.base")!,
                group.childNode(withName: "band.rig.happy")!, group.childNode(withName: "band.rig.instrument")!)
    }

    func testMemberAssetNamingContract() {
        let names = ["Triceratops", "Pterodactyl", "Ankylosaurus", "Brachiosaurus"]
        XCTAssertEqual(ForestBandMember.allCases.count, names.count)
        for (member, name) in zip(ForestBandMember.allCases, names) {
            XCTAssertEqual(ForestBandPart.base.assetName(for: member), "Band\(name)Base")
            XCTAssertEqual(ForestBandPart.happy.assetName(for: member), "Band\(name)Happy")
            XCTAssertEqual(ForestBandPart.instrument.assetName(for: member), "Band\(name)Instrument")
        }
    }

    func testMakeReturnsNilOnMissingPartOrInvalidSize() {
        for missing in ForestBandPart.allCases {
            XCTAssertNil(ForestBandMemberRig.make(member: .triceratops, size: 100) { _, part in
                part == missing ? nil : SKTexture()
            })
        }
        for size: CGFloat in [0, -10, .nan, .infinity] {
            XCTAssertNil(ForestBandMemberRig.make(member: .triceratops, size: size) { _, _ in SKTexture() })
        }
    }

    func testJoinedBeatPhaseAnimatesInstrumentAndBodyDeterministically() {
        for member in ForestBandMember.allCases {
            let rig = make(member)
            let (group, _, _, instrument) = nodes(rig)
            XCTAssertEqual(rig.name, "band.rig.\(member.rawValue)")
            let layout = ForestBandMemberLayout.layout(for: member)
            for phase: CGFloat in [0, 0.25, 0.5] {
                let pose = ForestBandMemberPose(joined: true, beatPhase: phase)
                rig.apply(pose, reduced: false)
                let pulse: CGFloat = phase == 0 ? 0 : (phase == 0.25 ? 0.5 : 1)
                let wave: CGFloat = phase == 0.25 ? 1 : 0
                let expected: CGFloat
                switch member {
                case .triceratops: expected = -layout.instrumentSwing * pulse
                case .pterodactyl: expected = 0
                case .ankylosaurus: expected = layout.instrumentSwing * pulse
                case .brachiosaurus: expected = layout.instrumentSwing * wave
                }
                XCTAssertEqual(group.position.y, 100 * layout.bodyBob * pulse, accuracy: 1e-6)
                XCTAssertEqual(group.zRotation, layout.bodySway * wave, accuracy: 1e-6)
                XCTAssertEqual(group.xScale, 1 + 0.04 * pulse, accuracy: 1e-6)
                XCTAssertEqual(instrument.zRotation, expected, accuracy: 1e-6)
                let before = [group.position.x, group.position.y, group.zRotation, group.xScale, group.yScale, instrument.zRotation]
                rig.apply(pose, reduced: false)
                XCTAssertEqual(before, [group.position.x, group.position.y, group.zRotation, group.xScale, group.yScale, instrument.zRotation])
            }
            // The maracas' quarter-beat samples are zeros; eighth-beat samples exercise its shake.
            if member == .pterodactyl {
                rig.apply(ForestBandMemberPose(joined: true, beatPhase: 0.125), reduced: false)
                XCTAssertEqual(instrument.zRotation, layout.instrumentSwing, accuracy: 1e-6)
                rig.apply(ForestBandMemberPose(joined: true, beatPhase: 0.375), reduced: false)
                XCTAssertEqual(instrument.zRotation, -layout.instrumentSwing, accuracy: 1e-6)
            }
            rig.apply(ForestBandMemberPose(joined: false, beatPhase: 0.25, entrance: 0.5, happy: true), reduced: false)
            XCTAssertEqual(group.position, .zero)
            XCTAssertEqual(group.zRotation, 0)
            XCTAssertEqual(group.xScale, 1)
            XCTAssertEqual(instrument.zRotation, 0)
        }
    }

    func testEntranceCelebrationPopsScaleAndShowsHappyExpression() {
        let rig = make()
        let (group, base, happy, _) = nodes(rig)
        rig.apply(ForestBandMemberPose(joined: true, entrance: 0.5), reduced: false)
        XCTAssertEqual(group.xScale, 1.28, accuracy: 1e-6)
        XCTAssertTrue(base.isHidden)
        XCTAssertFalse(happy.isHidden)
        rig.apply(ForestBandMemberPose(joined: true), reduced: false)
        XCTAssertEqual(group.xScale, 1)
        XCTAssertFalse(base.isHidden)
        XCTAssertTrue(happy.isHidden)
    }

    func testJoinedTintIsIndependentOfReducedMotion() {
        for member in ForestBandMember.allCases {
            let rig = make(member)
            let (_, base, happy, instrument) = nodes(rig)
            for reduced in [false, true] {
                for joined in [false, true] {
                    rig.apply(ForestBandMemberPose(joined: joined), reduced: reduced)
                    for node in [base, happy, instrument] {
                        let sprite = node as! SKSpriteNode
                        XCTAssertEqual(sprite.colorBlendFactor, joined ? 0 : 0.42, accuracy: 1e-6)
                    }
                }
            }
        }
    }

    func testReduceMotionZeroesTransformsWhilePreservingHappyExpression() {
        let rig = make()
        let (group, base, happy, instrument) = nodes(rig)
        let pose = ForestBandMemberPose(joined: true, beatPhase: 0.25, entrance: 0.5, happy: true)
        rig.apply(pose, reduced: false)
        rig.apply(pose, reduced: true)
        XCTAssertEqual(group.position, .zero)
        XCTAssertEqual(group.zRotation, 0)
        XCTAssertEqual(group.xScale, 1)
        XCTAssertEqual(group.yScale, 1)
        XCTAssertEqual(instrument.zRotation, 0)
        XCTAssertTrue(base.isHidden)
        XCTAssertFalse(happy.isHidden)
    }

    func testNonFinitePoseInputsDoNotProduceNaN() {
        let rig = make()
        let (group, _, _, instrument) = nodes(rig)
        for phase: CGFloat in [.nan, .infinity] {
            for entrance: CGFloat in [.nan, -.infinity] {
                rig.apply(ForestBandMemberPose(joined: true, beatPhase: phase, entrance: entrance), reduced: false)
                for value in [group.position.x, group.position.y, group.zRotation, group.xScale, group.yScale, instrument.zRotation] {
                    XCTAssertTrue(value.isFinite)
                }
                XCTAssertEqual(group.position, .zero)
                XCTAssertEqual(instrument.zRotation, 0)
            }
        }
    }
}
