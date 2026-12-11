import XCTest
import BeatLabDSP
import BeatLabCore
@testable import BeatLab

@MainActor
final class DrummerAccompanimentTests: XCTestCase {
    func testSynthesisIsDeterministicBoundedAndAudible() throws {
        for rate in [44_100.0, 48_000.0] {
            for bars in [1, 4] {
                let make: (Double) -> [Float]? = { rate in
                    bars == 1 ? DrummerBackingTrack.demoSamples(sampleRate: rate) : DrummerBackingTrack.concertSamples(sampleRate: rate)
                }
                let samples = try XCTUnwrap(make(rate))
                XCTAssertEqual(samples.map(\.bitPattern), try XCTUnwrap(make(rate)).map(\.bitPattern))
                XCTAssertEqual(samples.count, Int(rate) * 4 * bars)
                XCTAssertEqual(samples.first, 0); XCTAssertEqual(samples.last, 0)
                XCTAssertTrue(samples.allSatisfy(\.isFinite))
                let peak = try XCTUnwrap(samples.map { abs($0) }.max())
                XCTAssertGreaterThanOrEqual(peak, 0.08); XCTAssertLessThanOrEqual(peak, 0.185)
                for bar in 0..<bars {
                    let section = samples[(bar * 4 * Int(rate))..<((bar + 1) * 4 * Int(rate))]
                    let rms = sqrt(section.reduce(0.0) { $0 + Double($1 * $1) } / Double(section.count))
                    XCTAssertGreaterThan(rms, 0.001)
                }
            }
        }
        for rate in [0.0, -48_000, 44_100.5, .nan, .infinity, 7_999, 192_001] {
            XCTAssertNil(DrummerBackingTrack.concertSamples(sampleRate: rate))
            XCTAssertNil(DrummerBackingTrack.demoSamples(sampleRate: rate))
        }
    }

    func testChapterOneDemosHaveStablePeakAndZeroEndpoints() throws {
        for bpm in [60, 65] {
            for style in [DrummerMusicStyle.forestMarch, .dinoRock] {
                let demo = try XCTUnwrap(DrummerBackingTrack.demoSamples(sampleRate: 48_000, bpm: bpm, style: style))
                XCTAssertEqual(demo.first, 0); XCTAssertEqual(demo.last, 0)
                XCTAssertTrue(demo.allSatisfy(\.isFinite))
                XCTAssertEqual(try XCTUnwrap(demo.map { abs($0) }.max()), 0.18, accuracy: 0.000001)
            }
        }
    }

