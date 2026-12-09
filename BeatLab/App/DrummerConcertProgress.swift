import Foundation
import BeatLabCore

/// DRUM-02 (B+C): the forest concert reacting to real matcher results only.
/// Pure projection of `RhythmGameSnapshot`; no new score, currency or save.
struct DrummerConcertProgress: Equatable {
    /// Forest friends who join the band, one per completed bar.
    static let friends = ["三角龍", "翼龍", "甲龍", "長頸龍"]
    /// Bar indices (0..<4) whose friend has joined.
    let joinedBars: [Int]
    /// Bitmask of joined members (bit 0 = Triceratops, bit 1 = Pterodactyl, bit 2 = Ankylosaurus, bit 3 = Brachiosaurus).
    var joinedMask: UInt8 { Self.mask(forJoinedBars: joinedBars) }

    static func mask(forJoinedBars bars: [Int]) -> UInt8 {
        var result: UInt8 = 0
        for bar in bars where (0..<friends.count).contains(bar) {
            result |= UInt8(1 << bar)
        }
        return result
    }

    static func bars(fromMask mask: UInt8) -> [Int] {
        (0..<friends.count).filter { (mask & UInt8(1 << $0)) != 0 }
    }
    /// Active bar (0..<4) currently in progress, if any.
    let currentBarIndex: Int?
    /// Accepted hits so far in `currentBarIndex`.
    let currentBarAccepted: Int
    /// Minimum accepted hits needed in `currentBarIndex` for the next friend (ceil 75%).
    let currentBarRequired: Int
    /// Remaining hits needed in `currentBarIndex` to earn the next friend.
    var currentBarRemaining: Int { max(0, currentBarRequired - currentBarAccepted) }
    /// Name of the forest friend waiting for `currentBarIndex`, if any.
    var nextFriendName: String? {
        guard let bar = currentBarIndex, Self.friends.indices.contains(bar) else { return nil }
        return Self.friends[bar]
    }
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
            joinedBars = []; currentBarIndex = nil; currentBarAccepted = 0; currentBarRequired = 0
            friendsJoined = 0; lastJoinedBar = nil; energy = 0
            return
        }
        let barDuration = 240.0 / Double(snapshot.bpm)
        let countIn = barDuration
        let now = snapshot.epoch + elapsed
        let accepted = snapshot.accepted
        let targets = snapshot.targets.filter { $0.time.isFinite }
        var joined: [Int] = []
        var activeBar: Int? = nil
        var activeAccepted = 0
        var activeRequired = 0
        for bar in 0..<Self.friends.count {
            let start = snapshot.epoch + countIn + Double(bar) * barDuration
            let barTargets = targets.filter {
                let position = ($0.time - snapshot.epoch - countIn) / barDuration
                return position >= -1e-9 && floor(position + 1e-9) == Double(bar)
            }
            let end = barTargets.map(\.time).max().map {
                $0 + snapshot.alignment + TimingSession.matchingWindow
            } ?? (start + barDuration)
            let barHits = barTargets.filter({ accepted.contains($0.id) }).count
            if now > end + 1e-10, !barTargets.isEmpty,
               barHits * 4 >= barTargets.count * 3 {
                joined.append(bar)
            } else if activeBar == nil, now <= end + 1e-10, !barTargets.isEmpty {
                activeBar = bar
                activeAccepted = barHits
                activeRequired = (barTargets.count * 3 + 3) / 4
            }
        }
        joinedBars = joined
        currentBarIndex = activeBar
        currentBarAccepted = activeAccepted
        currentBarRequired = activeRequired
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
