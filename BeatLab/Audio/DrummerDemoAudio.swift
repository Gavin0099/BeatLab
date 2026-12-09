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

extension MetronomeAudio {
    /// C1 implements: schedule one bar of drum strokes (and an audible pulse)
    /// sample-accurately, starting the engine if needed. Returns nil when audio
    /// cannot play. Must not touch the RenderKernel used by judged practice.
    func playDrummerDemo(steps: [Stroke], stepsPerBeat: Int, bpm: Int) -> DrummerDemoTiming? { nil }
    /// C1 implements: stop demo audio immediately, leaving nothing scheduled.
    func stopDrummerDemo() {}
    /// C1 implements: free-play drum sound for a tap during the demo (not judged).
    @discardableResult
    func playDrummerDemoTap(_ stroke: Stroke) -> Bool { false }
}
