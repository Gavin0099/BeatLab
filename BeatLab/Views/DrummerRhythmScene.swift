import SpriteKit
import BeatLabCore
import UIKit

/// Read-only musical stage. Every pose is sampled from the existing logical
/// audio position; no SKAction, timer, collision or node creates a hit or sound.
///
/// DRUM-01 stage pass: a night concert stage with hand-coloured lanes, drum-head
/// notes, approach rings, spark bursts, judgement pops, a combo counter and a
/// centred drummer. All effects are pure functions of (now, actual hits), so a
/// paused session freezes every effect exactly like the drummer's pose.
final class DrummerRhythmScene: SKScene {
    var snapshot: (() -> RhythmGameSnapshot?)?
    var elapsed: (() -> Double)?
    var pressedStroke: (() -> Stroke?)?
    var demo: (() -> DrummerDemoTiming?)?
    var demoTime: (() -> Double)?
    var isDemo: (() -> Bool)?
    var pressSerial: (() -> Int)?
    /// Real earned member bitmask and energy.
    var concertState: (() -> (joinedMask: UInt8, energy: Double))?
    /// Count-based fallback for older callers.
    var concert: (() -> (joined: Int, energy: Double))?
    private var lastPress = 0
    private var pressTime = -Double.infinity
    private var previousJoinedMask: UInt8 = 0
    private var lastJoinedMemberIndex: Int?
    private var joinedTime = -Double.infinity
    private var friends: [SKNode] = []
    private var bandRigs: [ForestBandMemberRig?] = []
    private var friendJoinTimes: [Double] = Array(repeating: -.infinity, count: 4)
    private var stars: [SKShapeNode] = []
    private var beams: [SKShapeNode] = []
    private var demoNotes: [SKShapeNode] = []
    private var demoBanner: SKLabelNode?
    private var demoDots: [SKShapeNode] = []
    private var friendLabel: SKLabelNode?
    var rigTexture: (DrummerRigPart) -> SKTexture? = DrummerRig.bundleTexture
    var bandRigTexture: (ForestBandMember, ForestBandPart) -> SKTexture? = ForestBandMemberRig.bundleTexture
    private var rig: DrummerRig?
    var reduced = false
    var showActor = true
    private(set) var rebuildCount = 0
    private var lastEpoch: Double?
    private var lastVisualTime: Double?
    private var wasDemo = false
    private var builtSize = CGSize.zero
    private var builtActor = true
    private var targetIDs: [Int] = []
    private var notes: [Int: SKShapeNode] = [:]
    private var drumHeads: [SKShapeNode] = []
    private var kitHeads: [SKShapeNode] = []
    private var halos: [SKShapeNode] = []
    private var approach: [SKShapeNode] = []
    private var sticks: [SKNode] = []
    private var music: [SKLabelNode] = []
    private var sparks: [[SKShapeNode]] = []
    private var judges: [SKLabelNode] = []
    private var misses: [SKLabelNode] = []
    private var comboNumber: SKLabelNode?
    private var comboCaption: SKLabelNode?
    private var actor: SKSpriteNode?
    private var grids: [SKShapeNode] = []
    private let stage = SKCameraNode()

    // Stage palette: always a night stage so effects read clearly in light and dark mode.
    private let skyTop = UIColor(red: 0.12, green: 0.11, blue: 0.24, alpha: 1)
    private let skyBottom = UIColor(red: 0.27, green: 0.17, blue: 0.33, alpha: 1)
    private let leftColor = UIColor(red: 0.20, green: 0.78, blue: 0.80, alpha: 1)
    private let rightColor = UIColor(red: 1.00, green: 0.55, blue: 0.26, alpha: 1)
    private let gold = UIColor(red: 1.00, green: 0.84, blue: 0.30, alpha: 1)
    private let skin = UIColor(red: 0.99, green: 0.95, blue: 0.84, alpha: 1)
    private let white = UIColor.white
    private let shadowInk = UIColor(red: 0.08, green: 0.07, blue: 0.14, alpha: 1)

    static let unjoinedFriendAlpha: CGFloat = 0.58
    private var hitY: CGFloat { 66 }
    private var rigHeight: CGFloat { min(176, max(144, min(size.width * 0.48, size.height * 0.34))) }
    private var heroHeight: CGFloat { rigHeight * 0.85 }
    private var bandSize: CGFloat { showActor ? min(98, max(76, rigHeight * 0.56)) : 38 }
    private var topY: CGFloat { max(hitY + 110, size.height - (showActor ? rigHeight + 18 : 46)) }
    private var stageFloorY: CGFloat { topY + 24 }
    private func friendHomePosition(for index: Int) -> CGPoint {
        if !showActor {
            return CGPoint(x: size.width * [CGFloat(0.10), 0.20, 0.80, 0.90][index], y: size.height - 22)
        }
        let heroCenterY = size.height - rigHeight * 0.54
        switch index {
        case 0: return CGPoint(x: max(38, size.width * 0.115), y: max(stageFloorY + bandSize * 0.36, heroCenterY - rigHeight * 0.12))
        case 1: return CGPoint(x: max(60, size.width * 0.255), y: min(size.height - 38, heroCenterY + rigHeight * 0.29))
        case 2: return CGPoint(x: min(size.width - 38, size.width * 0.885), y: max(stageFloorY + bandSize * 0.36, heroCenterY - rigHeight * 0.12))
        default: return CGPoint(x: min(size.width - 60, size.width * 0.745), y: min(size.height - 38, heroCenterY + rigHeight * 0.29))
        }
    }

    private func laneX(_ hand: Stroke) -> CGFloat { size.width * (hand == .left ? 0.25 : 0.75) }
    private func laneColor(_ hand: Stroke) -> UIColor { hand == .left ? leftColor : rightColor }
    private func laneIndex(_ hand: Stroke) -> Int { hand == .left ? 0 : 1 }

    override func didMove(to view: SKView) { backgroundColor = skyTop; rebuild() }

