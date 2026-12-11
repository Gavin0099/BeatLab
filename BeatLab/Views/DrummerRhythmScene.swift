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
    private var backdrop: DrummerStageBackdrop.Handles?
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
    private var shellSprites: [SKSpriteNode?] = [nil, nil]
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

    static let unjoinedFriendAlpha: CGFloat = 0.88
    private var layout: DrummerStageLayout { DrummerStageLayout(size: size, showActor: showActor) }
    private func laneX(_ hand: Stroke) -> CGFloat { layout.laneX(for: hand) }
    private func laneColor(_ hand: Stroke) -> UIColor { hand == .left ? leftColor : rightColor }
    private func laneIndex(_ hand: Stroke) -> Int { hand == .left ? 0 : 1 }

    override func didMove(to view: SKView) { backgroundColor = UIImage(named: "DrummerStageTreehouseBg") == nil ? skyTop : .clear; rebuild() }

    @discardableResult private func shape(_ path: CGPath, fill: UIColor, stroke: UIColor = .clear, width: CGFloat = 0, name: String? = nil, z: CGFloat = 0, parent: SKNode? = nil) -> SKShapeNode {
        let node = SKShapeNode(path: path); node.fillColor = fill; node.strokeColor = stroke; node.lineWidth = width; node.name = name; node.zPosition = z
        (parent ?? self).addChild(node); return node
    }
    @discardableResult private func label(_ text: String, x: CGFloat, y: CGFloat, font: CGFloat, color: UIColor, z: CGFloat = 8, name: String? = nil) -> SKLabelNode {
        let node = SKLabelNode(text: text); node.fontName = "AvenirNext-Heavy"; node.fontSize = font; node.fontColor = color
        node.position = CGPoint(x: x, y: y); node.verticalAlignmentMode = .center; node.zPosition = z; node.name = name; addChild(node); return node
    }
    private func styleCue(_ cue: SKShapeNode, color: UIColor, width: CGFloat, height: CGFloat) {
        cue.fillColor = color; cue.strokeColor = UIColor(red: 0.30, green: 0.17, blue: 0.12, alpha: 1); cue.lineWidth = 3
        let inner = SKShapeNode(ellipseOf: CGSize(width: width * 0.65, height: height * 0.55))
        inner.name = "note.inner"; inner.fillColor = skin; inner.strokeColor = .clear; inner.alpha = 0.9; inner.position.y = 1
        cue.addChild(inner)
        let shine = SKShapeNode(ellipseOf: CGSize(width: width * 0.24, height: height * 0.12))
        shine.name = "note.shine"; shine.fillColor = white; shine.strokeColor = .clear
        shine.position = CGPoint(x: -width * 0.14, y: height * 0.16); cue.addChild(shine)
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
        music = []; shellSprites = [nil, nil]; sparks = []; judges = []; misses = []; grids = []; actor = nil; rig = nil; comboNumber = nil; comboCaption = nil
        friends = []; bandRigs = []; friendJoinTimes = Array(repeating: -.infinity, count: 4)
        stars = []; beams = []; demoNotes = []; demoDots = []
        previousJoinedMask = preservedMask; lastJoinedMemberIndex = nil; joinedTime = -.infinity
        builtSize = size; builtActor = showActor
        stage.position = CGPoint(x: size.width / 2, y: size.height / 2); addChild(stage); camera = stage

        // Night stage: gradient sky, a few fixed stars, two spotlights and a warm floor.
        let sky = SKSpriteNode(texture: gradientTexture(height: size.height), size: size)
        sky.position = CGPoint(x: size.width / 2, y: size.height / 2); sky.zPosition = -10; sky.name = "concert.sky"
        sky.isHidden = UIImage(named: "DrummerStageTreehouseBg") != nil; addChild(sky)
        let starSpots: [(CGFloat, CGFloat)] = [(0.08, 0.93), (0.18, 0.80), (0.46, 0.96), (0.62, 0.86), (0.90, 0.92), (0.84, 0.74), (0.05, 0.66), (0.95, 0.58)]
        for (x, y) in starSpots {
            let star = shape(CGPath(ellipseIn: CGRect(x: size.width * x - 1.5, y: size.height * y - 1.5, width: 3, height: 3), transform: nil), fill: white, name: "concert.star.\(stars.count)", z: -9)
            stars.append(star)
        }
        for side in [CGFloat(0), 1] {
            let beam = CGMutablePath()
            let source = CGPoint(x: side == 0 ? -10 : size.width + 10, y: size.height + 10)
            beam.move(to: source)
            beam.addLine(to: CGPoint(x: size.width * (side == 0 ? 0.14 : 0.48), y: layout.stageFloorY))
            beam.addLine(to: CGPoint(x: size.width * (side == 0 ? 0.52 : 0.86), y: layout.stageFloorY))
            beam.closeSubpath()
            beams.append(shape(beam, fill: gold, name: "concert.beam.\(beams.count)", z: -8))
        }
        if UIImage(named: "DrummerStageTreehouseBg") == nil {
            shape(CGPath(rect: CGRect(x: 0, y: 0, width: size.width, height: layout.hitY + 6), transform: nil), fill: shadowInk.withAlphaComponent(0.55), z: -7)
            shape(CGPath(rect: CGRect(x: 0, y: layout.hitY + 5, width: size.width, height: 2), transform: nil), fill: gold.withAlphaComponent(0.35), z: -6)
        }

        if showActor {
            for (index, side) in ["Left", "Right"].enumerated() {
                guard let image = UIImage(named: "DrummerStageFoliage\(side)") else { continue }
                let foliage = SKSpriteNode(texture: SKTexture(image: image))
                foliage.name = "concert.foliage.\(side.lowercased())"
                foliage.size = CGSize(width: size.width * 0.21, height: min(130, layout.rigHeight * 0.54))
                foliage.position = CGPoint(x: index == 0 ? foliage.size.width * 0.42 : size.width - foliage.size.width * 0.42, y: layout.stageFloorY + foliage.size.height * 0.44)
                foliage.zPosition = 0.55; addChild(foliage)
            }
        }
        for index in 0..<7 {
            let light = SKShapeNode(circleOfRadius: 2.5)
            light.name = "concert.floorLight.\(index)"; light.fillColor = gold; light.strokeColor = .clear
            light.position = CGPoint(x: size.width * CGFloat(index + 1) / 8, y: layout.stageFloorY + 4)
            light.zPosition = 0.2; addChild(light)
        }
        let handles = DrummerStageBackdrop.build(layout: layout)
        addChild(handles.root); backdrop = handles
        let dimmer = SKSpriteNode(color: .black, size: size); dimmer.position = CGPoint(x: size.width / 2, y: size.height / 2)
        dimmer.zPosition = -8.5; dimmer.name = "concert.dimmer"; addChild(dimmer)
        for member in ForestBandMember.allCases {
            let index = member.rawValue
            let friend = SKNode(); friend.name = "friend.\(index)"
            friend.position = layout.bandPositions[index]
            friend.zPosition = (member == .pterodactyl || member == .brachiosaurus) ? 0.45 : 0.85
            let color = member.accentColor
            let pad = SKShapeNode(ellipseOf: CGSize(width: layout.bandSize * 0.68, height: layout.bandSize * 0.18))
            pad.name = "friend.pad"; pad.position.y = -layout.bandSize * 0.38; pad.fillColor = gold.withAlphaComponent(0.18)
            pad.strokeColor = gold.withAlphaComponent(0.40); pad.zPosition = -1.2; friend.addChild(pad)
            let cone = CGMutablePath(); cone.move(to: CGPoint(x: 0, y: layout.bandSize * 0.95))
            let beamBottomY = max(-layout.bandSize * 0.40, layout.stageFloorY - friend.position.y)
            cone.addLine(to: CGPoint(x: -layout.bandSize * 0.42, y: beamBottomY))
            cone.addLine(to: CGPoint(x: layout.bandSize * 0.42, y: beamBottomY)); cone.closeSubpath()
            let beam = shape(cone, fill: color.withAlphaComponent(0.22), name: "friend.beam", z: -1.5, parent: friend)
            beam.isHidden = true
            let halo = SKShapeNode(circleOfRadius: layout.bandSize * 0.46); halo.name = "friend.halo"
            halo.fillColor = gold.withAlphaComponent(0.12); halo.strokeColor = gold.withAlphaComponent(0.28)
            halo.lineWidth = 2; halo.zPosition = -1; halo.isHidden = true; friend.addChild(halo)
            let waiting = SKLabelNode(text: "等待")
            waiting.name = "friend.waiting"; waiting.fontName = "AvenirNext-Bold"
            waiting.fontSize = showActor ? 11 : 9; waiting.fontColor = .white
            waiting.position.y = -layout.bandSize * 0.34; waiting.zPosition = 3
            friend.addChild(waiting)
            let note = SKLabelNode(text: index.isMultiple(of: 2) ? "♪" : "♫")
            note.name = "friend.note"; note.fontName = "AvenirNext-Heavy"; note.fontSize = showActor ? 16 : 10
            note.fontColor = color; note.zPosition = 2; note.alpha = 0; friend.addChild(note)
            for k in 0..<6 {
                let burst = SKShapeNode(circleOfRadius: 4.5)
                burst.name = "friend.burst.\(k)"; burst.fillColor = index.isMultiple(of: 2) ? gold : color
                burst.strokeColor = .clear; burst.zPosition = 2.2; burst.alpha = 0; friend.addChild(burst)
            }
            if let bandRig = ForestBandMemberRig.make(member: member, size: layout.bandSize, texture: bandRigTexture) {
                friend.addChild(bandRig); bandRigs.append(bandRig)
            } else {
            let silhouette = SKNode(); silhouette.setScale(layout.bandSize * 0.6 / 48); friend.addChild(silhouette)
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
        let bannerY = layout.demoBannerY
        friendLabel = label("", x: size.width / 2, y: bannerY - 42, font: 20, color: gold, name: "friend.joined")
        demoBanner = label("", x: size.width / 2, y: bannerY, font: 27, color: white, name: "demo.banner")
        for index in 0..<4 {
            let dot = shape(CGPath(ellipseIn: CGRect(x: -5, y: -5, width: 10, height: 10), transform: nil), fill: white, name: "demo.dot.\(index)", z: 8)
            dot.position = CGPoint(x: size.width / 2 + CGFloat(index * 22 - 33), y: bannerY - 27); demoDots.append(dot)
        }
        for hand in [Stroke.left, .right] {
            let x = laneX(hand), color = laneColor(hand)
            let lane = CGMutablePath()
            lane.move(to: CGPoint(x: hand == .left ? layout.highwayBottomLeftX : size.width / 2, y: layout.hitY))
            lane.addLine(to: CGPoint(x: hand == .left ? size.width / 2 : layout.highwayBottomRightX, y: layout.hitY))
            lane.addLine(to: CGPoint(x: hand == .left ? size.width / 2 : layout.highwayTopRightX, y: layout.laneTopY))
            lane.addLine(to: CGPoint(x: hand == .left ? layout.highwayTopLeftX : size.width / 2, y: layout.laneTopY))
            lane.closeSubpath()
            shape(lane, fill: color.withAlphaComponent(0.18), stroke: color.withAlphaComponent(0.45), width: 2, name: hand == .left ? "highway.left" : "highway.right", z: -2)
            let rail = CGMutablePath()
            rail.move(to: CGPoint(x: hand == .left ? layout.highwayBottomLeftX : layout.highwayBottomRightX, y: layout.hitY))
            rail.addLine(to: CGPoint(x: hand == .left ? layout.highwayTopLeftX : layout.highwayTopRightX, y: layout.laneTopY))
            shape(rail, fill: .clear, stroke: color.withAlphaComponent(0.65), width: 2, name: hand == .left ? "highway.rail.left" : "highway.rail.right", z: -1)

            // Approach ring tightens onto the drum head as the next note arrives.
            let ring = shape(CGPath(ellipseIn: CGRect(x: -50, y: -27, width: 100, height: 54), transform: nil), fill: .clear, stroke: white, width: 3,
                             name: hand == .left ? "approach.left" : "approach.right", z: 4)
            ring.position = CGPoint(x: x, y: layout.hitY); ring.alpha = 0; approach.append(ring)

            let halo = shape(CGPath(ellipseIn: CGRect(x: -57, y: -31, width: 114, height: 62), transform: nil), fill: .clear, stroke: color.withAlphaComponent(0.8), width: 3,
                             name: hand == .left ? "strike.left" : "strike.right", z: 1)
            halo.position = CGPoint(x: x, y: layout.hitY); halos.append(halo)
            let innerGlow = SKShapeNode(ellipseOf: CGSize(width: 96, height: 48))
            innerGlow.name = hand == .left ? "strikeGlow.left" : "strikeGlow.right"; innerGlow.fillColor = .clear; innerGlow.strokeColor = gold
            innerGlow.lineWidth = 2; innerGlow.alpha = 0; innerGlow.zPosition = 3; halo.addChild(innerGlow)

            // Drum shell with a rim stripe, a cream head and the hand marker.
            let base = shape(CGPath(roundedRect: CGRect(x: x - 48, y: layout.drumBottomY, width: 96, height: layout.drumHeight), cornerWidth: 12, cornerHeight: 12, transform: nil),
                             fill: color, stroke: shadowInk.withAlphaComponent(0.5), width: 2, z: 1)
            base.name = hand == .left ? "drum.left" : "drum.right"
            let side = hand == .left ? "Left" : "Right"
            if let image = UIImage(named: "DrummerDrumShell\(side)") {
                let sprite = SKSpriteNode(texture: SKTexture(image: image), size: CGSize(width: 122, height: 78))
                sprite.name = "drum.shell.sprite"; shellSprites[hand == .left ? 0 : 1] = sprite; sprite.position = CGPoint(x: x, y: layout.drumBottomY + layout.drumHeight / 2)
                sprite.zPosition = 1.6; addChild(sprite); base.fillColor = .clear; base.strokeColor = .clear
            }

            if UIImage(named: "DrummerDrumShell\(side)") == nil {
            for stripe in 0..<3 {
                let lx = x - 30 + CGFloat(stripe) * 30
                let line = CGMutablePath(); line.move(to: CGPoint(x: lx, y: 18)); line.addLine(to: CGPoint(x: lx, y: 58))
                shape(line, fill: .clear, stroke: white.withAlphaComponent(0.35), width: 2, z: 1.5)
            }
            }
            let head = shape(CGPath(ellipseIn: CGRect(x: -48, y: -24, width: 96, height: 48), transform: nil), fill: skin, stroke: color, width: 4, z: 2)
            head.name = hand == .left ? "head.left" : "head.right"
            head.position = CGPoint(x: x, y: layout.hitY); drumHeads.append(head)
            if let image = UIImage(named: "DrummerDrumHead\(side)") {
                let sprite = SKSpriteNode(texture: SKTexture(image: image), size: CGSize(width: 126, height: 68))
                sprite.name = "drum.head.sprite"; sprite.zPosition = 1; head.addChild(sprite)
                head.fillColor = .clear; head.strokeColor = .clear
            }

            if UIImage(named: "DrummerDrumHead\(side)") == nil {
                shape(CGPath(ellipseIn: CGRect(x: x - 34, y: layout.hitY - 15, width: 68, height: 30), transform: nil), fill: .clear, stroke: color.withAlphaComponent(0.35), width: 1.5, z: 3)
            }
            if UIImage(named: "DrummerDrumShell\(side)") == nil {
                label(hand == .left ? "左" : "右", x: x, y: 32, font: 22, color: white, z: 3)
            }

            var pool: [SKShapeNode] = []
            for index in 0..<12 {
                let star = CGMutablePath()
                for point in 0..<8 {
                    let angle = CGFloat(point) * .pi / 4
                    let radius: CGFloat = point.isMultiple(of: 2) ? 5 : 2
                    let position = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
                    if point == 0 { star.move(to: position) } else { star.addLine(to: position) }
                }
                star.closeSubpath()
                let spark = shape(star, fill: gold,
                                  name: "spark.\(hand == .left ? "left" : "right").\(index)", z: 9)
                spark.alpha = 0; pool.append(spark)
            }
            sparks.append(pool)
            let judge = label("", x: size.width / 2, y: layout.feedbackBridgeY, font: 14, color: gold, z: 10, name: hand == .left ? "judge.left" : "judge.right")
            let outline = SKLabelNode(); outline.name = "judgeShadow"; outline.fontName = "AvenirNext-Heavy"; outline.fontSize = 14
            outline.fontColor = shadowInk.withAlphaComponent(0.75); outline.verticalAlignmentMode = .center
            outline.position = CGPoint(x: 1.5, y: -2); outline.zPosition = -0.5; judge.addChild(outline)
            judge.alpha = 0; judges.append(judge)
            let miss = label("再試試", x: size.width / 2, y: layout.feedbackBridgeY, font: 18, color: UIColor(red: 1, green: 0.62, blue: 0.42, alpha: 1), z: 10, name: hand == .left ? "miss.left" : "miss.right")
            let missShadow = SKLabelNode(text: "再試試"); missShadow.name = "missShadow"; missShadow.fontName = "AvenirNext-Heavy"; missShadow.fontSize = 18
            missShadow.fontColor = shadowInk.withAlphaComponent(0.9); missShadow.verticalAlignmentMode = .center
            missShadow.position = CGPoint(x: 1.5, y: -2); missShadow.zPosition = -0.5; miss.addChild(missShadow)
            miss.alpha = 0; misses.append(miss)
        }
        let divider = CGMutablePath(); divider.move(to: CGPoint(x: size.width / 2, y: layout.hitY))
        divider.addLine(to: CGPoint(x: size.width / 2, y: layout.laneTopY))
        shape(divider, fill: .clear, stroke: gold.withAlphaComponent(0.35), width: 1, name: "highway.divider", z: -1)
        for index in 0..<20 { let grid = SKShapeNode(); grid.strokeColor = (index.isMultiple(of: 2) ? leftColor : rightColor).withAlphaComponent(0.35); grid.lineWidth = 1.5; grid.zPosition = -1; addChild(grid); grids.append(grid) }

        let comboY = layout.feedbackBridgeY + 50
        comboNumber = label("", x: size.width / 2, y: comboY, font: 40, color: gold, z: 7, name: "comboNumber")
        comboCaption = label("連擊", x: size.width / 2, y: comboY - 24, font: 15, color: white.withAlphaComponent(0.85), z: 7, name: "comboCaption")
        comboNumber?.alpha = 0; comboCaption?.alpha = 0

        if showActor { buildActor() }
        else { label("恐龍鼓手", x: size.width / 2, y: size.height - 22, font: 18, color: white) }
    }

    private func buildActor() {
        let center = layout.heroCenter
        let scale = layout.heroHeight / 140
        // Spotlight pool on the stage floor behind the drummer.
        let pool = shape(CGPath(ellipseIn: CGRect(x: center.x - 80, y: center.y - 58, width: 160, height: 28), transform: nil), fill: gold.withAlphaComponent(0.22), z: 0)
        pool.name = "performerStage"
        pool.strokeColor = gold.withAlphaComponent(0.65); pool.lineWidth = 2
        if let newRig = DrummerRig.make(height: layout.heroHeight, texture: rigTexture) {
            let wrapper = SKNode(); wrapper.name = "drummer"; wrapper.position = center; wrapper.zPosition = 1
            wrapper.addChild(newRig); addChild(wrapper); rig = newRig
            let leftContact = layout.kitContact(leftHand: true)
            let rightContact = layout.kitContact(leftHand: false)
            newRig.leftContact = CGPoint(x: leftContact.x - center.x, y: leftContact.y - center.y)
            newRig.rightContact = CGPoint(x: rightContact.x - center.x, y: rightContact.y - center.y)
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
            let kitHead = shape(CGPath(ellipseIn: headRect, transform: nil), fill: skin, stroke: laneColor(hand), width: 2, name: "kit.head.\(side)", z: 4)
            let contactFX = SKShapeNode(circleOfRadius: 6 * scale)
            contactFX.name = "kit.contact.\(side)"; contactFX.position = CGPoint(x: x, y: headRect.midY)
            contactFX.fillColor = gold; contactFX.strokeColor = skin; contactFX.lineWidth = 2
            contactFX.alpha = 0; contactFX.zPosition = 2; kitHead.addChild(contactFX)
            kitHeads.append(kitHead)
            if let image = UIImage(named: index == 0 ? "DrummerMiniDrumLeft" : "DrummerMiniDrumRight") {
                let sprite = SKSpriteNode(texture: SKTexture(image: image), size: CGSize(width: shellRect.width * 1.12, height: (shellRect.height + headRect.height) * 1.05))
                sprite.name = "kit.sprite.\(side)"; sprite.position = CGPoint(x: shellRect.midX, y: shellRect.midY + headRect.height * 0.22); sprite.zPosition = 0.5; kitHead.addChild(sprite)
                childNode(withName: "kit.shell.\(side)")?.alpha = 0; kitHead.strokeColor = .clear
                kitHead.fillColor = UIColor(red: 0.99, green: 0.95, blue: 0.84, alpha: 0.001)
            }
            let pivot = SKNode(); pivot.name = index == 0 ? "stick.left" : "stick.right"
            pivot.position = CGPoint(x: x + (index == 0 ? 4 : -4), y: center.y - 10); pivot.zPosition = 5
            let shaft = SKShapeNode(rect: CGRect(x: -2.5, y: 0, width: 5, height: 38), cornerRadius: 2.5)
            shaft.fillColor = UIColor(red: 0.85, green: 0.62, blue: 0.36, alpha: 1); shaft.strokeColor = shadowInk; shaft.lineWidth = 1
            let tip = SKShapeNode(ellipseOf: CGSize(width: 9, height: 9)); tip.position = CGPoint(x: 0, y: 38)
            tip.fillColor = skin; tip.strokeColor = shadowInk; tip.lineWidth = 1; shaft.addChild(tip)
            pivot.addChild(shaft); pivot.isHidden = rig != nil; addChild(pivot); sticks.append(pivot)
        }
        for index in 0..<3 {
            let note = SKLabelNode(text: "♪"); note.fontName = "AvenirNext-Heavy"; note.fontSize = 18; note.fontColor = gold
            note.alpha = 0; note.zPosition = 8; note.name = "playedMusic.\(index)"; addChild(note); music.append(note)
        }
    }

    private func judgement(_ grade: TimingGrade) -> (String, UIColor) {
        switch grade {
        case .perfect: return ("完美！", gold)
        case .early: return ("很棒！", UIColor(red: 0.48, green: 0.88, blue: 1, alpha: 1))
        case .late: return ("很棒！", UIColor(red: 1, green: 0.78, blue: 0.48, alpha: 1))
        case .extra: return ("多按", white.withAlphaComponent(0.72))
        }
    }

    func resetTransientVisuals() {
        lastPress = 0; pressTime = -.infinity
        previousJoinedMask = 0; lastJoinedMemberIndex = nil; joinedTime = -.infinity
        friendJoinTimes = Array(repeating: -.infinity, count: 4)
        clearStrikeVisuals()
        for friend in friends {
            friend.childNode(withName: "friend.note")?.alpha = 0
            for index in 0..<6 {
                if let burst = friend.childNode(withName: "friend.burst.\(index)") {
                    burst.alpha = 0; burst.position = .zero; burst.setScale(1)
                }
            }
        }
        friendLabel?.alpha = 0
    }

    private func clearStrikeVisuals() {
        sparks.flatMap { $0 }.forEach { $0.alpha = 0; $0.setScale(1) }
        for (index, halo) in halos.enumerated() {
            halo.alpha = 0; halo.setScale(1)
            if let inner = halo.childNode(withName: index == 0 ? "strikeGlow.left" : "strikeGlow.right") {
                inner.alpha = 0; inner.setScale(1)
            }
        }
        for head in drumHeads {
            head.position.y = layout.hitY; head.setScale(1); head.fillColor = skin
            if let sprite = head.childNode(withName: "drum.head.sprite") as? SKSpriteNode {
                sprite.colorBlendFactor = 0; head.fillColor = .clear
            }
        }
        stage.position = CGPoint(x: size.width / 2, y: size.height / 2)
        approach.forEach { $0.alpha = 0; $0.setScale(1) }
        updateKit(hand: nil, motion: 0)
        for (index, stick) in sticks.enumerated() { stick.zRotation = index == 0 ? 0.35 : -0.35 }
        actor?.setScale(1)
        rig?.apply(DrummerRigPose(), reduced: reduced)
        comboNumber?.setScale(1); comboCaption?.setScale(1)
        judges.forEach { $0.alpha = 0; $0.setScale(1) }; misses.forEach { $0.alpha = 0; $0.setScale(1) }
        shellSprites.forEach { $0?.yScale = 1 }
        music.forEach { $0.alpha = 0 }; comboNumber?.alpha = 0; comboCaption?.alpha = 0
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
        guard let value = snapshot?(), value.bpm > 0 else { clearStrikeVisuals(); notes.values.forEach { $0.isHidden = true }; updateKit(hand: nil, motion: 0); rig?.apply(DrummerRigPose(), reduced: reduced); return }
        let countInBeat = Int(now / (60 / Double(value.bpm)))
        if countInBeat < 4 {
            demoBanner?.text = countInBeat == 3 ? "換你了！" : "準備好了嗎？"
            demoBanner?.alpha = 1
            for (index, dot) in demoDots.enumerated() { dot.alpha = index == countInBeat ? 1 : 0.3 }
        }
        let ids = value.targets.map(\.id)
        if ids != targetIDs {
            notes.values.forEach { $0.removeFromParent() }; notes = [:]; targetIDs = ids
            let radius = min(22, size.width * 0.068)
            for target in value.targets {
                let color = laneColor(target.stroke)
                let cue = SKShapeNode(ellipseOf: CGSize(width: radius * 2.6, height: radius * 1.5))
                cue.name = "note.\(target.id)"; cue.zPosition = 6
                styleCue(cue, color: color, width: radius * 2.6, height: radius * 1.5)
                addChild(cue); notes[target.id] = cue
            }
        }
        let travel = layout.topY - layout.hitY, accepted = value.accepted, missed = value.missed(at: now)
        let recovering = now >= 4 * (60 / Double(value.bpm)) && DrummerStageView.consecutiveMisses(in: value, elapsed: now) >= 2
        var nearest: [Double] = [.infinity, .infinity]
        for target in value.targets {
            guard let distance = value.distance(target, elapsed: now), let cue = notes[target.id] else { continue }
            cue.isHidden = distance > 1 + 1e-10 || accepted.contains(target.id) || missed.contains(target.id)
            let projected = reduced ? ceil(max(0, distance) * 4) / 4 : max(0, distance)
            let progress = layout.perspectiveProgress(for: CGFloat(projected))
            cue.position = CGPoint(x: layout.perspectiveCenterX(for: target.stroke, progress: progress), y: layout.hitY + CGFloat(projected) * travel)
            cue.setScale(reduced ? 1 : layout.perspectiveNoteScale(progress: progress))
            cue.alpha = reduced && distance > 0.10 ? 0.65 : 1
            let remaining = target.time + value.alignment - value.epoch - now
            if !accepted.contains(target.id), !missed.contains(target.id), remaining >= 0 { nearest[laneIndex(target.stroke)] = min(nearest[laneIndex(target.stroke)], remaining) }
        }
        // Approach rings: visible for the last quarter of travel, tightening to the head.
        for (index, ring) in approach.enumerated() {
            let distance = nearest[index]
            if recovering && distance.isFinite && distance == nearest.min() {
                let phase = now / (60 / Double(value.bpm))
                ring.strokeColor = gold
                ring.setScale(1)
                ring.alpha = reduced ? 0.6 : 0.4 + 0.3 * pow(sin(CGFloat(phase) * .pi), 2)
            } else if !recovering && distance <= 0.35 {
                let t = CGFloat(distance / 0.35)
                ring.strokeColor = white
                ring.setScale(reduced ? 1 : 1 + t * 0.6); ring.alpha = 0.25 + (1 - t) * 0.65
            } else { ring.alpha = 0 }
        }
        let divisions = min(4, max(1, value.subdivisions)), beat = 60 / Double(value.bpm)
        let aligned = (now - value.alignment) / beat * Double(divisions)
        let phase = reduced ? 0 : aligned - floor(aligned)
        for (index, grid) in grids.enumerated() {
            let row = index / 2
            let y = layout.hitY + CGFloat((Double(row) - phase) / Double(2 * divisions)) * travel
            grid.isHidden = row > 2 * divisions + 1 || y < layout.hitY || y > layout.topY
            let path = CGMutablePath()
            let progress = min(1, max(0, 1 - (y - layout.hitY) / travel))
            let hand: Stroke = index.isMultiple(of: 2) ? .left : .right
            let x = layout.perspectiveCenterX(for: hand, progress: progress), width = size.width * (0.10 + 0.12 * progress)
            path.move(to: CGPoint(x: x - width / 2, y: y + 5)); path.addLine(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x + width / 2, y: y + 5))
            grid.path = path
        }
        let last = value.hits.last, age = last.map { value.epoch + now - $0.inputTime } ?? .infinity
        let serial = pressSerial?() ?? lastPress
        if serial != lastPress { lastPress = serial; pressTime = now }
        let pressAge = pressSerial == nil ? age : now - pressTime
        let hand = pressedStroke?() ?? last?.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke } ?? .right
        let lastHitHand = last?.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke }
        for (index, head) in drumHeads.enumerated() {
            let active = pressAge >= 0 && pressAge < 0.10 && ((index == 0) == (hand == .left))
            head.position.y = layout.hitY - (active && !reduced ? 4 : 0)
            head.xScale = active && !reduced ? 1.10 : 1
            head.yScale = active && !reduced ? 0.84 : 1
            shellSprites[index]?.yScale = active && !reduced ? 0.94 : 1
            head.fillColor = active ? white : skin
            if let sprite = head.childNode(withName: "drum.head.sprite") as? SKSpriteNode {
                sprite.color = .white; sprite.colorBlendFactor = active ? 0.52 : 0
                head.fillColor = .clear
            }
            let glowing = age >= 0 && age < 0.24 && last?.targetID != nil && last?.grade != .extra && lastHitHand != nil && ((index == 0) == (lastHitHand == .left))
            let t = glowing ? CGFloat(age / 0.24) : 1
            let halo = halos[index]
            halo.alpha = glowing ? 1 - t : 0
            let perfect = last?.grade == .perfect && last?.targetID != nil
            halo.setScale(reduced ? 1 : 1 + t * (perfect ? 0.52 : 0.24))
            halo.lineWidth = perfect ? 4 : 2.5
            if let inner = halo.childNode(withName: index == 0 ? "strikeGlow.left" : "strikeGlow.right") as? SKShapeNode {
                inner.alpha = perfect && glowing ? 1 : 0
                // Compensate for the parent ring so the inner wave grows independently.
                inner.lineWidth = 2.5
                inner.setScale(reduced ? 1 : (1 + t * 0.28) / halo.xScale)
            }
            if perfect { halo.strokeColor = gold }
            else if last?.grade == .extra { halo.strokeColor = white.withAlphaComponent(0.35) }
            else if last?.grade != nil { halo.strokeColor = laneColor(index == 0 ? .left : .right) }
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
            pool.alpha = min(1, pool.alpha + CGFloat(motion) * 0.5)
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
            (matched != nil && matched?.grade != .extra && strikeAge >= 0 && strikeAge < (value.perfectStreak(at: now) >= 3 && latestMissAge >= 0.45 ? 0.70 : 0.5) ? .happy : .neutral)
        let beatPosition = (now - value.alignment) / beat
        let beatPhase = beatPosition - floor(beatPosition)
        let idleBounce: CGFloat = reduced ? 0 : (value.perfectStreak(at: now) >= 3 ? 0.30 : 0.22) * pow(sin(CGFloat(beatPhase) * .pi), 2)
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
        if recovering { misses.forEach { $0.alpha = 0 } }
        updateCombo(value, now: now)
        if value.perfectStreak(at: now) >= 4, let pool = childNode(withName: "performerStage") {
            let pulse: CGFloat = reduced ? 0.12 : 0.12 + 0.08 * pow(sin(CGFloat(now) * .pi), 2)
            pool.alpha = min(1, pool.alpha + pulse)
        }
        // A tiny stage shake on a perfect strike; none with Reduce Motion.
        var shake: CGFloat = 0
        if !reduced, matched?.grade == .perfect, strikeAge >= 0, strikeAge < 0.12 { shake = 3.0 * sin(CGFloat(strikeAge / 0.12) * .pi * 3) }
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
        let count = CGFloat(mask.nonzeroBitCount)
        let streak = isDemo?() == true ? 0 : (snapshot?()?.perfectStreak(at: now) ?? 0)
        let streakRatio = min(1, CGFloat(streak) / 8)
        childNode(withName: "concert.dimmer")?.alpha = max(0.02, 0.22 - count * 0.048 - energy * 0.04 - streakRatio * 0.03)
        for beam in beams { beam.alpha = 0.03 + count * 0.045 + energy * 0.06 + streakRatio * 0.05 }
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
        let beatPulse: CGFloat = reduced ? 0 : pow(sin(beatPhase * .pi), 2)
        for index in 0..<7 { childNode(withName: "concert.floorLight.\(index)")?.alpha = min(1, 0.25 + count * 0.16 + beatPulse * 0.20) }
        for side in ["left", "right"] { childNode(withName: "highway.rail.\(side)")?.alpha = reduced ? 0.55 + count * 0.04 : 0.55 + 0.25 * beatPulse + count * 0.04 }
        if let backdrop { DrummerStageBackdrop.update(backdrop, layout: layout, now: now, energy: energy, beatPhase: beatPhase, joinedMask: mask, reduced: reduced) }
        for (index, friend) in friends.enumerated() {
            let isJoined = (mask & UInt8(1 << index)) != 0
            friend.alpha = isJoined ? 1 : Self.unjoinedFriendAlpha
            friend.childNode(withName: "friend.waiting")?.isHidden = isJoined
            let memberAge = now - friendJoinTimes[index]
            let entrance: CGFloat = (isJoined && memberAge >= 0 && memberAge < 1.0) ? CGFloat(1 - memberAge / 1.0) : 0
            let pulse = pow(sin(beatPhase * .pi), 2)
            let bounce: CGFloat = isJoined && !reduced ? 2.5 * pulse : 0
            let pop = sin(entrance * .pi)
            friend.setScale(!isJoined && bandRigs[index] != nil ? 0.92 : (bandRigs[index] == nil && isJoined && !reduced ? 1 + 0.15 * pop : 1))
            let leap: CGFloat = isJoined && !reduced ? 12 * pop : 0
            let peek = layout.peekingBandPositions[index], destination = layout.bandPositions[index]
            let blend: CGFloat = isJoined ? (reduced ? 0 : max(0, (entrance - 0.80) / 0.20)) : 1
            friend.position.x = destination.x + (peek.x - destination.x) * blend
            friend.position.y = destination.y + bounce + leap
            friend.zPosition = isJoined ? ((index == 1 || index == 3) ? 0.65 : 0.85) : 0.25
            for k in 0..<6 {
                guard let burst = friend.childNode(withName: "friend.burst.\(k)") else { continue }
                if isJoined && entrance > 0 && !reduced {
                    let angle = CGFloat(k) * .pi / 3 + 0.3
                    let radius = layout.bandSize * (0.26 + 0.42 * (1 - entrance))
                    burst.position = CGPoint(x: cos(angle) * radius, y: sin(angle) * radius)
                    burst.alpha = min(1, entrance * 1.25); burst.setScale(0.6 + 0.6 * pop)
                } else {
                    burst.alpha = 0; burst.position = .zero; burst.setScale(1)
                }
            }
            bandRigs[index]?.apply(ForestBandMemberPose(joined: isJoined, beatPhase: beatPhase, entrance: entrance, happy: isJoined && (entrance > 0 || energy >= 0.75 || allJoined)), reduced: reduced)
            if !(isJoined && reduced), let sprite = friend.childNode(withName: "band.rig.\(index)/band.rig.group/band.rig.base") as? SKSpriteNode {
                let left = -sprite.anchorPoint.x * sprite.size.width, bottom = -sprite.anchorPoint.y * sprite.size.height
                let points = [CGPoint(x: left, y: bottom), CGPoint(x: left + sprite.size.width, y: bottom),
                              CGPoint(x: left, y: bottom + sprite.size.height), CGPoint(x: left + sprite.size.width, y: bottom + sprite.size.height)]
                    .map { convert($0, from: sprite) }
                let margin: CGFloat = 0.25
                if let minX = points.map(\.x).min(), let maxX = points.map(\.x).max(),
                   let minY = points.map(\.y).min(), let maxY = points.map(\.y).max() {
                    friend.position.x += max(0, margin - minX) - max(0, maxX - (size.width - margin))
                    friend.position.y += max(0, margin - minY) - max(0, maxY - (size.height - margin))
                }
            }
            if let halo = friend.childNode(withName: "friend.halo") {
                halo.isHidden = !isJoined
                halo.setScale(isJoined && !reduced ? 1 + 0.30 * sin(entrance * .pi) + 0.05 * pulse : 1)
            }
            if let beam = friend.childNode(withName: "friend.beam") as? SKShapeNode {
                let bottom = max(-layout.bandSize * 0.40, (layout.stageFloorY - friend.position.y) / friend.yScale)
                let cone = CGMutablePath(); cone.move(to: CGPoint(x: 0, y: layout.bandSize * 0.95))
                cone.addLine(to: CGPoint(x: -layout.bandSize * 0.42, y: bottom))
                cone.addLine(to: CGPoint(x: layout.bandSize * 0.42, y: bottom)); cone.closeSubpath()
                beam.path = cone
                beam.isHidden = !isJoined
                beam.alpha = isJoined ? (allJoined ? 0.32 : 0.22) + (reduced ? 0 : 0.14 * sin(entrance * .pi)) : 0
            }
            friend.childNode(withName: "friend.pad")?.alpha = isJoined ? 0.55 : 0.15
            if let note = friend.childNode(withName: "friend.note") {
                note.position = CGPoint(x: sin(beatPhase * 2 * .pi) * 6, y: layout.bandSize * (0.28 + 0.34 * beatPhase))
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
                styleCue(cue, color: laneColor(stroke), width: 48, height: 28); cue.zPosition = 6; addChild(cue); demoNotes.append(cue)
            }
        }
        let travelDuration = max(timing.stepDuration * 4, 0.001)
        for (index, cue) in demoNotes.enumerated() {
            let stroke = timing.steps[index], distance = (Double(index) * timing.stepDuration - now) / travelDuration
            cue.fillColor = laneColor(stroke)
            cue.isHidden = stroke == .rest || distance < 0 || distance > 1
            let projected = reduced ? ceil(max(0, distance) * 4) / 4 : max(0, distance)
            let progress = layout.perspectiveProgress(for: CGFloat(projected))
            cue.position = CGPoint(x: layout.perspectiveCenterX(for: stroke, progress: progress), y: layout.hitY + CGFloat(projected) * (layout.topY - layout.hitY))
            cue.setScale(reduced ? 1 : layout.perspectiveNoteScale(progress: progress))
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
            shellSprites[index]?.yScale = tapped == hand && !reduced ? 0.94 : 1
            head.position.y = layout.hitY - ((tapped == hand && !reduced) ? 4 : 0)
            head.xScale = tapped == hand && !reduced ? 1.10 : 1
            head.yScale = tapped == hand && !reduced ? 0.84 : 1
            head.fillColor = tapped == hand ? white : skin
            if let sprite = head.childNode(withName: "drum.head.sprite") as? SKSpriteNode {
                sprite.color = .white; sprite.colorBlendFactor = tapped == hand ? 0.52 : 0
                head.fillColor = .clear
            }
            halos[index].childNode(withName: index == 0 ? "strikeGlow.left" : "strikeGlow.right")?.alpha = 0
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
            head.yScale = 1 - 0.12 * amount
            head.xScale = 1 + 0.04 * amount
            // The head path uses scene coordinates; scale around its own center.
            let center = head.path?.boundingBoxOfPath ?? .zero
            head.position.x = center.midX * (1 - head.xScale)
            head.position.y = center.midY * (1 - head.yScale) - 2.5 * amount
            if let effect = head.childNode(withName: "kit.contact.\(index == 0 ? "left" : "right")") {
                effect.alpha = max(0, (amount - 0.85) / 0.15)
                // Counter the head squash so the flash remains centered at contact.
                effect.xScale = 1 / head.xScale; effect.yScale = 1 / head.yScale
            }
            let sprite = head.childNode(withName: "kit.sprite.\(index == 0 ? "left" : "right")") as? SKSpriteNode
            if let sprite {
                sprite.color = .white; sprite.colorBlendFactor = amount * 0.3
            }
            head.fillColor = UIColor(red: 0.99 + 0.01 * amount, green: 0.95 + 0.05 * amount, blue: 0.84 + 0.16 * amount, alpha: sprite != nil ? 0.001 : 1)
        }
    }

    /// Sparks and judgement text for the latest real match in each lane, and a
    /// short "漏了" for the most recently expired target in each lane.
    private func updateLaneEffects(_ value: RhythmGameSnapshot, now: Double) {
        let missed = value.missed(at: now)
        for hand in [Stroke.left, .right] {
            let lane = laneIndex(hand), x = laneX(hand)
            let hit = value.hits.last(where: { hit in hit.grade != .extra && hit.targetID.flatMap { id in value.targets.first(where: { $0.id == id })?.stroke } == hand })
            let age = hit.map { value.epoch + now - $0.inputTime } ?? .infinity
            let live = age >= 0 && age < 0.45
            let latest = value.hits.last
            let latestAge = latest.map { value.epoch + now - $0.inputTime } ?? .infinity
            let extraPress = latest?.grade == .extra && latestAge >= 0 && latestAge < 0.45 && (pressedStroke?() ?? .right) == hand
            for (index, spark) in sparks[lane].enumerated() {
                guard live, !reduced, !extraPress, let hit, hit.grade != .extra,
                      hit.grade == .perfect || index.isMultiple(of: 2) else { spark.alpha = 0; continue }
                let t = CGFloat(age / 0.45), eased = 1 - (1 - t) * (1 - t)
                let angle = CGFloat(index) / 12 * 2 * .pi + 0.2
                let perfect = hit.grade == .perfect
                let radius: CGFloat = perfect ? 18 + 60 * eased : 14 + 32 * eased
                spark.position = CGPoint(x: x + cos(angle) * radius, y: layout.hitY + 8 + sin(angle) * radius)
                spark.fillColor = perfect ? (index.isMultiple(of: 2) ? gold : skin) : laneColor(hand)
                spark.alpha = (1 - t) * (perfect ? 1 : 0.70)
                spark.setScale(perfect ? 1.35 - 0.85 * t : 1)
            }
            let judge = judges[lane]
            if let hit, age >= 0, age < 0.6 {
                let (text, color) = judgement(hit.grade)
                judge.text = text; judge.fontColor = color
                judge.fontSize = hit.grade == .perfect ? 22 : 19
                if let shadow = judge.childNode(withName: "judgeShadow") as? SKLabelNode { shadow.text = text; shadow.fontSize = judge.fontSize }
                let t = CGFloat(age / 0.6)
                judge.position = CGPoint(x: size.width / 2, y: layout.feedbackBridgeY)
                judge.setScale(!reduced && age < 0.14 ? 1.28 - 0.28 * CGFloat(age / 0.14) : 1)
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
                miss.position = CGPoint(x: size.width / 2, y: layout.feedbackBridgeY)
                let pop: CGFloat = !reduced && expired < 0.12 ? 1.15 - 0.15 * CGFloat(expired / 0.12) : 1
                miss.setScale(pop)
                // Keep the vertical pop while fitting between notes that cross the label.
                let labelFrame = miss.calculateAccumulatedFrame()
                let centerX = miss.position.x
                var availableHalfWidth = max(centerX - labelFrame.minX, labelFrame.maxX - centerX)
                for note in notes.values where !note.isHidden && note.alpha > 0 {
                    let frame = note.calculateAccumulatedFrame()
                    guard frame.maxY >= labelFrame.minY && frame.minY <= labelFrame.maxY else { continue }
                    let innerDistance: CGFloat
                    if frame.maxX <= centerX { innerDistance = centerX - frame.maxX }
                    else if frame.minX >= centerX { innerDistance = frame.minX - centerX }
                    else { innerDistance = 0 }
                    availableHalfWidth = min(availableHalfWidth, max(0, innerDistance - 3))
                }
                let labelHalfWidth = max(centerX - labelFrame.minX, labelFrame.maxX - centerX)
                if labelHalfWidth > 0 { miss.xScale = pop * min(1, availableHalfWidth / labelHalfWidth) }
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
        let fade = CGFloat(max(0, min(1, (0.8 - age) / 0.4)))
        comboNumber.alpha = fade; comboCaption.alpha = 0.78 * fade
    }
}
