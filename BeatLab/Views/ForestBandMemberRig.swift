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

struct ForestBandMemberPose: Equatable {
    /// True once this member's bar has been earned via real matcher results.
    var joined: Bool = false
    /// 0...1 fractional beat phase derived from logical audio `now`.
    var beatPhase: CGFloat = 0
    /// 0...1 celebration/entrance intensity right after joining (0 when settled).
    var entrance: CGFloat = 0
    /// True when celebrating (joined entrance or high stage energy / perfect streak).
    var happy: Bool = false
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
                instrumentPivot: CGPoint(x: 0.393, y: 0.426),
                instrumentSwing: 0.45,
                bodyBob: 0.04,
                bodySway: 0.04
            )
        case .pterodactyl:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.50),
                instrumentPivot: CGPoint(x: 0.256, y: 0.588),
                instrumentSwing: 0.28,
                bodyBob: 0.055,
                bodySway: 0.07
            )
        case .ankylosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.14),
                instrumentPivot: CGPoint(x: 0.602, y: 0.467),
                instrumentSwing: 0.30,
                bodyBob: 0.04,
                bodySway: 0.045
            )
        case .brachiosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.12),
                instrumentPivot: CGPoint(x: 0.553, y: 0.447),
                instrumentSwing: 0.22,
                bodyBob: 0.035,
                bodySway: 0.055
            )
        }
    }
}

/// Shared simplified 3-part cutout rig for each Forest Band member (implemented in DRUM-04I5).
final class ForestBandMemberRig: SKNode {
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
        let showHappy = pose.joined && (pose.happy || entrance > 0)
        base?.isHidden = showHappy
        happy?.isHidden = !showHappy
        guard pose.joined, !reduced else {
            bodyGroup?.position = .zero
            bodyGroup?.zRotation = 0
            bodyGroup?.setScale(1)
            instrument?.zRotation = 0
            return
        }
        let layout = ForestBandMemberLayout.layout(for: member)
        let beatPulse = pow(sin(phase * .pi), 2)
        let beatWave = sin(phase * 2 * .pi)
        let pop = sin(entrance * .pi)
        bodyGroup?.position = CGPoint(x: 0, y: canvasSize * layout.bodyBob * beatPulse + canvasSize * 0.08 * pop)
        bodyGroup?.zRotation = layout.bodySway * beatWave
        bodyGroup?.setScale(1 + 0.18 * pop)
        switch member {
        case .triceratops: instrument?.zRotation = -layout.instrumentSwing * beatPulse
        case .pterodactyl: instrument?.zRotation = layout.instrumentSwing * sin(phase * 4 * .pi)
        case .ankylosaurus: instrument?.zRotation = layout.instrumentSwing * beatPulse
        case .brachiosaurus: instrument?.zRotation = layout.instrumentSwing * beatWave
        }
    }
}
