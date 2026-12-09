import AVFoundation
import BeatLabCore

/// DRUM-02 (A): one bar the dinosaur plays before the child's turn.
/// Audio-only demonstration: never creates a TimingSession, never judged,
/// never saved. Times use the same host-seconds clock as `PracticeStore.now()`.
struct DrummerDemoTiming: Equatable {
    /// Host seconds of the first demo step (audible time).
    let start: Double
    /// One bar of the lesson pattern; `.rest` steps are silent.
    let steps: [Stroke]
    /// Seconds per pattern step (60 / bpm / stepsPerBeat).
    let stepDuration: Double
    var duration: Double { Double(steps.count) * stepDuration }
    /// Step index sounding at `elapsed` seconds after `start`, if any.
    func step(at elapsed: Double) -> Int? {
        guard elapsed.isFinite, stepDuration > 0, elapsed >= 0, elapsed < duration else { return nil }
        return min(steps.count - 1, Int(elapsed / stepDuration))
    }
}
