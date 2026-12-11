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

private struct DrumFilter {
    let b0: Double, b1: Double, b2: Double, a1: Double, a2: Double
    var z1 = 0.0, z2 = 0.0
    init(rate: Double, frequency: Double, highpass: Bool) {
        let w = 2 * Double.pi * frequency / rate
        let c = cos(w), alpha = sin(w) / sqrt(2.0), a0 = 1 + alpha
        b0 = (highpass ? 1 + c : 1 - c) / (2 * a0)
        b1 = (highpass ? -(1 + c) : 1 - c) / a0
        b2 = b0; a1 = -2 * c / a0; a2 = (1 - alpha) / a0
    }
    mutating func process(_ x: Double) -> Double {
        let y = b0 * x + z1
        z1 = b1 * x - a1 * y + z2; z2 = b2 * x - a2 * y
        return y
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
        var main = synthesize(rate: rate, count: mainCount, beatDuration: beatDuration, bars: bars, style: style, coda: false)
        var coda = synthesize(rate: rate, count: codaCount, beatDuration: beatDuration, bars: bars, style: style, coda: true)
        normalize(&main, &coda)
        return DrummerBandStems(sampleRate: sampleRate, base: main.0, stems: main.1,
                                codaBase: coda.0, codaStems: coda.1)
    }

