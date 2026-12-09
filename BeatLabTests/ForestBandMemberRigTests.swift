import XCTest
@testable import BeatLab

@MainActor
final class ForestBandMemberRigTests: XCTestCase {
    func testMemberAssetNamingContract() {
        XCTAssertEqual(ForestBandMember.allCases.count, 4)
        XCTAssertEqual(ForestBandMember.triceratops.baseAssetName, "BandTriceratopsBase")
        XCTAssertEqual(ForestBandMember.pterodactyl.instrumentAssetName, "BandPterodactylInstrument")
        XCTAssertEqual(ForestBandMember.ankylosaurus.happyAssetName, "BandAnkylosaurusHappy")
        XCTAssertEqual(ForestBandMember.brachiosaurus.baseAssetName, "BandBrachiosaurusBase")
    }
}
