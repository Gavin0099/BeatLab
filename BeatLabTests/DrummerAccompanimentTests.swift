import XCTest
import BeatLabDSP
import BeatLabCore
@testable import BeatLab

@MainActor
final class DrummerAccompanimentTests: XCTestCase {
    func testSynthesisIsDeterministicBoundedAndAudible() throws {
        for rate in [44_100.0, 48_000.0] {
            for bars in [1, 4] {
                let make: (Double) -> [Float]? = bars == 1 ? DrummerBackingTrack.demoSamples : DrummerBackingTrack.concertSamples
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
        audio.start(configuration: .defaultValue, practiceFeedback: true, drummerAccompaniment: true)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
        audio.stop()
        audio.start(configuration: config, practiceFeedback: true)
        XCTAssertFalse(audio.drummerAccompanimentAvailable)
    }
}
