import Foundation
import BeatLabCore

/// DRUM-02 (B+C): the forest concert reacting to real matcher results only.
/// Pure projection of `RhythmGameSnapshot`; no new score, currency or save.
struct DrummerConcertProgress: Equatable {
    /// Forest friends who join the band, one per completed bar.
    static let friends = ["三角龍", "翼龍", "甲龍", "長頸龍"]
    /// Bars that have ended with enough accepted targets (C4 defines the rule).
    let friendsJoined: Int
    /// Bar index (0-based) of the most recent friend to join, if any.
    let lastJoinedBar: Int?
    /// 0...1 stage brightness: rises with accepted hits, dips on misses.
    let energy: Double

    /// Projects matcher results at the supplied presentation time.
    init(snapshot: RhythmGameSnapshot?, elapsed: Double) {
        guard let snapshot, elapsed.isFinite, snapshot.bpm > 0,
              snapshot.epoch.isFinite, snapshot.alignment.isFinite else {
            friendsJoined = 0; lastJoinedBar = nil; energy = 0
            return
        }
        let barDuration = 240.0 / Double(snapshot.bpm)
        let countIn = barDuration
        let now = snapshot.epoch + elapsed
        let accepted = snapshot.accepted
        let targets = snapshot.targets.filter { $0.time.isFinite }
        var joined: [Int] = []
        for bar in 0..<Self.friends.count {
            let start = snapshot.epoch + countIn + Double(bar) * barDuration
            let barTargets = targets.filter {
                let position = ($0.time - snapshot.epoch - countIn) / barDuration
                return position >= -1e-9 && floor(position + 1e-9) == Double(bar)
            }
            let end = barTargets.map(\.time).max().map {
                $0 + snapshot.alignment + TimingSession.matchingWindow
            } ?? (start + barDuration)
            if now > end + 1e-10, !barTargets.isEmpty,
               barTargets.filter({ accepted.contains($0.id) }).count * 4 >= barTargets.count * 3 {
                joined.append(bar)
            }
        }
        friendsJoined = joined.count
        lastJoinedBar = joined.last
        let due = targets.filter {
            let time = $0.time + snapshot.alignment
            return time <= now && time > now - barDuration
        }
        if due.isEmpty {
            energy = 0
        } else {
            let hits = due.filter { accepted.contains($0.id) }.count
            energy = 0.15 + 0.85 * Double(hits) / Double(due.count)
        }
    }
}
