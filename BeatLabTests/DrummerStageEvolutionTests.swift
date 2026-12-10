import XCTest
import SpriteKit
@testable import BeatLab

@MainActor
final class DrummerStageEvolutionTests: XCTestCase {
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
                        XCTAssertGreaterThan(hypot(positions[i].x - positions[j].x, positions[i].y - positions[j].y), 55)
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

}
