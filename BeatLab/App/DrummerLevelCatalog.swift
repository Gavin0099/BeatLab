import Foundation
import BeatLabCore

/// Data-driven drum-first music style presets shared across all formal lessons.
enum DrummerMusicStyle: String, CaseIterable, Equatable, Sendable {
    case forestMarch = "forest_march"
    case dinoRock = "dino_rock"
    case jungleCarnival = "jungle_carnival"
    case funkGroove = "funk_groove"
    case forestAdventure = "forest_adventure"

    var displayName: String {
        switch self {
        case .forestMarch: return "森林進行曲"
        case .dinoRock: return "恐龍搖滾"
        case .jungleCarnival: return "叢林嘉年華"
        case .funkGroove: return "Funk Groove"
        case .forestAdventure: return "恐龍大冒險"
        }
    }
}

/// Data-driven stage, music, and pedagogy metadata for a BeatLab formal lesson.
struct DrummerLevelSpec: Equatable, Sendable {
    let lessonID: String
    let lessonNumber: Int
    let chapterNumber: Int
    let chapterTitle: String
    let stageTitle: String
    let musicStyle: DrummerMusicStyle
    let skillTag: String
    let pedagogicalTip: String
}

enum DrummerLevelCatalog {
    static func spec(for lesson: Lesson, fallbackNumber: Int = 3) -> DrummerLevelSpec {
        if let known = specsByID[lesson.id] { return known }
        return DrummerLevelSpec(
            lessonID: lesson.id,
            lessonNumber: max(1, fallbackNumber),
            chapterNumber: 1,
            chapterTitle: "森林鼓手",
            stageTitle: "森林音樂會",
            musicStyle: .forestMarch,
            skillTag: "節奏練習",
            pedagogicalTip: lesson.instruction
        )
    }

    static let orderedSpecs: [DrummerLevelSpec] = []
    static let specsByID: [String: DrummerLevelSpec] = [:]
}
