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
            XCTAssertEqual(group.position.y, 100 * layout.bodyBob * 0.35 * 0.5, accuracy: 1e-6)
            XCTAssertEqual(group.zRotation, layout.bodySway * 0.45, accuracy: 1e-6)
            XCTAssertEqual(group.xScale, 1 + 0.015 * 0.5, accuracy: 1e-6)
            XCTAssertEqual(instrument.zRotation, 0)
        }
    }

    func testWaitingMemberSwaysGentlyWithoutPlayingInstrumentAndFreezesForReduceMotion() {
        for member in ForestBandMember.allCases {
            let rig = make(member)
            let (group, base, happy, instrument) = nodes(rig)
            let pose = ForestBandMemberPose(joined: false, beatPhase: 0.25, entrance: 0.5, happy: true)
            let layout = ForestBandMemberLayout.layout(for: member)
            rig.apply(pose, reduced: false)
            XCTAssertGreaterThan(group.position.y, 0)
            XCTAssertEqual(group.position.y, 100 * layout.bodyBob * 0.35 * 0.5, accuracy: 1e-6)
            XCTAssertEqual(group.zRotation, layout.bodySway * 0.45, accuracy: 1e-6)
            XCTAssertEqual(group.xScale, 1.0075, accuracy: 1e-6)
            XCTAssertEqual(instrument.zRotation, 0)
            XCTAssertFalse(base.isHidden)
            XCTAssertTrue(happy.isHidden)
            rig.apply(pose, reduced: true)
            XCTAssertEqual(group.position, .zero)
            XCTAssertEqual(group.zRotation, 0)
            XCTAssertEqual(group.xScale, 1)
            XCTAssertEqual(group.yScale, 1)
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
                        XCTAssertEqual(sprite.colorBlendFactor, joined ? 0 : ForestBandMemberRig.unjoinedTintBlend, accuracy: 1e-6)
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

    func testBackdropProgressesByJoinedCountAndFreezesForReduceMotion() throws {
        let layout = DrummerStageLayout(size: CGSize(width: 390, height: 620), showActor: true)
        let handles = DrummerStageBackdrop.build(layout: layout)
        let ring = try XCTUnwrap(handles.climaxRing)
        let floor = try XCTUnwrap(handles.root.childNode(withName: "concert.stageFloor"))
        let horizon = try XCTUnwrap(handles.root.childNode(withName: "concert.stageHorizon"))
        let initialFloorAlpha = floor.alpha
        let initialHorizonAlpha = horizon.alpha
        let lights: [CGFloat] = [0.20, 0.42, 0.62, 0.82, 1]
        let flies: [CGFloat] = [0.12, 0.32, 0.52, 0.72, 0.92]
        let glows: [CGFloat] = [0, 0, 0.06, 0.14, 0.28]
        let rings: [CGFloat] = [0, 0, 0, 0.20, 0.65]
        XCTAssertEqual(handles.fairyLights[0].alpha, lights[0], accuracy: 1e-6)
        XCTAssertEqual(handles.fireflies[0].alpha, flies[0], accuracy: 1e-6)
        XCTAssertEqual(handles.bandShadows[0].alpha, 0.18, accuracy: 1e-6)
        for count in 0...4 {
            let mask = UInt8((1 << count) - 1)
            DrummerStageBackdrop.update(handles, layout: layout, now: 2, energy: 0, beatPhase: 0.5, joinedMask: mask | 0xF0, reduced: true)
            XCTAssertEqual(handles.fairyLights[0].alpha, lights[count], accuracy: 1e-6)
            XCTAssertEqual(handles.fireflies[0].alpha, flies[count], accuracy: 1e-6)
            XCTAssertEqual(handles.fullBandGlow.alpha, glows[count], accuracy: 1e-6)
            XCTAssertEqual(ring.alpha, rings[count], accuracy: 1e-6)
            for (index, shadow) in handles.bandShadows.enumerated() {
                XCTAssertEqual(shadow.alpha, index < count ? 0.46 : 0.18, accuracy: 1e-6)
            }
            let positions = handles.fireflies.map(\.position)
            DrummerStageBackdrop.update(handles, layout: layout, now: 8, energy: 0, beatPhase: 0, joinedMask: mask, reduced: true)
            XCTAssertEqual(handles.fireflies.map(\.position), positions)
        }
        XCTAssertGreaterThan(floor.alpha, initialFloorAlpha)
        XCTAssertGreaterThan(horizon.alpha, initialHorizonAlpha)
        let restingPositions = handles.fireflies.map(\.position)
        let restingColor = ring.strokeColor
        DrummerStageBackdrop.update(handles, layout: layout, now: 2, energy: 0, beatPhase: 0.5, joinedMask: 0x0F, reduced: false)
        XCTAssertEqual(handles.fullBandGlow.alpha, 0.38, accuracy: 1e-6)
        XCTAssertEqual(ring.alpha, 0.65, accuracy: 1e-6)
        XCTAssertNotEqual(ring.strokeColor, restingColor)
        XCTAssertNotEqual(handles.fireflies.map(\.position), restingPositions)
        for fly in handles.fireflies {
            XCTAssertGreaterThanOrEqual(fly.position.y - 2.5, layout.stageFloorY + 10)
        }
        DrummerStageBackdrop.update(handles, layout: layout, now: 2, energy: 0, beatPhase: 0.5, joinedMask: 0x0F, reduced: true)
        XCTAssertEqual(ring.strokeColor, restingColor)
        DrummerStageBackdrop.update(handles, layout: layout, now: .greatestFiniteMagnitude, energy: .nan, beatPhase: .greatestFiniteMagnitude, joinedMask: 0x0F, reduced: false)
        XCTAssertTrue(handles.fullBandGlow.alpha.isFinite)
        XCTAssertTrue(handles.fairyLights.allSatisfy { $0.alpha.isFinite })
        XCTAssertTrue(handles.fireflies.allSatisfy { $0.position.x.isFinite && $0.position.y.isFinite && $0.alpha.isFinite })
    }

}
