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
    static func chapter(for lesson: Lesson, fallbackNumber: Int = 1) -> (number: Int, title: String) {
        if let known = specsByID[lesson.id] { return (known.chapterNumber, known.chapterTitle) }
        return chapterForNumber(max(1, fallbackNumber))
    }

    private static func chapterForNumber(_ number: Int) -> (number: Int, title: String) {
        if number <= 4 { return (1, "森林鼓手") }
        if number <= 8 { return (2, "叢林節奏探險") }
        return (3, "森林巨星")
    }

    static func spec(for lesson: Lesson, fallbackNumber: Int = 3) -> DrummerLevelSpec {
        if let known = specsByID[lesson.id] { return known }
        let number = max(1, fallbackNumber)
        let chapter = chapterForNumber(number)
        let stages = ["森林音樂會", "叢林派對舞台", "星光大舞台"]
        let styles = DrummerMusicStyle.allCases
        return DrummerLevelSpec(
            lessonID: lesson.id,
            lessonNumber: number, chapterNumber: chapter.number,
            chapterTitle: chapter.title,
            stageTitle: stages[chapter.number - 1],
            musicStyle: styles[(number - 1) % styles.count],
            skillTag: "節奏練習",
            pedagogicalTip: lesson.instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "跟著節奏穩穩練習" : lesson.instruction
        )
    }

    static let orderedSpecs: [DrummerLevelSpec] = [
        DrummerLevelSpec(lessonID: "first-beat",
            lessonNumber: 1, chapterNumber: 1, chapterTitle: "森林鼓手",
            stageTitle: "森林音樂會", musicStyle: .forestMarch,
            skillTag: "四分音符 · 右手",
            pedagogicalTip: "跟著大拍穩穩敲右手"),
        DrummerLevelSpec(lessonID: "quarter-hands",
            lessonNumber: 2, chapterNumber: 1, chapterTitle: "森林鼓手",
            stageTitle: "森林音樂會", musicStyle: .forestMarch,
            skillTag: "四分音符 · 左右交替",
            pedagogicalTip: "大拍右手左手輪流敲"),
        DrummerLevelSpec(lessonID: "eighth",
            lessonNumber: 3, chapterNumber: 1, chapterTitle: "森林鼓手",
            stageTitle: "森林音樂會", musicStyle: .dinoRock,
            skillTag: "八分音符 · 右手",
            pedagogicalTip: "一拍兩下，穩定跟上八分拍"),
        DrummerLevelSpec(lessonID: "eighth-hands",
            lessonNumber: 4, chapterNumber: 1, chapterTitle: "森林鼓手",
            stageTitle: "森林音樂會", musicStyle: .dinoRock,
            skillTag: "八分音符 · 左右交替",
            pedagogicalTip: "右左交替，流暢敲出搖滾感"),
        DrummerLevelSpec(lessonID: "quarter-rest",
            lessonNumber: 5, chapterNumber: 2, chapterTitle: "叢林節奏探險",
            stageTitle: "叢林派對舞台", musicStyle: .jungleCarnival,
            skillTag: "四分音符與休止",
            pedagogicalTip: "留白也是節奏，空格先停手"),
        DrummerLevelSpec(lessonID: "eighth-rest",
            lessonNumber: 6, chapterNumber: 2, chapterTitle: "叢林節奏探險",
            stageTitle: "叢林派對舞台", musicStyle: .jungleCarnival,
            skillTag: "八分音符與空拍",
            pedagogicalTip: "左右手搭配休止，保持乾淨空拍"),
        DrummerLevelSpec(lessonID: "sixteenth",
            lessonNumber: 7, chapterNumber: 2, chapterTitle: "叢林節奏探險",
            stageTitle: "叢林派對舞台", musicStyle: .funkGroove,
            skillTag: "十六分音符 · 右手",
            pedagogicalTip: "一拍四格均勻連擊，先穩再快"),
        DrummerLevelSpec(lessonID: "sixteenth-hands",
            lessonNumber: 8, chapterNumber: 2, chapterTitle: "叢林節奏探險",
            stageTitle: "叢林派對舞台", musicStyle: .funkGroove,
            skillTag: "十六分音符 · 左右交替",
            pedagogicalTip: "快速右左輪流，保持每拍等距"),
        DrummerLevelSpec(lessonID: "offbeat",
            lessonNumber: 9, chapterNumber: 3, chapterTitle: "森林巨星",
            stageTitle: "星光大舞台", musicStyle: .forestAdventure,
            skillTag: "反拍切分基礎",
            pedagogicalTip: "大拍先留白，反拍準確敲下"),
        DrummerLevelSpec(lessonID: "mixed",
            lessonNumber: 10, chapterNumber: 3, chapterTitle: "森林巨星",
            stageTitle: "星光大舞台", musicStyle: .forestAdventure,
            skillTag: "綜合節奏大合奏",
            pedagogicalTip: "結合左右手、十六分與休止，率領全員合奏"),
    ]
    static let specsByID: [String: DrummerLevelSpec] = Dictionary(uniqueKeysWithValues: orderedSpecs.map { ($0.lessonID, $0) })
}
