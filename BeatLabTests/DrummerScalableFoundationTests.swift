import XCTest
@testable import BeatLab
import BeatLabCore

final class DrummerScalableFoundationTests: XCTestCase {
    func testCatalogCoversAllTenBundledFormalLessonsWithUniqueNumbersAndNonEmptyMetadata() throws {
        let lessons = try LessonCatalog.bundled().lessons
        let ids = ["first-beat", "quarter-hands", "eighth", "eighth-hands", "quarter-rest", "eighth-rest", "sixteenth", "sixteenth-hands", "offbeat", "mixed"]
        let styles: [DrummerMusicStyle] = [.forestMarch, .forestMarch, .dinoRock, .dinoRock, .jungleCarnival, .jungleCarnival, .funkGroove, .funkGroove, .forestAdventure, .forestAdventure]
        let chapters = [1, 1, 1, 1, 2, 2, 2, 2, 3, 3]
        XCTAssertEqual(lessons.map(\.id), ids)
        XCTAssertEqual(DrummerLevelCatalog.orderedSpecs.map(\.lessonID), ids)
        XCTAssertEqual(DrummerLevelCatalog.orderedSpecs.map(\.lessonNumber), Array(1...10))
        XCTAssertEqual(Set(DrummerLevelCatalog.orderedSpecs.map(\.lessonNumber)).count, 10)
        for (index, lesson) in lessons.prefix(ids.count).enumerated() {
            let spec = try XCTUnwrap(DrummerLevelCatalog.specsByID[lesson.id])
            XCTAssertEqual(DrummerLevelCatalog.spec(for: lesson, fallbackNumber: 30), spec)
            XCTAssertEqual(spec.lessonNumber, index + 1)
            XCTAssertEqual(spec.chapterNumber, chapters[index])
            XCTAssertEqual(spec.musicStyle, styles[index])
            XCTAssertEqual(DrummerLevelCatalog.chapter(for: lesson, fallbackNumber: 30).number, chapters[index])
            XCTAssertFalse(spec.chapterTitle.isEmpty)
            XCTAssertFalse(spec.stageTitle.isEmpty)
            XCTAssertFalse(spec.skillTag.isEmpty)
            XCTAssertFalse(spec.pedagogicalTip.isEmpty)
        }
        XCTAssertEqual(DrummerLevelCatalog.specsByID["eighth"]?.stageTitle, "森林音樂會")
    }

    func testCatalogProvidesSafeFallbackForFutureLessons11Through30() throws {
        let template = try XCTUnwrap(LessonCatalog.bundled().lessons.first)
        let data = try JSONEncoder().encode(template)
        var fixture = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let expectedStyles: [DrummerMusicStyle] = [.forestMarch, .dinoRock, .jungleCarnival, .funkGroove, .forestAdventure]
        for (number, style) in zip(11...30, Array(repeating: expectedStyles, count: 4).flatMap { $0 }) {
            fixture["id"] = "future-\(number)"
            fixture["instruction"] = "保留課程提示 \(number)"
            let lesson = try JSONDecoder().decode(Lesson.self, from: JSONSerialization.data(withJSONObject: fixture))
            let spec = DrummerLevelCatalog.spec(for: lesson, fallbackNumber: number)
            let chapter = DrummerLevelCatalog.chapter(for: lesson, fallbackNumber: number)
            XCTAssertEqual(spec.lessonID, lesson.id)
            XCTAssertEqual(spec.lessonNumber, number)
            XCTAssertEqual(spec.chapterNumber, 3)
            XCTAssertEqual(spec.chapterTitle, "森林巨星")
            XCTAssertEqual(spec.stageTitle, "星光大舞台")
            XCTAssertEqual(chapter.number, spec.chapterNumber)
            XCTAssertEqual(chapter.title, spec.chapterTitle)
            XCTAssertEqual(spec.musicStyle, style)
            XCTAssertFalse(spec.skillTag.isEmpty)
            XCTAssertEqual(spec.pedagogicalTip, lesson.instruction)
        }
        fixture["id"] = "unvalidated"; fixture["instruction"] = " "
        let invalid = try JSONDecoder().decode(Lesson.self, from: JSONSerialization.data(withJSONObject: fixture))
        let fallback = DrummerLevelCatalog.spec(for: invalid, fallbackNumber: -1)
        XCTAssertEqual(fallback.lessonNumber, 1)
        XCTAssertFalse(fallback.pedagogicalTip.isEmpty)
    }