    #if !DEBUG
    func testChapterOnePackSynthesisMeetsReleaseBudget() throws {
        // Warm the synthesis path; the measured interval contains only generation.
        _ = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 48_000, bpm: 60, bars: 4, style: .forestMarch))
        for bpm in [60, 65] {
            for style in [DrummerMusicStyle.forestMarch, .dinoRock] {
                let start = ProcessInfo.processInfo.systemUptime
                let generated = DrummerBackingTrack.bandStems(sampleRate: 48_000, bpm: bpm, bars: 4, style: style)
                let elapsed = ProcessInfo.processInfo.systemUptime - start
                XCTAssertNotNil(generated)
                XCTAssertLessThan(elapsed, 0.25, "Synthesis exceeded Release budget at \(bpm) BPM for \(style)")
            }
        }
    }
    #endif

    func testOfflineKernelMixesOnlyDuringTheBedAndHonorsMute() throws {
        let rate = 48_000
        let settings = BLSettings(bpm: 60, meter: 2, subdivision: 0, accent: 1, beatPattern: 0, timbre: 0)
        let bed = try XCTUnwrap(DrummerBackingTrack.concertSamples(sampleRate: Double(rate)))
        func render(withBed: Bool, gain: Float) throws -> [Float] {
            let owner = try XCTUnwrap(RenderKernel(rate: UInt32(rate), settings: settings))
            let kernel = owner.pointer
            BLDSPSetGain(kernel, gain)
            if withBed {
                XCTAssertTrue(bed.withUnsafeBufferPointer { BLDSPSetPracticeBed(kernel, $0.baseAddress, UInt32($0.count), UInt32(rate * 4)) })
            }
            var output = [Float](repeating: 0, count: rate * 21)
            output.withUnsafeMutableBufferPointer { BLDSPRender(kernel, $0.baseAddress, UInt32($0.count), 999) }
            return output
        }
        let reference = try render(withBed: false, gain: 1)
        let mixed = try render(withBed: true, gain: 1)
        XCTAssertEqual(mixed[..<(rate * 4)].map(\.bitPattern), reference[..<(rate * 4)].map(\.bitPattern))
        XCTAssertEqual(mixed[(rate * 20)...].map(\.bitPattern), reference[(rate * 20)...].map(\.bitPattern))
        for bar in 0..<4 {
            let betweenClicks = (rate * (4 + 4 * bar) + rate / 4)..<(rate * (4 + 4 * bar) + rate / 2)
            XCTAssertGreaterThan(betweenClicks.reduce(0.0) { $0 + abs(Double(mixed[$1] - reference[$1])) }, 0.1)
        }
        XCTAssertTrue(try render(withBed: true, gain: 0).allSatisfy { $0 == 0 })
    }

    func testAvailabilityFollowsTransportAndEligibility() async throws {
        let audio = MetronomeAudio(); defer { audio.stop() }
        let config = try MetronomeConfiguration(tempo: Tempo(bpm: 60), timeSignature: .fourFour, subdivision: .quarter, accentEnabled: true)
        audio.start(configuration: config, practiceFeedback: true, eggMission: true, drummerAccompaniment: true)
        XCTAssertTrue(audio.isPlaying, audio.status ?? "Graph failed")
        XCTAssertTrue(audio.drummerAccompanimentAvailable); XCTAssertFalse(audio.practiceGrooveAvailable)
        for _ in 0..<40 where audio.audibleEpoch() == nil { try await Task.sleep(nanoseconds: 50_000_000) }
        XCTAssertNotNil(audio.pausePractice()); XCTAssertTrue(audio.drummerAccompanimentAvailable)
        XCTAssertNotNil(audio.resumePractice(bpm: 60)); XCTAssertTrue(audio.drummerAccompanimentAvailable)
        audio.stop(); XCTAssertFalse(audio.drummerAccompanimentAvailable)
        audio.start(configuration: config, practiceFeedback: false, drummerAccompaniment: true)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
        audio.stop()
        let incompatible = try MetronomeConfiguration(tempo: Tempo(bpm: 80), timeSignature: .threeFour, subdivision: .quarter, accentEnabled: true)
        audio.start(configuration: incompatible, practiceFeedback: true, drummerAccompaniment: true)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
        audio.stop()
        audio.start(configuration: config, practiceFeedback: true)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
    }
    func testDrummerStemMixerRespectsCountInBoundaryRampAndExactMemberMask() throws {
        for rate in [44_100, 48_000] {
            let stems = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: Double(rate)))
            for size in [128, 256, 512, 1024] {
                let mixer = DrummerStemMixer(stems: stems, startFrame: Int64(rate * 4), gain: 1)
                var buffer = [Float](repeating: 0, count: size)
                buffer.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: 0, count: UInt32(size)) }
                XCTAssertTrue(buffer.allSatisfy { $0 == 0 })
                let start = rate * 4 + 10
                buffer = [Float](repeating: 0, count: size)
                buffer.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(start), count: UInt32(size)) }
                for i in 0..<size { XCTAssertEqual(buffer[i], stems.base[10 + i]) }
                mixer.setMask(2)
                buffer = [Float](repeating: 0, count: size)
                buffer.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(start + size), count: UInt32(size)) }
                for i in 0..<size { XCTAssertEqual(buffer[i], stems.base[10 + size + i]) }
                let boundary = rate * 4 + rate / 2
                var ramp = [Float](repeating: 0, count: rate / 20)
                ramp.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(boundary), count: UInt32($0.count)) }
                for i in (rate / 40 + 2)..<ramp.count {
                    XCTAssertEqual(ramp[i], stems.base[rate / 2 + i] + stems.stems[1][rate / 2 + i], accuracy: 0.00001)
                }
                let rampWindow = Int((Double(rate) * 0.025).rounded())
                for i in 0..<min(rampWindow, ramp.count) {
                    let expectedGain = min(Float(1), Float(i + 1) / Float(rampWindow))
                    XCTAssertEqual(ramp[i], stems.base[rate / 2 + i] + expectedGain * stems.stems[1][rate / 2 + i], accuracy: 0.0001)
                }
                mixer.setMask(0b0101)
                let nextBoundary = rate * 4 + rate
                var nonContiguous = [Float](repeating: 0, count: rate / 20)
                nonContiguous.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(nextBoundary), count: UInt32($0.count)) }
                for i in (rate / 40 + 2)..<nonContiguous.count {
                    XCTAssertEqual(nonContiguous[i], stems.base[rate + i] + stems.stems[0][rate + i] + stems.stems[2][rate + i], accuracy: 0.00001)
                }
                mixer.setGain(0)
                buffer = [Float](repeating: 0, count: size)
                buffer.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(nextBoundary + nonContiguous.count), count: UInt32(size)) }
                XCTAssertTrue(buffer.allSatisfy { $0 == 0 })
            }
            for mask: UInt8 in 0..<16 {
                let fullMixer = DrummerStemMixer(stems: stems, startFrame: Int64(rate * 4), gain: 1)
                fullMixer.setMask(mask)
                var out = [Float](repeating: 0, count: rate)
                out.withUnsafeMutableBufferPointer { fullMixer.mix(into: $0.baseAddress!, startFrame: Int64(rate * 4), count: UInt32($0.count)) }
                XCTAssertTrue(out.allSatisfy(\.isFinite))
                let peak = out.reduce(Float(0)) { max($0, abs($1)) }
                XCTAssertLessThanOrEqual(peak, 0.19)
            }
        }
    }

    func testDrummerStemMixerPauseResumePreservesExactPhaseAndMask() throws {
        let rate = 44_100
        let stems = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: Double(rate)))
        let a = DrummerStemMixer(stems: stems, startFrame: Int64(4 * rate), gain: 1)
        let b = DrummerStemMixer(stems: stems, startFrame: Int64(4 * rate), gain: 1)
        a.setMask(1); b.setMask(1)
        var prefixA = [Float](repeating: 0, count: 6 * rate), prefixB = prefixA
        prefixA.withUnsafeMutableBufferPointer { a.mix(into: $0.baseAddress!, startFrame: 0, count: UInt32($0.count)) }
        prefixB.withUnsafeMutableBufferPointer { b.mix(into: $0.baseAddress!, startFrame: 0, count: UInt32($0.count)) }
        var resumed = [Float](repeating: 0, count: 4096), continuous = resumed
        resumed.withUnsafeMutableBufferPointer { a.mix(into: $0.baseAddress!, startFrame: Int64(6 * rate), count: UInt32($0.count)) }
        continuous.withUnsafeMutableBufferPointer { b.mix(into: $0.baseAddress!, startFrame: Int64(6 * rate), count: UInt32($0.count)) }
        XCTAssertEqual(resumed, continuous)
    }

    func testMetronomeAudioDynamicMaskLifecycleAndFinaleCoda() throws {
        let audio = MetronomeAudio(); defer { audio.stop() }
        let config = try MetronomeConfiguration(tempo: Tempo(bpm: 60), timeSignature: .fourFour, subdivision: .quarter, accentEnabled: true)
        audio.start(configuration: config, practiceFeedback: true, drummerAccompaniment: true)
        XCTAssertTrue(audio.drummerDynamicStemsAvailable)
        XCTAssertEqual(audio.drummerBandMask, 0)
        audio.updateDrummerBandMask(2); audio.updateDrummerBandMask(2)
        XCTAssertEqual(audio.drummerBandMask, 2)
        audio.stop()
        XCTAssertEqual(audio.drummerBandMask, 0); XCTAssertFalse(audio.drummerDynamicStemsAvailable)
        XCTAssertFalse(audio.playDrummerFinale(mask: 0))
        audio.setGain(0); XCTAssertFalse(audio.playDrummerFinale(mask: 15))
        audio.setGain(1); XCTAssertTrue(audio.playDrummerFinale(mask: 15))
        audio.stopDrummerFinale()
        audio.setGap(1); audio.start(configuration: config, practiceFeedback: true, drummerAccompaniment: true)
        XCTAssertFalse(audio.drummerDynamicStemsAvailable)
    }

    func testVariableTempoMixerBoundaryAndResume() throws {
        let rate: UInt32 = 44_100
        for (bpm, startFrame, eighth) in [(65, 162_831, 20_354), (75, 141_120, 17_640)] {
            let settings = BLSettings(bpm: Int32(bpm), meter: 2, subdivision: 0, accent: 1, beatPattern: 0, timbre: 0)
            let original = try XCTUnwrap(RenderKernel(rate: rate, settings: settings))
            let continuous = try XCTUnwrap(RenderKernel(rate: rate, settings: settings))
            let stems = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: Double(rate), bpm: bpm, style: .dinoRock))
            let a = DrummerStemMixer(stems: stems, startFrame: Int64(startFrame), gain: 1, bpm: bpm)
            let b = DrummerStemMixer(stems: stems, startFrame: Int64(startFrame), gain: 1, bpm: bpm)
            XCTAssertEqual(a.boundaryFrames, Int64(eighth))
            func render(_ kernel: RenderKernel, mixer: DrummerStemMixer?, count: Int) -> [Float] {
                var output = [Float](repeating: 0, count: count)
                output.withUnsafeMutableBufferPointer {
                    BLDSPRender(kernel.pointer, $0.baseAddress!, UInt32(count), 100)
                    var clock = BLClock()
                    XCTAssertTrue(BLDSPReadClock(kernel.pointer, &clock))
                    mixer?.mix(into: $0.baseAddress!, startFrame: clock.renderStartFrame, count: UInt32(count))
                }
                return output
            }
            let prefix = render(original, mixer: a, count: startFrame + eighth - 257)
            XCTAssertEqual(prefix, render(continuous, mixer: b, count: prefix.count))
            a.setMask(2); b.setMask(2)
            let beforePause = render(original, mixer: a, count: 769)
            XCTAssertEqual(beforePause, render(continuous, mixer: b, count: beforePause.count))
            let countIn = try XCTUnwrap(RenderKernel(rate: rate, settings: settings))
            let referenceCountIn = try XCTUnwrap(RenderKernel(rate: rate, settings: settings))
            let bridge = PracticeResumeBridge(original: original, countIn: countIn, frames: UInt32(startFrame), rate: Double(rate), stemMixer: a)
            let tail = 4096
            var resumed = [Float](repeating: 0, count: startFrame + tail)
            resumed.withUnsafeMutableBufferPointer { bridge.render($0.baseAddress!, count: UInt32($0.count), host: 10_000_000_000) }
            XCTAssertEqual(Array(resumed.prefix(startFrame)), render(referenceCountIn, mixer: nil, count: startFrame))
            XCTAssertEqual(Array(resumed.suffix(tail)), render(continuous, mixer: b, count: tail))

            let mixer = DrummerStemMixer(stems: stems, startFrame: Int64(startFrame), gain: 1, bpm: bpm)
            mixer.setMask(1)
            var initial = [Float](repeating: 0, count: eighth - 1)
            initial.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(startFrame), count: UInt32($0.count)) }
            mixer.setMask(2)
            var boundary = [Float](repeating: 0, count: 400)
            boundary.withUnsafeMutableBufferPointer { mixer.mix(into: $0.baseAddress!, startFrame: Int64(startFrame + eighth - 1), count: UInt32($0.count)) }
            XCTAssertEqual(boundary[0], stems.base[eighth - 1] + stems.stems[0][eighth - 1], accuracy: 0.00001)
            let rampFrames = Float((Double(rate) * 0.025).rounded())
            for i in 1..<boundary.count {
                let gain = min(1, Float(i) / rampFrames)
                let offset = eighth - 1 + i
                let expected = stems.base[offset] + (1 - gain) * stems.stems[0][offset] + gain * stems.stems[1][offset]
                XCTAssertEqual(boundary[i], expected, accuracy: 0.00001)
            }
        }
    }

    func testTempoChangeDisablesActiveAccompaniment() throws {
        let audio = MetronomeAudio(); defer { audio.stop() }
        let initial = try MetronomeConfiguration(tempo: Tempo(bpm: 65), timeSignature: .fourFour, subdivision: .quarter, accentEnabled: true)
        let changed = try MetronomeConfiguration(tempo: Tempo(bpm: 75), timeSignature: .fourFour, subdivision: .quarter, accentEnabled: true)
        audio.start(configuration: initial, practiceFeedback: true, drummerAccompaniment: true, drummerBars: 8, drummerStyle: .dinoRock)
        XCTAssertTrue(audio.drummerDynamicStemsAvailable)
        audio.request(initial)
        XCTAssertTrue(audio.drummerDynamicStemsAvailable)
        audio.request(changed)
        XCTAssertFalse(audio.drummerDynamicStemsAvailable)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
    }

}
