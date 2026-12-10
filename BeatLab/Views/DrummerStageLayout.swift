import CoreGraphics
import BeatLabCore

/// Shared SpriteKit (bottom-up) and SwiftUI stage geometry.
struct DrummerStageLayout: Equatable, Sendable {
    let size: CGSize
    let showActor: Bool
    let hitY: CGFloat = 66
    let drumBottomY: CGFloat = 14
    let drumHeight: CGFloat = 52
    var drumTouchHeight: CGFloat { min(max(hitY + 44, 96), max(96, size.height * 0.28)) }
    var leftLaneX: CGFloat { size.width * 0.25 }
    var rightLaneX: CGFloat { size.width * 0.75 }
    var laneWidth: CGFloat { min(114, size.width * 0.36) }
    var rigHeight: CGFloat { min(176, max(144, min(size.width * 0.48, size.height * 0.34))) }
    var heroHeight: CGFloat { rigHeight * 0.85 }
    var heroCenter: CGPoint { CGPoint(x: size.width / 2, y: size.height - rigHeight * 0.54) }
    var bandSize: CGFloat { showActor ? min(98, max(76, rigHeight * 0.56)) : 38 }
    var topY: CGFloat { max(hitY + 110, size.height - (showActor ? rigHeight + 18 : 46)) }
    var laneTopY: CGFloat { topY + 20 }
    var stageFloorY: CGFloat { topY + 24 }
    var stageDeckHeight: CGFloat { max(22, rigHeight * 0.24) }
    var bandPositions: [CGPoint] {
        guard showActor else {
            return [0.10, 0.20, 0.80, 0.90].map { CGPoint(x: size.width * $0, y: size.height - 22) }
        }
        let frontY = max(stageFloorY + bandSize * 0.36, heroCenter.y - rigHeight * 0.12)
        let backY = min(size.height - 38, heroCenter.y + rigHeight * 0.29)
        return [CGPoint(x: max(38, size.width * 0.115), y: frontY),
                CGPoint(x: max(60, size.width * 0.255), y: backY),
                CGPoint(x: min(size.width - 38, size.width * 0.885), y: frontY),
                CGPoint(x: min(size.width - 60, size.width * 0.745), y: backY)]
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
        CGRect(x: x - 48, y: drumBottomY, width: 96, height: hitY + 24 - drumBottomY)
    }
    var touchZoneLeft: CGRect { CGRect(x: 0, y: 0, width: size.width / 2, height: drumTouchHeight) }
    var touchZoneRight: CGRect { CGRect(x: size.width / 2, y: 0, width: size.width / 2, height: drumTouchHeight) }
}
