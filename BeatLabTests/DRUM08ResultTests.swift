import XCTest
import SwiftUI
import UIKit
import BeatLabCore
@testable import BeatLab

@MainActor
final class DRUM08ResultTests: XCTestCase {
    func testPresentationTiersAndJoinedBarResolution() {
        XCTAssertEqual((0...4).map { GameResultView.presentationTier(joinedCount: $0) },
                       [.zero, .one, .two, .three, .fullBand])
        XCTAssertEqual(GameResultView.presentationTier(joinedCount: -1), .zero)
        XCTAssertEqual(GameResultView.presentationTier(joinedCount: 5), .fullBand)
        XCTAssertEqual(GameResultView.resolvedJoinedBars(joinedBars: [-1, 1, 3, 4], fallbackCount: 4), [1, 3])
        XCTAssertEqual(GameResultView.resolvedJoinedBars(joinedBars: [], fallbackCount: 4), [])
        XCTAssertEqual(GameResultView.resolvedJoinedBars(joinedBars: nil, fallbackCount: 2), [0, 1])
        XCTAssertEqual(GameResultView.resolvedJoinedBars(joinedBars: nil, fallbackCount: -1), [])
        XCTAssertEqual(GameResultView.resolvedJoinedBars(joinedBars: nil, fallbackCount: 8), [0, 1, 2, 3])
        XCTAssertNil(GameResultView.resolvedJoinedBars(joinedBars: nil, fallbackCount: nil))
    }

    func testResultRendersAtLargeAndAccessibility5() throws {
        let summary = try TimingSession(targets: [TimingTarget(id: 0, time: 1, stroke: .right)]).summary
        for count in [0, 2, 4] {
            for (name, size) in [("large", DynamicTypeSize.large), ("accessibility5", .accessibility5)] {
                let view = GameResultView(celebration: AnyView(Image("AdventureDinosaurCelebration").resizable().scaledToFit().frame(height: 120)),
                    title: "演奏完成", summary: summary, stars: count == 0 ? 0 : 2,
                    concertTheme: true, concertJoinedBars: Set(0..<count), best: 2,
                    comparison: false, saved: true, saveFailed: false, advice: "一起繼續演奏！",
                    retry: {}, next: {}, retrySave: {}, discard: {}, journey: {})
                    .padding().frame(width: 390).background(ConcertStageTheme.skyBottom)
                    .environment(\.dynamicTypeSize, size)
                let renderer = ImageRenderer(content: view)
                let data = try XCTUnwrap(renderer.uiImage?.pngData())
                XCTAssertFalse(data.isEmpty)
                if let directory = ProcessInfo.processInfo.environment["DRUM08_RESULT_DIR"], !directory.isEmpty {
                    try data.write(to: URL(fileURLWithPath: directory, isDirectory: true)
                        .appendingPathComponent("result-\(count)-\(name).png"))
                }
            }
        }
    }
}
