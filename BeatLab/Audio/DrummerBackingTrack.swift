import Foundation

/// Original four-bar accompaniment, synthesized before the render callback.
enum DrummerBackingTrack {
    static let maxPeak: Float = 0.19

    static func concertSamples(sampleRate: Double) -> [Float]? {
        samples(sampleRate: sampleRate, bars: 4)
    }

    static func demoSamples(sampleRate: Double) -> [Float]? {
        samples(sampleRate: sampleRate, bars: 1)
    }

    private static func samples(sampleRate: Double, bars: Int) -> [Float]? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate) else { return nil }
        let rate = Int(sampleRate)
        let count = bars * 4 * rate
        var result = [Float](repeating: 0, count: count)
        // C, Am, F, G7, resolving to C at the end of the fourth bar.
        let chords: [[Double]] = [[261.63, 329.63, 392.00], [220.00, 261.63, 329.63],
                                  [174.61, 220.00, 261.63], [196.00, 246.94, 293.66, 349.23]]
        let melody: [[Double]] = [[523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 440.00, 523.25],
                                   [440.00, 523.25, 659.25, 523.25, 587.33, 440.00, 392.00, 440.00],
                                   [440.00, 523.25, 659.25, 523.25, 392.00, 440.00, 523.25, 659.25],
                                   [392.00, 587.33, 659.25, 783.99, 587.33, 392.00, 523.25, 523.25]]
        let roots = [130.81, 110.00, 87.31, 98.00]
        var seed: UInt32 = 0x4254_4C42
        var peak: Float = 0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let bar = i / (rate * 4)
            let beatTime = t.truncatingRemainder(dividingBy: 1)
            let eighthTime = t.truncatingRemainder(dividingBy: 0.5)
            let eighth = (i % (rate * 4)) * 2 / rate
            let note = melody[bar][min(eighth, 7)]
            let malletEnvelope = min(1, eighthTime * 250) * exp(-eighthTime * 8)
            let mallet = malletEnvelope * (sin(2 * .pi * note * eighthTime) + 0.30 * sin(2 * .pi * note * 2.76 * eighthTime)) * 0.055
            let bassFrequency = roots[bar] * ((i / rate) % 4 < 2 ? 1 : 1.5)
            let bassTime = t.truncatingRemainder(dividingBy: 2)
            let bassPhase = 2 * Double.pi * bassFrequency * bassTime
            let bass = 0.035 * min(1, bassTime * 80) * exp(-bassTime * 2) * (sin(bassPhase) + 0.18 * sin(2 * bassPhase))
            let barTime = t.truncatingRemainder(dividingBy: 4)
            let padEnvelope = min(1, barTime * 4, (4 - barTime) * 4)
            let cadence = bar == 3 ? max(0, min(1, (barTime - 3) * 4)) : 0
            let currentPad = chords[bar].reduce(0.0) { $0 + sin(2 * .pi * $1 * t) }
            let resolvedPad = cadence > 0 ? chords[0].reduce(0.0) { $0 + sin(2 * .pi * $1 * t) } : 0
            let pad = (currentPad * (1 - cadence) + resolvedPad * cadence) * 0.006 * padEnvelope
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            let shaker = 0.003 * noise * min(1, eighthTime * 500) * exp(-eighthTime * 80)
            // Last two notes of the phrase imply the resolution while the pad settles.
            let resolution = bar == 3 && barTime >= 3 ? 0.010 * sin(2 * .pi * 261.63 * t) * sin(.pi * beatTime) : 0
            let fade = min(1, t / 0.008, Double(count - 1 - i) / (sampleRate * 0.012))
            result[i] = Float((mallet + bass + pad + shaker + resolution) * fade)
            peak = max(peak, abs(result[i]))
        }
        guard peak > 0, peak.isFinite else { return nil }
        let gain = Float(0.16) / peak
        for i in result.indices { result[i] *= gain }
        return result
    }
}
