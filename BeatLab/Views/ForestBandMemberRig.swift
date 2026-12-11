import SpriteKit
import UIKit

/// DRUM-04I0 shared contract for the 4 simplified Forest Band members.
/// Pure deterministic presentation: pose is a function of logical audio time and
/// real `DrummerConcertProgress` state only (no SKAction, no wall-clock timer).
enum ForestBandMember: Int, CaseIterable {
    case triceratops = 0  // 三角龍 · 木琴手
    case pterodactyl = 1  // 翼龍 · 沙鈴手
    case ankylosaurus = 2 // 甲龍 · 鈴鼓手
    case brachiosaurus = 3 // 長頸龍 · 弦樂手

    var displayName: String { DrummerConcertProgress.friends[rawValue] }
    var instrumentLabel: String {
        switch self {
        case .triceratops: return "木琴"
        case .pterodactyl: return "沙鈴"
        case .ankylosaurus: return "鈴鼓"
        case .brachiosaurus: return "弦樂"
        }
    }

    var accentColor: UIColor {
        switch self {
        case .triceratops: return UIColor(red: 0.30, green: 0.79, blue: 0.82, alpha: 1)
        case .pterodactyl: return UIColor(red: 1.00, green: 0.82, blue: 0.36, alpha: 1)
        case .ankylosaurus: return UIColor(red: 1.00, green: 0.56, blue: 0.37, alpha: 1)
        case .brachiosaurus: return UIColor(red: 0.72, green: 0.63, blue: 1.00, alpha: 1)
        }
    }

    var baseAssetName: String {
        switch self {
        case .triceratops: return "BandTriceratopsBase"
        case .pterodactyl: return "BandPterodactylBase"
        case .ankylosaurus: return "BandAnkylosaurusBase"
        case .brachiosaurus: return "BandBrachiosaurusBase"
        }
    }

    var happyAssetName: String {
        switch self {
        case .triceratops: return "BandTriceratopsHappy"
        case .pterodactyl: return "BandPterodactylHappy"
        case .ankylosaurus: return "BandAnkylosaurusHappy"
        case .brachiosaurus: return "BandBrachiosaurusHappy"
        }
    }

    var instrumentAssetName: String {
        switch self {
        case .triceratops: return "BandTriceratopsInstrument"
        case .pterodactyl: return "BandPterodactylInstrument"
        case .ankylosaurus: return "BandAnkylosaurusInstrument"
        case .brachiosaurus: return "BandBrachiosaurusInstrument"
        }
    }
}

enum ForestBandPart: CaseIterable {
    case base
    case happy
    case instrument

    func assetName(for member: ForestBandMember) -> String {
        switch self {
        case .base: return member.baseAssetName
        case .happy: return member.happyAssetName
        case .instrument: return member.instrumentAssetName
        }
    }
}

enum ForestBandPresentationState: Equatable {
    case waiting, joining, playing, result
}

struct ForestBandMemberPose: Equatable {
    /// True once this member's bar has been earned via real matcher results.
    var joined: Bool = false
    /// 0...1 fractional beat phase derived from logical audio `now`.
    var beatPhase: CGFloat = 0
    /// 0...1 celebration/entrance intensity right after joining (0 when settled).
    var entrance: CGFloat = 0
    /// True when celebrating (joined entrance or high stage energy / perfect streak).
    var happy: Bool = false
    var result: Bool = false
    var presentationState: ForestBandPresentationState {
        if !joined { return .waiting }
        if result { return .result }
        return entrance > 0 ? .joining : .playing
    }
}

struct ForestBandMemberLayout: Equatable {
    /// Body anchor in normalized SpriteKit coordinates (bottom-left 0,0 -> top-right 1,1).
    let bodyAnchor: CGPoint
    /// Instrument/playing-arm pivot in normalized SpriteKit coordinates.
    let instrumentPivot: CGPoint
    /// Peak angular swing (radians) of the instrument/arm on each beat.
    let instrumentSwing: CGFloat
    /// Vertical body bob fraction of canvas size on each beat.
    let bodyBob: CGFloat
    /// Gentle body sway (radians) on each beat.
    let bodySway: CGFloat

    static func layout(for member: ForestBandMember) -> ForestBandMemberLayout {
        switch member {
        case .triceratops:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.14),
                instrumentPivot: CGPoint(x: 0.377, y: 0.415),
                instrumentSwing: 0.50,
                bodyBob: 0.065,
                bodySway: 0.05
            )
        case .pterodactyl:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.50),
                instrumentPivot: CGPoint(x: 0.220, y: 0.601),
                instrumentSwing: 0.36,
                bodyBob: 0.095,
                bodySway: 0.11
            )
        case .ankylosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.14),
                instrumentPivot: CGPoint(x: 0.637, y: 0.471),
                instrumentSwing: 0.38,
                bodyBob: 0.060,
                bodySway: 0.08
            )
        case .brachiosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.12),
                instrumentPivot: CGPoint(x: 0.566, y: 0.434),
                instrumentSwing: 0.30,
                bodyBob: 0.050,
                bodySway: 0.09
            )
        }
    }
}

