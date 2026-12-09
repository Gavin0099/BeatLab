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

    /// C4 implements. Stub keeps the stage dark and the band empty.
    init(snapshot: RhythmGameSnapshot?, elapsed: Double) {
        friendsJoined = 0; lastJoinedBar = nil; energy = 0
    }
}