    private static func synthesize(rate: Int, count: Int, beatDuration: Double, bars: Int, style: DrummerMusicStyle, coda: Bool) -> ([Float], [[Float]]) {
        let sampleRate = Double(rate)
        let slowTempoScale = min(1, 1 / beatDuration)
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
                strum: [true, true, false, true, true, true, false, true])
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
        let metalScale = min(1, sampleRate * 0.419 / 7600)
        let metalFrequencies = [4100.0, 5700.0, 7600.0].map { $0 * metalScale }
        var seed: UInt32 = 0x4254_4c42
        // Two band-pass stages keep the upper edge below Nyquist.
        let upper = min(5_500.0, sampleRate * 0.419)
        let center = sqrt(2_000 * upper)
        let q = center / (upper - 2_000)
        let omega = 2 * Double.pi * center / sampleRate
        let alpha = sin(omega) / (2 * q)
        let a0 = 1 + alpha
        let bp0 = alpha / a0
        let bp1 = -2 * cos(omega) / a0
        let bp2 = (1 - alpha) / a0
        let shakerDrive = 6 * max(1, sqrt(sampleRate / 48_000))
        let shakerGain = 0.0395
        let baseGain = (coda ? 0.049 : 0.0485) * (style == .dinoRock ? 1.03 : 1)
        let ukeGain = (coda ? 0.039 : 0.038) * (style == .funkGroove ? 1.1 : 1)
        // A chord pulse repeats on each beat. Cache one beat per harmony so
        // the render loop only reads it; the final index handles rounded beats.
        let beatFrames = Int(ceil(beatDuration * sampleRate)) + 1
        let pianoPulses = profile.chords.map { chord -> [Double] in
            var pulse = [Double](repeating: 0, count: beatFrames)
            for i in pulse.indices {
                let age = Double(i) / sampleRate
                let decay = exp(-age * 3.0)
                let envelope = max(0, min(1, age * 350, (beatDuration - age) * 350))
                for frequency in chord {
                    pulse[i] += sin(2 * Double.pi * frequency * age) * decay * envelope
                }
            }
            return pulse
        }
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
            let funkOffbeat = style == .funkGroove && eighthIndex % 4 == 1
                ? 0.24 * min(1, e * 125, (beatDuration / 2 - e) * 125) * exp(-8 * e) : 0
            let bounce = 1 + (profile.bass[beat % 4] - 1) * accentFade + funkOffbeat
            let bass = bounce * 0.032 * (0.8 + 0.2 * min(1, b * 125, (beatDuration - b) * 125) * exp(-b * 3)) *
                (0.40 * sin(phase) + 0.85 * sin(phase * 2) + 0.95 * sin(phase * 3))
            let beatStart = Int((Double(beat) * beatDuration * sampleRate).rounded())
            let pianoIndex = min(beatFrames - 1, max(0, i - beatStart))
            let piano = pianoPulses[harmony][pianoIndex]
            base[i] = Float(fade * baseGain * tanh((bass * harmonyFade + 0.025 * piano) / 0.020))
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Double(seed) / Double(UInt32.max) * 2 - 1
            var accent = profile.shaker[eighthIndex % 8]
            if style == .funkGroove && Int(beatPos * 4) % 2 == 1 { accent *= 1.3 }
            let grain = 0.45 + 0.55 * abs(sin(2 * .pi * 47 * e + 0.5))
            let noiseInput = tanh(noise * 2) * accent * grain * min(1, e * 350, (beatDuration / 2 - e) * 350) * exp(-e * 2 * slowTempoScale)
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
            stems[1][i] = Float(fade * shakerGain * filteredShaker)
            let backbeat = beat % 2 == 1
            if !backbeat { continue }
            let pickup = eighthIndex % 4 == 3
            let jingleEnv = (backbeat ? min(1, b * 350, (beatDuration - b) * 350) * exp(-b * 4 * slowTempoScale) : 0) + (pickup ? 0.5 * min(1, e * 350, (beatDuration / 2 - e) * 350) * exp(-e * 8 * slowTempoScale) : 0)
            // Both banks stay below Nyquist throughout their supported rate ranges.
            var metal = 0.0
            if jingleEnv > 0 {
                for (index, frequency) in metalFrequencies.enumerated() {
                    let age = b - Double(index) * 0.004
                    if age >= 0 { metal += sin(2 * .pi * frequency * age) * exp(-age * Double(index) * 2) }
                }
            }
            let tamb = profile.tamb[beat % 4] * 0.060 * jingleEnv * (metal * 0.55 + bandNoise) + (backbeat ? 0.032 * sin(2 * .pi * 260 * b) * exp(-b * 8) : 0)
            stems[2][i] = Float(fade * 0.042 * tanh(tamb / 0.010))
        }
        // Independent struck and plucked events have bounded tails. Fixed-frequency
        // oscillators use phase rotation, avoiding repeated trigonometry per sample.
        func addTone(_ destination: inout [Float], _ start: Int, _ frequency: Double, _ duration: Double,
                     _ decay: Double, _ amplitude: Double) {
            guard start < destination.count, frequency < sampleRate * 0.42 else { return }
            let length = min(destination.count - start, Int(duration * sampleRate))
            let angle = 2 * Double.pi * frequency / sampleRate
            let stepSin = sin(angle), stepCos = cos(angle)
            let decayStep = exp(-decay * slowTempoScale / sampleRate)
            var sine = 0.0, cosine = 1.0, envelope = 1.0
            destination.withUnsafeMutableBufferPointer { buffer in
                for n in 0..<length {
                    let attack = min(1, Double(n) * 500 / sampleRate)
                    let tail = min(1, Double(length - n) * 500 / sampleRate)
                    buffer[start + n] += Float(amplitude * sine * envelope * attack * tail)
                    let next = sine * stepCos + cosine * stepSin
                    cosine = cosine * stepCos - sine * stepSin
                    sine = next; envelope *= decayStep
                }
            }
        }
        var chordCache: [Int: [Float]] = [:]
        let totalEighths = Int(ceil(Double(count) / (sampleRate * beatDuration / 2)))
        for eighth in 0..<totalEighths {
            let bar = coda ? 0 : min(eighth / 8, max(0, bars - 1))
            let cadence = !coda && eighth >= bars * 8 - 2
            let harmony = cadence ? 0 : bar % 4
            let chord = profile.chords[harmony]
            let note = style == .forestMarch
                ? (cadence ? (eighth % 2 == 0 ? 523.25 : 659.25) : melody[bar % 4][coda ? (eighth % 2 == 0 ? 0 : 2) : eighth % 8])
                : chord[profile.motif[eighth % 8]] * 2
            let start = Int((Double(eighth) * beatDuration * sampleRate / 2).rounded())
            let length = beatDuration / 2
            let velocity = style == .jungleCarnival && eighth % 2 == 0 ? 0.42 : 1.0
            addTone(&stems[0], start, note, length, 3, 0.065 * velocity)
            addTone(&stems[0], start, note * 3.98, length, 9, 0.065 * 0.38 * velocity)
            addTone(&stems[0], start, note * 9.1, length, 15, 0.065 * 0.14 * velocity)
            if eighth == 0 || (!coda && eighth == bars * 8 - 2) || profile.strum[eighth % 8] {
                if chordCache[harmony] == nil {
                    var rendered = [Float](repeating: 0, count: Int(ceil(length * sampleRate)) + 1)
                    for string in 0..<4 {
                        let delay = Double(string) * 0.018
                        for (partial, strength) in [1.0, 0.45, 0.25, 0.12].enumerated() {
                            addTone(&rendered, Int((delay * sampleRate).rounded()), chord[string] * Double(partial + 1),
                                    max(0, length - delay), style == .funkGroove ? 5 : 2.5, strength)
                        }
                    }
                    chordCache[harmony] = rendered
                }
                if let rendered = chordCache[harmony], start < count {
                    let available = min(rendered.count, count - start)
                    stems[3].withUnsafeMutableBufferPointer { buffer in
                        for n in 0..<available { buffer[start + n] += rendered[n] }
                    }
                }
            }
        }
        for i in 0..<count {
            let fade = min(1.0, Double(i) / (sampleRate * 0.008), Double(count - 1 - i) / (sampleRate * 0.012))
            stems[0][i] = Float(fade * 0.034 * tanh(Double(stems[0][i]) / 0.018))
            stems[3][i] = Float(fade * ukeGain * tanh(Double(stems[3][i]) * 0.030 / 0.012))
        }
        addDrums(to: &base, rate: rate, beatDuration: beatDuration, style: style)
        return (base, stems)
    }

    /// Bounded drum events are rendered before playback, never in the callback.
    private static func addDrums(to base: inout [Float], rate: Int, beatDuration: Double, style: DrummerMusicStyle) {
        let sr = Double(rate), limit = sr * 0.42
        var seed: UInt32 = 0x719a_3c41
        func render(_ beat: Double, _ kind: Int, _ velocity: Double) {
            let start = Int((beat * beatDuration * sr).rounded())
            guard start < base.count else { return }
            let duration = kind == 0 ? 0.43 : (kind == 1 ? 0.32 : 0.11)
            let length = min(base.count - start, Int(duration * sr))
            // Noise bands and snare wire use rate-limited filter corners.
            let hp = exp(-2 * Double.pi * min(1500, limit * 0.6) / sr)
            let lp = 1 - exp(-2 * Double.pi * min(5500, limit * 0.98) / sr)
            var previous = 0.0, high = 0.0, low = 0.0, phase = 0.0
            var wireHigh = DrumFilter(rate: sr, frequency: min(1500, limit * 0.6), highpass: true)
            var wireLow = DrumFilter(rate: sr, frequency: min(5500, limit * 0.98), highpass: false)
            for n in 0..<length {
                let t = Double(n) / sr
                seed = seed &* 1_664_525 &+ 1_013_904_223
                let noise = Double(seed) / Double(UInt32.max) * 2 - 1
                high = hp * (high + noise - previous); previous = noise
                low += lp * (high - low)
                let value: Double
                switch kind {
                case 0:
                    phase += 2 * .pi * (49 + 90 * exp(-32 * t)) / sr
                    value = 0.48 * sin(phase) * exp(-12 * t) + 0.12 * sin(2 * .pi * 205 * t) * exp(-25 * t) + 0.09 * low * exp(-180 * t)
                case 1:
                    let body = (sin(2 * .pi * 195 * t) + 0.5 * sin(2 * .pi * 330 * t)) * exp(-20 * t)
                    value = 0.19 * body + 0.35 * wireLow.process(wireHigh.process(noise)) * exp(-20 * t)
                case 2:
                    value = (0.13 * low + 0.055 * sin(2 * .pi * min(3400, limit * 0.95) * t)) * exp(-40 * t)
                default:
                    value = (0.23 * sin(2 * .pi * 870 * t) + 0.15 * sin(2 * .pi * 1420 * t) + 0.12 * low) * exp(-55 * t)
                }
                let edge = min(1, t * 667, Double(base.count - 1 - start - n) / (sr * 0.012))
                base[start + n] += Float(velocity * 0.042 * value * max(0, edge))
            }
        }
        let beats = Int(ceil(Double(base.count) / (sr * beatDuration)))
        for beat in 0..<beats {
            let within = beat % 4
            if within == 0 || within == 2 { render(Double(beat), 0, 1) }
            if within == 1 || within == 3 { render(Double(beat), 1, 1) }
            render(Double(beat), 2, 0.7)
            render(Double(beat) + 0.5, 2, style == .dinoRock ? 0.8 : 0.5)
            if style == .forestMarch && within == 3 { render(Double(beat) + 0.5, 3, 0.45) }
            if style == .dinoRock && within == 3 { render(Double(beat) + 0.5, 0, 0.6) }
            if style == .forestAdventure && within == 0 { render(Double(beat) + 0.5, 0, 0.5) }
            if style == .jungleCarnival { render(Double(beat) + 0.5, 3, 0.8) }
            if style == .funkGroove && within == 1 { render(Double(beat) + 0.5, 1, 0.35) }
            if (style == .funkGroove && within == 2) || (style == .jungleCarnival && within == 1) {
                render(Double(beat) + 0.5, 0, 0.65)
            }
        }
    }

    // Positive and negative extrema bound all masks, with Float addition headroom.
    private static func normalize(_ main: inout ([Float], [[Float]]), _ coda: inout ([Float], [[Float]])) {
        var peak: Float = 0
        for group in [main, coda] {
            let a = group.1[0], b = group.1[1], c = group.1[2], d = group.1[3]
            for i in group.0.indices {
                var positive = group.0[i], negative = group.0[i]
                positive += max(0, a[i]); negative += min(0, a[i])
                positive += max(0, b[i]); negative += min(0, b[i])
                positive += max(0, c[i]); negative += min(0, c[i])
                positive += max(0, d[i]); negative += min(0, d[i])
                peak = max(peak, abs(positive), abs(negative))
            }
        }
        let gain = peak > 0 ? min(1, Float(0.1844) / peak) : 1
        func scale(_ samples: inout [Float]) {
            samples.withUnsafeMutableBufferPointer { buffer in
                for i in buffer.indices { buffer[i] *= gain }
            }
        }
        scale(&main.0)
        for j in 0..<4 { scale(&main.1[j]) }
        scale(&coda.0)
        for j in 0..<4 { scale(&coda.1[j]) }
    }

    static func demoSamples(sampleRate: Double, bpm: Int = 60, style: DrummerMusicStyle = .forestMarch) -> [Float]? {
        guard sampleRate.isFinite, sampleRate == sampleRate.rounded(),
              (8_000...192_000).contains(sampleRate), (30...240).contains(bpm) else { return nil }
        let beatDuration = 60.0 / Double(bpm)
        let count = max(2, Int((4.0 * beatDuration * sampleRate).rounded()))
        let (base, stems) = synthesize(rate: Int(sampleRate), count: count, beatDuration: beatDuration, bars: 1, style: style, coda: false)
        var samples = DrummerBandStems.sum(base, stems, 9)
        guard let peak = samples.map({ abs($0) }).max(), peak > 0, peak.isFinite else { return nil }
        let gain: Float = 0.18 / peak
        for i in samples.indices { samples[i] *= gain }
        return samples
    }
}
