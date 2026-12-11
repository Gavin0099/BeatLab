import CoreGraphics
import BeatLabCore

/// Shared SpriteKit (bottom-up) and SwiftUI stage geometry.
struct DrummerStageLayout: Equatable, Sendable {
    let size: CGSize
    let showActor: Bool
    let hitY: CGFloat = 66
    let drumBottomY: CGFloat = 12
    let drumHeight: CGFloat = 56
    var drumTouchHeight: CGFloat { min(max(hitY + 50, 108), max(108, size.height * 0.28)) }
    var leftLaneX: CGFloat { size.width * 0.25 }
    var rightLaneX: CGFloat { size.width * 0.75 }
    var laneWidth: CGFloat { min(114, size.width * 0.36) }
    var rigHeight: CGFloat {
        let expandedHeight = min(254, max(154, min(size.width * 0.62, size.height * 0.37)))
        let expansion = min(1, max(0, (size.height - 440) / 20))
        return 144 + (expandedHeight - 144) * expansion
    }
    var heroHeight: CGFloat { rigHeight * 0.86 }
    func kitContact(leftHand: Bool) -> CGPoint {
        let scale = heroHeight / 140
        return CGPoint(x: heroCenter.x + (leftHand ? -58 : 60) * scale,
                       y: heroCenter.y - 22 * scale - 2.5)
    }
    var heroCenter: CGPoint { CGPoint(x: size.width / 2, y: size.height - rigHeight * 0.54) }
    var bandSize: CGFloat { showActor ? min(106, max(72, rigHeight * 0.45)) : 38 }
    var topY: CGFloat {
        // Leave room for both compact band rows and their entrance motion.
        max(hitY + 110, size.height - (showActor ? rigHeight + 18 : 78))
    }
    var laneTopY: CGFloat { topY + 20 }
    var stageFloorY: CGFloat { topY + 24 }
    var stageDeckHeight: CGFloat { max(22, rigHeight * 0.24) }
    var bandPositions: [CGPoint] {
        let maxBandTopReach = bandSize * (0.5 * ForestBandMemberRig.maxEntranceScale + ForestBandMemberRig.maxVerticalLiftRatio) + 7
        guard showActor else {
            let backY = size.height - maxBandTopReach
            let frontY = backY - 8
            return [CGPoint(x: size.width * 0.10, y: frontY),
                    CGPoint(x: size.width * 0.25, y: backY),
                    CGPoint(x: size.width * 0.90, y: frontY),
                    CGPoint(x: size.width * 0.75, y: backY)]
        }
        let maxBandHalfWidth = bandSize * 0.5 * ForestBandMemberRig.maxEntranceScale + 2
        let backY = min(size.height - maxBandTopReach, max(stageFloorY + bandSize * 0.44, heroCenter.y + rigHeight * 0.18))
        let frontY = max(stageFloorY + bandSize * 0.34, min(backY - 40, heroCenter.y - rigHeight * 0.16))
        return [CGPoint(x: max(maxBandHalfWidth, size.width * 0.13), y: frontY),
                CGPoint(x: max(maxBandHalfWidth + 12, size.width * 0.255), y: backY),
                CGPoint(x: min(size.width - maxBandHalfWidth, size.width * 0.87), y: frontY),
                CGPoint(x: min(size.width - maxBandHalfWidth - 12, size.width * 0.745), y: backY)]
    }
    var highwayTopLeftX: CGFloat { size.width * 0.25 }
    var highwayTopRightX: CGFloat { size.width * 0.75 }
    var highwayBottomLeftX: CGFloat { size.width * 0.06 }
    var highwayBottomRightX: CGFloat { size.width * 0.94 }
    var feedbackBridgeY: CGFloat { max(hitY + 64, topY - 10) }
    func perspectiveCenterX(for stroke: Stroke, progress: CGFloat) -> CGFloat {
        let p = min(1, max(0, progress))
        let top = size.width * (stroke == .left ? 0.375 : 0.625)
        let bottom = laneX(for: stroke)
        return top + (bottom - top) * p
    }
    func perspectiveNoteScale(progress: CGFloat) -> CGFloat { 0.64 + 0.42 * min(1, max(0, progress)) }
    func perspectiveProgress(for distance: CGFloat) -> CGFloat { min(1, max(0, 1 - distance)) }
    func peekingBandPosition(for index: Int) -> CGPoint { peekingBandPositions[index] }
    var peekingBandPositions: [CGPoint] {
        let peekHalfWidth = bandSize * 0.44 + 2
        return bandPositions.enumerated().map { index, point in
            let outward: CGFloat = (index == 0 || index == 2) ? 10 : 6
            let x = min(size.width - peekHalfWidth, max(peekHalfWidth, point.x + (index < 2 ? -outward : outward)))
            return CGPoint(x: x, y: point.y)
        }
    }
    var demoBannerY: CGFloat { min(size.height * 0.64, topY - 18) }
    var stagePromptY: CGFloat { stageFloorY - 16 }
    var comboY: CGFloat { hitY + (topY - hitY) * 0.55 }
    var judgeLeftCenter: CGPoint { CGPoint(x: leftLaneX, y: hitY + 46) }
    var judgeRightCenter: CGPoint { CGPoint(x: rightLaneX, y: hitY + 46) }
    var outerJudgeY: CGFloat { hitY + 52 }
    var centerChannelX: CGFloat { size.width * 0.50 }
    func laneX(for stroke: Stroke) -> CGFloat { stroke == .left ? leftLaneX : rightLaneX }
    var visualDrumBoundsLeft: CGRect { drumBounds(x: leftLaneX) }
    var visualDrumBoundsRight: CGRect { drumBounds(x: rightLaneX) }
    private func drumBounds(x: CGFloat) -> CGRect {
        // Enclose the textured shell and head at rest.
        let shellBottom = drumBottomY + (drumHeight - 74) / 2
        let headTop = hitY + 32
        return CGRect(x: x - 59, y: shellBottom, width: 118, height: headTop - shellBottom)
    }
    var touchZoneLeft: CGRect { CGRect(x: 0, y: 0, width: size.width / 2, height: drumTouchHeight) }
    var touchZoneRight: CGRect { CGRect(x: size.width / 2, y: 0, width: size.width / 2, height: drumTouchHeight) }
}