    func testAllTenLessonsHaveValidMultiBPMDrummerStemsAndDemoSamples() throws {
        func assertOutput(_ samples: [Float], count: Int, context: String) {
            XCTAssertEqual(samples.count, count, context)
            XCTAssertEqual(samples.first, 0, context)
            XCTAssertEqual(samples.last, 0, context)
            XCTAssertTrue(samples.allSatisfy(\.isFinite), context)
            let peak = samples.reduce(Float.zero) { max($0, abs($1)) }
            XCTAssertGreaterThan(peak, 0, context)
            XCTAssertLessThanOrEqual(peak, DrummerBackingTrack.maxPeak, context)
        }
        for lesson in try LessonCatalog.bundled().lessons {
            let spec = DrummerLevelCatalog.spec(for: lesson)
            let band = try XCTUnwrap(DrummerBackingTrack.bandStems(sampleRate: 48_000, bpm: lesson.bpm, bars: lesson.bars, style: spec.musicStyle))
            let demo = try XCTUnwrap(DrummerBackingTrack.demoSamples(sampleRate: 48_000, bpm: lesson.bpm, style: spec.musicStyle))
            let expected = Int((48_000.0 * 60 * Double(lesson.bars * 4) / Double(lesson.bpm)).rounded())
            let demoExpected = Int((48_000.0 * 60 * 4 / Double(lesson.bpm)).rounded())
            XCTAssertEqual(band.base.count, expected, lesson.id)
            XCTAssertEqual(band.stems.count, 4, lesson.id)
            let validShape = band.stems.count == 4 && band.stems.allSatisfy { $0.count == expected } && band.base.count == expected
            XCTAssertTrue(validShape, lesson.id)
            assertOutput(demo, count: demoExpected, context: "\(lesson.id) demo")
            if validShape {
                for mask: UInt8 in [0, 0x0F] {
                    assertOutput(band.mix(mask: mask), count: expected, context: "\(lesson.id) mask \(mask)")
                }
            }
        }
    }

    @MainActor
    func testFormalDrummerLessonStartsWithRealProgressAndSavesStarsWithoutLockingToLessonThree() async throws {
        let name = "BeatLabTests.DrummerFormal.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let repository = ProgressRepository(defaults: defaults)
        let store = PracticeStore(repository: repository), audio = MetronomeAudio()
        defer { store.cancel(audio: audio); audio.stop() }
        let lesson = try XCTUnwrap(store.lessons.first { $0.id == "first-beat" })
        let second = try XCTUnwrap(store.lessons.dropFirst().first)
        let third = try XCTUnwrap(store.lessons.dropFirst(2).first)
        XCTAssertTrue(store.unlocked(lesson))
        XCTAssertFalse(store.unlocked(second))
        XCTAssertFalse(store.unlocked(third))
        store.startDrummerLesson(lesson, audio: audio, includeDemo: false)
        XCTAssertFalse(store.isComparison)
        XCTAssertEqual(store.presentation, .drummer)
        for _ in 0..<80 where store.phase == .preparing { try await Task.sleep(nanoseconds: 25_000_000) }
        XCTAssertEqual(store.phase, .playing)
        let snapshot = try XCTUnwrap(store.gameSnapshot)
        for target in snapshot.targets { store.tap(at: target.time, stroke: target.stroke) }
        for _ in 0..<1200 where store.phase == .playing { try await Task.sleep(nanoseconds: 25_000_000) }
        XCTAssertEqual(store.phase, .finished)
        XCTAssertEqual(store.stars, 3)
        XCTAssertTrue(store.resultSaved)
        let restored = PracticeStore(repository: repository)
        XCTAssertEqual(restored.progress.results[lesson.id]?.stars, 3)
        XCTAssertTrue(restored.unlocked(second))
        XCTAssertFalse(restored.unlocked(third))
    }

    @MainActor
    func testChapterOneUsesDrummerStageAndChaptersTwoThreeStayIsolated() throws {
        let lessons = try LessonCatalog.bundled().lessons
        let ids = ["first-beat", "quarter-hands", "eighth", "eighth-hands", "quarter-rest", "eighth-rest", "sixteenth", "sixteenth-hands", "offbeat", "mixed"]
        XCTAssertEqual(lessons.map(\.id), ids, "Bundled catalog must match the chapter boundary")
        for (index, lesson) in lessons.enumerated() {
            XCTAssertEqual(PracticeView.usesDrummerStage(lesson), index < 4, "Unexpected stage for lesson \(lesson.id) at index \(index)")
        }
    }

