import Foundation

struct Event: Decodable {
    let role: String, instrument: String, beat: Double, duration_beats: Double
    let midi_note: Int, velocity: Double, articulation: String
}
struct Coda: Decodable { let beats: Int; let events: [Event] }
struct Arrangement: Decodable {
    let style_id: String, title_zh: String, key: String
    let seed: Int, bpm: Int, bars: Int, sample_rate: Int, beats_per_bar: Int
    let events: [Event], coda: Coda
}
struct RNG {
    var state: UInt64
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state >> 11) / 9007199254740992.0 * 2 - 1
    }
}
struct Biquad {
    let b0: Double, b1: Double, b2: Double, a1: Double, a2: Double
    var z1 = 0.0, z2 = 0.0
    init(highpass frequency: Double) { self.init(frequency: frequency, highpass: true) }
    init(lowpass frequency: Double) { self.init(frequency: frequency, highpass: false) }
    private init(frequency: Double, highpass: Bool) {
        let w = 2 * Double.pi * frequency / 48000
        let c = cos(w), alpha = sin(w) / sqrt(2.0), a0 = 1 + alpha
        b0 = (highpass ? (1 + c) : (1 - c)) / (2 * a0)
        b1 = (highpass ? -(1 + c) : (1 - c)) / a0
        b2 = b0
        a1 = -2 * c / a0
        a2 = (1 - alpha) / a0
    }
    mutating func process(_ input: Double) -> Double {
        let result = b0 * input + z1
        z1 = b1 * input - a1 * result + z2
        z2 = b2 * input - a2 * result
        return result
    }
}
let sr = 48000.0, pi2 = Double.pi * 2
let roles = ["base", "xylophone", "maracas", "tambourine", "ukulele"]
let names = ["00_base.wav", "01_xylophone.wav", "02_maracas.wav", "03_tambourine.wav", "04_ukulele.wav"]
let allowed: [String: Set<String>] = ["base": ["kick", "snare", "rim", "closed_hat", "open_hat", "bass"], "xylophone": ["xylophone"], "maracas": ["maracas"], "tambourine": ["tambourine"], "ukulele": ["ukulele"]]
let arts: Set<String> = ["normal", "accent", "ghost", "strum_down", "strum_up", "muted", "roll"]
enum SynthError: Error { case invalid(String) }
func validate(_ events: [Event], beats: Double) throws {
    for e in events {
        guard let instruments = allowed[e.role], instruments.contains(e.instrument), arts.contains(e.articulation), e.beat.isFinite, e.beat >= 0, e.beat < beats, e.duration_beats.isFinite, e.duration_beats > 0, e.midi_note >= 0, e.midi_note <= 127, e.velocity.isFinite, e.velocity >= 1, e.velocity <= 127, e.velocity.rounded() == e.velocity, e.duration_beats <= beats else { throw SynthError.invalid("Invalid event: \(e.role)/\(e.instrument) at beat \(e.beat)") }
    }
}
func render(_ events: [Event], beats: Double, bpm: Int, seed: Int) -> [[Double]] {
    let secondsPerBeat = 60.0 / Double(bpm)
    let count = Int((beats * secondsPerBeat * sr).rounded())
    var tracks = Array(repeating: Array(repeating: 0.0, count: count), count: 5)
    for (index, e) in events.enumerated() {
        guard let track = roles.firstIndex(of: e.role) else { continue }
        let start = Int((e.beat * secondsPerBeat * sr).rounded())
        let gate = e.duration_beats * secondsPerBeat
        let natural: Double
        switch e.instrument {
        case "kick": natural = 0.43
        case "snare": natural = 0.32
        case "rim": natural = 0.11
        case "closed_hat": natural = 0.11
        case "open_hat": natural = 0.52
        case "bass": natural = min(1.3, max(0.16, gate + 0.12))
        case "xylophone": natural = min(1.5, max(0.28, gate + 0.25))
        case "maracas": natural = 0.18
        case "tambourine": natural = 0.42
        default: natural = min(1.5, max(0.18, gate + 0.18))
        }
        let length = min(count - start, Int(natural * sr))
        if length <= 0 { continue }
        var rng = RNG(state: UInt64(seed) &+ UInt64(index + 1) &* 0x9e3779b97f4a7c15)
        if rng.state == 0 { rng.state = 1 }
        let vel = e.velocity / 127
        let emphasis = e.articulation == "accent" ? 1.12 : (e.articulation == "ghost" ? 0.62 : 1.0)
        let amp = vel * emphasis
        let f = 440 * pow(2, Double(e.midi_note - 69) / 12)
        func partial(_ multiple: Double, _ time: Double) -> Double {
            let frequency = f * multiple
            return frequency < sr * 0.48 ? sin(pi2 * frequency * time) : 0
        }
        var low = 0.0, high = 0.0, phase = 0.0
        // Cascaded second-order Butterworth high/low pass: 1.5–5.5 kHz.
        var snareHP = Biquad(highpass: 1500)
        var snareLP = Biquad(lowpass: 5500)
        for n in 0..<length {
            let t = Double(n) / sr
            let noise = rng.next()
            low += 0.19 * (noise - low)
            high += 0.65 * (noise - high)
            let band = high - low
            let attack = min(1.0, t / 0.0015)
            let endFade = min(1.0, Double(length - n) / (sr * 0.012))
            var x = 0.0
            switch e.instrument {
            case "kick":
                phase += pi2 * (49 + 90 * exp(-t * 32)) / sr
                x = 0.48 * sin(phase) * exp(-t * 12) + 0.12 * sin(pi2 * 205 * t) * exp(-t * 25) + 0.09 * band * exp(-t * 180)
            case "snare":
                let body = (sin(pi2 * 195 * t) + 0.5 * sin(pi2 * 330 * t)) * exp(-t * 20)
                x = 0.19 * body + 0.35 * snareLP.process(snareHP.process(noise)) * exp(-t * (17 + 9 * (1 - vel)))
            case "rim":
                x = (0.23 * sin(pi2 * 870 * t) + 0.15 * sin(pi2 * 1420 * t) + 0.12 * band) * exp(-t * 55)
            case "closed_hat", "open_hat":
                let decay = e.instrument == "closed_hat" ? 54.0 : 10.0
                let metal = sin(pi2 * 3400 * t) + 0.7 * sin(pi2 * 4900 * t) + 0.55 * sin(pi2 * 6700 * t) + 0.4 * sin(pi2 * 8800 * t)
                x = (0.052 * metal + 0.07 * band) * exp(-t * decay)
            case "bass":
                let env = exp(-t * 3.5) * min(1, max(0, (gate + 0.12 - t) / 0.1))
                x = (0.12 * partial(1, t) + 0.16 * partial(2, t) * exp(-t * 2) + 0.11 * partial(3, t) * exp(-t * 4) + 0.018 * band * exp(-t * 45)) * env
            case "xylophone":
                x = 0.16 * (partial(1, t) * exp(-t * 5) + 0.38 * partial(3.98, t) * exp(-t * 18) + 0.14 * partial(9.1, t) * exp(-t * 34))
            case "maracas":
                let grain = 0.45 + 0.55 * abs(sin(pi2 * 47 * t + 0.5))
                x = 0.18 * band * grain * exp(-t * 28)
            case "tambourine":
                let jingle = sin(pi2 * 4100 * t) * exp(-t * 17) + 0.65 * sin(pi2 * 5700 * max(0, t - 0.004)) * exp(-max(0, t - 0.004) * 19) + 0.5 * sin(pi2 * 7600 * max(0, t - 0.009)) * exp(-max(0, t - 0.009) * 23)
                x = 0.045 * jingle + 0.075 * band * exp(-t * 24) + 0.07 * sin(pi2 * 420 * t) * exp(-t * 45)
            default:
                let decay = e.articulation == "muted" ? 22.0 : 4.5
                let env = exp(-t * decay) * min(1, max(0, (gate + 0.18 - t) / 0.12))
                x = 0.12 * (partial(1, t) + 0.5 * partial(2, t) * exp(-t * 3) + 0.25 * partial(3, t) * exp(-t * 6) + 0.14 * partial(4.01, t) * exp(-t * 10)) * env + 0.014 * band * exp(-t * 90)
            }
            tracks[track][start + n] += x * amp * attack * endFade
        }
    }
    // Identical timeline fades preserve linear reconstruction of all stem masks.
    for i in 0..<count {
        let fade = min(1.0, min(Double(i) / (sr * 0.002), Double(count - 1 - i) / (sr * 0.010)))
        for j in 0..<5 { tracks[j][i] *= max(0, fade) }
    }
    return tracks
}
func wav(_ samples: [Double], path: URL) throws {
    var data = Data()
    func ascii(_ s: String) { data.append(contentsOf: s.utf8) }
    func u16(_ n: UInt16) { var v = n.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
    func u32(_ n: UInt32) { var v = n.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
    ascii("RIFF"); u32(UInt32(36 + samples.count * 2)); ascii("WAVEfmt "); u32(16); u16(1); u16(1); u32(48000); u32(96000); u16(2); u16(16); ascii("data"); u32(UInt32(samples.count * 2))
    for x in samples {
        guard x.isFinite, abs(x) <= 1 else { throw SynthError.invalid("Non-finite or clipping sample in \(path.lastPathComponent)") }
        let n = Int16((x * 32767).rounded())
        u16(UInt16(bitPattern: n))
    }
    try data.write(to: path, options: .atomic)
}
func stats(_ a: [Double]) -> [String: Double] {
    let peak = a.reduce(0.0) { max($0, abs($1)) }
    let rms = sqrt(a.reduce(0.0) { $0 + $1 * $1 } / Double(max(1, a.count)))
    return ["peak": peak, "rms": rms, "crest_db": rms > 0 && peak > 0 ? 20 * log10(peak / rms) : 0, "duration_seconds": Double(a.count) / sr]
}
do {
    guard CommandLine.arguments.count == 3 else { throw SynthError.invalid("Usage: DrumFirstSynth arrangement.json output-directory") }
    let a = try JSONDecoder().decode(Arrangement.self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
    guard a.seed > 0, [60,65,70,75].contains(a.bpm), [4,8].contains(a.bars), a.sample_rate == 48000, a.beats_per_bar == 4, a.coda.beats == 2 else { throw SynthError.invalid("Invalid arrangement parameters") }
    try validate(a.events, beats: Double(a.bars * 4)); try validate(a.coda.events, beats: 2)
    let out = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    let startTime = Date()
    var tracks = render(a.events, beats: Double(a.bars * 4), bpm: a.bpm, seed: a.seed)
    var coda = render(a.coda.events, beats: 2, bpm: a.bpm, seed: a.seed)
    // Sum of absolute stem values bounds every one of the 16 optional-layer masks.
    var bound = 0.0
    for group in [tracks, coda] { for i in 0..<group[0].count { var total = 0.0; for track in group { total += abs(track[i]) }; bound = max(bound, total) } }
    guard bound.isFinite else { throw SynthError.invalid("Non-finite mix") }
    let gain = min(1.0, 0.95 / max(bound, 1e-12))
    for j in 0..<5 { for i in tracks[j].indices { tracks[j][i] *= gain }; for i in coda[j].indices { coda[j][i] *= gain } }
    func mix(_ group: [[Double]]) -> [Double] { var result = Array(repeating: 0.0, count: group[0].count); for t in group { for i in result.indices { result[i] += t[i] } }; return result }
    let full = mix(tracks), codaMix = mix(coda)
    var fileStats: [String: [String: Double]] = [:]
    for j in 0..<5 { try wav(tracks[j], path: out.appendingPathComponent(names[j])); fileStats[names[j]] = stats(tracks[j]) }
    try wav(full, path: out.appendingPathComponent("mix_4of4.wav")); fileStats["mix_4of4.wav"] = stats(full)
    try wav(codaMix, path: out.appendingPathComponent("coda_4of4.wav")); fileStats["coda_4of4.wav"] = stats(codaMix)
    let report: [String: Any] = ["sample_rate": 48000, "shared_gain": gain, "mask_peak_bound": bound * gain, "render_seconds": Date().timeIntervalSince(startTime), "files": fileStats]
    let json = try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys])
    FileHandle.standardOutput.write(json); FileHandle.standardOutput.write(Data([10]))
} catch {
    FileHandle.standardError.write(Data("DrumFirstSynth: \(error)\n".utf8)); exit(1)
}
