import SpriteKit
import UIKit

/// DRUM-03 interface (owned by me; implementation by the rig packet).
/// Part-based dinosaur drummer built from transparent PNG parts in
/// Assets.xcassets. Pure presentation: a pose is a function of its inputs
/// only, so pause, replay and Reduce Motion stay deterministic. It never
/// reads audio, judgement or save state.
enum DrummerRigPart: String, CaseIterable {
    case body = "DrumDinoBody"          // torso, legs, tail; seated; no head or arms
    case head = "DrumDinoHead"          // neutral face
    case headHappy = "DrumDinoHeadHappy" // perfect hit / celebration
    case headOops = "DrumDinoHeadOops"   // missed beat, playful
    case armLeft = "DrumDinoArmLeft"     // arm + stick, shoulder at pivot
    case armRight = "DrumDinoArmRight"
}

struct DrummerRigPose: Equatable {
    enum Mood: Equatable { case neutral, happy, oops }
    /// 0 = rest, 1 = stick on the drum head.
    var leftStrike: CGFloat = 0
    var rightStrike: CGFloat = 0
    /// 0...1 body squash/bob.
    var bounce: CGFloat = 0
    var mood: Mood = .neutral
}

enum DrummerRigLayout {
    static let body = CGPoint(x: 0.50, y: 0.10)
    static let head = CGPoint(x: 0.504, y: 0.497)
    static let armLeft = CGPoint(x: 0.396, y: 0.413)
    static let armRight = CGPoint(x: 0.622, y: 0.413)
    // Tips in the original shared artwork canvas, in SpriteKit coordinates.
    static let leftTip = CGPoint(x: 0.175, y: 0.687)
    static let rightTip = CGPoint(x: 0.847, y: 0.687)
    static let squash: CGFloat = 0.05
}

final class DrummerRig: SKNode {
    /// Returns nil when any required part is missing, so the scene keeps the
    /// legacy mascot and stick shapes (no broken stage without art).
    static func make(height: CGFloat, texture: (DrummerRigPart) -> SKTexture? = DrummerRig.bundleTexture) -> DrummerRig? {
        guard height.isFinite, height > 0 else { return nil }
        var textures: [DrummerRigPart: SKTexture] = [:]
        for part in DrummerRigPart.allCases {
            guard let value = texture(part) else { return nil }
            textures[part] = value
        }
        let rig = DrummerRig()
        rig.name = "drummer.rig"
        let canvas = CGSize(width: height, height: height)
        func sprite(_ part: DrummerRigPart, anchor: CGPoint, z: CGFloat) -> SKSpriteNode {
            let node = SKSpriteNode(texture: textures[part], size: canvas)
            let names: [DrummerRigPart: String] = [.body: "body", .head: "head", .headHappy: "headHappy", .headOops: "headOops", .armLeft: "armLeft", .armRight: "armRight"]
            node.name = "drummer.rig." + names[part]!
            node.anchorPoint = anchor
            // Offset each pivot by its location in the common square canvas;
            // this keeps every unrotated image aligned around the canvas center.
            node.position = CGPoint(x: (anchor.x - 0.5) * height, y: (anchor.y - 0.5) * height)
            node.zPosition = z
            rig.addChild(node)
            return node
        }
        rig.body = sprite(.body, anchor: DrummerRigLayout.body, z: 0)
        rig.heads = [sprite(.head, anchor: DrummerRigLayout.head, z: 1),
                     sprite(.headHappy, anchor: DrummerRigLayout.head, z: 1),
                     sprite(.headOops, anchor: DrummerRigLayout.head, z: 1)]
        rig.left = sprite(.armLeft, anchor: DrummerRigLayout.armLeft, z: 4)
        rig.right = sprite(.armRight, anchor: DrummerRigLayout.armRight, z: 4)
        rig.canvasHeight = height
        rig.leftContact = CGPoint(x: -58 * height / 140, y: -22 * height / 140 - 2.5)
        rig.rightContact = CGPoint(x: 60 * height / 140, y: -22 * height / 140 - 2.5)
        rig.apply(DrummerRigPose(), reduced: false)
        return rig
    }

    static func bundleTexture(_ part: DrummerRigPart) -> SKTexture? {
        UIImage(named: part.rawValue).map { SKTexture(image: $0) }
    }

    private var body: SKSpriteNode?
    private var heads: [SKSpriteNode] = []
    private var left: SKSpriteNode?
    private var right: SKSpriteNode?
    private var canvasHeight: CGFloat = 0
    // Targets are in rig coordinates and match the front kit head centers.
    var leftContact: CGPoint = .zero
    var rightContact: CGPoint = .zero

    func stickTip(leftHand: Bool) -> CGPoint {
        guard let arm = leftHand ? left : right else { return .zero }
        let pivot = leftHand ? DrummerRigLayout.armLeft : DrummerRigLayout.armRight
        let tip = leftHand ? DrummerRigLayout.leftTip : DrummerRigLayout.rightTip
        return convert(CGPoint(x: (tip.x - pivot.x) * canvasHeight,
                               y: (tip.y - pivot.y) * canvasHeight), from: arm)
    }

    func apply(_ pose: DrummerRigPose, reduced: Bool) {
        func clamp(_ value: CGFloat) -> CGFloat { value.isFinite ? min(1, max(0, value)) : 0 }
        let bounce = reduced ? 0 : clamp(pose.bounce)
        let bodyScale = 1 - DrummerRigLayout.squash * bounce
        body?.yScale = bodyScale
        // Squash the head around the body anchor so the neck stays joined.
        let neckDip = (DrummerRigLayout.head.y - DrummerRigLayout.body.y) * canvasHeight * (1 - bodyScale)
        let headY = (DrummerRigLayout.head.y - 0.5) * canvasHeight - neckDip
        // Shoulders ride the same squash so the arms stay attached as well.
        for (arm, pivot) in [(left, DrummerRigLayout.armLeft), (right, DrummerRigLayout.armRight)] {
            arm?.position.y = (pivot.y - 0.5) * canvasHeight - (pivot.y - DrummerRigLayout.body.y) * canvasHeight * (1 - bodyScale)
        }
        func aim(_ arm: SKSpriteNode?, pivot: CGPoint, tip: CGPoint, target: CGPoint, amount: CGFloat) {
            guard let arm else { return }
            let rest = CGPoint(x: (tip.x - pivot.x) * canvasHeight, y: (tip.y - pivot.y) * canvasHeight)
            let desired = CGPoint(x: target.x - arm.position.x, y: target.y - arm.position.y)
            let angle = atan2(desired.y, desired.x) - atan2(rest.y, rest.x)
            let shortest = atan2(sin(angle), cos(angle))
            let length = hypot(desired.x, desired.y) / hypot(rest.x, rest.y)
            arm.zRotation = shortest * amount
            arm.setScale(1 + (length - 1) * amount)
        }
        aim(left, pivot: DrummerRigLayout.armLeft, tip: DrummerRigLayout.leftTip,
            target: leftContact, amount: reduced ? 0 : clamp(pose.leftStrike))
        aim(right, pivot: DrummerRigLayout.armRight, tip: DrummerRigLayout.rightTip,
            target: rightContact, amount: reduced ? 0 : clamp(pose.rightStrike))
        for head in heads {
            head.position.y = headY
            head.yScale = bodyScale
        }
        let selected: Int = pose.mood == .happy ? 1 : (pose.mood == .oops ? 2 : 0)
        for (index, head) in heads.enumerated() { head.isHidden = index != selected }
    }
}
