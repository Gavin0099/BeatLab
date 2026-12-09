import Foundation

// Run from the repository root:
// swiftc -O BeatLab/Audio/DrummerBackingTrack.swift art-source/DRUM-04-music/drum04j/export_stems.swift -o /tmp/drum04j-export && /tmp/drum04j-export
@main
struct ExportStems {
    static func main() throws {
        let directory = URL(fileURLWithPath: "art-source/DRUM-04-music/drum04j")
        let band = DrummerBackingTrack.bandStems(sampleRate: 48_000)!
        let tracks: [(String, [Float])] = [
            ("00_base_only.wav", band.base),
            ("01_stem_triceratops_xylophone.wav", band.stems[0]),
            ("02_stem_pterodactyl_maracas.wav", band.stems[1]),
            ("03_stem_ankylosaurus_tambourine.wav", band.stems[2]),
            ("04_stem_brachiosaurus_ukulele.wav", band.stems[3]),
            ("05_partial_tri_ankylo.wav", band.mix(mask: 0b0101)),
            ("06_full_band_4of4.wav", band.mix(mask: 0b1111)),
            ("07_finale_coda_4of4.wav", band.mixCoda(mask: 0b1111))
        ]
        func append<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
            var little = value.littleEndian
            withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        for (name, samples) in tracks {
            var data = Data()
            data.append(contentsOf: "RIFF".utf8)
            append(UInt32(36 + samples.count * 2), to: &data)
            data.append(contentsOf: "WAVEfmt ".utf8)
            append(UInt32(16), to: &data); append(UInt16(1), to: &data)
            append(UInt16(1), to: &data); append(UInt32(48_000), to: &data)
            append(UInt32(96_000), to: &data); append(UInt16(2), to: &data)
            append(UInt16(16), to: &data); data.append(contentsOf: "data".utf8)
            append(UInt32(samples.count * 2), to: &data)
            for sample in samples {
                append(Int16((max(-1, min(1, sample)) * 32767).rounded()), to: &data)
            }
            try data.write(to: directory.appendingPathComponent(name))
        }
    }
}
