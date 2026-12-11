import XCTest
import SwiftUI
import UIKit
@testable import BeatLab
import BeatLabCore

@MainActor
final class DRUM08HomeTests: XCTestCase {
    func testAdventureArtworkRendersInBothAppearancesAtAccessibilitySize() {
        for scheme in [ColorScheme.light, .dark] {
            let content = HomeAdventureArtwork()
                .frame(width: 100, height: 88)
                .environment(\.colorScheme, scheme)
                .environment(\.dynamicTypeSize, .accessibility5)
            let renderer = ImageRenderer(content: content)
            XCTAssertNotNil(renderer.uiImage)
        }
    }

    func testChapterMapMatchesCatalogAndUsesExistingArtwork() throws {
        let lessons = try LessonCatalog.bundled().lessons
        for chapter in HomeChapter.all {
            let first = lessons[chapter.firstLessonIndex]
            XCTAssertEqual(DrummerLevelCatalog.chapter(for: first, fallbackNumber: chapter.firstLessonIndex + 1).number, chapter.number)
            XCTAssertEqual(DrummerLevelCatalog.chapter(for: first, fallbackNumber: chapter.firstLessonIndex + 1).title, chapter.title)
            XCTAssertNotNil(UIImage(named: chapter.character), chapter.character)
            XCTAssertNotNil(UIImage(named: chapter.scene), chapter.scene)
            for (unlocked, size) in [(true, DynamicTypeSize.large), (false, .accessibility5)] {
                let renderer = ImageRenderer(content: HomeChapterCard(chapter: chapter, unlocked: unlocked).frame(width: 120).environment(\.dynamicTypeSize, size))
                XCTAssertNotNil(renderer.uiImage)
            }
        }
    }
}
