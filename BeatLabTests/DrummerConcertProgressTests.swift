import XCTest
@testable import BeatLab
import BeatLabCore

@MainActor
final class DrummerConcertProgressTests: XCTestCase {
    func testDrummerHUDCollectionLabelCueAndSongProgressContract() {
        for (count, expected) in [(-1, "森林樂團 0/4"), (0, "森林樂團 0/4"), (1, "森林樂團 1/4"), (4, "森林樂團 4/4"), (9, "森林樂團 4/4")] {
            XCTAssertEqual(DrummerHUD.collectionLabel(joinedCount: count), expected)
        }
        XCTAssertEqual(DrummerHUD.conciseFriendCue(friendsJoined: 0, nextFriendName: nil, remaining: 0), "跟拍邀請森林朋友！")
        XCTAssertEqual(DrummerHUD.conciseFriendCue(friendsJoined: 1, nextFriendName: "小兔", remaining: 3), "再跟上 3 拍，小兔就會加入！")
        XCTAssertEqual(DrummerHUD.conciseFriendCue(friendsJoined: 4, nextFriendName: nil, remaining: 0), "全員大合奏中！")
        XCTAssertEqual(DrummerHUD.songProgressLabel, "曲目進度")
    }
    func testFloatingCueVisibility() {
        XCTAssertFalse(DrummerStageView.shouldShowFloatingCue(phase: .playing, isResuming: false))
        XCTAssertTrue(DrummerStageView.shouldShowFloatingCue(phase: .playing, isResuming: true))
        XCTAssertTrue(DrummerStageView.shouldShowFloatingCue(phase: .demo, isResuming: false))
        XCTAssertTrue(DrummerStageView.shouldShowFloatingCue(phase: .paused, isResuming: false))
        XCTAssertFalse(DrummerStageView.shouldShowFloatingCue(phase: .idle, isResuming: false))
        XCTAssertFalse(DrummerStageView.shouldShowFloatingCue(phase: .finished, isResuming: false))
    }
    private func snapshot(_ ids: [Int], alignment: Double = 0, late: Int? = nil) throws -> RhythmGameSnapshot {
        let targets = (0..<32).map { TimingTarget(id: $0, time: 104 + Double($0) * 0.5, stroke: .right) }
        var session = try TimingSession(targets: targets, calibrationOffset: alignment)
        for id in ids {
            session.tap(at: targets[id].time + alignment + (id == late ? 0.17 : 0))
        }
        return RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100,
                                  duration: 20.18, alignment: alignment, bpm: 60, subdivisions: 2)
    }

    func testAllHitsAndNoInput() throws {
        let all = DrummerConcertProgress(snapshot: try snapshot(Array(0..<32)), elapsed: 20)
        XCTAssertEqual(all.friendsJoined, 4)
        XCTAssertEqual(all.lastJoinedBar, 3)
        let none = DrummerConcertProgress(snapshot: try snapshot([]), elapsed: 20)
        XCTAssertEqual(none.friendsJoined, 0)
        XCTAssertNil(none.lastJoinedBar)
    }

    func testThresholdAndBarEnd() throws {
        let six = try snapshot(Array(0..<6))
        XCTAssertEqual(DrummerConcertProgress(snapshot: six, elapsed: 7.681).friendsJoined, 1)
        XCTAssertEqual(DrummerConcertProgress(snapshot: try snapshot(Array(0..<5)), elapsed: 7.681).friendsJoined, 0)
        let all = try snapshot(Array(0..<8))
        XCTAssertEqual(DrummerConcertProgress(snapshot: all, elapsed: 7.68).friendsJoined, 0)
        XCTAssertEqual(DrummerConcertProgress(snapshot: all, elapsed: 7.681).friendsJoined, 1)
    }

    func testLateHitAndAlignmentDelayBarEnd() throws {
        let late = try snapshot([0, 1, 2, 3, 4, 7], late: 7)
        XCTAssertEqual(DrummerConcertProgress(snapshot: late, elapsed: 7.66).friendsJoined, 0)
        XCTAssertEqual(DrummerConcertProgress(snapshot: late, elapsed: 7.681).friendsJoined, 1)
        let aligned = try snapshot(Array(0..<8), alignment: 0.2)
        XCTAssertEqual(DrummerConcertProgress(snapshot: aligned, elapsed: 7.8).friendsJoined, 0)
        XCTAssertEqual(DrummerConcertProgress(snapshot: aligned, elapsed: 7.881).friendsJoined, 1)
    }

    func testEnergyAndInvalidInputs() throws {
        let none = try snapshot([])
        let some = try snapshot([0, 1])
        let all = try snapshot([0, 1, 2, 3])
        XCTAssertEqual(DrummerConcertProgress(snapshot: all, elapsed: 3.99).energy, 0)
        let values = [none, some, all].map { DrummerConcertProgress(snapshot: $0, elapsed: 5.5).energy }
        XCTAssertEqual(values[0], 0.15, accuracy: 0.00001)
        XCTAssertLessThan(values[0], values[1])
        XCTAssertLessThan(values[1], values[2])
        XCTAssertEqual(values[2], 1, accuracy: 0.00001)
        for elapsed in [Double.nan, .infinity, -.infinity] {
            let result = DrummerConcertProgress(snapshot: all, elapsed: elapsed)
            XCTAssertEqual(result.friendsJoined, 0)
            XCTAssertNil(result.lastJoinedBar)
            XCTAssertEqual(result.energy, 0)
        }
        let missing = DrummerConcertProgress(snapshot: nil, elapsed: 20)
        XCTAssertEqual(missing.friendsJoined, 0)
        XCTAssertNil(missing.lastJoinedBar)
        XCTAssertEqual(missing.energy, 0)
    }
    func testSkippedBarIdentityMaskProjectsExactEarnedMembers() throws {
        let skipped = DrummerConcertProgress(snapshot: try snapshot(Array(8..<14)), elapsed: 11.7)
        XCTAssertEqual(skipped.joinedBars, [1]); XCTAssertEqual(skipped.joinedMask, 0b0010)
        XCTAssertEqual(skipped.currentBarIndex, 2); XCTAssertEqual(skipped.nextFriendName, DrummerConcertProgress.friends[2])
        let alternating = DrummerConcertProgress(snapshot: try snapshot(Array(0..<6) + Array(16..<22)), elapsed: 15.7)
        XCTAssertEqual(alternating.joinedBars, [0, 2]); XCTAssertEqual(alternating.joinedMask, 0b0101)
        XCTAssertEqual(alternating.currentBarIndex, 3); XCTAssertEqual(alternating.nextFriendName, DrummerConcertProgress.friends[3])
        let below = DrummerConcertProgress(snapshot: try snapshot(Array(8..<13)), elapsed: 11.7)
        XCTAssertEqual(below.joinedMask, 0)
    }

    func testEightBarLessonMapsTwoBarsPerFriendAndPreservesSeventyFivePercentRule() throws {
        let targets = (0..<64).map { TimingTarget(id: $0, time: 104 + Double($0) * 0.5, stroke: .right) }
        func makeSnapshot(_ ids: [Int]) throws -> RhythmGameSnapshot {
            var session = try TimingSession(targets: targets, calibrationOffset: 0)
            for id in ids { session.tap(at: targets[id].time) }
            return RhythmGameSnapshot(targets: targets, hits: session.hits, epoch: 100,
                                      duration: 36.18, alignment: 0, bpm: 60, subdivisions: 2)
        }
        let twelve = try makeSnapshot(Array(0..<12))
        let eight = try makeSnapshot(Array(0..<8))
        let afterFirstBar = DrummerConcertProgress(snapshot: eight, elapsed: 8.1)
        XCTAssertEqual(afterFirstBar.currentBarIndex, 0)
        XCTAssertEqual(afterFirstBar.currentBarAccepted, 8)
        XCTAssertEqual(afterFirstBar.currentBarRequired, 12)
        XCTAssertEqual(afterFirstBar.joinedMask, 0)
        XCTAssertEqual(DrummerConcertProgress(snapshot: twelve, elapsed: 11.68).joinedMask, 0)
        XCTAssertEqual(DrummerConcertProgress(snapshot: twelve, elapsed: 11.681).joinedMask, 0b0001)
        let eleven = try makeSnapshot(Array(0..<11))
        XCTAssertEqual(DrummerConcertProgress(snapshot: eleven, elapsed: 11.681).joinedMask, 0)
        let sparse = try makeSnapshot(Array(16..<28) + Array(48..<60))
        let result = DrummerConcertProgress(snapshot: sparse, elapsed: 36)
        XCTAssertEqual(result.joinedBars, [1, 3])
        XCTAssertEqual(result.joinedMask, 0b1010)
        XCTAssertEqual(result.lastJoinedBar, 3)
    }

}