    @discardableResult private func shape(_ path: CGPath, fill: UIColor, stroke: UIColor = .clear, width: CGFloat = 0, name: String? = nil, z: CGFloat = 0, parent: SKNode? = nil) -> SKShapeNode {
        let node = SKShapeNode(path: path); node.fillColor = fill; node.strokeColor = stroke; node.lineWidth = width; node.name = name; node.zPosition = z
        (parent ?? self).addChild(node); return node
    }
    @discardableResult private func label(_ text: String, x: CGFloat, y: CGFloat, font: CGFloat, color: UIColor, z: CGFloat = 8, name: String? = nil) -> SKLabelNode {
        let node = SKLabelNode(text: text); node.fontName = "AvenirNext-Heavy"; node.fontSize = font; node.fontColor = color
        node.position = CGPoint(x: x, y: y); node.verticalAlignmentMode = .center; node.zPosition = z; node.name = name; addChild(node); return node
    }
    private func gradientTexture(height: CGFloat) -> SKTexture {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 4, height: max(height, 1)))
        let image = renderer.image { context in
            let colors = [skyTop.cgColor, skyBottom.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: max(height, 1)), options: [])
            }
        }
        return SKTexture(image: image)
    }

    private func rebuild() {
        guard size.width > 0, size.height > 0 else { return }
        guard rebuildCount == 0 || abs(builtSize.width - size.width) > 0.5 || abs(builtSize.height - size.height) > 0.5 || builtActor != showActor else { return }
        let preservedMask = rebuildCount > 0 ? (concertState?().joinedMask ?? previousJoinedMask) : 0
        rebuildCount += 1
        removeAllChildren(); notes = [:]; targetIDs = []; drumHeads = []; kitHeads = []; halos = []; approach = []; sticks = []
        music = []; sparks = []; judges = []; misses = []; grids = []; actor = nil; rig = nil; comboNumber = nil; comboCaption = nil
        friends = []; bandRigs = []; friendJoinTimes = Array(repeating: -.infinity, count: 4)
        stars = []; beams = []; demoNotes = []; demoDots = []
        previousJoinedMask = preservedMask; lastJoinedMemberIndex = nil; joinedTime = -.infinity
        builtSize = size; builtActor = showActor
        stage.position = CGPoint(x: size.width / 2, y: size.height / 2); addChild(stage); camera = stage

        // Night stage: gradient sky, a few fixed stars, two spotlights and a warm floor.
        let sky = SKSpriteNode(texture: gradientTexture(height: size.height), size: size)
        sky.position = CGPoint(x: size.width / 2, y: size.height / 2); sky.zPosition = -10; addChild(sky)
        let starSpots: [(CGFloat, CGFloat)] = [(0.08, 0.93), (0.18, 0.80), (0.46, 0.96), (0.62, 0.86), (0.90, 0.92), (0.84, 0.74), (0.05, 0.66), (0.95, 0.58)]
        for (x, y) in starSpots {
            let star = shape(CGPath(ellipseIn: CGRect(x: size.width * x - 1.5, y: size.height * y - 1.5, width: 3, height: 3), transform: nil), fill: white, name: "concert.star.\(stars.count)", z: -9)
            stars.append(star)
        }
        for side in [CGFloat(0), 1] {
            let beam = CGMutablePath()
            let source = CGPoint(x: side == 0 ? -10 : size.width + 10, y: size.height + 10)
            beam.move(to: source)
            beam.addLine(to: CGPoint(x: size.width * (side == 0 ? 0.14 : 0.48), y: stageFloorY))
            beam.addLine(to: CGPoint(x: size.width * (side == 0 ? 0.52 : 0.86), y: stageFloorY))
            beam.closeSubpath()
            beams.append(shape(beam, fill: gold, name: "concert.beam.\(beams.count)", z: -8))
        }
        shape(CGPath(rect: CGRect(x: 0, y: 0, width: size.width, height: hitY + 6), transform: nil), fill: shadowInk.withAlphaComponent(0.55), z: -7)
        shape(CGPath(rect: CGRect(x: 0, y: hitY + 5, width: size.width, height: 2), transform: nil), fill: gold.withAlphaComponent(0.35), z: -6)

        if showActor {
            shape(CGPath(rect: CGRect(x: 0, y: stageFloorY, width: size.width, height: max(22, rigHeight * 0.24)), transform: nil),
                  fill: UIColor(red: 0.16, green: 0.13, blue: 0.27, alpha: 0.78), name: "concert.stageFloor", z: -7.2)
            shape(CGPath(rect: CGRect(x: 10, y: stageFloorY, width: max(0, size.width - 20), height: 2), transform: nil),
                  fill: gold.withAlphaComponent(0.45), name: "concert.stageHorizon", z: -5.8)
        }
        let dimmer = SKSpriteNode(color: .black, size: size); dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dimmer.zPosition = -8.5; dimmer.name = "concert.dimmer"; addChild(dimmer)
        let glowHeight = max(0, min(rigHeight * 0.72, (size.height - stageFloorY) * 0.92))
        let glow = SKShapeNode(ellipseOf: CGSize(width: size.width * 0.90, height: glowHeight))
        glow.name = "concert.fullBandGlow"; glow.position = CGPoint(x: size.width / 2, y: stageFloorY + glowHeight / 2)
        glow.fillColor = gold.withAlphaComponent(0.45); glow.strokeColor = .clear; glow.zPosition = -6.5; glow.alpha = 0; addChild(glow)
        for member in ForestBandMember.allCases {
            let index = member.rawValue
            let friend = SKNode(); friend.name = "friend.\(index)"
            friend.position = friendHomePosition(for: index)
            friend.zPosition = (member == .pterodactyl || member == .brachiosaurus) ? 0.45 : 0.85
            let color = member.accentColor
            let pad = SKShapeNode(ellipseOf: CGSize(width: bandSize * 0.68, height: bandSize * 0.18))
            pad.name = "friend.pad"; pad.position.y = -bandSize * 0.38; pad.fillColor = color.withAlphaComponent(0.18)
            pad.strokeColor = color.withAlphaComponent(0.40); pad.zPosition = -1.2; friend.addChild(pad)
            let cone = CGMutablePath(); cone.move(to: CGPoint(x: 0, y: bandSize * 0.95))
            let beamBottomY = max(-bandSize * 0.40, stageFloorY - friend.position.y)
            cone.addLine(to: CGPoint(x: -bandSize * 0.42, y: beamBottomY))
            cone.addLine(to: CGPoint(x: bandSize * 0.42, y: beamBottomY)); cone.closeSubpath()
            let beam = shape(cone, fill: color.withAlphaComponent(0.22), name: "friend.beam", z: -1.5, parent: friend)
            beam.isHidden = true
            let halo = SKShapeNode(circleOfRadius: bandSize * 0.46); halo.name = "friend.halo"
            halo.fillColor = color.withAlphaComponent(0.20); halo.strokeColor = color.withAlphaComponent(0.75)
            halo.lineWidth = 2; halo.zPosition = -1; halo.isHidden = true; friend.addChild(halo)
            let note = SKLabelNode(text: index.isMultiple(of: 2) ? "♪" : "♫")
            note.name = "friend.note"; note.fontName = "AvenirNext-Heavy"; note.fontSize = showActor ? 16 : 10
            note.fontColor = color; note.zPosition = 2; note.alpha = 0; friend.addChild(note)
            for k in 0..<6 {
                let burst = SKShapeNode(circleOfRadius: 4.5)
                burst.name = "friend.burst.\(k)"; burst.fillColor = index.isMultiple(of: 2) ? gold : color
                burst.strokeColor = .clear; burst.zPosition = 2.2; burst.alpha = 0; friend.addChild(burst)
            }
            if let bandRig = ForestBandMemberRig.make(member: member, size: bandSize, texture: bandRigTexture) {
                friend.addChild(bandRig); bandRigs.append(bandRig)
            } else {
            let silhouette = SKNode(); silhouette.setScale(bandSize * 0.6 / 48); friend.addChild(silhouette)
            let body = SKShapeNode(ellipseOf: CGSize(width: 27, height: 28)); body.fillColor = color; body.strokeColor = skin; body.lineWidth = 1.5; silhouette.addChild(body)
            let neck = SKShapeNode(ellipseOf: CGSize(width: 14, height: 23)); neck.position = CGPoint(x: 5, y: 12); neck.fillColor = color; neck.strokeColor = skin; neck.lineWidth = 1; silhouette.addChild(neck)
            let head = SKShapeNode(ellipseOf: CGSize(width: 22, height: 18)); head.position = CGPoint(x: 5, y: 20); head.fillColor = color; head.strokeColor = skin; head.lineWidth = 1.5; silhouette.addChild(head)
            let crest = CGMutablePath(); crest.move(to: CGPoint(x: -5, y: 24)); crest.addLine(to: CGPoint(x: -3, y: 34)); crest.addLine(to: CGPoint(x: 3, y: 28)); crest.addLine(to: CGPoint(x: 8, y: 34)); crest.addLine(to: CGPoint(x: 11, y: 26)); crest.closeSubpath()
            shape(crest, fill: color, stroke: skin, width: 1, z: -0.5, parent: silhouette)
            let eye = SKShapeNode(circleOfRadius: 3); eye.fillColor = white; eye.strokeColor = .clear; eye.position = CGPoint(x: 9, y: 21); silhouette.addChild(eye)
            let pupil = SKShapeNode(circleOfRadius: 1.5); pupil.fillColor = shadowInk; pupil.strokeColor = .clear; pupil.position = CGPoint(x: 0.5, y: 0); eye.addChild(pupil)
            bandRigs.append(nil)
            }
            addChild(friend); friends.append(friend)
        }
        let bannerY = min(size.height * 0.64, topY - 18)
        friendLabel = label("", x: size.width / 2, y: bannerY - 42, font: 20, color: gold, name: "friend.joined")
        demoBanner = label("", x: size.width / 2, y: bannerY, font: 27, color: white, name: "demo.banner")
        for index in 0..<4 {
            let dot = shape(CGPath(ellipseIn: CGRect(x: -5, y: -5, width: 10, height: 10), transform: nil), fill: white, name: "demo.dot.\(index)", z: 8)
            dot.position = CGPoint(x: size.width / 2 + CGFloat(index * 22 - 33), y: bannerY - 27); demoDots.append(dot)
        }
        let laneWidth = min(114, size.width * 0.36)
        for hand in [Stroke.left, .right] {
            let x = laneX(hand), color = laneColor(hand)
            shape(CGPath(roundedRect: CGRect(x: x - laneWidth / 2, y: hitY, width: laneWidth, height: topY - hitY + 20), cornerWidth: 18, cornerHeight: 18, transform: nil),
                  fill: color.withAlphaComponent(0.10), stroke: color.withAlphaComponent(0.45), width: 2, z: -2)
            let rail = CGMutablePath(); rail.move(to: CGPoint(x: x, y: hitY)); rail.addLine(to: CGPoint(x: x, y: topY + 16))
            shape(rail, fill: .clear, stroke: white.withAlphaComponent(0.10), width: 1, z: -1)

            // Approach ring tightens onto the drum head as the next note arrives.
            let ring = shape(CGPath(ellipseIn: CGRect(x: -50, y: -27, width: 100, height: 54), transform: nil), fill: .clear, stroke: white, width: 3,
                             name: hand == .left ? "approach.left" : "approach.right", z: 4)
            ring.position = CGPoint(x: x, y: hitY); ring.alpha = 0; approach.append(ring)

            let halo = shape(CGPath(ellipseIn: CGRect(x: -57, y: -31, width: 114, height: 62), transform: nil), fill: .clear, stroke: color.withAlphaComponent(0.8), width: 3,
                             name: hand == .left ? "strike.left" : "strike.right", z: 1)
            halo.position = CGPoint(x: x, y: hitY); halos.append(halo)

            // Drum shell with a rim stripe, a cream head and the hand marker.
            let base = shape(CGPath(roundedRect: CGRect(x: x - 48, y: 14, width: 96, height: 52), cornerWidth: 12, cornerHeight: 12, transform: nil),
                             fill: color, stroke: shadowInk.withAlphaComponent(0.5), width: 2, z: 1)
            base.name = hand == .left ? "drum.left" : "drum.right"
            for stripe in 0..<3 {
                let lx = x - 30 + CGFloat(stripe) * 30
                let line = CGMutablePath(); line.move(to: CGPoint(x: lx, y: 18)); line.addLine(to: CGPoint(x: lx, y: 58))
                shape(line, fill: .clear, stroke: white.withAlphaComponent(0.35), width: 2, z: 1.5)
            }
            let head = shape(CGPath(ellipseIn: CGRect(x: -48, y: -24, width: 96, height: 48), transform: nil), fill: skin, stroke: color, width: 4, z: 2)
            head.position = CGPoint(x: x, y: hitY); drumHeads.append(head)
            shape(CGPath(ellipseIn: CGRect(x: x - 34, y: hitY - 15, width: 68, height: 30), transform: nil), fill: .clear, stroke: color.withAlphaComponent(0.35), width: 1.5, z: 3)
            label(hand == .left ? "左" : "右", x: x, y: 32, font: 22, color: white, z: 3)

            var pool: [SKShapeNode] = []
            for index in 0..<8 {
                let spark = shape(CGPath(ellipseIn: CGRect(x: -4, y: -4, width: 8, height: 8), transform: nil), fill: gold,
                                  name: "spark.\(hand == .left ? "left" : "right").\(index)", z: 9)
                spark.alpha = 0; pool.append(spark)
            }
            sparks.append(pool)
            let judge = label("", x: x, y: hitY + 46, font: 24, color: gold, z: 10, name: hand == .left ? "judge.left" : "judge.right")
            let outline = SKLabelNode(); outline.name = "judgeShadow"; outline.fontName = "AvenirNext-Heavy"; outline.fontSize = 24
            outline.fontColor = shadowInk.withAlphaComponent(0.75); outline.verticalAlignmentMode = .center
            outline.position = CGPoint(x: 1.5, y: -2); outline.zPosition = -0.5; judge.addChild(outline)
            judge.alpha = 0; judges.append(judge)
            let miss = label("漏了", x: x, y: hitY + 40, font: 18, color: white.withAlphaComponent(0.8), z: 10, name: hand == .left ? "miss.left" : "miss.right")
            miss.alpha = 0; misses.append(miss)
        }
        for _ in 0..<10 { let grid = SKShapeNode(); grid.strokeColor = white.withAlphaComponent(0.10); grid.lineWidth = 1; grid.zPosition = -1; addChild(grid); grids.append(grid) }

        let comboY = hitY + (topY - hitY) * 0.55
        comboNumber = label("", x: size.width / 2, y: comboY, font: 40, color: gold, z: 7, name: "comboNumber")
        comboCaption = label("連擊", x: size.width / 2, y: comboY - 30, font: 15, color: white.withAlphaComponent(0.85), z: 7, name: "comboCaption")
        comboNumber?.alpha = 0; comboCaption?.alpha = 0

        if showActor { buildActor() }
        else { label("恐龍鼓手", x: size.width / 2, y: size.height - 22, font: 18, color: white) }
    }

    private func buildActor() {
        let center = CGPoint(x: size.width / 2, y: size.height - rigHeight * 0.54)
        let scale = heroHeight / 140
        // Spotlight pool on the stage floor behind the drummer.
        let pool = shape(CGPath(ellipseIn: CGRect(x: center.x - 80, y: center.y - 58, width: 160, height: 28), transform: nil), fill: gold.withAlphaComponent(0.22), z: 0)
        pool.name = "performerStage"
        pool.strokeColor = gold.withAlphaComponent(0.65); pool.lineWidth = 2
        if let newRig = DrummerRig.make(height: heroHeight, texture: rigTexture) {
            let wrapper = SKNode(); wrapper.name = "drummer"; wrapper.position = center; wrapper.zPosition = 1
            wrapper.addChild(newRig); addChild(wrapper); rig = newRig
        } else {
            let dino = SKSpriteNode(imageNamed: "HomeDinosaur"); dino.name = "drummer"; dino.size = CGSize(width: 100, height: 100)
            dino.position = center; dino.zPosition = 1; addChild(dino); actor = dino
        }
        // Front kit masks the running legs of the reused mascot; sticks are articulated props.
        for index in 0..<2 {
            let hand: Stroke = index == 0 ? .left : .right
            let x = center.x + (rig != nil ? (index == 0 ? -58 : 60) * scale : (index == 0 ? -24 : 28))
            let shellRect = rig != nil ? CGRect(x: x - 26 * scale, y: center.y - 56 * scale, width: 52 * scale, height: 34 * scale) : CGRect(x: x - 24, y: center.y - 54, width: 48, height: 34)
            let headRect = rig != nil ? CGRect(x: x - 27 * scale, y: center.y - 31 * scale, width: 54 * scale, height: 18 * scale) : CGRect(x: x - 25, y: center.y - 28, width: 50, height: 17)
            let side = index == 0 ? "left" : "right"
            shape(CGPath(roundedRect: shellRect, cornerWidth: 8, cornerHeight: 8, transform: nil),
                  fill: laneColor(hand), stroke: shadowInk.withAlphaComponent(0.5), width: 1.5, name: "kit.shell.\(side)", z: 3)
            kitHeads.append(shape(CGPath(ellipseIn: headRect, transform: nil), fill: skin, stroke: laneColor(hand), width: 2, name: "kit.head.\(side)", z: 4))
            let pivot = SKNode(); pivot.name = index == 0 ? "stick.left" : "stick.right"
            pivot.position = CGPoint(x: x + (index == 0 ? 4 : -4), y: center.y - 10); pivot.zPosition = 5
            let shaft = SKShapeNode(rect: CGRect(x: -2.5, y: 0, width: 5, height: 38), cornerRadius: 2.5)
            shaft.fillColor = UIColor(red: 0.85, green: 0.62, blue: 0.36, alpha: 1); shaft.strokeColor = shadowInk; shaft.lineWidth = 1
            let tip = SKShapeNode(ellipseOf: CGSize(width: 9, height: 9)); tip.position = CGPoint(x: 0, y: 38)
            tip.fillColor = skin; tip.strokeColor = shadowInk; tip.lineWidth = 1; shaft.addChild(tip)
            pivot.addChild(shaft); pivot.isHidden = rig != nil; addChild(pivot); sticks.append(pivot)
        }
        label("1 & 2 &", x: size.width - 48, y: size.height - 20, font: 13, color: white.withAlphaComponent(0.75))
        for index in 0..<3 {
            let note = SKLabelNode(text: "♪"); note.fontName = "AvenirNext-Heavy"; note.fontSize = 18; note.fontColor = gold
            note.alpha = 0; note.zPosition = 8; note.name = "playedMusic.\(index)"; addChild(note); music.append(note)
        }
    }

    private func judgement(_ grade: TimingGrade) -> (String, UIColor) {
        switch grade {
        case .perfect: return ("Perfect!", gold)
        case .early: return ("早一點", UIColor(red: 0.55, green: 0.80, blue: 1, alpha: 1))
        case .late: return ("晚一點", UIColor(red: 1, green: 0.70, blue: 0.55, alpha: 1))
        case .extra: return ("多按", white.withAlphaComponent(0.7))
        }
    }

    func resetTransientVisuals() {
        lastPress = 0; pressTime = -.infinity
        previousJoinedMask = 0; lastJoinedMemberIndex = nil; joinedTime = -.infinity
        friendJoinTimes = Array(repeating: -.infinity, count: 4)
        sparks.flatMap { $0 }.forEach { $0.alpha = 0 }
        judges.forEach { $0.alpha = 0 }; misses.forEach { $0.alpha = 0 }
        music.forEach { $0.alpha = 0 }; comboNumber?.alpha = 0; comboCaption?.alpha = 0
        friendLabel?.alpha = 0
    }

    override func update(_ currentTime: TimeInterval) {
        guard size.width > 0, size.height > 0 else { return }
        if builtSize != size || builtActor != showActor { rebuild() }
        let showingDemo = isDemo?() == true
        let now = showingDemo ? (demoTime?() ?? 0) : (elapsed?() ?? 0)
        guard now.isFinite, now >= 0 else { return }
        let epoch = showingDemo ? nil : snapshot?()?.epoch
        if (epoch != nil && lastEpoch != nil && epoch != lastEpoch) ||
            (now < 0.05 && (lastVisualTime ?? 0) >= 0.05) || (wasDemo && !showingDemo) {
            resetTransientVisuals()
        }
        if let epoch { lastEpoch = epoch }
        lastVisualTime = now; wasDemo = showingDemo
        updateConcert(now: now)
        if showingDemo { updateDemo(now: now); return }
        demoBanner?.alpha = 0; demoDots.forEach { $0.alpha = 0 }; demoNotes.forEach { $0.removeFromParent() }; demoNotes = []
        guard let value = snapshot?(), value.bpm > 0 else { updateKit(hand: nil, motion: 0); rig?.apply(DrummerRigPose(), reduced: reduced); return }
        let ids = value.targets.map(\.id)
        if ids != targetIDs {
            notes.values.forEach { $0.removeFromParent() }; notes = [:]; targetIDs = ids
            let radius = min(22, size.width * 0.068)
            for target in value.targets {
                let color = laneColor(target.stroke)
                let cue = SKShapeNode(ellipseOf: CGSize(width: radius * 2.6, height: radius * 1.5))
                cue.name = "note.\(target.id)"; cue.fillColor = color; cue.strokeColor = white; cue.lineWidth = 3; cue.zPosition = 6
                let inner = SKShapeNode(ellipseOf: CGSize(width: radius * 1.6, height: radius * 0.8))
                inner.fillColor = skin; inner.strokeColor = .clear; inner.alpha = 0.9; inner.position.y = 1; cue.addChild(inner)
                addChild(cue); notes[target.id] = cue
            }
        }
        let travel = topY - hitY, accepted = value.accepted, missed = value.missed(at: now)
        var nearest: [Double] = [.infinity, .infinity]
        for target in value.targets {
            guard let distance = value.distance(target, elapsed: now), let cue = notes[target.id] else { continue }
            cue.isHidden = distance > 1 + 1e-10 || accepted.contains(target.id) || missed.contains(target.id)
            let projected = reduced ? ceil(max(0, distance) * 4) / 4 : max(0, distance)
            cue.position = CGPoint(x: laneX(target.stroke), y: hitY + CGFloat(projected) * travel)
            cue.alpha = reduced && distance > 0.10 ? 0.65 : 1
            if !cue.isHidden, distance >= -0.05 { nearest[laneIndex(target.stroke)] = min(nearest[laneIndex(target.stroke)], max(0, distance)) }
        }
        // Approach rings: visible for the last quarter of travel, tightening to the head.
        for (index, ring) in approach.enumerated() {
            let distance = nearest[index]
            if distance <= 0.25 {
                let t = CGFloat(distance / 0.25)
                ring.setScale(reduced ? 1 : 1 + t * 0.6); ring.alpha = 0.25 + (1 - t) * 0.65
            } else { ring.alpha = 0 }
        }
        let divisions = min(4, max(1, value.subdivisions)), beat = 60 / Double(value.bpm)
        let aligned = (now - value.alignment) / beat * Double(divisions)
        let phase = reduced ? 0 : aligned - floor(aligned)
        for (index, grid) in grids.enumerated() {
            let y = hitY + CGFloat((Double(index) - phase) / Double(2 * divisions)) * travel
            grid.isHidden = index > 2 * divisions + 1 || y < hitY || y > topY
            let path = CGMutablePath()
            for hand in [Stroke.left, .right] { let x = laneX(hand); path.move(to: CGPoint(x: x - 48, y: y)); path.addLine(to: CGPoint(x: x + 48, y: y)) }
            grid.path = path
        }
        let last = value.hits.last, age = last.map { value.epoch + now - $0.inputTime } ?? .infinity
        let pressing = age >= 0 && age < 0.13
        let hand = pressedStroke?() ?? last?.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke } ?? .right
        for (index, head) in drumHeads.enumerated() {
            let active = pressing && ((index == 0) == (hand == .left))
            let sink = active && !reduced ? pow(sin(CGFloat(age / 0.13) * .pi), 2) : 0
            head.position.y = hitY - 3 * sink
            head.fillColor = active ? white : skin
            let glowing = age >= 0 && age < 0.3 && ((index == 0) == (hand == .left))
            let glow = glowing ? 1 - CGFloat(age / 0.3) : 0
            halos[index].alpha = 0.45 + glow * 0.55
            let wave = glowing && !reduced ? pow(sin(CGFloat(age / 0.3) * .pi), 2) : 0
            halos[index].setScale(1 + wave * 0.14)
            if glowing && last?.grade == .perfect && last?.targetID != nil && age < 0.25 {
                halos[index].strokeColor = gold
            } else {
                halos[index].strokeColor = glowing && last?.grade == .extra ? white.withAlphaComponent(0.5) : laneColor(index == 0 ? .left : .right).withAlphaComponent(0.8)
            }
        }
        // A miss/extra cannot drive a successful strike or lamp. Read the last
        // actual match so a rapid extra does not erase its continuous rebound.
        let matched = value.hits.last(where: { $0.targetID != nil })
        let strikeAge = matched.map { value.epoch + now - $0.inputTime } ?? .infinity
        let matchedHand = matched?.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke }
        // Smooth velocity at preparation, contact (90ms), and return (360ms).
        // These are visual durations, not judgement windows or latency claims.
        var motion: Double = 0
        if strikeAge >= 0 && strikeAge < 0.36 && !reduced {
            let phase = strikeAge / 0.36
            let u = phase < 0.25 ? phase / 0.25 : (phase - 0.25) / 0.75
            let eased = u * u * (3 - 2 * u)
            motion = phase < 0.25 ? eased : 1 - eased
        }
        updateKit(hand: matchedHand, motion: CGFloat(motion))
        if let pool = childNode(withName: "performerStage"), !reduced, matched?.grade == .perfect, strikeAge >= 0, strikeAge < 0.36 {
            pool.alpha = min(1, pool.alpha + CGFloat(motion) * 0.3)
        }
        for (index, stick) in sticks.enumerated() {
            let rest: CGFloat = index == 0 ? 0.35 : -0.35
            let direction: CGFloat = index == 0 ? 1 : -1
            stick.zRotation = rest + (((index == 0) == (matchedHand == .left)) ? direction * CGFloat(motion) * 2 : 0)
        }
        actor?.setScale(1 + CGFloat(motion) * 0.04)
        var latestMissAge = Double.infinity
        for target in value.targets where missed.contains(target.id) {
            let closedAt: Double = target.time + value.alignment + TimingSession.matchingWindow
            let age: Double = value.epoch + now - closedAt
            if age >= 0 && age < latestMissAge { latestMissAge = age }
        }
        let mood: DrummerRigPose.Mood = latestMissAge < 0.45 && latestMissAge < strikeAge ? .oops :
            (matched != nil && matched?.grade != .extra && strikeAge >= 0 && strikeAge < 0.5 ? .happy : .neutral)
        let beatPosition = (now - value.alignment) / beat
        let beatPhase = beatPosition - floor(beatPosition)
        let idleBounce: CGFloat = reduced ? 0 : 0.22 * pow(sin(CGFloat(beatPhase) * .pi), 2)
        let strikeBounce = CGFloat(motion) * (matched?.grade == .perfect ? 1 : 0.65)
        rig?.apply(DrummerRigPose(leftStrike: matchedHand == .left ? CGFloat(motion) : 0,
                                  rightStrike: matchedHand == .right ? CGFloat(motion) : 0,
                                  bounce: max(strikeBounce, idleBounce), mood: mood), reduced: reduced)
        for (index, note) in music.enumerated() {
            let visible = strikeAge >= 0 && strikeAge < 0.5
            let progress = visible ? CGFloat(strikeAge / 0.5) : 0
            note.alpha = visible ? (1 - progress) * (matched?.grade == .perfect ? 1 : 0.7) : 0
            note.position = CGPoint(x: size.width / 2 + 52 + CGFloat(index) * 15 + (reduced ? 0 : progress * 14),
                                    y: size.height - 60 + (reduced ? 0 : progress * 34))
        }
        updateLaneEffects(value, now: now)
        updateCombo(value, now: now)
        if value.perfectStreak(at: now) >= 4, let pool = childNode(withName: "performerStage") {
            let pulse: CGFloat = reduced ? 0.12 : 0.12 + 0.08 * pow(sin(CGFloat(now) * .pi), 2)
            pool.alpha = min(1, pool.alpha + pulse)
        }
        // A tiny stage shake on a perfect strike; none with Reduce Motion.
        var shake: CGFloat = 0
        if !reduced, matched?.grade == .perfect, strikeAge >= 0, strikeAge < 0.12 { shake = 2.5 * sin(CGFloat(strikeAge / 0.12) * .pi * 3) }
        stage.position = CGPoint(x: size.width / 2 + shake, y: size.height / 2)

    }

    private func updateConcert(now: Double) {
        let mask: UInt8
        let rawEnergy: Double
        if let state = concertState?() {
            mask = state.joinedMask & 0x0F; rawEnergy = state.energy
        } else if let legacy = concert?() {
            let count = min(4, max(0, legacy.joined))
            mask = UInt8((1 << count) - 1); rawEnergy = legacy.energy
        } else { mask = 0; rawEnergy = 0 }
        let allJoined = mask == 0x0F
        let energy = CGFloat(rawEnergy.isFinite ? min(1, max(0, rawEnergy)) : 0)
        childNode(withName: "concert.dimmer")?.alpha = 0.38 - energy * 0.30
        for beam in beams { beam.alpha = 0.04 + energy * 0.14 + (allJoined ? 0.06 : 0) }
        childNode(withName: "performerStage")?.alpha = 0.45 + energy * 0.35
        for (index, star) in stars.enumerated() {
            let twinkle = reduced ? 1 : 0.75 + 0.25 * sin(CGFloat(now) * 2 + CGFloat(index))
            star.alpha = (0.25 + energy * 0.75) * twinkle
        }
        let addedMask = mask & ~previousJoinedMask
        let removedMask = previousJoinedMask & ~mask
        for index in 0..<4 {
            let bit = UInt8(1 << index)
            if addedMask & bit != 0 {
                friendJoinTimes[index] = now; joinedTime = now; lastJoinedMemberIndex = index
            }
            if removedMask & bit != 0 { friendJoinTimes[index] = -.infinity }
        }
        if mask == 0 { joinedTime = -.infinity; lastJoinedMemberIndex = nil }
        else if let index = lastJoinedMemberIndex, mask & UInt8(1 << index) == 0 {
            lastJoinedMemberIndex = nil; joinedTime = -.infinity
        }
        previousJoinedMask = mask
        let age = now - joinedTime
        let demoTiming = isDemo?() == true ? demo?() : nil
        let game = isDemo?() == true ? nil : snapshot?()
        let beatDuration = demoTiming.flatMap { $0.stepDuration.isFinite && $0.stepDuration > 0 ? $0.stepDuration : nil }
            ?? game.flatMap { $0.bpm > 0 ? 60 / Double($0.bpm) : nil } ?? 1
        let alignment = game.flatMap { $0.alignment.isFinite ? $0.alignment : nil } ?? 0
        let phase = (now - alignment) / beatDuration
        let beatPhase = CGFloat(phase - floor(phase))
        childNode(withName: "concert.fullBandGlow")?.alpha = allJoined ? (reduced ? 0.26 : 0.22 + 0.08 * pow(sin(beatPhase * .pi), 2)) : 0
        for (index, friend) in friends.enumerated() {
            let isJoined = (mask & UInt8(1 << index)) != 0
            friend.alpha = isJoined ? 1 : Self.unjoinedFriendAlpha
            let memberAge = now - friendJoinTimes[index]
            let entrance: CGFloat = (isJoined && memberAge >= 0 && memberAge < 1.0) ? CGFloat(1 - memberAge / 1.0) : 0
            let pulse = pow(sin(beatPhase * .pi), 2)
            let bounce: CGFloat = isJoined && !reduced ? 4 * pulse : 0
            let pop = sin(entrance * .pi)
            friend.setScale(isJoined && entrance > 0 && !reduced ? 1 + 0.28 * pop : 1)
            let leap: CGFloat = isJoined && entrance > 0 && !reduced ? 18 * pop : 0
            friend.position.y = friendHomePosition(for: index).y + bounce + leap
            for k in 0..<6 {
                guard let burst = friend.childNode(withName: "friend.burst.\(k)") else { continue }
                if isJoined && entrance > 0 && !reduced {
                    let angle = CGFloat(k) * .pi / 3 + 0.3
                    let radius = bandSize * (0.26 + 0.42 * (1 - entrance))
                    burst.position = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
                    burst.alpha = min(1, entrance * 1.25); burst.setScale(0.6 + 0.6 * pop)
                } else {
                    burst.alpha = 0; burst.position = .zero; burst.setScale(1)
                }
            }
            bandRigs[index]?.apply(ForestBandMemberPose(joined: isJoined, beatPhase: beatPhase, entrance: entrance, happy: isJoined && (entrance > 0 || energy >= 0.75 || allJoined)), reduced: reduced)
            if let halo = friend.childNode(withName: "friend.halo") {
                halo.isHidden = !isJoined
                halo.setScale(isJoined && !reduced ? 1 + 0.30 * sin(entrance * .pi) + 0.05 * pulse : 1)
            }
            if let beam = friend.childNode(withName: "friend.beam") as? SKShapeNode {
                let bottom = max(-bandSize * 0.40, (stageFloorY - friend.position.y) / friend.yScale)
                let cone = CGMutablePath(); cone.move(to: CGPoint(x: 0, y: bandSize * 0.95))
                cone.addLine(to: CGPoint(x: -bandSize * 0.42, y: bottom))
                cone.addLine(to: CGPoint(x: bandSize * 0.42, y: bottom)); cone.closeSubpath()
                beam.path = cone
                beam.isHidden = !isJoined
                beam.alpha = isJoined ? (allJoined ? 0.32 : 0.22) + (reduced ? 0 : 0.14 * sin(entrance * .pi)) : 0
            }
            friend.childNode(withName: "friend.pad")?.alpha = isJoined ? 1 : 0.45
            if let note = friend.childNode(withName: "friend.note") {
                note.position = CGPoint(x: sin(beatPhase * 2 * .pi) * 6, y: bandSize * (0.28 + 0.34 * beatPhase))
                note.alpha = isJoined && !reduced && showActor ? sin(beatPhase * .pi) : 0
            }
        }
        if allJoined { friendLabel?.text = "森林樂團全員到齊！" }
        else if let index = lastJoinedMemberIndex {
            let member = ForestBandMember.allCases[index]
            friendLabel?.text = "\(member.displayName)・\(member.instrumentLabel)手加入了！"
        } else { friendLabel?.text = "" }
        friendLabel?.alpha = age >= 0 && age < 1.8 ? 1 : 0
    }

    private func updateDemo(now: Double) {
        notes.values.forEach { $0.isHidden = true }
        judges.forEach { $0.alpha = 0 }; misses.forEach { $0.alpha = 0 }
        sparks.flatMap { $0 }.forEach { $0.alpha = 0 }
        music.forEach { $0.alpha = 0 }; comboNumber?.alpha = 0; comboCaption?.alpha = 0
        approach.forEach { $0.alpha = 0 }
        stage.position = CGPoint(x: size.width / 2, y: size.height / 2)
        guard let timing = demo?(), timing.stepDuration > 0 else { demoBanner?.alpha = 0; updateKit(hand: nil, motion: 0); rig?.apply(DrummerRigPose(), reduced: reduced); return }
        let step = timing.step(at: now)
        let gap = now >= timing.duration
        demoBanner?.text = gap ? "換你！" : "聽恐龍打"; demoBanner?.alpha = 1
        for (index, dot) in demoDots.enumerated() {
            dot.alpha = gap ? 0 : (step.map { index == min(3, $0 * 4 / max(1, timing.steps.count)) } == true ? 1 : 0.3)
        }
        if demoNotes.count != timing.steps.count {
            demoNotes.forEach { $0.removeFromParent() }; demoNotes = []
            for (index, stroke) in timing.steps.enumerated() {
                let cue = SKShapeNode(ellipseOf: CGSize(width: 48, height: 28)); cue.name = "demo.note.\(index)"
                cue.fillColor = laneColor(stroke); cue.strokeColor = white; cue.lineWidth = 2; cue.zPosition = 6; addChild(cue); demoNotes.append(cue)
            }
        }
        let travelDuration = max(timing.stepDuration * 4, 0.001)
        for (index, cue) in demoNotes.enumerated() {
            let stroke = timing.steps[index], distance = (Double(index) * timing.stepDuration - now) / travelDuration
            cue.fillColor = laneColor(stroke)
            cue.isHidden = stroke == .rest || distance < 0 || distance > 1
            let projected = reduced ? ceil(max(0, distance) * 4) / 4 : max(0, distance)
            cue.position = CGPoint(x: laneX(stroke), y: hitY + CGFloat(projected) * (topY - hitY))
        }
        let serial = pressSerial?() ?? 0
        if serial != lastPress { lastPress = serial; pressTime = now }
        let tapped = now - pressTime >= 0 && now - pressTime < 0.13 ? pressedStroke?() : nil
        let stroke = step.map { timing.steps[$0] }
        let strikeAge = step.map { now - Double($0) * timing.stepDuration } ?? .infinity
        let striking = strikeAge >= 0 && strikeAge < min(0.18, timing.stepDuration) && stroke != .rest
        for (index, head) in drumHeads.enumerated() {
            let hand: Stroke = index == 0 ? .left : .right
            let active = striking && stroke == hand
            head.position.y = hitY - ((tapped == hand && !reduced) ? 3 : 0)
            head.fillColor = tapped == hand ? white : skin
            halos[index].alpha = active ? 1 : 0.35; halos[index].setScale(1)
            halos[index].strokeColor = laneColor(hand).withAlphaComponent(active ? 1 : 0.5)
        }
        for (index, stick) in sticks.enumerated() {
            let hand: Stroke = index == 0 ? .left : .right
            let rest: CGFloat = index == 0 ? 0.35 : -0.35
            stick.zRotation = rest + (striking && stroke == hand && !reduced ? (index == 0 ? 1 : -1) * 1.5 : 0)
        }
        actor?.setScale(1)
        let window = min(0.28, timing.stepDuration)
        var demoMotion: CGFloat = 0
        if !reduced, stroke != .rest, strikeAge >= 0, strikeAge < window {
            let phase = strikeAge / window
            let u = phase < 0.25 ? phase / 0.25 : (phase - 0.25) / 0.75
            let eased = u * u * (3 - 2 * u)
            demoMotion = CGFloat(phase < 0.25 ? eased : 1 - eased)
        }
        updateKit(hand: stroke, motion: demoMotion)
        let stepPosition = now / timing.stepDuration
        let stepPhase = stepPosition - floor(stepPosition)
        let idleBounce: CGFloat = reduced ? 0 : 0.18 * pow(sin(CGFloat(stepPhase) * .pi), 2)
        rig?.apply(DrummerRigPose(leftStrike: stroke == .left ? demoMotion : 0,
                                  rightStrike: stroke == .right ? demoMotion : 0,
                                  bounce: max(idleBounce, demoMotion)), reduced: reduced)
    }

    private func updateKit(hand: Stroke?, motion: CGFloat) {
        for (index, head) in kitHeads.enumerated() {
            let amount = !reduced && hand == (index == 0 ? .left : .right) ? min(1, max(0, motion)) : 0
            head.position.y = -2.5 * amount
            head.fillColor = UIColor(red: 0.99 + 0.01 * amount, green: 0.95 + 0.05 * amount, blue: 0.84 + 0.16 * amount, alpha: 1)
        }
    }

    /// Sparks and judgement text for the latest real match in each lane, and a
    /// short "漏了" for the most recently expired target in each lane.
    private func updateLaneEffects(_ value: RhythmGameSnapshot, now: Double) {
        let missed = value.missed(at: now)
        for hand in [Stroke.left, .right] {
            let lane = laneIndex(hand), x = laneX(hand)
            let hit = value.hits.last(where: { hit in hit.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke } == hand })
            let age = hit.map { value.epoch + now - $0.inputTime } ?? .infinity
            let live = age >= 0 && age < 0.45
            for (index, spark) in sparks[lane].enumerated() {
                guard live, !reduced, let hit else { spark.alpha = 0; continue }
                let t = CGFloat(age / 0.45), eased = 1 - (1 - t) * (1 - t)
                let angle = CGFloat(index) / 8 * 2 * .pi + 0.2
                spark.position = CGPoint(x: x + cos(angle) * (16 + 54 * eased), y: hitY + 8 + sin(angle) * (10 + 40 * eased))
                spark.fillColor = hit.grade == .perfect ? gold : laneColor(hand)
                spark.alpha = 1 - t; spark.setScale(1.2 - 0.6 * t)
            }
            let judge = judges[lane]
            if let hit, age >= 0, age < 0.6 {
                let (text, color) = judgement(hit.grade)
                judge.text = text; judge.fontColor = color
                (judge.childNode(withName: "judgeShadow") as? SKLabelNode)?.text = text
                let t = CGFloat(age / 0.6)
                judge.position = CGPoint(x: x, y: hitY + 46 + (reduced ? 0 : 26 * t))
                judge.setScale(reduced ? 1 : (age < 0.08 ? 1.35 - CGFloat(age / 0.08) * 0.35 : 1))
                judge.alpha = t < 0.6 ? 1 : (1 - t) / 0.4
            } else { judge.alpha = 0 }
            // Most recent expiry in this lane, measured from its window close.
            let expired = value.targets.filter { $0.stroke == hand && missed.contains($0.id) }
                .map { value.epoch + now - ($0.time + value.alignment + TimingSession.matchingWindow) }
                .filter { $0 >= 0 }.min()
            let miss = misses[lane]
            if let expired, expired < age { judge.alpha = 0 }
            if let expired, expired < 0.6, !(live && age < expired) {
                miss.alpha = 1 - CGFloat(expired / 0.6)
                miss.position = CGPoint(x: x, y: hitY + 40 - (reduced ? 0 : CGFloat(expired / 0.6) * 14))
            } else { miss.alpha = 0 }
        }
    }

    private func updateCombo(_ value: RhythmGameSnapshot, now: Double) {
        guard let comboNumber, let comboCaption else { return }
        let streak = value.perfectStreak(at: now)
        guard streak >= 2 else { comboNumber.alpha = 0; comboCaption.alpha = 0; return }
        comboNumber.text = "\(streak)"
        let lastPerfect = value.hits.last(where: { $0.grade == .perfect && $0.targetID != nil })
        let age = lastPerfect.map { value.epoch + now - $0.inputTime } ?? .infinity
        let pop = !reduced && age >= 0 && age < 0.15 ? 1.3 - CGFloat(age / 0.15) * 0.3 : 1
        comboNumber.setScale(pop); comboNumber.fontColor = streak >= 8 ? gold : white
        comboNumber.alpha = 0.95; comboCaption.alpha = 0.85
    }
}
