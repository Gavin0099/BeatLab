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
                instrumentPivot: CGPoint(x: 0.50, y: 0.42),
                instrumentSwing: 0.24,
                bodyBob: 0.04,
                bodySway: 0.04
            )
        case .pterodactyl:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.50),
                instrumentPivot: CGPoint(x: 0.50, y: 0.48),
                instrumentSwing: 0.30,
                bodyBob: 0.055,
                bodySway: 0.07
            )
        case .ankylosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.14),
                instrumentPivot: CGPoint(x: 0.50, y: 0.44),
                instrumentSwing: 0.26,
                bodyBob: 0.04,
                bodySway: 0.045
            )
        case .brachiosaurus:
            return ForestBandMemberLayout(
                bodyAnchor: CGPoint(x: 0.50, y: 0.12),
                instrumentPivot: CGPoint(x: 0.50, y: 0.42),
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
        for part in ForestBandPart.allCases {
            guard texture(member, part) != nil else { return nil }
        }
        return nil
    }

    func apply(_ pose: ForestBandMemberPose, reduced: Bool) {}
}