    @MainActor
    func testChapterOneFormalLessonsSupportSixtyAndSixtyFiveBPMDynamicAudio() async throws {
        let name = "BeatLabTests.ChapterOneFormal.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let repository = ProgressRepository(defaults: defaults)
        let lessons = try LessonCatalog.bundled().lessons
        let first = try XCTUnwrap(lessons.first { $0.id == "first-beat" })
        let second = try XCTUnwrap(lessons.first { $0.id == "quarter-hands" })
        let audio = MetronomeAudio()
        defer { audio.stop() }

        @MainActor
        func assertFormalStart(_ lesson: Lesson, at bpm: Int, in store: PracticeStore) async throws {
            defer { store.cancel(audio: audio) }
            XCTAssertTrue(store.unlocked(lesson), lesson.id)
            XCTAssertEqual(lesson.bpm, bpm, lesson.id)
            XCTAssertEqual(DrummerLevelCatalog.spec(for: lesson).musicStyle, .forestMarch, lesson.id)
            XCTAssertFalse(audio.drummerDynamicStemsAvailable, "Audio must reset before \(lesson.id)")
            store.startDrummerLesson(lesson, audio: audio, includeDemo: false)
            for _ in 0..<100 where store.phase == .preparing {
                try await Task.sleep(nanoseconds: 25_000_000)
            }
            XCTAssertEqual(store.phase, .playing, store.notice ?? lesson.id)
            XCTAssertEqual(store.selected?.id, lesson.id)
            XCTAssertEqual(store.presentation, .drummer, lesson.id)
            XCTAssertFalse(store.isComparison, lesson.id)
            XCTAssertTrue(audio.drummerDynamicStemsAvailable, lesson.id)
            let snapshot = try XCTUnwrap(store.gameSnapshot, lesson.id)
            let firstBeat = try XCTUnwrap(audio.displayBeat(now: snapshot.epoch + 0.25), lesson.id)
            XCTAssertEqual(firstBeat.configuration.tempo.bpm, bpm, lesson.id)
        }

        let freshStore = PracticeStore(repository: repository)
        XCTAssertFalse(freshStore.unlocked(second))
        try await assertFormalStart(first, at: 60, in: freshStore)

        var session = try TimingSession(targets: first.pattern.targets(bpm: first.bpm, bars: first.bars, epoch: 100))
        for target in session.targets { session.tap(at: target.time) }
        var progress = PracticeProgress()
        progress.record(first, summary: session.summary)
        try repository.save(progress)
        let unlockedStore = PracticeStore(repository: repository)
        try await assertFormalStart(second, at: 65, in: unlockedStore)
    }

    @MainActor
    func testChapterOneDrummerPreviewAllowsAllFourLessonsWithoutSavingProgress() throws {
        let name = "BeatLabTests.ChapterOnePreview.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let repository = ProgressRepository(defaults: defaults)
        var initialProgress = PracticeProgress()
        initialProgress.mode = .standard
        try repository.save(initialProgress)
        let store = PracticeStore(repository: repository)
        let audio = MetronomeAudio()
        defer { audio.stop() }
        defer { store.cancel(audio: audio) }
        let lessons = try LessonCatalog.bundled().lessons
        let ids = ["first-beat", "quarter-hands", "eighth", "eighth-hands"]
        store.demoPlayer = { _, steps, subdivision, bpm in
            DrummerDemoTiming(start: PracticeStore.now(), steps: steps, stepDuration: 60 / Double(bpm * subdivision))
        }
        let initialData = try XCTUnwrap(defaults.data(forKey: ProgressRepository.storageKey))
        for (index, id) in ids.enumerated() {
            let lesson = try XCTUnwrap(lessons.first { $0.id == id })
            if index > 0 { XCTAssertFalse(store.unlocked(lesson), id) }
            store.startDrummerPreview(lesson, audio: audio)
            XCTAssertEqual(store.selected?.id, id)
            XCTAssertEqual(store.presentation, .drummer, id)
            XCTAssertTrue(store.isComparison, id)
            XCTAssertEqual(store.phase, .demo, id)
            XCTAssertNotNil(store.demo, id)
            XCTAssertEqual(repository.load().0, initialProgress, id)
            XCTAssertEqual(defaults.data(forKey: ProgressRepository.storageKey), initialData, id)
            store.cancel(audio: audio)
            XCTAssertEqual(repository.load().0, initialProgress, id)
            XCTAssertEqual(defaults.data(forKey: ProgressRepository.storageKey), initialData, id)
        }
    }

}
