import XCTest
@testable import BeatLab

@MainActor
final class DrummerStagePolishTests: XCTestCase {
    func testConcertProgressRemainingPlaceholder() {
        let empty = DrummerConcertProgress(snapshot: nil, elapsed: 0)
        XCTAssertNil(empty.currentBarIndex)
        XCTAssertEqual(empty.currentBarRemaining, 0)
    }
}
