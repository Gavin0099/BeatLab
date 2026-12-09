import XCTest
@testable import BeatLab

@MainActor
final class DrummerAccompanimentTests: XCTestCase {
    func testPlaceholderInvalidRatesRejected() {
        XCTAssertNil(DrummerBackingTrack.concertSamples(sampleRate: 0))
        XCTAssertNil(DrummerBackingTrack.demoSamples(sampleRate: .nan))
    }
}
