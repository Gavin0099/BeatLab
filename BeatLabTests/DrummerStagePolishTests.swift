import XCTest
import SpriteKit
import UIKit
import BeatLabCore
@testable import BeatLab

@MainActor
final class DrummerStagePolishTests: XCTestCase {
    func testDecorativeSpotlightsAndFullBandGlowStayStrictlyAboveNoteLanes() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let scene = DrummerRhythmScene(size: size)
            scene.showActor = true
            scene.concertState = { (0x0F, 1.0) }
            scene.didMove(to: SKView()); scene.update(0)
            let layout = DrummerStageLayout(size: size, showActor: true)
            let topY = layout.topY
            let floorY = layout.stageFloorY
            XCTAssertGreaterThan(floorY, topY + 20)
            for name in ["concert.stageFloor", "concert.stageHorizon"] {
                let node = try XCTUnwrap(scene.childNode(withName: "//" + name) as? SKShapeNode)
                XCTAssertEqual(try XCTUnwrap(node.path).boundingBox.minY, floorY, accuracy: 0.001)
            }
            for index in 0..<2 {
                let beam = try XCTUnwrap(scene.childNode(withName: "concert.beam.\(index)") as? SKShapeNode)
                XCTAssertEqual(try XCTUnwrap(beam.path).boundingBox.minY, floorY, accuracy: 0.001)
                XCTAssertEqual(beam.alpha, 0.27, accuracy: 0.001)
            }
            let glow = try XCTUnwrap(scene.childNode(withName: "//concert.fullBandGlow") as? SKShapeNode)
            XCTAssertGreaterThanOrEqual(glow.position.y + (try XCTUnwrap(glow.path)).boundingBox.minY + 0.001, floorY)
            for index in 0..<4 {
                let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                let beam = try XCTUnwrap(friend.childNode(withName: "friend.beam") as? SKShapeNode)
                XCTAssertGreaterThanOrEqual(friend.position.y + (try XCTUnwrap(beam.path)).boundingBox.minY + 0.001, floorY)
            }
            for index in 0..<4 { XCTAssertNil(scene.childNode(withName: "lamp.\(index)")) }
            for (side, fraction) in [("left", CGFloat(0.25)), ("right", CGFloat(0.75))] {
                let approach = try XCTUnwrap(scene.childNode(withName: "approach.\(side)"))
                XCTAssertEqual(approach.position.x, size.width * fraction, accuracy: 0.001)
                XCTAssertEqual(approach.position.y, 66, accuracy: 0.001)
                let drum = try XCTUnwrap(scene.childNode(withName: "drum.\(side)") as? SKShapeNode)
                let bounds = try XCTUnwrap(drum.path).boundingBox
                XCTAssertEqual(bounds.midX, size.width * fraction, accuracy: 0.001)
                XCTAssertEqual(bounds.minY, 12, accuracy: 0.001)
                XCTAssertEqual(bounds.maxY, 68, accuracy: 0.001)
            }
        }
    }

    func testConcertProgressRemainingPlaceholder() {
        let empty = DrummerConcertProgress(snapshot: nil, elapsed: 0)
        XCTAssertNil(empty.currentBarIndex)
        XCTAssertEqual(empty.currentBarRemaining, 0)
    }

    private func texture(_ part: DrummerRigPart) -> SKTexture? {
        SKTexture(image: UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).image { context in
            UIColor.red.setFill(); context.cgContext.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        })
    }

    func testResponsiveRigAndKit() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let scene = DrummerRhythmScene(size: size); scene.rigTexture = texture; scene.didMove(to: SKView())
            let layout = DrummerStageLayout(size: size, showActor: true)
            let body = try XCTUnwrap(scene.childNode(withName: "drummer/drummer.rig/drummer.rig.body") as? SKSpriteNode)
            let heroHeight = layout.heroHeight
            XCTAssertEqual(body.size.height, heroHeight, accuracy: 0.001)
            let center = try XCTUnwrap(scene.childNode(withName: "drummer")).position
            XCTAssertEqual(center.y, layout.heroCenter.y, accuracy: 0.001)
            for (side, offset) in [("left", CGFloat(-58)), ("right", CGFloat(60))] {
                let head = try XCTUnwrap(scene.childNode(withName: "kit.head.\(side)") as? SKShapeNode)
                let rect = try XCTUnwrap(head.path).boundingBox
                XCTAssertEqual(rect.midX, center.x + offset * heroHeight / 140, accuracy: 0.001)
                XCTAssertEqual(rect.midY, center.y - 22 * heroHeight / 140, accuracy: 0.001)
            }
        }
    }

    func testMatchedAndDemoHeadReactionAndExtra() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left)]
        var session = try TimingSession(targets: targets)
        var now = 1.0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420)); scene.rigTexture = texture
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.elapsed = { now }; scene.didMove(to: SKView())
        let left = try XCTUnwrap(scene.childNode(withName: "kit.head.left") as? SKShapeNode)
        let right = try XCTUnwrap(scene.childNode(withName: "kit.head.right") as? SKShapeNode)
        scene.update(0); let normalColor = left.fillColor
        session.tap(at: 101); now = 1.09; scene.update(1)
        XCTAssertEqual(left.position.y, 0); XCTAssertEqual(right.position.y, 0)
        session.tap(at: 104); now = 4.09; scene.update(2)
        // DRUM-08H: the struck head squashes (yScale) and dips instead of a fixed 2.5 pt drop.
        XCTAssertLessThan(left.yScale, 0.95); XCTAssertEqual(right.yScale, 1); XCTAssertEqual(right.position.y, 0)
        XCTAssertNotEqual(left.fillColor, normalColor)
        scene.reduced = true; scene.update(3); XCTAssertEqual(left.position.y, 0)
        scene.reduced = false; scene.isDemo = { true }; scene.demo = { DrummerDemoTiming(start: 0, steps: [.right], stepDuration: 0.5) }
        scene.demoTime = { now }; now = 0.07; scene.update(4)
        XCTAssertLessThan(right.yScale, 0.95); XCTAssertEqual(left.yScale, 1); XCTAssertEqual(left.position.y, 0)
        scene.reduced = true; scene.update(5); XCTAssertEqual(right.position.y, 0)
    }

    func testFriendsFollowBeatAndFreeze() throws {
        var now = 0.0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demoTime = { now }; scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
        scene.concert = { (2, 0.5) }; scene.didMove(to: SKView()); scene.update(0)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.0")); let base = friend.position.y
        for index in 0..<4 { XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, index < 2 ? 1 : DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.0001) }
        now = 0.5; scene.update(1); XCTAssertGreaterThan(friend.position.y, base)
        let paused = friend.position; scene.update(999); XCTAssertEqual(friend.position, paused)
        scene.reduced = true; scene.update(2); XCTAssertEqual(friend.position.y, base, accuracy: 0.0001)
        now = 0.75; scene.update(3); XCTAssertEqual(friend.position.y, base, accuracy: 0.0001)
    }

    func testProgressProjectionsAndInvalidInputs() throws {
        let targets = (0..<32).map { TimingTarget(id: $0, time: 104 + Double($0) * 0.5, stroke: .right) }
        var session = try TimingSession(targets: targets)
        for id in 0..<6 { session.tap(at: targets[id].time) }
        let snapshot = RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 21, alignment: 0, bpm: 60, subdivisions: 2)
        let first = DrummerConcertProgress(snapshot: snapshot, elapsed: 5)
        XCTAssertEqual(first.currentBarIndex, 0); XCTAssertEqual(first.currentBarRemaining, 0); XCTAssertEqual(first.nextFriendName, DrummerConcertProgress.friends[0])
        let second = DrummerConcertProgress(snapshot: snapshot, elapsed: 7.7)
        XCTAssertEqual(second.joinedBars, [0]); XCTAssertEqual(second.currentBarIndex, 1); XCTAssertEqual(second.currentBarRemaining, 6); XCTAssertEqual(second.nextFriendName, DrummerConcertProgress.friends[1])
        let last = DrummerConcertProgress(snapshot: snapshot, elapsed: 20)
        XCTAssertNil(last.currentBarIndex); XCTAssertNil(last.nextFriendName); XCTAssertEqual(last.currentBarRemaining, 0)
        for elapsed in [Double.nan, .infinity, -.infinity] {
            let invalid = DrummerConcertProgress(snapshot: snapshot, elapsed: elapsed)
            XCTAssertNil(invalid.currentBarIndex); XCTAssertNil(invalid.nextFriendName); XCTAssertEqual(invalid.currentBarRemaining, 0)
        }
        XCTAssertNil(DrummerConcertProgress(snapshot: nil, elapsed: 0).nextFriendName)
    }
    func testForestFriendsSitInUpperPerformanceStageWithoutOccludingLanes() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            let scene = DrummerRhythmScene(size: size)
            scene.showActor = true; scene.didMove(to: SKView())
            let layout = DrummerStageLayout(size: size, showActor: true)
            let rigHeight = layout.rigHeight
            let topY = layout.topY
            for index in 0..<4 {
                let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                XCTAssertGreaterThan(friend.position.y, topY + 24)
                XCTAssertLessThanOrEqual(friend.position.y, size.height - 34)
                if index < 2 { XCTAssertLessThan(friend.position.x, size.width / 2) }
                else { XCTAssertGreaterThan(friend.position.x, size.width / 2) }
                if index == 0 || index == 2 {
                    XCTAssertGreaterThan(abs(friend.position.x - size.width / 2), rigHeight * 0.30)
                }
            }
        }
    }

    func testDramaticJoinMomentPopsScaleLeapsAndBurstsStarsAndRespectsReduceMotion() throws {
        var now = 4.0
        var mask: UInt8 = 0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demoTime = { now }
        scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
        scene.concertState = { (mask, 0.5) }
        scene.didMove(to: SKView()); scene.update(0)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.0"))
        let burst = try XCTUnwrap(friend.childNode(withName: "friend.burst.0"))
        let baseY = friend.position.y
        mask = 1; scene.update(1)
        now = 4.35; scene.update(2)
        let group = friend.childNode(withName: "//band.rig.group")
        XCTAssertGreaterThan(friend.xScale * (group?.xScale ?? 1), 1.1)
        XCTAssertGreaterThan(friend.position.y + (group?.position.y ?? 0), baseY + 2)
        XCTAssertGreaterThan(burst.alpha, 0.3)
        XCTAssertGreaterThan(hypot(burst.position.x, burst.position.y), 0)
        scene.reduced = true; scene.update(3)
        XCTAssertEqual(friend.xScale, 1, accuracy: 0.001)
        XCTAssertEqual(friend.position.y, baseY, accuracy: 0.001)
        XCTAssertEqual(burst.alpha, 0)
        scene.reduced = false; now = 5.2; scene.update(4)
        XCTAssertEqual(friend.xScale, 1, accuracy: 0.001)
        XCTAssertEqual(burst.alpha, 0)
    }

    func testForestBandMemberJoinEntranceAndFallback() throws {
        var now = 4.0
        var joined = 0
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.bandRigTexture = { _, _ in nil }
        scene.isDemo = { true }; scene.demoTime = { now }
        scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
        scene.concert = { (joined, 0.5) }
        scene.didMove(to: SKView()); scene.update(0)
        let friend = try XCTUnwrap(scene.childNode(withName: "friend.0"))
        let halo = try XCTUnwrap(friend.childNode(withName: "friend.halo"))
        let base = friend.position.y
        for index in 0..<4 {
            XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.001)
        }
        joined = 1; scene.update(1)
        XCTAssertEqual(friend.alpha, 1, accuracy: 0.001); XCTAssertFalse(halo.isHidden)
        now = 4.2; scene.update(2)
        XCTAssertGreaterThan(halo.xScale, 1); XCTAssertGreaterThan(friend.position.y, base)
        now = 5.0; scene.update(3); XCTAssertEqual(halo.xScale, 1, accuracy: 0.001)
        scene.reduced = true; now = 4.2; scene.update(4)
        XCTAssertEqual(halo.xScale, 1, accuracy: 0.001); XCTAssertEqual(friend.position.y, base, accuracy: 0.001)
        joined = 0; scene.update(5)
        XCTAssertEqual(friend.alpha, DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.001); XCTAssertTrue(halo.isHidden)
    }

    func testDrummerMissCueIsConciseSinglePhrase() {
        XCTAssertEqual(DrummerStageView.missCueText, "接下一拍")
    }

    func testGameResultViewResolvesExactMemberIdentityForSkippedAndFullBand() {
        func resolve(_ bars: Set<Int>?, _ count: Int?) -> Set<Int>? {
            GameResultView.resolvedJoinedBars(joinedBars: bars, fallbackCount: count)
        }
        XCTAssertNil(resolve(nil, nil))
        let empty = resolve([], 0)!
        XCTAssertEqual(empty, [])
        XCTAssertEqual(GameResultView.concertHeadline(for: empty), "森林朋友等著和你一起演奏！")
        let skipped = resolve([1], 1)!
        XCTAssertEqual(skipped, [1]); XCTAssertTrue(skipped.contains(1)); XCTAssertFalse(skipped.contains(0))
        XCTAssertEqual(GameResultView.concertHeadline(for: skipped), "太棒了！森林朋友來一起演奏！")
        let noncontiguous = resolve([0, 2], nil)!
        XCTAssertEqual(noncontiguous, [0, 2])
        XCTAssertTrue(noncontiguous.contains(0)); XCTAssertTrue(noncontiguous.contains(2))
        XCTAssertFalse(noncontiguous.contains(1)); XCTAssertFalse(noncontiguous.contains(3))
        let full = resolve([0, 1, 2, 3], nil)!
        XCTAssertEqual(full, [0, 1, 2, 3])
        XCTAssertEqual(GameResultView.concertHeadline(for: full), "森林樂團全員大合奏完成！")
        XCTAssertEqual(resolve([-1, 1, 4, 99], nil), [1])
        XCTAssertEqual(resolve(nil, 2), [0, 1])
        XCTAssertEqual(resolve(nil, -3), [])
        XCTAssertEqual(resolve(nil, 9), [0, 1, 2, 3])
    }

    func testConcertResultTitleHonestyAcrossStarsAndBandCounts() {
        XCTAssertEqual(GameResultView.concertResultTitle(stars: 3, joinedCount: 4, comparison: false), "森林音樂會大合奏成功！")
        XCTAssertEqual(GameResultView.concertResultTitle(stars: 1, joinedCount: 2, comparison: false), "森林音樂會演出成功！")
        XCTAssertEqual(GameResultView.concertResultTitle(stars: 0, joinedCount: 0, comparison: true), "再聽一次，再演奏一次！")
        XCTAssertEqual(GameResultView.concertResultTitle(stars: 0, joinedCount: 2, comparison: true), "森林音樂會完成！")
        XCTAssertEqual(GameResultView.concertResultTitle(stars: 0, joinedCount: 4, comparison: false), "再聽一次，再演奏一次！")
    }

    func testGameResultFriendBadgeAssetNameContract() {
        for member in ForestBandMember.allCases {
            XCTAssertEqual(GameResultView.friendBadgeAssetName(for: member, joined: true), member.happyAssetName)
            XCTAssertEqual(GameResultView.friendBadgeAssetName(for: member, joined: false), member.baseAssetName)
        }
    }

    func testAllFourJoinedBandMembersHaveNonOverlappingUpperStageLayout() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            for showActor in [true, false] {
                let scene = DrummerRhythmScene(size: size)
                scene.showActor = showActor
                scene.rigTexture = texture
                scene.bandRigTexture = { _, _ in self.texture(.body) }
                scene.isDemo = { true }; scene.demoTime = { 4.25 }
                scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 2) }
                scene.concert = { (4, 1.0) }
                scene.didMove(to: SKView()); scene.update(0); scene.update(1)
                var positions: [CGPoint] = []
                for index in 0..<4 {
                    let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                    let rig = try XCTUnwrap(friend.childNode(withName: "band.rig.\(index)"))
                    XCTAssertEqual(friend.alpha, 1, accuracy: 0.0001)
                    XCTAssertFalse(try XCTUnwrap(rig.childNode(withName: "//band.rig.happy")).isHidden)
                    XCTAssertTrue(try XCTUnwrap(rig.childNode(withName: "//band.rig.base")).isHidden)
                    XCTAssertNotEqual(try XCTUnwrap(rig.childNode(withName: "//band.rig.instrument")).zRotation, 0)
                    XCTAssertTrue(friend.position.x.isFinite && friend.position.y.isFinite)
                    if showActor {
                        let topY = DrummerStageLayout(size: size, showActor: true).topY
                        XCTAssertGreaterThan(friend.position.y, topY + 24)
                        XCTAssertLessThanOrEqual(friend.position.y, size.height - 34)
                    }
                    positions.append(friend.position)
                }
                if showActor {
                    let hero = try XCTUnwrap(scene.childNode(withName: "drummer")).position
                    for (a, b) in [(0, 1), (2, 3)] {
                        XCTAssertGreaterThan(positions[b].y, positions[a].y)
                        XCTAssertGreaterThan(hypot(positions[a].x - positions[b].x, positions[a].y - positions[b].y), 45)
                        XCTAssertGreaterThan(hypot(positions[b].x - hero.x, positions[b].y - hero.y), 75)
                    }
                }
            }
        }
    }

    func testRapidConsecutiveHitsKeepAllBandRigsDeterministicAndReduceMotionSafe() throws {
        let targets = (0..<16).map { TimingTarget(id: $0, time: 100 + Double($0) * 0.25, stroke: $0.isMultiple(of: 2) ? .left : .right) }
        var session = try TimingSession(targets: targets)
        var now = 0.0
        var joined = 4
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.rigTexture = texture; scene.bandRigTexture = { _, _ in self.texture(.body) }
        scene.elapsed = { now }; scene.concert = { (joined, 1.0) }
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 5, alignment: 0, bpm: 120, subdivisions: 2) }
        scene.didMove(to: SKView())
        func transforms() throws -> [[CGFloat]] {
            try (0..<4).map { index in
                let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                let rig = try XCTUnwrap(friend.childNode(withName: "band.rig.\(index)"))
                let group = try XCTUnwrap(rig.childNode(withName: "band.rig.group"))
                let instrument = try XCTUnwrap(rig.childNode(withName: "//band.rig.instrument"))
                return [friend.position.x, friend.position.y, friend.xScale, friend.yScale, friend.zRotation,
                        rig.position.x, rig.position.y, rig.xScale, rig.yScale, rig.zRotation,
                        group.position.x, group.position.y, group.xScale, group.yScale, group.zRotation,
                        instrument.position.x, instrument.position.y, instrument.xScale, instrument.yScale, instrument.zRotation]
            }
        }
        for step in 0...80 {
            now = Double(step) * 0.05
            if step % 5 == 0 && step / 5 < targets.count { session.tap(at: targets[step / 5].time) }
            scene.update(Double(step))
            XCTAssertTrue(try transforms().flatMap { $0 }.allSatisfy(\.isFinite))
        }
        let frozen = try transforms()
        scene.update(999); XCTAssertEqual(try transforms(), frozen)
        scene.reduced = true; now += 0.125; scene.update(1000)
        for index in 0..<4 {
            let rig = try XCTUnwrap(scene.childNode(withName: "friend.\(index)/band.rig.\(index)"))
            XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "band.rig.group")).position, .zero)
            XCTAssertEqual(try XCTUnwrap(rig.childNode(withName: "//band.rig.instrument")).zRotation, 0)
        }
        joined = 0; now = 0; scene.update(1001)
        XCTAssertTrue(try transforms().flatMap { $0 }.allSatisfy(\.isFinite))
        for index in 0..<4 { XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.0001) }
    }

    func testBandProportionsSpotlightsNotesAndFullBandClimax() throws {
        for size in [CGSize(width: 320, height: 420), CGSize(width: 390, height: 600)] {
            var now = 0.0
            var joined = 0
            let scene = DrummerRhythmScene(size: size)
            scene.bandRigTexture = { _, _ in SKTexture() }
            scene.isDemo = { true }; scene.demoTime = { now }
            scene.demo = { DrummerDemoTiming(start: 0, steps: [.left], stepDuration: 1) }
            scene.concert = { (joined, 0.5) }; scene.didMove(to: SKView()); scene.update(0)
            let bandSize = DrummerStageLayout(size: size, showActor: true).bandSize
            let friend = try XCTUnwrap(scene.childNode(withName: "friend.0"))
            let sprite = try XCTUnwrap(friend.childNode(withName: "//band.rig.base") as? SKSpriteNode)
            XCTAssertGreaterThanOrEqual(sprite.size.height / bandSize, 0.9)
            XCTAssertLessThanOrEqual(sprite.size.height / bandSize, 1.1)
            let beam = try XCTUnwrap(friend.childNode(withName: "friend.beam"))
            let note = try XCTUnwrap(friend.childNode(withName: "friend.note"))
            let halo = try XCTUnwrap(friend.childNode(withName: "friend.halo"))
            let glow = try XCTUnwrap(scene.childNode(withName: "//concert.fullBandGlow"))
            let label = try XCTUnwrap(scene.childNode(withName: "friend.joined") as? SKLabelNode)
            XCTAssertTrue(beam.isHidden); XCTAssertEqual(note.alpha, 0); XCTAssertEqual(glow.alpha, 0)
            XCTAssertEqual(friend.alpha, DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.001)
            joined = 1; now = 0.5; scene.update(1)
            XCTAssertFalse(beam.isHidden); XCTAssertGreaterThan(note.alpha, 0.8)
            XCTAssertTrue(try XCTUnwrap(scene.childNode(withName: "friend.1/friend.beam")).isHidden)
            XCTAssertTrue(label.text?.contains("三角龍") == true); XCTAssertTrue(label.text?.contains("木琴") == true)
            joined = 4; scene.update(2)
            XCTAssertGreaterThan(glow.alpha, 0.2)
            for index in 0..<4 { XCTAssertFalse(try XCTUnwrap(scene.childNode(withName: "friend.\(index)/friend.beam")).isHidden) }
            XCTAssertEqual(label.text, "森林樂團全員到齊！")
            scene.reduced = true; scene.update(3)
            XCTAssertEqual(note.alpha, 0); XCTAssertEqual(halo.xScale, 1, accuracy: 0.001)
        }
    }

    func testSceneLightsExactEarnedMemberOnSkippedBars() throws {
        var mask: UInt8 = 0b0010
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.isDemo = { true }; scene.demoTime = { 0.5 }; scene.concertState = { (mask, 0.7) }
        scene.didMove(to: SKView()); scene.update(0)
        func check(_ index: Int, _ joined: Bool) throws {
            XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)")).alpha, joined ? 1 : DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.001)
            XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "friend.\(index)/friend.beam")).isHidden, !joined)
        }
        try check(0, false); try check(1, true)
        let label = try XCTUnwrap(scene.childNode(withName: "friend.joined") as? SKLabelNode)
        XCTAssertTrue(label.text?.contains("翼龍") == true); XCTAssertTrue(label.text?.contains("沙鈴") == true)
        mask = 0b0101; scene.update(1)
        for index in 0..<4 { try check(index, index == 0 || index == 2) }
        let glow = try XCTUnwrap(scene.childNode(withName: "//concert.fullBandGlow"))
        let partialGlow = glow.alpha
        XCTAssertGreaterThan(partialGlow, 0)
        mask = 0b1111; scene.update(2)
        XCTAssertGreaterThan(glow.alpha, partialGlow); XCTAssertEqual(label.text, "森林樂團全員到齊！")
        mask = 0; scene.update(3)
        XCTAssertEqual(glow.alpha, 0)
        for index in 0..<4 { try check(index, false) }
    }

    func testPerfectEarlyExtraVisualDifferentiationAndStreakEncouragement() throws {
        let targets = (0..<5).map { TimingTarget(id: $0, time: 104 + Double($0), stroke: .left) }
        var session = try TimingSession(targets: targets)
        var now = 4.05
        let scene = DrummerRhythmScene(size: CGSize(width: 320, height: 420))
        scene.elapsed = { now }; scene.pressedStroke = { .left }
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 12, alignment: 0, bpm: 60) }
        scene.didMove(to: SKView())
        let halo = try XCTUnwrap(scene.childNode(withName: "strike.left") as? SKShapeNode)
        let pool = try XCTUnwrap(scene.childNode(withName: "performerStage"))
        session.tap(at: 104); scene.update(0)
        let gold = halo.strokeColor
        session.tap(at: 104.4); now = 4.5; scene.update(1)
        XCTAssertNotEqual(halo.strokeColor, gold)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "spark.left.0")).alpha, 0)
        XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: "comboNumber")).alpha, 0)
        session.tap(at: 104.85); now = 4.9; scene.update(2)
        XCTAssertNotEqual(halo.strokeColor, gold)
        var perfects = try TimingSession(targets: targets)
        for time in [104.0, 105.0, 106.0] { perfects.tap(at: time) }
        session = perfects; now = 6.3; scene.update(3)
        let before = pool.alpha
        perfects.tap(at: 107); session = perfects; now = 7.3; scene.update(4)
        XCTAssertGreaterThan(pool.alpha, before)
        let frozen = pool.alpha; scene.update(999); XCTAssertEqual(pool.alpha, frozen)
        scene.reduced = true; scene.update(6); let staticAlpha = pool.alpha
        now = 7.4; scene.update(7); XCTAssertEqual(pool.alpha, staticAlpha, accuracy: 0.001)
    }

    func testCountInRemainingBeatsUsesTempoInsteadOfHardcodedFourSeconds() {
        for (bpm, values) in [(60, [(0.0, 4), (1.2, 3), (3.9, 1)]), (120, [(0.0, 4), (0.6, 3), (1.9, 1)])] {
            for (elapsed, expected) in values {
                XCTAssertEqual(DrummerStageView.countInRemainingBeats(elapsed: elapsed, bpm: bpm), expected)
            }
            XCTAssertNil(DrummerStageView.countInRemainingBeats(elapsed: bpm == 60 ? 4 : 2, bpm: bpm))
        }
        for elapsed in [-1.0, Double.nan, .infinity] {
            XCTAssertNil(DrummerStageView.countInRemainingBeats(elapsed: elapsed, bpm: 60))
        }
    }

    func testSceneIgnoresSubPointResizePreservesJoinedStateAndResetsCleanlyAcross20Restarts() throws {
        var mask: UInt8 = 0
        var now = 0.0
        var epoch = 100.0
        var session = try TimingSession(targets: [TimingTarget(id: 0, time: epoch + 1, stroke: .left)])
        let scene = DrummerRhythmScene(size: CGSize(width: 390, height: 600))
        scene.elapsed = { now }; scene.concertState = { (mask, 0.5) }
        scene.snapshot = { RhythmGameSnapshot(targets: [TimingTarget(id: 0, time: epoch + 1, stroke: .left)], hits: session.hits, epoch: epoch, duration: 10, alignment: 0, bpm: 60) }
        scene.didMove(to: SKView()); scene.update(0)
        XCTAssertEqual(scene.rebuildCount, 1)
        scene.size = CGSize(width: 390.4, height: 599.7); scene.update(1)
        XCTAssertEqual(scene.rebuildCount, 1)
        mask = 3; now = 1; scene.update(1.5)
        scene.size = CGSize(width: 375, height: 560); scene.update(2)
        XCTAssertEqual(scene.rebuildCount, 2)
        for index in 0..<2 {
            let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
            XCTAssertEqual(friend.alpha, 1); XCTAssertEqual(friend.xScale, 1)
            XCTAssertEqual(try XCTUnwrap(friend.childNode(withName: "friend.burst.0")).alpha, 0)
        }
        for run in 0..<20 {
            epoch = 100 + Double(run * 30)
            let targets = [TimingTarget(id: 0, time: epoch + 1, stroke: .left)]
            session = try TimingSession(targets: targets); session.tap(at: epoch + 1)
            mask = 15; now = 1.1; scene.update(Double(run * 2 + 3))
            epoch += 20; session = try TimingSession(targets: [TimingTarget(id: 0, time: epoch + 1, stroke: .left)])
            mask = 0; now = 0; scene.update(Double(run * 2 + 4))
            for index in 0..<4 {
                let friend = try XCTUnwrap(scene.childNode(withName: "friend.\(index)"))
                XCTAssertEqual(friend.alpha, DrummerRhythmScene.unjoinedFriendAlpha, accuracy: 0.0001)
                XCTAssertTrue([friend.position.x, friend.position.y, friend.xScale, friend.yScale, friend.zRotation].allSatisfy(\.isFinite))
            }
            for name in ["spark.left.0", "spark.right.0", "judge.left", "judge.right", "miss.left", "miss.right", "comboNumber", "comboCaption"] {
                XCTAssertEqual(try XCTUnwrap(scene.childNode(withName: name)).alpha, 0)
            }
        }
    }

    func testHitFeelPreGlowPressSquashSinglePulseAndOutOfLaneJudgements() throws {
        let target = TimingTarget(id: 0, time: 101, stroke: .left)
        var session = try TimingSession(targets: [target])
        var now = 0.85
        let scene = DrummerRhythmScene(size: CGSize(width: 390, height: 600))
        scene.elapsed = { now }; scene.pressedStroke = { .left }
        scene.snapshot = { RhythmGameSnapshot(targets: [target], hits: session.hits, epoch: 100, duration: 5, alignment: 0, bpm: 120) }
        scene.didMove(to: SKView()); scene.update(0)
        XCTAssertNotNil(scene.childNode(withName: "concert.backdrop"))
        XCTAssertNotNil(scene.childNode(withName: "//concert.forest.far"))
        let layout = DrummerStageLayout(size: scene.size, showActor: true)
        for name in ["judge.left", "judge.right", "miss.left", "miss.right"] {
            let node = try XCTUnwrap(scene.childNode(withName: name))
            XCTAssertGreaterThan(node.position.x, layout.leftLaneX + layout.laneWidth / 2)
            XCTAssertLessThan(node.position.x, layout.rightLaneX - layout.laneWidth / 2)
        }
        XCTAssertGreaterThan(try XCTUnwrap(scene.childNode(withName: "approach.left")).alpha, 0.3)
        session.tap(at: 101); now = 1; scene.update(1)
        let head = try XCTUnwrap(scene.childNode(withName: "head.left"))
        let ring = try XCTUnwrap(scene.childNode(withName: "strike.left") as? SKShapeNode)
        XCTAssertLessThan(head.yScale, 0.95)
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        XCTAssertTrue(ring.strokeColor.getRed(&red, green: &green, blue: &blue, alpha: &alpha))
        XCTAssertEqual(red, 1, accuracy: 0.001); XCTAssertEqual(green, 0.84, accuracy: 0.001)
        XCTAssertEqual(blue, 0.30, accuracy: 0.001); XCTAssertEqual(alpha, 1, accuracy: 0.001)
        XCTAssertGreaterThan(ring.alpha, 0)
        scene.reduced = true; scene.update(2)
        XCTAssertEqual(head.yScale, 1); XCTAssertEqual(head.xScale, 1)
        now = 1.3; scene.update(3)
        XCTAssertEqual(ring.alpha, 0)
    }

    func testDrum06PerfectEarlyAndExtraSparkCounts() throws {
        let targets = [TimingTarget(id: 0, time: 104, stroke: .left), TimingTarget(id: 1, time: 106, stroke: .left)]
        var session = try TimingSession(targets: targets)
        var now = 4.05
        let scene = DrummerRhythmScene(size: CGSize(width: 390, height: 600))
        scene.elapsed = { now }; scene.pressedStroke = { .left }
        scene.snapshot = { RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100, duration: 10, alignment: 0, bpm: 60) }
        scene.didMove(to: SKView())
        func visibleSparks() throws -> Int {
            try (0..<12).filter { try XCTUnwrap(scene.childNode(withName: "spark.left.\($0)")).alpha > 0 }.count
        }
        session.tap(at: 104); scene.update(0)
        let perfectCount = try visibleSparks(); XCTAssertEqual(perfectCount, 12)
        for index in 0..<12 { XCTAssertGreaterThan(try XCTUnwrap(scene.childNode(withName: "spark.left.\(index)")).alpha, 0) }
        session.tap(at: 104.1); now = 4.11; scene.update(1)
        XCTAssertEqual(try visibleSparks(), 0)
        session.tap(at: 105.85); now = 5.9; scene.update(2)
        let earlyCount = try visibleSparks(); XCTAssertEqual(earlyCount, 6)
        for index in 0..<12 {
            let alpha = try XCTUnwrap(scene.childNode(withName: "spark.left.\(index)")).alpha
            if index.isMultiple(of: 2) { XCTAssertGreaterThan(alpha, 0) } else { XCTAssertEqual(alpha, 0) }
        }
        XCTAssertGreaterThan(perfectCount, earlyCount); XCTAssertGreaterThan(earlyCount, 0)
    }

}
