import Foundation

struct DrummerBandStems: Equatable {
    let sampleRate: Double
    let base: [Float]
    let stems: [[Float]]
    let codaBase: [Float]
    let codaStems: [[Float]]

    func mix(mask: UInt8) -> [Float] { Self.sum(base, stems, mask) }
    func mixCoda(mask: UInt8) -> [Float] { Self.sum(codaBase, codaStems, mask) }

    private static func sum(_ base: [Float], _ stems: [[Float]], _ mask: UInt8) -> [Float] {
        var output = base
        for stem in 0..<4 where mask & (1 << stem) != 0 {
            for i in output.indices { output[i] += stems[stem][i] }
        }
        return output
    }
}

/// Original four-bar accompaniment, synthesized before the render callback.
enum DrummerBackingTrack {
    static let maxPeak: Float = 0.19

    static func concertSamples(sampleRate: Double) -> [Float]? {
        bandStems(sampleRate: sampleRate)?.mix(mask: 0x0f)
    }

    static func bandStems(sampleRate: Double) -> DrummerBandStems? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate) else { return nil }
        let rate = Int(sampleRate)
        let main = synthesize(rate: rate, seconds: 16, coda: false)
        let coda = synthesize(rate: rate, seconds: 2, coda: true)
        return DrummerBandStems(sampleRate: sampleRate, base: main.0, stems: main.1,
                                codaBase: coda.0, codaStems: coda.1)
    }

    private static func synthesize(rate: Int, seconds: Int, coda: Bool) -> ([Float], [[Float]]) {
        let count = rate * seconds
        var base = [Float](repeating: 0, count: count)
        var stems = Array(repeating: [Float](repeating: 0, count: count), count: 4)
        let roots = [130.81, 110.0, 87.31, 98.0]
        let melody = [[523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 440.0, 523.25],
                      [440.0, 523.25, 659.25, 523.25, 587.33, 440.0, 392.0, 440.0],
                      [440.0, 523.25, 659.25, 523.25, 392.0, 440.0, 523.25, 659.25],
                      [392.0, 587.33, 659.25, 783.99, 587.33, 392.0, 523.25, 523.25]]
        let chords = [[261.63, 329.63, 392.0, 523.25], [220.0, 261.63, 329.63, 440.0],
                      [174.61, 220.0, 261.63, 349.23], [196.0, 246.94, 293.66, 349.23]]
        var seed: UInt32 = 0x4254_4c42
        var previousNoise = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let bar = coda ? 0 : min(i / (rate * 4), 3)
            let eighthIndex = Int(t * 2)
            let e = t - Double(eighthIndex) * 0.5
            let beat = Int(t)
            let b = t - Double(beat)
            let fade = min(1.0, t / 0.008, Double(count - 1 - i) / (Double(rate) * 0.012))
            let phase = 2 * Double.pi * roots[bar] * t
            base[i] = Float(fade * 0.025 * (0.8 + 0.2 * exp(-b * 3)) * (sin(phase) + 0.15 * sin(phase * 2)))
            let note = melody[bar][coda ? (eighthIndex % 2 == 0 ? 0 : 2) : eighthIndex % 8]
            let xphase = 2 * Double.pi * note * e
            let xyl = 0.040 * min(1, e * 500) * (sin(xphase) * exp(-e * 4) + 0.32 * sin(xphase * 2.76) * exp(-e * 24) + 0.14 * sin(xphase * 5.4) * exp(-e * 40))
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            let highNoise = (noise - previousNoise) * 0.5
            previousNoise = noise
            let shaker = 0.075 * (eighthIndex % 2 == 0 ? 1.0 : 0.7) * highNoise * min(1, e * 700) * exp(-e * 18)
            let backbeat = beat % 2 == 1
            let pickup = eighthIndex % 4 == 3
            let jingleEnv = (backbeat ? exp(-b * 5) : 0) + (pickup ? 0.5 * exp(-e * 8) : 0)
            let metal = sin(2 * .pi * 3200 * t) + 0.7 * sin(2 * .pi * 4730 * t) + 0.5 * sin(2 * .pi * 6800 * t)
            let tamb = 0.0215 * jingleEnv * (metal + highNoise * 0.8) + (backbeat ? 0.014 * sin(2 * .pi * 180 * b) * exp(-b * 20) : 0)
            let strumIndex = Int(t * 2)
            let strumStart = Double(strumIndex) * 0.5
            let strumAllowed = strumIndex % 4 == 0 || strumIndex % 4 == 3
            var uke = 0.0
            if strumAllowed {
                for string in 0..<4 {
                    let age = t - strumStart - Double(string) * 0.018
                    if age >= 0 {
                        let p = 2 * Double.pi * chords[!coda && t >= 15 ? 0 : bar][string] * age
                        uke += (sin(p) + 0.35 * sin(2 * p) + 0.15 * sin(3 * p)) * exp(-age * 3.0) * min(1, age * 500)
                    }
                }
            }
            stems[0][i] = Float(fade * xyl)
            stems[1][i] = Float(fade * shaker)
            stems[2][i] = Float(fade * tamb)
            stems[3][i] = Float(fade * 0.015 * uke)
        }
        return (base, stems)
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
