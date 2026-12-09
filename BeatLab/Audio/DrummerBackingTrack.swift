import Foundation

/// DRUM-04E owned original 60 BPM 4/4 drummer accompaniment bed interface.
/// All PCM buffers are prepared outside the audio render callback and peak-bounded
/// for safe mixing via `BLDSPSetPracticeBed` (`<= 0.19`).
enum DrummerBackingTrack {
    static let maxPeak: Float = 0.19

    /// 4-bar (16 s at 60 BPM) mono Float32 backing bed for the judged drummer run.
    static func concertSamples(sampleRate: Double) -> [Float]? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate) else { return nil }
        return nil
    }

    /// 1-bar (4 s at 60 BPM) mono Float32 backing intro for the drummer demo bar.
    static func demoSamples(sampleRate: Double) -> [Float]? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate) else { return nil }
        return nil
    }
}
