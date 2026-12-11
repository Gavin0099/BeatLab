import XCTest
import SwiftUI
@testable import BeatLab
import BeatLabCore

/// DRUM-08K: offline scalability check. New level variants are produced as
/// data only (lesson JSON + catalog fallback + shared theme/rig/result
/// components) and must present without any per-screen code. Fixtures are
/// never added to the bundled catalog, so no real lesson is unlocked or shipped.
/// Human-hour throughput is NOT_MEASURED here; this proves reuse, not 300x.
@MainActor
final class DRUM08ScaleFixtureTests: XCTestCase {
    private static let bpms = [60, 65, 70, 75]
    private static let bars = [4, 8]

    /// Builds `count` offline lesson variants from the bundled patterns.
    static func variants(_ count: Int) throws -> [(lesson: Lesson, number: Int)] {
        let templates = try LessonCatalog.bundled().lessons
        return try (0..<count).map { index in
            let template = templates[index % templates.count]
            var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(template)) as? [String: Any])
            json["id"] = "drum08k-fixture-\(index + 1)"
            json["title"] = "擴展測試 \(index + 1)"
            json["instruction"] = "跟著節奏穩穩敲（變體 \(index + 1)）"
            json["bpm"] = bpms[index % bpms.count]
            json["bars"] = bars[(index / bpms.count) % bars.count]
            let lesson = try JSONDecoder().decode(Lesson.self, from: JSONSerialization.data(withJSONObject: json))
            return (lesson, 11 + index)
        }
    }

    private struct StemKey: Hashable { let bpm: Int; let bars: Int; let style: DrummerMusicStyle }

    /// Returns how many variants presented without per-screen code.
    private func present(_ variants: [(lesson: Lesson, number: Int)], stems: inout [StemKey: Bool]) throws -> Int {
        let bundledIDs = Set(try LessonCatalog.bundled().lessons.map(\.id))
        var accepted = 0
        for (offset, variant) in variants.enumerated() {
            let lesson = variant.lesson, context = lesson.id
            XCTAssertNoThrow(try lesson.validate(), context)
            XCTAssertFalse(bundledIDs.contains(lesson.id), "fixture must stay offline: \(context)")
            let spec = DrummerLevelCatalog.spec(for: lesson, fallbackNumber: variant.number)
            XCTAssertEqual(spec.lessonID, lesson.id, context)
            XCTAssertFalse(spec.stageTitle.isEmpty || spec.chapterTitle.isEmpty || spec.skillTag.isEmpty, context)
            XCTAssertEqual(spec.pedagogicalTip, lesson.instruction, context)

            // Music comes from the existing data-driven backing track; one render per unique combination.
            let key = StemKey(bpm: lesson.bpm, bars: lesson.bars, style: spec.musicStyle)
            if stems[key] == nil {
                let band = DrummerBackingTrack.bandStems(sampleRate: 48_000, bpm: lesson.bpm, bars: lesson.bars, style: spec.musicStyle)
                let expected = Int((48_000.0 * 60 * Double(lesson.bars * 4) / Double(lesson.bpm)).rounded())
                let peak = band?.mix(mask: 0x0F).reduce(Float.zero) { max($0, abs($1)) } ?? .infinity
                stems[key] = band.map { $0.stems.count == 4 && $0.base.count == expected } == true && peak <= DrummerBackingTrack.maxPeak
            }
            XCTAssertEqual(stems[key], true, "stems \(key)")

            // Shared stage geometry: the band fits on screen for common phone sizes.
            for size in [CGSize(width: 390, height: 520), CGSize(width: 375, height: 460)] {
                let layout = DrummerStageLayout(size: size, showActor: true)
                for point in layout.bandPositions {
                    XCTAssertTrue(CGRect(origin: .zero, size: size).contains(point), "\(context) band at \(point) in \(size)")
                }
            }

            // Shared HUD and result presentation for every joined count.
            let joined = offset % 5
            XCTAssertEqual(DrummerHUD.collectionLabel(joinedCount: joined), "森林樂團 \(joined)/4")
            XCTAssertEqual(GameResultView.presentationTier(joinedCount: joined).rawValue, joined)
            let summary = try TimingSession(targets: [TimingTarget(id: 0, time: 1, stroke: .right)]).summary
            let view = GameResultView(celebration: AnyView(Image(systemName: "star.fill")), title: spec.stageTitle, summary: summary, stars: min(joined, 3),
                                      concertTheme: true, concertFriends: joined, concertJoinedBars: Set(0..<joined), best: 0, comparison: true,
                                      saved: false, saveFailed: false, advice: spec.pedagogicalTip,
                                      retry: {}, next: nil, retrySave: {}, discard: {}, journey: {})
                .frame(width: 390).padding().background(ConcertStageTheme.skyBottom)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 1
            XCTAssertNotNil(renderer.uiImage, context)

            accepted += 1
        }
        return accepted
    }

    func testOfflineVariantsScaleOneTenThirtyWithoutPerScreenCode() throws {
        var stems: [StemKey: Bool] = [:]
        var report: [[String: Any]] = []
        for tier in [1, 10, 30] {
            let start = Date()
            let accepted = try present(Self.variants(tier), stems: &stems)
            XCTAssertEqual(accepted, tier)
            report.append(["tier": tier, "accepted": accepted, "wall_seconds": Date().timeIntervalSince(start),
                           "human_hours": "NOT_MEASURED"])
        }
        if let dir = ProcessInfo.processInfo.environment["DRUM08_SCALE_DIR"] {
            let data = try JSONSerialization.data(withJSONObject: ["tiers": report, "unique_stem_renders": stems.count], options: [.prettyPrinted, .sortedKeys])
            try data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("08K-scale-report.json"))
        }
    }

    func testVariantsAreDistinctAndCoverBPMAndBarMatrix() throws {
        let thirty = try Self.variants(30)
        XCTAssertEqual(Set(thirty.map(\.lesson.id)).count, 30)
        XCTAssertEqual(Set(thirty.map(\.lesson.bpm)), Set(Self.bpms))
        XCTAssertEqual(Set(thirty.map(\.lesson.bars)), Set(Self.bars))
        XCTAssertEqual(Set(thirty.map { DrummerLevelCatalog.spec(for: $0.lesson, fallbackNumber: $0.number).musicStyle }).count,
                       DrummerMusicStyle.allCases.count)
    }
}
