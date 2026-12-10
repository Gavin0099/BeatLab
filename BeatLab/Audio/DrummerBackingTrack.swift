import Foundation

struct DrummerBandStems: Equatable {
    let sampleRate: Double
    let base: [Float]
    let stems: [[Float]]
    let codaBase: [Float]
    let codaStems: [[Float]]

    func mix(mask: UInt8) -> [Float] { Self.sum(base, stems, mask) }
    func mixCoda(mask: UInt8) -> [Float] { Self.sum(codaBase, codaStems, mask) }

    fileprivate static func sum(_ base: [Float], _ stems: [[Float]], _ mask: UInt8) -> [Float] {
        var output = base
        for stem in 0..<4 where mask & (1 << stem) != 0 {
            for i in output.indices { output[i] += stems[stem][i] }
        }
        return output
    }
}

/// Tempo-aware accompaniment, synthesized before the render callback.
enum DrummerBackingTrack {
    static let maxPeak: Float = 0.19

    static func concertSamples(sampleRate: Double, bpm: Int = 60, bars: Int = 4, style: DrummerMusicStyle = .forestMarch) -> [Float]? {
        bandStems(sampleRate: sampleRate, bpm: bpm, bars: bars, style: style)?.mix(mask: 0x0f)
    }

    static func bandStems(sampleRate: Double, bpm: Int = 60, bars: Int = 4, style: DrummerMusicStyle = .forestMarch) -> DrummerBandStems? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate), (30...240).contains(bpm),
              (1...16).contains(bars) else { return nil }
        let rate = Int(sampleRate)
        let beatDuration = 60.0 / Double(bpm)
        let mainCount = max(2, Int((Double(bars * 4) * beatDuration * sampleRate).rounded()))
        let codaCount = max(2, Int((2 * beatDuration * sampleRate).rounded()))
        let main = synthesize(rate: rate, count: mainCount, beatDuration: beatDuration, bars: bars, style: style, coda: false)
        let coda = synthesize(rate: rate, count: codaCount, beatDuration: beatDuration, bars: bars, style: style, coda: true)
        return DrummerBandStems(sampleRate: sampleRate, base: main.0, stems: main.1,
                                codaBase: coda.0, codaStems: coda.1)
    }

    private static func synthesize(rate: Int, count: Int, beatDuration: Double, bars: Int, style: DrummerMusicStyle, coda: Bool) -> ([Float], [[Float]]) {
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
        let profile: (roots: [Double], chords: [[Double]], motif: [Int], bass: [Double], shaker: [Double], tamb: [Double], strum: [Bool])
        switch style {
        case .forestMarch:
            profile = (
                roots: roots,
                chords: chords,
                motif: [0, 1, 2, 3, 4, 5, 6, 7],
                bass: [1, 1, 1, 1],
                shaker: [0.85, 1, 0.65, 1, 0.85, 1, 0.65, 1],
                tamb: [1, 1, 1, 1],
                strum: [true, false, false, true, true, false, false, true])
        case .dinoRock:
            profile = (
                roots: [98, 82.41, 130.81, 146.83],
                chords: [[196, 246.94, 293.66, 392], [164.81, 196, 246.94, 329.63], [261.63, 329.63, 392, 523.25], [293.66, 369.99, 440, 587.33]],
                motif: [0, 2, 1, 2, 3, 2, 1, 2],
                bass: [1.15, 0.9, 1.15, 0.9],
                shaker: [1, 0.85, 1, 0.85, 1, 0.85, 1, 0.85],
                tamb: [1, 1.35, 1, 1.35],
                strum: [true, true, true, true, true, true, true, true])
        case .jungleCarnival:
            profile = (
                roots: [87.31, 146.83, 116.54, 130.81],
                chords: [[174.61, 220, 261.63, 349.23], [293.66, 349.23, 440, 587.33], [233.08, 293.66, 349.23, 466.16], [261.63, 329.63, 392, 523.25]],
                motif: [0, 3, 1, 2, 1, 3, 2, 1],
                bass: [0.85, 1.15, 0.9, 1.2],
                shaker: [0.6, 1.3, 0.8, 1.2, 0.7, 1.4, 0.8, 1.1],
                tamb: [0.8, 1.15, 0.8, 1.3],
                strum: [false, true, true, true, false, true, true, true])
        case .funkGroove:
            profile = (
                roots: [146.83, 98, 110, 146.83],
                chords: [[293.66, 369.99, 440, 587.33], [196, 246.94, 293.66, 392], [220, 277.18, 329.63, 440], [293.66, 369.99, 440, 587.33]],
                motif: [0, 2, 3, 1, 2, 0, 3, 1],
                bass: [0.8, 1.2, 0.85, 1.1],
                shaker: [0.7, 1.1, 0.65, 1.2, 0.7, 1.1, 0.65, 1.2],
                tamb: [0.7, 1.15, 0.7, 1.15],
                strum: [false, true, false, true, false, true, false, true])
        case .forestAdventure:
            profile = (
                roots: [110, 164.81, 92.5, 146.83],
                chords: [[220, 277.18, 329.63, 440], [329.63, 415.3, 493.88, 659.25], [185, 220, 277.18, 369.99], [293.66, 369.99, 440, 587.33]],
                motif: [2, 3, 1, 2, 0, 3, 2, 1],
                bass: [1.1, 0.85, 1.05, 0.95],
                shaker: [0.9, 0.75, 1.1, 0.95, 0.8, 1.15, 0.7, 1.05],
                tamb: [1, 1.1, 0.85, 1.2],
                strum: [true, true, false, true, true, true, false, true])
        }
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
        let ukeGain = (coda ? 0.039 : 0.038) * (style == .funkGroove ? 1.1 : 1)
        var noiseX1 = 0.0, noiseX2 = 0.0, noiseY1 = 0.0, noiseY2 = 0.0
        var shapedX1 = 0.0, shapedX2 = 0.0, shapedY1 = 0.0, shapedY2 = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let beatPos = t / beatDuration
            let bar = coda ? 0 : min(Int(beatPos / 4), max(0, bars - 1))
            let eighthIndex = Int(beatPos * 2)
            let e = (beatPos * 2 - Double(eighthIndex)) * beatDuration / 2
            let beat = Int(beatPos)
            let b = (beatPos - Double(beat)) * beatDuration
            let fade = min(1.0, t / 0.008, Double(count - 1 - i) / (sampleRate * 0.012))
            let cadence = !coda && beatPos >= Double(bars * 4 - 1)
            let harmony = cadence ? 0 : bar % 4
            let harmonyStart = cadence ? Double(bars * 4 - 1) * beatDuration : Double(bar * 4) * beatDuration
            let harmonyEnd: Double
            if coda { harmonyEnd = Double(count) / sampleRate }
            else if cadence { harmonyEnd = Double(bars * 4) * beatDuration }
            else { harmonyEnd = Double(bar * 4 + (bar == bars - 1 ? 3 : 4)) * beatDuration }
            let harmonicTime = t - harmonyStart
            let harmonyFade = min(1, harmonicTime * 125, (harmonyEnd - t) * 125)
            let phase = 2 * Double.pi * profile.roots[harmony] * harmonicTime
            let accentFade = min(1, b * 125, (beatDuration - b) * 125)
            let bounce = 1 + (profile.bass[beat % 4] - 1) * accentFade
            let bass = bounce * 0.032 * (0.8 + 0.2 * min(1, b * 125, (beatDuration - b) * 125) * exp(-b * 3)) *
                (0.40 * sin(phase) + 0.85 * sin(phase * 2) + 0.95 * sin(phase * 3))
            let chord = profile.chords[harmony]
            var piano = 0.0
            for frequency in chord {
                let p = 2 * Double.pi * frequency * b
                piano += sin(p) * exp(-b * 3.0) * min(1, b * 350, (beatDuration - b) * 350)
            }
            base[i] = Float(fade * baseGain * tanh((bass * harmonyFade + 0.025 * piano) / 0.020))
            let note: Double
            if style == .forestMarch {
                note = cadence ? (eighthIndex % 2 == 0 ? 523.25 : 659.25) : melody[bar % 4][coda ? (eighthIndex % 2 == 0 ? 0 : 2) : eighthIndex % 8]
            } else {
                note = chord[profile.motif[eighthIndex % 8]] * 2
            }
            let xphase = 2 * Double.pi * note * e
            let xyl = 0.065 * min(1, e * 500, (beatDuration / 2 - e) * 500) * (sin(xphase) * exp(-e * 3) + 0.45 * sin(xphase * 2) * exp(-e * 9) + 0.22 * sin(xphase * 3) * exp(-e * 15))
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            var accent = profile.shaker[eighthIndex % 8]
            if style == .funkGroove && Int(beatPos * 4) % 2 == 1 { accent *= 1.3 }
            let noiseInput = tanh(noise * 2) * accent * min(1, e * 350, (beatDuration / 2 - e) * 350) * exp(-e * 2)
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
            let jingleEnv = (backbeat ? min(1, b * 350, (beatDuration - b) * 350) * exp(-b * 4) : 0) + (pickup ? 0.5 * min(1, e * 350, (beatDuration / 2 - e) * 350) * exp(-e * 8) : 0)
            // Both banks stay below Nyquist throughout their supported rate ranges.
            var metal = 0.0
            for frequency in metalFrequencies {
                metal += sin(2 * .pi * frequency * t)
            }
            let tamb = profile.tamb[beat % 4] * 0.060 * jingleEnv * (metal * 0.55 + bandNoise) + (backbeat ? 0.032 * sin(2 * .pi * 260 * b) * exp(-b * 8) : 0)
            let strumAllowed = profile.strum[eighthIndex % 8] ||
                (style == .forestMarch && !coda && eighthIndex == bars * 8 - 2)
            var uke = 0.0
            if strumAllowed {
                for string in 0..<4 {
                    let age = e - Double(string) * 0.018
                    if age >= 0 && (style != .funkGroove || age < 0.18) {
                        let p = 2 * Double.pi * chord[string] * age
                        let strum = sin(p) + 0.45 * sin(2 * p) + 0.25 * sin(3 * p) + 0.12 * sin(4 * p)
                        let decay = exp(-age * (style == .funkGroove ? 14 : 2.5))
                        let envelope = min(1, age * 500, (beatDuration / 2 - e) * 500)
                        let strumFade = style == .funkGroove ? min(1, (0.18 - age) * 200) : 1
                        uke += strum * decay * envelope * strumFade
                    }
                }
            }
            let xylVelocity = style == .jungleCarnival && eighthIndex % 2 == 0 ? 0.42 : 1.0
            stems[0][i] = Float(fade * xylVelocity * 0.03168 * tanh(xyl / 0.018))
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

    static func demoSamples(sampleRate: Double, bpm: Int = 60, style: DrummerMusicStyle = .forestMarch) -> [Float]? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate), (30...240).contains(bpm) else { return nil }
        let beatDuration = 60.0 / Double(bpm)
        let count = Int((4.0 * beatDuration * sampleRate).rounded())
        let (base, stems) = synthesize(rate: Int(sampleRate), count: count, beatDuration: beatDuration, bars: 1, style: style, coda: false)
        var samples = DrummerBandStems.sum(base, stems, 15)
        guard let peak = samples.map({ abs($0) }).max(), peak > 0, peak.isFinite else { return nil }
        let gain: Float = 0.18 / peak
        for i in samples.indices { samples[i] *= gain }
        return samples
    }
}
