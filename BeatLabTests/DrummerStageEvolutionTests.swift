import XCTest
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
}
