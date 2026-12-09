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
}
