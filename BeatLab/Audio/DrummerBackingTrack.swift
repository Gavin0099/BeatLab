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
        let sampleRate = Double(rate)
        var base = [Float](repeating: 0, count: count)
        var stems = Array(repeating: [Float](repeating: 0, count: count), count: 4)
        let roots = [130.81, 110.0, 87.31, 98.0]
        let melody = [[523.25, 659.25, 783.99, 659.25, 587.33, 523.25, 659.25, 523.25],
                      [659.25, 523.25, 659.25, 783.99, 587.33, 659.25, 523.25, 659.25],
                      [698.46, 523.25, 698.46, 880.0, 783.99, 698.46, 523.25, 698.46],
                      [783.99, 587.33, 698.46, 987.77, 783.99, 587.33, 698.46, 523.25]]
        let chords = [[261.63, 329.63, 392.0, 523.25], [261.63, 329.63, 440.0, 523.25],
                      [261.63, 349.23, 440.0, 523.25], [293.66, 349.23, 392.0, 493.88]]
        let metalFrequencies = rate <= 12_500 ? [2903.0, 3217.0, 3529.0] : [3200.0, 4730.0, 5900.0]
        var seed: UInt32 = 0x4254_4c42
        // Two band-pass stages keep the upper edge below Nyquist.
        let upper = min(6_000.0, sampleRate * 0.42)
        let center = sqrt(2_000 * upper)
        let q = center / (upper - 2_000)
        let omega = 2 * Double.pi * center / sampleRate
        let alpha = sin(omega) / (2 * q)
        let a0 = 1 + alpha
        let bp0 = alpha / a0
        let bp1 = -2 * cos(omega) / a0
        let bp2 = (1 - alpha) / a0
        let shakerDrive = 6 * max(1, sqrt(sampleRate / 48_000))
        let shakerGain = 0.0319 * min(1.25, max(1.0, pow(sampleRate / 48_000, 0.25)))
        let baseGain = coda ? 0.0415 : 0.041
        let ukeGain = coda ? 0.039 : 0.038
        var noiseX1 = 0.0, noiseX2 = 0.0, noiseY1 = 0.0, noiseY2 = 0.0
        var shapedX1 = 0.0, shapedX2 = 0.0, shapedY1 = 0.0, shapedY2 = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let bar = coda ? 0 : min(i / (rate * 4), 3)
            let eighthIndex = Int(t * 2)
            let e = t - Double(eighthIndex) * 0.5
            let beat = Int(t)
            let b = t - Double(beat)
            let fade = min(1.0, t / 0.008, Double(count - 1 - i) / (sampleRate * 0.012))
            let cadence = !coda && t >= 15
            let harmony = cadence ? 0 : bar
            let harmonyStart = cadence ? 15.0 : Double(bar * 4)
            let harmonyEnd: Double
            if coda { harmonyEnd = Double(seconds) }
            else if cadence { harmonyEnd = 16 }
            else { harmonyEnd = Double(bar * 4 + (bar == 3 ? 3 : 4)) }
            let harmonicTime = t - harmonyStart
            let harmonyFade = min(1, harmonicTime * 125, (harmonyEnd - t) * 125)
            let phase = 2 * Double.pi * roots[harmony] * harmonicTime
            let bass = 0.032 * (0.8 + 0.2 * min(1, b * 125, (1 - b) * 125) * exp(-b * 3)) *
                (0.40 * sin(phase) + 0.85 * sin(phase * 2) + 0.95 * sin(phase * 3))
            let chord = chords[harmony]
            var piano = 0.0
            for frequency in chord {
                let p = 2 * Double.pi * frequency * b
                piano += sin(p) * exp(-b * 3.0) * min(1, b * 350, (1 - b) * 350)
            }
            base[i] = Float(fade * baseGain * tanh((bass * harmonyFade + 0.025 * piano) / 0.020))
            let note = cadence ? (eighthIndex % 2 == 0 ? 523.25 : 659.25) : melody[bar][coda ? (eighthIndex % 2 == 0 ? 0 : 2) : eighthIndex % 8]
            let xphase = 2 * Double.pi * note * e
            let xyl = 0.065 * min(1, e * 500, (0.5 - e) * 500) * (sin(xphase) * exp(-e * 3) + 0.45 * sin(xphase * 2) * exp(-e * 9) + 0.22 * sin(xphase * 3) * exp(-e * 15))
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            let accent = eighthIndex % 2 == 1 ? 1.0 : (eighthIndex % 4 == 0 ? 0.85 : 0.65)
            let noiseInput = tanh(noise * 2) * accent * min(1, e * 350, (0.5 - e) * 350) * exp(-e * 2)
            let bandNoise = bp0 * (noiseInput - noiseX2) - bp1 * noiseY1 - bp2 * noiseY2
            noiseX2 = noiseX1
            noiseX1 = noiseInput
            noiseY2 = noiseY1
            noiseY1 = bandNoise
            let shaped = tanh(bandNoise * shakerDrive)
            let filteredShaker = bp0 * (shaped - shapedX2) - bp1 * shapedY1 - bp2 * shapedY2
            shapedX2 = shapedX1
            shapedX1 = shaped
            shapedY2 = shapedY1
            shapedY1 = filteredShaker
            let backbeat = beat % 2 == 1
            let pickup = eighthIndex % 4 == 3
            let jingleEnv = (backbeat ? min(1, b * 350, (1 - b) * 350) * exp(-b * 4) : 0) + (pickup ? 0.5 * min(1, e * 350, (0.5 - e) * 350) * exp(-e * 8) : 0)
            // Both banks stay below Nyquist throughout their supported rate ranges.
            var metal = 0.0
            for frequency in metalFrequencies {
                metal += sin(2 * .pi * frequency * t)
            }
            let tamb = 0.060 * jingleEnv * (metal * 0.55 + bandNoise) + (backbeat ? 0.032 * sin(2 * .pi * 260 * b) * exp(-b * 8) : 0)
            let strumAllowed = eighthIndex % 4 == 0 || eighthIndex % 4 == 3 || (!coda && eighthIndex == 30)
            var uke = 0.0
            if strumAllowed {
                for string in 0..<4 {
                    let age = e - Double(string) * 0.018
                    if age >= 0 {
                        let p = 2 * Double.pi * chord[string] * age
                        uke += (sin(p) + 0.45 * sin(2 * p) + 0.25 * sin(3 * p) + 0.12 * sin(4 * p)) * exp(-age * 2.5) * min(1, age * 500, (0.5 - e) * 500)
                    }
                }
            }
            stems[0][i] = Float(fade * 0.03168 * tanh(xyl / 0.018))
            stems[1][i] = Float(fade * shakerGain * filteredShaker)
            stems[2][i] = Float(fade * 0.035 * tanh(tamb / 0.010))
            stems[3][i] = Float(fade * ukeGain * tanh(uke * 0.030 / 0.012))
        }
        // The extrema cover every subset without rendering all sixteen mixes.
        var worstPeak: Float = 0
        for i in 0..<count {
            var positive = base[i]
            var negative = base[i]
            for stem in 0..<4 {
                positive += max(0, stems[stem][i])
                negative += min(0, stems[stem][i])
            }
            worstPeak = max(worstPeak, abs(positive), abs(negative))
        }
        let gain = min(1, (maxPeak - 0.002) / worstPeak)
        for i in 0..<count {
            base[i] *= gain
            for stem in 0..<4 { stems[stem][i] *= gain }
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
        let gain = Float(0.18) / peak
        for i in result.indices { result[i] *= gain }
        return result
    }
}