/// Shared simplified 3-part cutout rig for each Forest Band member (implemented in DRUM-04I5).
final class ForestBandMemberRig: SKNode {
    static let unjoinedTintBlend: CGFloat = 0.22
    static let maxEntranceScale: CGFloat = 1.32
    static let maxVerticalLiftRatio: CGFloat = 0.20
    let member: ForestBandMember

    init(member: ForestBandMember) {
        self.member = member
        super.init()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) not supported") }

    static func bundleTexture(_ member: ForestBandMember, _ part: ForestBandPart) -> SKTexture? {
        UIImage(named: part.assetName(for: member)).map { SKTexture(image: $0) }
    }

    static func make(
        member: ForestBandMember,
        size: CGFloat,
        texture: (ForestBandMember, ForestBandPart) -> SKTexture? = ForestBandMemberRig.bundleTexture
    ) -> ForestBandMemberRig? {
        guard size.isFinite, size > 0 else { return nil }
        var textures: [ForestBandPart: SKTexture] = [:]
        for part in ForestBandPart.allCases {
            guard let value = texture(member, part) else { return nil }
            textures[part] = value
        }
        let rig = ForestBandMemberRig(member: member)
        rig.name = "band.rig.\(member.rawValue)"
        rig.canvasSize = size
        let layout = ForestBandMemberLayout.layout(for: member)
        let canvas = CGSize(width: size, height: size)
        let group = SKNode()
        group.name = "band.rig.group"
        rig.addChild(group)
        rig.bodyGroup = group

        func sprite(_ part: ForestBandPart, name: String, anchor: CGPoint, z: CGFloat) -> SKSpriteNode {
            let node = SKSpriteNode(texture: textures[part], size: canvas)
            node.name = "band.rig." + name
            node.anchorPoint = anchor
            node.position = CGPoint(x: (anchor.x - 0.5) * size, y: (anchor.y - 0.5) * size)
            node.zPosition = z
            group.addChild(node)
            return node
        }
        rig.base = sprite(.base, name: "base", anchor: layout.bodyAnchor, z: 0)
        rig.happy = sprite(.happy, name: "happy", anchor: layout.bodyAnchor, z: 0)
        rig.happy?.isHidden = true
        rig.instrument = sprite(.instrument, name: "instrument", anchor: layout.instrumentPivot, z: 1)
        rig.apply(ForestBandMemberPose(), reduced: false)
        return rig
    }

    private var bodyGroup: SKNode?
    private var base: SKSpriteNode?
    private var happy: SKSpriteNode?
    private var instrument: SKSpriteNode?
    private var canvasSize: CGFloat = 0

    func apply(_ pose: ForestBandMemberPose, reduced: Bool) {
        let phase = pose.beatPhase.isFinite ? pose.beatPhase - floor(pose.beatPhase) : 0
        let entrance = pose.entrance.isFinite ? min(1, max(0, pose.entrance)) : 0
        let showHappy = pose.joined && (pose.happy || entrance > 0 || pose.presentationState == .result)
        base?.isHidden = showHappy
        happy?.isHidden = !showHappy
        let unlitTint = UIColor(red: 0.14, green: 0.18, blue: 0.30, alpha: 1)
        for sprite in [base, happy, instrument] {
            sprite?.color = unlitTint
            sprite?.colorBlendFactor = pose.joined ? 0 : Self.unjoinedTintBlend
        }
        instrument?.isHidden = !pose.joined
        guard !reduced else {
            bodyGroup?.position = .zero
            bodyGroup?.zRotation = 0
            bodyGroup?.setScale(1)
            instrument?.zRotation = 0
            return
        }
        let layout = ForestBandMemberLayout.layout(for: member)
        let beatPulse = pow(sin(phase * .pi), 2)
        let beatWave = sin(phase * 2 * .pi)
        if !pose.joined {
            bodyGroup?.position = CGPoint(x: 0, y: canvasSize * layout.bodyBob * 0.35 * beatPulse)
            bodyGroup?.zRotation = layout.bodySway * 0.45 * beatWave
            bodyGroup?.setScale(1 + 0.015 * beatPulse)
            instrument?.zRotation = 0
            return
        }
        let pop = sin(entrance * .pi)
        bodyGroup?.position = CGPoint(x: 0, y: canvasSize * layout.bodyBob * beatPulse + canvasSize * 0.10 * pop)
        bodyGroup?.zRotation = layout.bodySway * beatWave
        bodyGroup?.setScale(1 + 0.28 * pop + 0.04 * beatPulse)
        switch member {
        case .triceratops: instrument?.zRotation = -layout.instrumentSwing * beatPulse
        case .pterodactyl: instrument?.zRotation = layout.instrumentSwing * sin(phase * 4 * .pi)
        case .ankylosaurus: instrument?.zRotation = layout.instrumentSwing * beatPulse
        case .brachiosaurus: instrument?.zRotation = layout.instrumentSwing * beatWave
        }
    }
}
