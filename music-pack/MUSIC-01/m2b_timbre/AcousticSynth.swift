import Foundation

let sr = 48000.0
let roles = ["base", "triceratops_xylophone", "pterodactyl_maracas", "ankylosaurus_tambourine", "brachiosaurus_ukulele"]
struct Event: Decodable {
    let role: String; let beat: Double; let duration_beats: Double; let midi_note: Int; let velocity: Double; let articulation: String
}
struct Arrangement: Decodable {
    let seed: Int; let bpm: Double; let bars: Int; let beats_per_bar: Int; let events: [Event]; let coda_events: [Event]
}
struct RNG {
    var state: UInt64
    mutating func next() -> Double { state = state &* 6364136223846793005 &+ 1442695040888963407; return Double(state >> 11) / 4503599627370496.0 - 1.0 }
}
func event(_ role: String, _ beat: Double, _ note: Int, _ vel: Double = 0.8, _ duration: Double = 0.7, _ articulation: String = "normal") -> Event {
    Event(role: role, beat: beat, duration_beats: duration, midi_note: note, velocity: vel, articulation: articulation)
}
func synth(_ events: [Event], frames: Int, seed: UInt64 = 12345) -> [[Float]] {
    var tracks = Array(repeating: [Float](repeating: 0, count: frames), count: 5)
    var rng = RNG(state: seed)
    // Stable ordering gives reproducible chord staggering and noise.
    let ordered = events.enumerated().sorted { $0.element.beat == $1.element.beat ? $0.offset < $1.offset : $0.element.beat < $1.element.beat }
    var previousBeat = -1.0, chordIndex = 0
    for (_, e) in ordered {
        guard let role = roles.firstIndex(of: e.role) else { continue }
        if role == 4 && abs(e.beat - previousBeat) < 0.000001 { chordIndex += 1 } else { chordIndex = 0 }
        if role == 4 { previousBeat = e.beat }
        let stagger = role == 4 ? min(chordIndex, 8) * 672 : 0
        let start = Int(e.beat * sr) + stagger
        if start >= frames || start < 0 { continue }
        let f = 440.0 * pow(2.0, (Double(e.midi_note) - 69.0) / 12.0)
        let length: Double
        switch role { case 0: length = min(2.6, max(0.25, e.duration_beats * 1.25)); case 1: length = min(2.5, max(0.55, e.duration_beats * 1.8)); case 2: length = e.articulation == "roll" ? 0.28 : 0.12; case 3: length = e.articulation == "roll" ? 0.55 : 0.35; default: length = min(3.0, max(0.45, e.duration_beats * 1.7)) }
        let n = min(frames - start, Int(length * sr))
        let v = e.velocity * (e.articulation == "accent" ? 1.12 : 1.0)
        var prev = 0.0, bp1 = 0.0, bp2 = 0.0, body = 0.0
        let period = max(2, Int(sr / f))
        var string = [Double](repeating: 0, count: period)
        if role == 4 { for j in 0..<period { prev = 0.68 * prev + 0.32 * rng.next(); string[j] = prev }; prev = 0 }
        let center = 5700.0 + 600.0 * rng.next()
        let omega = 2 * Double.pi * center / sr, radius = 0.86
        for i in 0..<n {
            let t = Double(i) / sr
            var x = 0.0
            switch role {
            case 0:
                let env = exp(-t * 3.2) * min(1, t / 0.004)
                x = (sin(2 * .pi * f * t) + 0.22 * sin(2 * .pi * 2 * f * t) * exp(-t * 3) + 0.09 * sin(2 * .pi * 3 * f * t) * exp(-t * 6)) * env * 0.16
                x += rng.next() * exp(-t * 150) * 0.018
            case 1:
                let a = min(1, t / 0.003)
                x = (sin(2 * .pi * f * t) * exp(-t * 2.9) + 0.19 * sin(2 * .pi * f * 3.98 * t) * exp(-t * 10) + 0.08 * sin(2 * .pi * f * 2 * t) * exp(-t * 5)) * a * 0.12
                x += rng.next() * exp(-t * 220) * 0.015
                // Local early reflection, delayed without allocating an additional buffer.
                if i > 1152 { let q = t - 0.024; x += 0.018 * sin(2 * .pi * f * q) * exp(-q * 3.2) * min(1, q / 0.003) }
            case 2:
                let noise = rng.next(); let y = noise + 2 * radius * cos(omega) * bp1 - radius * radius * bp2; bp2 = bp1; bp1 = y
                let grain = pow(max(0, sin(.pi * min(1, t / length))), 1.4)
                let pulses = 0.55 + 0.45 * pow(sin(2 * .pi * 37 * t), 2)
                x = y * grain * pulses * 0.012
            case 3:
                let thump = sin(2 * .pi * 190 * t) * exp(-t * 28) * (e.midi_note == 60 ? 0.065 : 0.025)
                let freqs = [3100.0, 3937, 4673, 5411, 6389, 7543, 9173]
                var z = 0.0
                for (j, hz) in freqs.enumerated() { z += sin(2 * .pi * hz * t + Double(j)) * (0.65 + 0.35 * sin(2 * .pi * (18 + Double(j) * 3) * t)) }
                x = thump + z * exp(-t * 14) * min(1, t / 0.003) * 0.004
            default:
                let k = i % period; let next = (k + 1) % period
                let sample = string[k]; let avg = 0.5 * (sample + string[next]); prev = 0.38 * prev + 0.62 * avg; string[k] = prev * 0.996
                body = 0.985 * body + 0.015 * sample
                x = (sample * 0.16 + body * 0.12) * min(1, t / 0.002) * exp(-t * 0.65)
            }
            tracks[role][start + i] += Float(x * v)
        }
    }
    return tracks
}
func faded(_ data: inout [Float]) {
    let n = data.count
    for i in 0..<min(384, n) { data[i] *= Float(i) / 384 }
    for i in 0..<min(576, n) { data[n-1-i] *= Float(i) / 576 }
}
func mix(_ tracks: [[Float]], _ indices: [Int]) -> [Float] {
    var out = [Float](repeating: 0, count: tracks[0].count)
    for k in indices { for i in out.indices { out[i] += tracks[k][i] } }
    return out
}
func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) { var x = value.littleEndian; withUnsafeBytes(of: &x) { data.append(contentsOf: $0) } }
func writeWav(_ samples: [Float], _ url: URL) throws -> [String: Any] {
    var data = Data(); data.reserveCapacity(44 + samples.count * 2)
    data.append(contentsOf: Array("RIFF".utf8)); appendLE(UInt32(36 + samples.count * 2), to: &data); data.append(contentsOf: Array("WAVEfmt ".utf8)); appendLE(UInt32(16), to: &data); appendLE(UInt16(1), to: &data); appendLE(UInt16(1), to: &data); appendLE(UInt32(48000), to: &data); appendLE(UInt32(96000), to: &data); appendLE(UInt16(2), to: &data); appendLE(UInt16(16), to: &data); data.append(contentsOf: Array("data".utf8)); appendLE(UInt32(samples.count * 2), to: &data)
    var peak = 0.0, sum = 0.0, finite = true
    for s in samples { let x = Double(s); if !x.isFinite { finite = false; continue }; peak = max(peak, abs(x)); sum += x*x; let q = Int16(max(-32768, min(32767, Int((x * 32767).rounded())))); appendLE(q, to: &data) }
    guard finite && peak < 0.92 else { throw NSError(domain: "AcousticSynth", code: 2, userInfo: [NSLocalizedDescriptionKey: "non-finite or excessive peak \(peak) in \(url.lastPathComponent)"]) }
    try data.write(to: url, options: .atomic)
    return ["frames": samples.count, "peak_dbfs": 20 * log10(max(peak, 1e-12)), "rms_dbfs": 20 * log10(max(sqrt(sum / Double(samples.count)), 1e-12)), "zero_clipping": true]
}
func saveJSON(_ object: Any, _ url: URL) throws { let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]); try data.write(to: url, options: .atomic) }
func validate(_ a: Arrangement) throws {
    guard a.bpm == 60 && a.bars == 8 && a.beats_per_bar == 4 else { throw NSError(domain: "AcousticSynth", code: 1, userInfo: [NSLocalizedDescriptionKey: "expected 60 BPM, eight 4/4 bars"]) }
    for (events, limit) in [(a.events, 32.0), (a.coda_events, 2.0)] { for e in events {
        guard roles.contains(e.role), e.beat.isFinite, e.beat >= 0, e.beat < limit, e.duration_beats.isFinite, e.duration_beats > 0, (24...108).contains(e.midi_note), e.velocity.isFinite, e.velocity > 0, e.velocity <= 1, ["normal", "accent", "strum_down", "strum_up", "roll"].contains(e.articulation) else { throw NSError(domain: "AcousticSynth", code: 1, userInfo: [NSLocalizedDescriptionKey: "invalid event: \(e)"]) }
    } }
}
func render(_ input: URL, _ dir: URL) throws {
    let started = Date(); let a = try JSONDecoder().decode(Arrangement.self, from: Data(contentsOf: input)); try validate(a)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var tracks = synth(a.events, frames: 1536000, seed: UInt64(bitPattern: Int64(a.seed))); for i in tracks.indices { faded(&tracks[i]) }
    // One shared gain preserves exact additive stem relationships. Bound every delivered mix.
    let combinations = [[0], [1], [2], [3], [4], [0,1,2], [0,1,2,3,4]]
    var maximum: Float = 0
    for ids in combinations { for x in mix(tracks, ids) { maximum = max(maximum, abs(x)) } }
    if maximum > 0 { let gain = min(4, 0.79 / maximum); for k in tracks.indices { for i in tracks[k].indices { tracks[k][i] *= gain } } }
    var stats: [String: Any] = [:]
    for i in 0..<5 { let name = String(format: "%02d_%@.wav", i, roles[i]); stats[name] = try writeWav(tracks[i], dir.appendingPathComponent(name)) }
    for (name, ids) in [("mix_0of4_base.wav", [0]), ("mix_2of4_partial.wav", [0,1,2]), ("mix_4of4_full.wav", [0,1,2,3,4])] { stats[name] = try writeWav(mix(tracks, ids), dir.appendingPathComponent(name)) }
    let coda = synth(a.coda_events, frames: 96000, seed: 777); var c = mix(coda, [0,1,2,3,4]); faded(&c); let cp = c.map { abs($0) }.max() ?? 0; if cp > 0.79 { let gain = 0.79 / cp; for i in c.indices { c[i] *= gain } }; stats["coda_4of4.wav"] = try writeWav(c, dir.appendingPathComponent("coda_4of4.wav"))
    try saveJSON(["wall_ms": Date().timeIntervalSince(started) * 1000, "files": stats, "zero_clipping": true], dir.appendingPathComponent("render_stats.json"))
}
func drum(_ hz: Double) -> [Float] { var rng = RNG(state: UInt64(hz)); return (0..<28800).map { i in let t = Double(i)/sr; return Float((sin(2 * .pi * (hz*t + 24 * (1 - exp(-t*22))/22)) * exp(-t*12) * 0.34 + rng.next() * exp(-t*180) * 0.07) * min(1, t/0.001)) } }
func sfx(_ dir: URL) throws {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    var suite: [(String, [Float])] = [("sfx_drum_left.wav", drum(190)), ("sfx_drum_right.wav", drum(245))]
    let sets: [(String, [Event])] = [
        ("sfx_perfect_chime.wav", [event(roles[1],0,76), event(roles[1],0.04,85,0.6)]),
        ("sfx_join_triceratops.wav", [event(roles[1],0,72),event(roles[1],0.13,76),event(roles[1],0.26,79)]),
        ("sfx_join_pterodactyl.wav", [event(roles[2],0,60),event(roles[2],0.12,62),event(roles[2],0.24,60)]),
        ("sfx_join_ankylosaurus.wav", [event(roles[3],0,62,0.7,0.5,"roll"),event(roles[3],0.32,60,1)]),
        ("sfx_join_brachiosaurus.wav", [event(roles[4],0,60),event(roles[4],0,64),event(roles[4],0,67),event(roles[4],0,72)]),
        ("sfx_finale_fanfare.wav", [event(roles[0],0,48),event(roles[1],0,72),event(roles[1],0.14,76),event(roles[1],0.28,79),event(roles[2],0.12,60),event(roles[3],0.3,60),event(roles[4],0.3,60),event(roles[4],0.3,64),event(roles[4],0.3,67)])]
    for (name, events) in sets { let tracks = synth(events, frames: 72000); suite.append((name, mix(tracks, [0,1,2,3,4]))) }
    for (name, var audio) in suite { faded(&audio); _ = try writeWav(audio, dir.appendingPathComponent(name)) }
}
do {
    let args = CommandLine.arguments
    if args.count == 4 && args[1] == "render" { try render(URL(fileURLWithPath: args[2]), URL(fileURLWithPath: args[3], isDirectory: true)) }
    else if args.count == 3 && args[1] == "sfx" { try sfx(URL(fileURLWithPath: args[2], isDirectory: true)) }
    else { throw NSError(domain: "AcousticSynth", code: 1, userInfo: [NSLocalizedDescriptionKey: "usage: AcousticSynth render <arrangement.json> <output_dir> | sfx <output_dir>"]) }
} catch { fputs("AcousticSynth: \(error.localizedDescription)\n", stderr); exit(1) }
