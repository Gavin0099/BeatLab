import BeatLabCore
import SwiftUI
import XCTest
@testable import BeatLab

@MainActor
final class DRUM08MetronomeTests: XCTestCase {
    func testIdleMetronomeRendersAtLargeAndAccessibility5() throws {
        let suite = "DRUM08MetronomeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let configuration = ConfigurationStore(repository: ConfigurationRepository(defaults: defaults))
        let practice = PracticeStore(repository: ProgressRepository(defaults: defaults))
        // Initializing the audio object does not start its engine.
        let audio = MetronomeAudio()
        for size in [DynamicTypeSize.large, .accessibility5] {
            let screen = MetronomeView(openPractice: {})
                .environmentObject(configuration)
                .environmentObject(practice)
                .environmentObject(audio)
                .environment(\.dynamicTypeSize, size)
                .frame(width: 375, height: 667)
            XCTAssertNotNil(ImageRenderer(content: screen).uiImage)
        }
    }
}
