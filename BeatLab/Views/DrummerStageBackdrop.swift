import SpriteKit

enum DrummerStageBackdrop {
    struct Handles {
        let root: SKNode
        let fireflies: [SKShapeNode]
        let fairyLights: [SKShapeNode]
        let climaxRing: SKShapeNode?
        let fullBandGlow: SKShapeNode
        let heroShadow: SKShapeNode?
        let bandShadows: [SKShapeNode]
    }

    static func build(layout: DrummerStageLayout) -> Handles {
        let root = SKNode()
        root.name = "concert.backdrop"
        let floor = layout.stageFloorY
        let width = layout.size.width
        func shape(_ name: String, path: CGPath, fill: UIColor, stroke: UIColor = .clear, z: CGFloat) -> SKShapeNode {
            let node = SKShapeNode(path: path)
            node.name = name
            node.fillColor = fill
            node.strokeColor = stroke
            node.zPosition = z
            root.addChild(node)
            return node
        }
        let glow = shape("concert.fullBandGlow", path: CGPath(ellipseIn: CGRect(x: width * 0.14, y: floor, width: width * 0.72, height: layout.rigHeight * 0.8), transform: nil), fill: UIColor(red: 1, green: 0.72, blue: 0.25, alpha: 0.30), z: -6.5)
        glow.alpha = 0
        guard layout.showActor else {
            return Handles(root: root, fireflies: [], fairyLights: [], climaxRing: nil, fullBandGlow: glow, heroShadow: nil, bandShadows: [])
        }

        let far = CGMutablePath()
        far.move(to: CGPoint(x: 0, y: floor))
        for i in 0...20 {
            let x = width * CGFloat(i) / 20
            let height: CGFloat = i.isMultiple(of: 2) ? 0.62 : 0.30
            far.addLine(to: CGPoint(x: x, y: floor + layout.rigHeight * height))
        }
        far.addLine(to: CGPoint(x: width, y: floor))
        far.closeSubpath()
        _ = shape("concert.forest.far", path: far, fill: UIColor(red: 0.09, green: 0.14, blue: 0.25, alpha: 0.08), z: -9.2)
        let near = CGMutablePath()
        for (start, end) in [(CGFloat(0), width * 0.24), (width * 0.76, width)] {
            near.move(to: CGPoint(x: start, y: floor))
            for i in 0...6 {
                near.addLine(to: CGPoint(x: start + (end - start) * CGFloat(i) / 6, y: floor + layout.rigHeight * (i.isMultiple(of: 2) ? 0.78 : 0.36)))
            }
            near.addLine(to: CGPoint(x: end, y: floor))
            near.closeSubpath()
        }
        _ = shape("concert.forest.near", path: near, fill: UIColor(red: 0.08, green: 0.16, blue: 0.22, alpha: 0.12), z: -8.8)
        func wireY(_ t: CGFloat) -> CGFloat { max(floor + 4, layout.size.height - 26 + 16 * pow(2 * t - 1, 2)) }
        let wire = CGMutablePath()
        wire.move(to: CGPoint(x: 0, y: wireY(0)))
        for i in 1...40 {
            let t = CGFloat(i) / 40
            wire.addLine(to: CGPoint(x: width * t, y: wireY(t)))
        }
        let wireNode = shape("concert.fairylight.wire", path: wire, fill: .clear, stroke: UIColor(red: 1, green: 0.76, blue: 0.40, alpha: 0.35), z: -7.8)
        wireNode.lineWidth = 1
        let lights = (0..<8).map { i -> SKShapeNode in
            let t = CGFloat(i + 1) / 9
            let node = shape("concert.fairylight.\(i)", path: CGPath(ellipseIn: CGRect(x: -3.2, y: -3.2, width: 6.4, height: 6.4), transform: nil), fill: UIColor(red: 1, green: 0.74, blue: 0.32, alpha: 1), z: -7.8)
            node.position = CGPoint(x: width * t, y: max(floor + 3.2, wireY(t)))
            return node
        }
        _ = shape("concert.stageFloor", path: CGPath(rect: CGRect(x: 0, y: floor, width: width, height: layout.stageDeckHeight), transform: nil), fill: UIColor(red: 0.30, green: 0.19, blue: 0.12, alpha: 0.12), z: -7.2)
        for i in 0..<2 {
            let y = floor + layout.stageDeckHeight * CGFloat(i + 1) / 3
            _ = shape("concert.stagePlank.\(i)", path: CGPath(rect: CGRect(x: 0, y: y, width: width, height: 1), transform: nil), fill: UIColor(white: 1, alpha: 0.08), z: -7.1)
        }
        _ = shape("concert.stageHorizon", path: CGPath(rect: CGRect(x: 10, y: floor, width: max(0, width - 20), height: 2), transform: nil), fill: UIColor(red: 1, green: 0.76, blue: 0.40, alpha: 0.38), z: -5.8)
        func shadow(_ name: String, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> SKShapeNode {
            let node = shape(name, path: CGPath(ellipseIn: CGRect(x: -width / 2, y: -height / 2, width: width, height: height), transform: nil), fill: UIColor(red: 0.04, green: 0.04, blue: 0.10, alpha: 1), z: -0.4)
            node.position = CGPoint(x: x, y: max(floor + height / 2, y))
            return node
        }
        let hero = shadow("concert.shadow.hero", x: layout.heroCenter.x, y: max(floor + 6, layout.heroCenter.y - layout.heroHeight * 0.42), width: layout.heroHeight * 0.78, height: 14)
        hero.alpha = 0.42
        let shadows = layout.bandPositions.enumerated().map { i, position in
            let node = shadow("concert.shadow.band.\(i)", x: position.x, y: max(floor + 4, position.y - layout.bandSize * 0.42), width: layout.bandSize * 0.75, height: 8)
            node.alpha = 0.22
            return node
        }
        let flies = (0..<6).map { i -> SKShapeNode in
            let node = shape("concert.firefly.\(i)", path: CGPath(ellipseIn: CGRect(x: -2.5, y: -2.5, width: 5, height: 5), transform: nil), fill: UIColor(red: 1, green: 0.87, blue: 0.53, alpha: 1), z: -6.8)
            let lower = floor + 14
            let upper = max(lower, layout.size.height - 16)
            node.position = CGPoint(x: width * CGFloat(i + 1) / 7, y: lower + (upper - lower) * CGFloat((i * 3) % 7) / 6)
            node.userData = NSMutableDictionary(dictionary: ["homeX": node.position.x, "homeY": node.position.y])
            return node
        }
        let arch = CGMutablePath()
        arch.move(to: CGPoint(x: width * 0.17, y: floor))
        arch.addQuadCurve(to: CGPoint(x: width * 0.83, y: floor), control: CGPoint(x: width / 2, y: floor + layout.rigHeight * 1.25))
        let ring = shape("concert.climaxRing", path: arch, fill: .clear, stroke: UIColor(red: 1, green: 0.76, blue: 0.35, alpha: 1), z: -6.5)
        ring.lineWidth = 2
        ring.alpha = 0
        return Handles(root: root, fireflies: flies, fairyLights: lights, climaxRing: ring, fullBandGlow: glow, heroShadow: hero, bandShadows: shadows)
    }

    static func update(_ handles: Handles, layout: DrummerStageLayout, now: Double, energy: CGFloat, beatPhase: CGFloat, joinedMask: UInt8, reduced: Bool) {
        guard now.isFinite else { return }
        let energy = energy.isFinite ? min(1, max(0, energy)) : 0
        let allJoined = (joinedMask & 0x0F) == 0x0F
        for (i, light) in handles.fairyLights.enumerated() {
            let twinkle = reduced ? 0 : CGFloat(sin(now * 1.5 + Double(i) * .pi)) * 0.04
            light.alpha = min(1, max(0, 0.35 + energy * 0.45 + (allJoined ? 0.20 : 0) + twinkle))
        }
        for (i, fly) in handles.fireflies.enumerated() {
            guard let x = fly.userData?["homeX"] as? CGFloat, let y = fly.userData?["homeY"] as? CGFloat else { continue }
            let phase = now + Double(i) * 1.7
            fly.position = CGPoint(x: x + (reduced ? 0 : CGFloat(sin(phase)) * 6), y: max(layout.stageFloorY + 10, y + (reduced ? 0 : CGFloat(cos(phase)) * 5)))
            fly.alpha = 0.15 + energy * 0.45 + (allJoined ? 0.25 : 0)
        }
        let phase = beatPhase.isFinite ? beatPhase : 0
        handles.fullBandGlow.alpha = allJoined ? (reduced ? 0.26 : 0.22 + 0.08 * pow(sin(phase * .pi), 2)) : 0
        handles.climaxRing?.alpha = allJoined ? 0.55 : 0
        for (i, shadow) in handles.bandShadows.enumerated() {
            shadow.alpha = (joinedMask & UInt8(1 << i)) != 0 ? 0.42 : 0.22
        }
    }
}
