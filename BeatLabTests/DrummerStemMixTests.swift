import XCTest
@testable import BeatLab

final class DrummerStemMixTests: XCTestCase {
    func testJoinedMaskBitOrderContract() {
        XCTAssertEqual(DrummerConcertProgress.mask(forJoinedBars: []), 0b0000)
        XCTAssertEqual(DrummerConcertProgress.mask(forJoinedBars: [0]), 0b0001)
        XCTAssertEqual(DrummerConcertProgress.mask(forJoinedBars: [1]), 0b0010)
        XCTAssertEqual(DrummerConcertProgress.mask(forJoinedBars: [0, 2]), 0b0101)
        XCTAssertEqual(DrummerConcertProgress.mask(forJoinedBars: [0, 1, 2, 3]), 0b1111)
        XCTAssertEqual(DrummerConcertProgress.bars(fromMask: 0b1010), [1, 3])
    }

    private func rms(_ samples: [Float]) -> Double {
        sqrt(samples.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(samples.count))
    }

    func testBandStemsValidityAndInvalidSampleRates() throws {
        for rate in [0.0, -44_100, 44_100.5, 4_000, 384_000, .nan, .infinity] {
            XCTAssertNil(DrummerBackingTrack.bandStems(sampleRate: rate))
        }
        for rate in [44_100.0, 48_000.0] {
            let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: rate))
            XCTAssertEqual(band.base.count, 16 * Int(rate))
            XCTAssertEqual(band.codaBase.count, 2 * Int(rate))
            XCTAssertEqual(band.stems.count, 4)
            XCTAssertEqual(band.codaStems.count, 4)
            for samples in [band.base] + band.stems {
                XCTAssertEqual(samples.count, 16 * Int(rate))
                XCTAssertTrue(samples.allSatisfy(\.isFinite))
                XCTAssertGreaterThan(rms(samples), 0.005)
            }
            for samples in [band.codaBase] + band.codaStems {
                XCTAssertEqual(samples.count, 2 * Int(rate))
                XCTAssertTrue(samples.allSatisfy(\.isFinite))
                XCTAssertGreaterThan(rms(samples), 0.005)
            }
        }
    }

    func testAllSixteenMasksRespectPeakBudgetAndLinearSuperposition() throws {
        let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 48_000))
        for mask in UInt8(0)...UInt8(15) {
            for (base, stems, output) in [(band.base, band.stems, band.mix(mask: mask)),
                                          (band.codaBase, band.codaStems, band.mixCoda(mask: mask))] {
                var valid = true
                for i in output.indices {
                    var expected = base[i]
                    for stem in 0..<4 where mask & (1 << stem) != 0 { expected += stems[stem][i] }
                    if !output[i].isFinite || abs(output[i]) > DrummerBackingTrack.maxPeak ||
                        abs(output[i] - expected) > 0.000001 { valid = false; break }
                }
                XCTAssertTrue(valid, "Invalid mix for mask \(mask)")
                XCTAssertEqual(output.first, 0)
                XCTAssertEqual(output.last, 0)
            }
        }
    }

    func testEachInstrumentStemIsAudiblyDistinctFromBaseAndEachOther() throws {
        let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 48_000))
        let tracks = [band.base] + band.stems
        for i in tracks.indices {
            XCTAssertGreaterThan(rms(tracks[i]), 0.005)
            for j in (i + 1)..<tracks.count {
                var square = 0.0
                for k in tracks[i].indices {
                    let difference = Double(tracks[i][k] - tracks[j][k])
                    square += difference * difference
                }
                XCTAssertGreaterThan(sqrt(square / Double(tracks[i].count)), 0.005)
            }
        }
    }

    func testAudibleMidrangePresenceForIPhoneSpeakers() throws {
        for rate in [44_100.0, 48_000.0] {
            let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: rate))
            let firstBarCount = Int(rate) * 4
            let firstBarBase = Array(band.base.prefix(firstBarCount))
            let full = band.mix(mask: 15)
            let firstBarFull = Array(full.prefix(firstBarCount))
            XCTAssertGreaterThanOrEqual(rms(band.base), 0.025)
            XCTAssertGreaterThanOrEqual(rms(firstBarBase), 0.025)
            for stem in band.stems {
                XCTAssertGreaterThanOrEqual(rms(stem), 0.012)
            }
            XCTAssertGreaterThanOrEqual(rms(full), 0.050)
            XCTAssertGreaterThan(rms(full), 1.35 * rms(band.base))
            XCTAssertGreaterThanOrEqual(rms(firstBarFull), 0.050)
        }
    }

    func testCombinedWithClicksAndPlayerDrumsDoesNotClip() throws {
        let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 48_000))
        let peak = try XCTUnwrap(band.mix(mask: 15).map { abs($0) }.max())
        XCTAssertLessThanOrEqual(peak, DrummerBackingTrack.maxPeak)
        XCTAssertLessThan(Double(peak) + 0.35 + 0.45, 1.0)
    }
    // Hann-windowed sinusoidal projections provide an independent midrange check.
    private func projectedEnergy(_ samples: [Float], rate: Double, start: Int = 0, count: Int = 2048,
                                 frequencies: StrideThrough<Double> = stride(from: 200.0, through: 660.0, by: 10.0)) -> Double {
        let window = (0..<count).map { 0.5 - 0.5 * cos(2 * .pi * Double($0) / Double(count - 1)) }
        let windowSum = window.reduce(0, +)
        var energy = 0.0
        for frequency in frequencies {
            var real = 0.0, imaginary = 0.0
            for i in 0..<count {
                let phase = 2 * Double.pi * frequency * Double(i) / rate
                let value = Double(samples[start + i]) * window[i]
                real += value * cos(phase); imaginary += value * sin(phase)
            }
            energy += (real * real + imaginary * imaginary) / (windowSum * windowSum)
        }
        return energy
    }

    func testTempoBarsAndStylesHaveBoundedLinearMixes() throws {
        let rate = 8_000.0
        // BPM, demo, four bars, eight bars, coda; independently fixed fixtures.
        let fixtures = [(60, 32_000, 128_000, 256_000, 16_000),
                        (65, 29_538, 118_154, 236_308, 14_769),
                        (70, 27_429, 109_714, 219_429, 13_714),
                        (75, 25_600, 102_400, 204_800, 12_800)]
        for (bpm, demoCount, fourCount, eightCount, codaCount) in fixtures {
            for style in DrummerMusicStyle.allCases {
                let demo = try XCTUnwrap(DrummerBackingTrack.demoSamples(sampleRate: rate, bpm: bpm, style: style))
                XCTAssertEqual(demo.count, demoCount)
                XCTAssertEqual(demo.map { abs($0) }.max()!, 0.18, accuracy: 0.000001)
            }
            for (bars, count) in [(4, fourCount), (8, eightCount)] {
                var signatures: [[Float]] = []
                for style in DrummerMusicStyle.allCases {
                    let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: rate, bpm: bpm, bars: bars, style: style))
                    XCTAssertEqual(band.stems.count, 4); XCTAssertEqual(band.codaStems.count, 4)
                    for track in [band.base] + band.stems { XCTAssertEqual(track.count, count) }
                    for track in [band.codaBase] + band.codaStems { XCTAssertEqual(track.count, codaCount) }
                    XCTAssertGreaterThanOrEqual(rms(band.base), 0.025)
                    XCTAssertGreaterThan(projectedEnergy(band.base, rate: rate), 0.00001)
                    for stem in band.stems { XCTAssertGreaterThanOrEqual(rms(stem), 0.012) }
                    for mask: UInt8 in 0..<16 {
                        for (base, stems, mix) in [(band.base, band.stems, band.mix(mask: mask)), (band.codaBase, band.codaStems, band.mixCoda(mask: mask))] {
                            let selected = (0..<4).filter { mask & (1 << $0) != 0 }.map { stems[$0] }
                            XCTAssertEqual(mix.first, 0); XCTAssertEqual(mix.last, 0)
                            for i in mix.indices {
                                var expected = base[i]
                                for stem in selected { expected += stem[i] }
                                if !mix[i].isFinite || abs(mix[i]) > 0.19 || mix[i] != expected {
                                    XCTFail("Invalid mix at BPM \(bpm), bars \(bars), style \(style), mask \(mask)"); break
                                }
                            }
                        }
                    }
                    signatures.append(Array(band.mix(mask: 15).prefix(4_000)))
                }
                for i in signatures.indices { for j in (i + 1)..<signatures.count {
                    XCTAssertGreaterThan(rms(zip(signatures[i], signatures[j]).map { pair in pair.0 - pair.1 }), 0.003)
                } }
            }
        }
        for bpm in [29, 241] {
            XCTAssertNil(DrummerBackingTrack.bandStems(sampleRate: rate, bpm: bpm))
            XCTAssertNil(DrummerBackingTrack.demoSamples(sampleRate: rate, bpm: bpm))
        }
        for bars in [0, 17] { XCTAssertNil(DrummerBackingTrack.bandStems(sampleRate: rate, bars: bars)) }
    }

    func testChapterOnePacksMeetAudibilityAndMixContractsAt48kHz() throws {
        let rate = 48_000.0
        for bpm in [60, 65] {
            for style in [DrummerMusicStyle.forestMarch, .dinoRock] {
                let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: rate, bpm: bpm, bars: 4, style: style))
                XCTAssertGreaterThanOrEqual(rms(band.base), 0.028)
                for stem in band.stems { XCTAssertGreaterThanOrEqual(rms(stem), 0.014) }
                let downbeat = Array(band.base.prefix(Int(rate / 4)))
                XCTAssertGreaterThan(rms(downbeat), 0.005)
                XCTAssertGreaterThan(projectedEnergy(downbeat, rate: rate), 0.00001)
                let secondBeat = Int((60.0 / Double(bpm) * rate).rounded())
                let wireFrequencies = stride(from: 3_500.0, through: 5_500.0, by: 20.0)
                let attackEnergy = projectedEnergy(band.base, rate: rate, start: secondBeat + 240,
                                                   count: 2_400, frequencies: wireFrequencies)
                let precedingEnergy = projectedEnergy(band.base, rate: rate, start: secondBeat - 3_840,
                                                      count: 2_400, frequencies: wireFrequencies)
                XCTAssertGreaterThanOrEqual(attackEnergy, 0.25e-6)
                XCTAssertGreaterThan(attackEnergy, 4 * precedingEnergy)
                XCTAssertGreaterThanOrEqual(rms(band.mix(mask: 15)), 0.050)
                for mask: UInt8 in 0..<16 {
                    for (base, stems, mix) in [(band.base, band.stems, band.mix(mask: mask)),
                                               (band.codaBase, band.codaStems, band.mixCoda(mask: mask))] {
                        XCTAssertEqual(mix.first, 0); XCTAssertEqual(mix.last, 0)
                        let selected = (0..<4).filter { mask & (1 << $0) != 0 }.map { stems[$0] }
                        for i in mix.indices {
                            var expected = base[i]
                            for stem in selected { expected += stem[i] }
                            if !mix[i].isFinite || abs(mix[i]) > 0.19 || mix[i] != expected {
                                XCTFail("Invalid mix at \(bpm) BPM, \(style), mask \(mask), sample \(i)")
                                break
                            }
                        }
                    }
                }
            }
        }
    }

    func testMaximumValidSampleRateProducesFiniteBoundedStems() throws {
        let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 192_000, bpm: 240, bars: 1))
        XCTAssertEqual(band.base.count, 192_000)
        for track in [band.base, band.codaBase] + band.stems + band.codaStems {
            XCTAssertTrue(track.allSatisfy(\.isFinite))
        }
        XCTAssertLessThanOrEqual(try XCTUnwrap(band.mix(mask: 15).map { abs($0) }.max()), 0.19)
    }

}
