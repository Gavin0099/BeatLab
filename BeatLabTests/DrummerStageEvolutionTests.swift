import XCTest
import SpriteKit
import UIKit
@testable import BeatLab
import BeatLabCore

@MainActor
final class DrummerStageEvolutionTests: XCTestCase {
    func testFirstPlayCountInAndConsecutiveMissRecoveryGuidance() throws {
        XCTAssertEqual((1...4).reversed().map { DrummerStageView.countInBanner(remainingBeats: $0) },
                       ["準備好了嗎？ 4", "準備好了嗎？ 3", "準備好了嗎？ 2", "換你了！ 1"])
        XCTAssertEqual(DrummerStageView.missRecoveryCue(consecutiveMisses: 1), "接下一拍")
        for count in [2, 3, 5] {
            XCTAssertEqual(DrummerStageView.missRecoveryCue(consecutiveMisses: count), "沒關係，接下一拍")
        }
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left),
                       TimingTarget(id: 1, time: 105, stroke: .right),
                       TimingTarget(id: 2, time: 107, stroke: .left)]
        var now = 1.5
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.elapsed = { now }
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: [], epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.didMove(to: SKView()); scene.update(0)
        let banner = try XCTUnwrap(scene.childNode(withName: "demo.banner") as? SKLabelNode)
        XCTAssertEqual(banner.alpha, 1); XCTAssertEqual(banner.text, "準備好了嗎？")
        XCTAssertGreaterThan(try XCTUnwrap(scene.childNode(withName: "demo.dot.1")).alpha,
                             try XCTUnwrap(scene.childNode(withName: "demo.dot.0")).alpha)
        now = 3.2; scene.update(1); XCTAssertEqual(banner.text, "換你了！")
        now = 4.1; scene.update(2); XCTAssertEqual(banner.alpha, 0)
        now = 5.3; scene.update(3)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "miss.left")).alpha, 0)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "miss.right")).alpha, 0)
        XCTAssertGreaterThan(try XCTUnwrap(scene.childNode(withName: "approach.left")).alpha, 0)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "approach.right")).alpha, 0)
    }
    func testBPlusPerspectiveHighwayPeekingBandAndTactileDrumContracts() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let layout = DrummerStageLayout(size: size, showActor: true)
            XCTAssertEqual(layout.highwayTopLeftX, size.width * 0.25, accuracy: 0.001)
            XCTAssertEqual(layout.highwayTopRightX, size.width * 0.75, accuracy: 0.001)
            XCTAssertEqual(layout.highwayBottomLeftX, size.width * 0.06, accuracy: 0.001)
            XCTAssertEqual(layout.highwayBottomRightX, size.width * 0.94, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveProgress(for: -1), 1, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveProgress(for: 2), 0, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveCenterX(for: .left, progress: 0), size.width * 0.375, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveCenterX(for: .right, progress: 1), size.width * 0.75, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveNoteScale(progress: -1), 0.64, accuracy: 0.001)
            XCTAssertEqual(layout.perspectiveNoteScale(progress: 2), 1.06, accuracy: 0.001)
            for point in layout.peekingBandPositions {
                XCTAssertGreaterThan(point.y, layout.stageFloorY + 2)
                XCTAssertGreaterThan(point.x, 0); XCTAssertLessThan(point.x, size.width)
            }
            var now = 1.0
            var serial = 0
            var mask: UInt8 = 0
            let scene = DrummerRhythmScene(size: size)
            scene.elapsed = { now }; scene.pressSerial = { serial }; scene.pressedStroke = { .left }
            scene.concertState = { (mask, 0) }
            scene.snapshot = { RhythmGameSnapshot(targets: [TimingTarget(id: 0, time: 3, stroke: .left)], hits: [], epoch: 0, duration: 10, alignment: 0, bpm: 60) }
            scene.didMove(to: SKView()); scene.update(0)
            XCTAssertNotNil(scene.childNode(withName: "highway.left")); XCTAssertNotNil(scene.childNode(withName: "highway.right"))
            let friend = try XCTUnwrap(scene.childNode(withName: "friend.0"))
            XCTAssertEqual(friend.position.x, layout.peekingBandPosition(for: 0).x, accuracy: 0.001)
            serial = 1; now += 0.01; scene.update(1)
            XCTAssertLessThan(try XCTUnwrap(scene.childNode(withName: "head.left")).yScale, 1)
            for index in 0..<8 {
                XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "spark.left.\(index)")).alpha, 0)
            }
            mask = 1; scene.update(2)
            scene.reduced = true; scene.update(2)
            XCTAssertEqual(friend.position.y, layout.bandPositions[0].y, accuracy: 0.001)
            XCTAssertEqual(friend.position.x, layout.bandPositions[0].x, accuracy: 0.001)
            scene.reduced = false; now += 1.1; scene.update(3)
            XCTAssertEqual(friend.position.x, layout.bandPositions[0].x, accuracy: 0.001)
        }
    }

    func testSharedGeometryAcrossDeviceViewports() {
        let viewports: [(CGSize, Bool)] = [
            (CGSize(width: 355, height: 460), true),
            (CGSize(width: 370, height: 620), true),
            (CGSize(width: 410, height: 700), true),
            (CGSize(width: 355, height: 380), false)
        ]
        for (size, showActor) in viewports {
            let layout = DrummerStageLayout(size: size, showActor: showActor)
            XCTAssertGreaterThanOrEqual(layout.stageFloorY, layout.laneTopY + 4)
            XCTAssertGreaterThanOrEqual(layout.laneTopY - layout.hitY, 130)
            XCTAssertTrue(layout.touchZoneLeft.contains(layout.visualDrumBoundsLeft))
            XCTAssertTrue(layout.touchZoneRight.contains(layout.visualDrumBoundsRight))
            XCTAssertEqual(layout.bandPositions.count, 4)
            let coordinates = [layout.hitY, layout.drumBottomY, layout.drumHeight, layout.drumTouchHeight,
                layout.leftLaneX, layout.rightLaneX, layout.laneWidth, layout.rigHeight, layout.heroHeight,
                layout.heroCenter.x, layout.heroCenter.y, layout.bandSize, layout.topY, layout.laneTopY,
                layout.stageFloorY, layout.stageDeckHeight, layout.demoBannerY, layout.stagePromptY,
                layout.comboY, layout.judgeLeftCenter.x, layout.judgeLeftCenter.y,
                layout.judgeRightCenter.x, layout.judgeRightCenter.y, layout.outerJudgeY, layout.centerChannelX]
                + layout.bandPositions.flatMap { [$0.x, $0.y] }
                + [layout.visualDrumBoundsLeft, layout.visualDrumBoundsRight, layout.touchZoneLeft, layout.touchZoneRight]
                    .flatMap { [$0.minX, $0.minY, $0.width, $0.height] }
            XCTAssertTrue(coordinates.allSatisfy { $0.isFinite && $0 >= 0 })
            if showActor {
                let positions = layout.bandPositions
                XCTAssertTrue(positions.allSatisfy { $0.y > layout.stageFloorY })
                XCTAssertGreaterThan(positions[1].y, positions[0].y)
                XCTAssertGreaterThan(positions[3].y, positions[2].y)
                for i in positions.indices {
                    XCTAssertGreaterThan(hypot(positions[i].x - layout.heroCenter.x, positions[i].y - layout.heroCenter.y), 75)
                    for j in positions.indices where j > i {
                        XCTAssertGreaterThan(hypot(positions[i].x - positions[j].x, positions[i].y - positions[j].y), 45)
                    }
                }
            }
        }
    }

    func testForestConcertBackdropStaysStrictlyAboveStageFloorAndRespectsReduceMotion() {
        for size in [CGSize(width: 355, height: 460), CGSize(width: 390, height: 620)] {
            let layout = DrummerStageLayout(size: size, showActor: true)
            let handles = DrummerStageBackdrop.build(layout: layout)
            let names = ["concert.forest.far", "concert.forest.near", "concert.stageFloor", "concert.stageHorizon", "concert.fairylight.wire", "concert.stagePlank.0", "concert.stagePlank.1"]
            for name in names {
                XCTAssertNotNil(handles.root.childNode(withName: name), name)
            }
            XCTAssertEqual(handles.fairyLights.count, 8)
            XCTAssertEqual(handles.fireflies.count, 6)
            XCTAssertEqual(handles.bandShadows.count, 4)
            XCTAssertNotNil(handles.heroShadow)
            XCTAssertNotNil(handles.climaxRing)
            for node in handles.root.children {
                guard let shape = node as? SKShapeNode, let path = shape.path else {
                    XCTFail("Expected a shape path for \(node.name ?? "unnamed")")
                    continue
                }
                XCTAssertGreaterThanOrEqual(path.boundingBoxOfPath.minY + shape.position.y, layout.stageFloorY, node.name ?? "unnamed")
            }
            DrummerStageBackdrop.update(handles, layout: layout, now: 1, energy: 0.5, beatPhase: 0.5, joinedMask: 0, reduced: false)
            XCTAssertEqual(handles.fullBandGlow.alpha, 0)
            XCTAssertEqual(handles.climaxRing?.alpha, 0)
            DrummerStageBackdrop.update(handles, layout: layout, now: 2, energy: 0.5, beatPhase: 0.5, joinedMask: 0x0F, reduced: false)
            XCTAssertGreaterThan(handles.fullBandGlow.alpha, 0.2)
            XCTAssertGreaterThan(handles.climaxRing?.alpha ?? 0, 0.4)
            for fly in handles.fireflies {
                XCTAssertGreaterThanOrEqual(fly.position.y - 2.5, layout.stageFloorY)
            }
            DrummerStageBackdrop.update(handles, layout: layout, now: 3, energy: 0.5, beatPhase: 0.5, joinedMask: 0x0F, reduced: true)
            let positions = handles.fireflies.map(\.position)
            DrummerStageBackdrop.update(handles, layout: layout, now: 10, energy: 0.5, beatPhase: 0.5, joinedMask: 0x0F, reduced: true)
            XCTAssertEqual(handles.fireflies.map(\.position), positions)
        }
    }

    func testAllBandMembersStayStrictlyInsideStageBoundsAcrossPeakEntranceAndBeatFrames() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            for showActor in [true, false] {
                var now = 4.0
                var mask: UInt8 = 0
                let scene = DrummerRhythmScene(size: size)
                scene.showActor = showActor
                let texture = SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
                    UIColor.white.setFill(); context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
                })
                scene.bandRigTexture = { _, _ in texture }
                scene.isDemo = { true }; scene.demoTime = { now }
                scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
                scene.concertState = { (mask, 0.5) }
                scene.didMove(to: SKView()); scene.update(0)
                mask = 0x0F; scene.update(1)
                for time in [4.0, 4.15, 4.25, 4.35, 4.5, 4.65, 4.75, 5.0, 5.25, 5.5] {
                    now = time; scene.update(time)
                    for index in 0..<4 {
                        let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                        for part in ["base", "happy"] {
                            let sprite = try XCTUnwrap(friend.childNode(withName: "band.rig.\(index)/band.rig.group/band.rig.\(part)") as? SKSpriteNode)
                            let left = -sprite.anchorPoint.x * sprite.size.width
                            let bottom = -sprite.anchorPoint.y * sprite.size.height
                            let points = [CGPoint(x: left, y: bottom), CGPoint(x: left + sprite.size.width, y: bottom),
                                          CGPoint(x: left, y: bottom + sprite.size.height),
                                          CGPoint(x: left + sprite.size.width, y: bottom + sprite.size.height)]
                                .map { scene.convert($0, from: sprite) }
                            let detail = "size=\(size) time=\(time) member=\(index) part=\(part)"
                            XCTAssertLessThanOrEqual(points.map(\.y).max()!, size.height - 0.20, detail)
                            XCTAssertGreaterThanOrEqual(points.map(\.y).min()!, 0.20, detail)
                            XCTAssertGreaterThanOrEqual(points.map(\.x).min()!, 0.20, detail)
                            XCTAssertLessThanOrEqual(points.map(\.x).max()!, size.width - 0.20, detail)
                        }
                    }
                }
            }
        }
    }

    func testDrum06FeedbackLabelsNonGhostWaitingAndFiveStageLighting() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left), TimingTarget(id: 1, time: 106, stroke: .left)]
        var session = try TimingSession(targets: targets)
        var now = 4.05
        var mask: UInt8 = 0
        let scene = DrummerRhythmScene(size: CGSize(width: 390, height: 600))
        scene.elapsed = { now }; scene.pressedStroke = { .left }; scene.concertState = { (mask, 0) }
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.didMove(to: SKView()); scene.update(0)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(scene.childNode(withName: "friend.0")).alpha, 0.85)
        XCTAssertFalse(scene.children.compactMap { ($0 as? SKLabelNode)?.text }.contains("1 & 2 &"))
        let dimmer = try XCTUnwrap(scene.childNode(withName: "concert.dimmer"))
        let beam = try XCTUnwrap(scene.childNode(withName: "concert.beam.0"))
        var dimmers: [CGFloat] = [], beams: [CGFloat] = []
        for count in 0...4 {
            mask = UInt8((1 << count) - 1); scene.update(Double(count + 1))
            dimmers.append(dimmer.alpha); beams.append(beam.alpha)
        }
        for index in 1...4 { XCTAssertLessThan(dimmers[index], dimmers[index - 1]); XCTAssertGreaterThan(beams[index], beams[index - 1]) }
        session.tap(at: 104); scene.update(6)
        let judge = try XCTUnwrap(scene.childNode(withName: "judge.left") as? SKLabelNode)
        XCTAssertEqual(judge.text, "完美！"); XCTAssertEqual(judge.fontSize, 22)
        session.tap(at: 105.85); now = 5.9; scene.update(7)
        XCTAssertEqual(judge.text, "很棒！"); XCTAssertEqual(judge.fontSize, 19)
        let missScene = DrummerRhythmScene(size: scene.size)
        missScene.elapsed = { 4.3 }
        missScene.snapshot = { RhythmGameSnapshot(targets: [targets[0]], hits: [], epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        missScene.didMove(to: SKView()); missScene.update(0)
        let miss = try XCTUnwrap(missScene.childNode(withName: "miss.left") as? SKLabelNode)
        XCTAssertEqual(miss.text, "再試試"); XCTAssertEqual(miss.fontSize, 18)
        XCTAssertGreaterThan(miss.alpha, 0)
    }

}
