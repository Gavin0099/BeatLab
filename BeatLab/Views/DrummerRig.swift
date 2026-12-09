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

final class DrummerRig: SKNode {
    /// Returns nil when any required part is missing, so the scene keeps the
    /// legacy mascot and stick shapes (no broken stage without art).
    static func make(height: CGFloat, texture: (DrummerRigPart) -> SKTexture? = DrummerRig.bundleTexture) -> DrummerRig? {
        nil
    }

    static func bundleTexture(_ part: DrummerRigPart) -> SKTexture? {
        UIImage(named: part.rawValue).map { SKTexture(image: $0) }
    }

    func apply(_ pose: DrummerRigPose, reduced: Bool) {}
}
