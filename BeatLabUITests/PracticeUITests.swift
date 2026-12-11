import XCTest

final class PracticeUITests: XCTestCase {
    @MainActor
    private func openFirstCompanionLesson(in app: XCUIApplication) throws {
        let lesson = app.buttons["journeyLesson.first-beat"]
        // Observe the visible, hittable frame, then prove the actual touch and
        // exact transition without a launch route or score substitution.
        try reveal(lesson, in: app)
        XCTAssertTrue(lesson.isEnabled)
        lesson.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 1 關 ·"))
    }
    @MainActor
    private func openCompanion(_ key: String, in app: XCUIApplication) throws {
        try selectTab("練習", in: app)
        try reveal(app.buttons["chooseCompanion"], in: app); app.buttons["chooseCompanion"].tap()
        XCTAssertTrue(app.navigationBars["選擇夥伴"].waitForExistence(timeout: 5))
        try reveal(app.buttons["companion.\(key)"], in: app); app.buttons["companion.\(key)"].tap()
        try waitForCompanionDismissal(in: app)
        try openFirstCompanionLesson(in: app)
    }
    @MainActor
    private func companionTouchRetry(_ key: String, title: String, mission: String) throws {
        let app = freshApp(); try openCompanion(key, in: app)
        XCTAssertTrue(app.staticTexts[mission].exists); capture(app, "\(key) themed preparation")
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.buttons["practiceTapPad"].waitForExistence(timeout: 5))
        let scene = app.otherElements["eggMissionScene"], pad = app.buttons["practiceTapPad"], stop = app.buttons["stopPractice"]
        // Resolve the geometry once, then send a genuine multitap gesture.
        // Repeated AX queries plus a4s sleep used up the actual20s lesson.
        XCTAssertTrue(scene.exists); XCTAssertLessThan(scene.frame.maxY, pad.frame.minY)
        XCTAssertTrue(pad.isHittable)
        // Observe the actual count-in ending; a fast AX pass must not send the
        // entire gesture before the transport accepts practice input.
        let cue = app.staticTexts["jumpCue"]
        XCTAssertTrue(cue.waitForExistence(timeout: 5))
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT label BEGINSWITH %@", "先聽"), object: cue)
        guard XCTWaiter.wait(for: [ready], timeout: 8) == .completed else {
            XCTFail("Actual companion count-in did not end")
            return
        }
        pad.tap(withNumberOfTaps: 10, numberOfTouches: 1)
        XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "), "Actual UIKit touches must produce a real accepted hit")
        assertEssentialGameRows(in: app)
        capture(app, "\(key) actual live runner"); stop.tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
        try openFirstCompanionLesson(in: app)
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.staticTexts["jumpMatches"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["jumpMatches"].label, "命中 0 / 16")
        app.buttons["stopPractice"].tap()
    }
    @MainActor
    private func assertEssentialGameRows(in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let heading = app.staticTexts["activeLessonNumber"].frame
        let count = app.staticTexts["jumpMatches"].frame
        // Independent normal-text legibility bounds, not copied layout values.
        XCTAssertGreaterThanOrEqual(heading.height, 16)
        XCTAssertGreaterThanOrEqual(count.height, 10)
        XCTAssertGreaterThanOrEqual(heading.minY, window.minY)
        XCTAssertLessThanOrEqual(count.maxY, app.buttons["practiceTapPad"].frame.minY)
    }
    @MainActor
    func testCatCloudActualTouchCancelAndRestart() throws {
        try companionTouchRetry("cat", title: "貓咪", mission: "把魚送回雲端小屋")
    }
    @MainActor
    func testRobotCircuitActualTouchCancelAndRestart() throws {
        try companionTouchRetry("robot", title: "機器人", mission: "把能源送回充電站")
    }
    @MainActor
    func testBothCompanionsNoInputReallyFailsAndRetryKeepsProgressLocked() throws {
        for key in ["cat", "robot"] {
            let app = freshApp(); try openCompanion(key, in: app)
            try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
            XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout: 30))
            XCTAssertTrue(app.staticTexts["practiceSummary"].label.contains("再"))
            XCTAssertEqual(app.otherElements["practiceStars"].label, "這次得到 0 顆星")
            XCTAssertFalse(app.buttons["nextLesson"].exists); capture(app, "\(key) actual failure")
            try reveal(app.buttons["retryLesson"], in: app); app.buttons["retryLesson"].tap()
            XCTAssertTrue(app.staticTexts["jumpMatches"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["jumpMatches"].label, "命中 0 / 16")
            app.buttons["stopPractice"].tap()
            XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
        }
    }
    @MainActor
    func testBothCompanionLargestTextControlsCanBeReached() throws {
        for key in ["cat", "robot"] {
            let app = freshApp(largestText: true); try openCompanion(key, in: app)
            capture(app, "\(key) accessibility preparation")
            try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
            XCTAssertTrue(app.buttons["practiceTapPad"].waitForExistence(timeout: 5))
            try reveal(app.buttons["stopPractice"], in: app); capture(app, "\(key) accessibility stop")
            app.buttons["stopPractice"].tap()
            try openFirstCompanionLesson(in: app)
            try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
            try reveal(app.buttons["practiceTapPad"], in: app); XCTAssertTrue(app.buttons["practiceTapPad"].isHittable)
            capture(app, "\(key) accessibility pad")
            app.terminate()
        }
    }
    @MainActor
    func testSeededTenLessonsPreparationStartCancelSmoke() async throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        // The QA runner seeds only this isolated DEBUG suite, with reviewed v1
        // progress. No production bypass and no owner progress are modified.
        app.launchEnvironment["BEATLAB_UI_TEST_SUITE"] = "BeatLabUITests.TenLessonSmoke"
        app.launch()
        guard app.staticTexts["10 / 10 關"].waitForExistence(timeout: 5) else {
            throw XCTSkip("Requires explicit isolated TenLessonSmoke fixture; unseeded run is not walkthrough evidence")
        }
        let fixtures = ["first-beat", "quarter-hands", "eighth", "eighth-hands", "quarter-rest", "eighth-rest", "sixteenth", "sixteenth-hands", "offbeat", "mixed"]
        try reveal(app.buttons["dailyPractice"], in: app)
        app.buttons["dailyPractice"].tap()
        for (index, id) in fixtures.enumerated() {
            let browse = app.buttons["browseLessons"]
            try reveal(browse, in: app); browse.tap()
            XCTAssertTrue(app.navigationBars["節奏挑戰"].waitForExistence(timeout: 5))
            let lesson = app.buttons["lesson.\(id)"]
            try reveal(lesson, in: app)
            XCTAssertTrue(lesson.isEnabled)
            lesson.tap()
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 \(index + 1) 關 ·"), "Preparation must match selected catalog ID \(id)")
            capture(app, "Lesson \(index + 1) preparation")
            let start = app.buttons["startLesson"]
            try reveal(start, in: app); start.tap()
            // Start/Stop smoke: send the genuine cancellation immediately.
            // AX queries and screenshots here can outlast the real short lesson.
            // Preparation identity and unchanged progress remain observable gates.
            app.buttons["stopPractice"].tap()
            XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["journeyProgress"].label, "10 / 10 關完成")
            let prepare = app.buttons["prepareRecommended"]
            try reveal(prepare, in: app); prepare.tap()
        }
    }
    @MainActor
    private func assertWholeGameVisible(_ app: XCUIApplication, dual: Bool) {
        let scene=app.otherElements["rhythmGameStage"].firstMatch
        let pad=app.buttons[dual ? "practiceTapPad.right" : "practiceTapPad"],stop=app.buttons["stopPractice"]
        XCTAssertTrue(pad.waitForExistence(timeout:5));XCTAssertTrue(scene.exists)
        let window=app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(scene.frame.height,44)
        let top=app.statusBars.firstMatch.exists ? app.statusBars.firstMatch.frame.maxY : window.minY
        XCTAssertGreaterThanOrEqual(scene.frame.minY,top)
        XCTAssertLessThanOrEqual(scene.frame.maxY,pad.frame.minY)
        XCTAssertLessThanOrEqual(stop.frame.maxY,window.maxY)
        XCTAssertGreaterThanOrEqual(pad.frame.height,44);XCTAssertGreaterThanOrEqual(stop.frame.height,44)
        XCTAssertTrue(pad.isHittable);XCTAssertTrue(stop.isHittable)
        if dual {
            let left=app.buttons["practiceTapPad.left"]
            XCTAssertTrue(left.isHittable);XCTAssertGreaterThanOrEqual(left.frame.height,44)
            XCTAssertLessThanOrEqual(left.frame.maxX,pad.frame.minX,"Left-hand pad must be physically left of the right-hand pad")
        }
    }
    @MainActor
    func testFirstLargestTextShowsWholeGameSceneAndReachableControls() throws {
        let app=freshApp(largestText:true)
        try reveal(app.buttons["dailyPractice"],in:app);app.buttons["dailyPractice"].tap()
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        assertWholeGameVisible(app,dual:false)
        XCTAssertEqual(app.staticTexts["activeLessonNumber"].label,"第 1 關")
        let initialHeight=app.otherElements["rhythmPlayfield"].firstMatch.frame.height
        capture(app,"GAME28 largest first full scene and controls")
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
        XCTAssertEqual(app.otherElements["rhythmPlayfield"].firstMatch.frame.height,initialHeight,accuracy:0.1,"Feedback must not resize the game stage")
        assertWholeGameVisible(app,dual:false);capture(app,"GAME28 largest first active stable stage")
        app.buttons["stopPractice"].tap()
    }
    @MainActor
    func testFourthLargestTextWholeSceneZeroResultStarsClearTabAndRetry() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.LayoutFourth"
        app.launchArguments=["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch();XCTAssertTrue(app.staticTexts["3 / 10 關"].waitForExistence(timeout:5))
        try reveal(app.buttons["dailyPractice"],in:app);app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 4 關"))
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        assertWholeGameVisible(app,dual:true)
        XCTAssertEqual(app.staticTexts["activeLessonNumber"].label,"第 4 關")
        capture(app,"GAME28 largest fourth full scene and controls")
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:25))
        let stars=app.otherElements["practiceStars"]
        XCTAssertEqual(stars.label,"這次得到 0 顆星");XCTAssertFalse(app.buttons["nextLesson"].exists)
        try reveal(stars,in:app,requiresHit:false)
        XCTAssertLessThanOrEqual(stars.frame.maxY,app.tabBars.firstMatch.frame.minY)
        capture(app,"GAME28 largest zero result stars clear tab")
        try reveal(app.buttons["retryLesson"],in:app);app.buttons["retryLesson"].tap()
        assertWholeGameVisible(app,dual:true)
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 32")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label,"3 / 10 關完成")
        try reveal(app.buttons["journeyChapter.1"],in:app);app.buttons["journeyChapter.1"].tap()
        try reveal(app.buttons["journeyLesson.quarter-rest"],in:app,requiresHit:false)
        XCTAssertFalse(app.buttons["journeyLesson.quarter-rest"].isEnabled)
    }

    @MainActor
    func testHighDensityActualTouchesCancelAnd64Or40NoteRestart() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.HighLevels"
        app.launch();XCTAssertTrue(app.staticTexts["9 / 10 關"].waitForExistence(timeout:5))
        try selectTab("練習", in: app)
        for (level,id,total) in [(7,"sixteenth",64),(8,"sixteenth-hands",64),(10,"mixed",40)] {
            try reveal(app.buttons["journeyChapter.2"],in:app);app.buttons["journeyChapter.2"].tap()
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5));XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 \(level) 關"))
            capture(app,"GAME30 level\(level) grouped preparation")
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            assertWholeGameVisible(app,dual:level != 7)
            let lane=app.otherElements["rhythmPlayfield"].firstMatch,window=app.windows.firstMatch.frame
            XCTAssertGreaterThanOrEqual(lane.frame.minX,window.minX);XCTAssertLessThanOrEqual(lane.frame.maxX,window.maxX)
            XCTAssertEqual(lane.label,"左、右節奏軌道，音符到固定黃線時敲擊")
            XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / \(total)")
            let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
            XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
            let pad=app.buttons[level == 7 ? "practiceTapPad" : "practiceTapPad.right"],height=app.otherElements["eggMissionScene"].firstMatch.frame.height
            if level == 7{pad.tap(withNumberOfTaps:10,numberOfTouches:1)}else{pad.tap(withNumberOfTaps:5,numberOfTouches:1);app.buttons["practiceTapPad.left"].tap(withNumberOfTaps:5,numberOfTouches:1)}
            XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "))
            XCTAssertEqual(app.otherElements["eggMissionScene"].firstMatch.frame.height,height,accuracy:0.1)
            capture(app,"GAME30 level\(level) actual touches")
            app.buttons["stopPractice"].tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["journeyProgress"].label,"9 / 10 關完成")
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            XCTAssertTrue(pad.waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / \(total)")
            app.buttons["stopPractice"].tap()
        }
    }
    @MainActor
    func testMixedLargestTextZeroResultAndFortyNoteRetry() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.HighLargest"
        app.launchArguments=["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch();XCTAssertTrue(app.staticTexts["9 / 10 關"].waitForExistence(timeout:5))
        try reveal(app.buttons["dailyPractice"],in:app);app.buttons["dailyPractice"].tap()
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        assertWholeGameVisible(app,dual:true)
        let lane=app.otherElements["rhythmPlayfield"].firstMatch,window=app.windows.firstMatch.frame
        XCTAssertGreaterThanOrEqual(lane.frame.minX,window.minX);XCTAssertLessThanOrEqual(lane.frame.maxX,window.maxX)
        XCTAssertEqual(lane.label,"左、右節奏軌道，音符到固定黃線時敲擊");XCTAssertEqual(app.staticTexts["activeLessonNumber"].label,"第 10 關")
        capture(app,"GAME30 largest mixed full scene and four groups")
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:25))
        XCTAssertEqual(app.otherElements["practiceStars"].label,"這次得到 0 顆星");XCTAssertFalse(app.buttons["nextLesson"].exists)
        XCTAssertEqual(app.otherElements["eggMissionScene"].value as? String,"需要再試一次，抵達 0/40 座小島")
        try reveal(app.otherElements["practiceStars"],in:app,requiresHit:false)
        XCTAssertLessThanOrEqual(app.otherElements["practiceStars"].frame.maxY,app.tabBars.firstMatch.frame.minY)
        capture(app,"GAME30 largest mixed zero result")
        try reveal(app.buttons["retryLesson"],in:app);app.buttons["retryLesson"].tap()
        assertWholeGameVisible(app,dual:true);XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 40")
        app.buttons["stopPractice"].tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["journeyProgress"].label,"9 / 10 關完成")
    }

    @MainActor
    func testRestLessonsActualGridWaitTouchesCancelAndEmptyRestart() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.RestLevels"
        app.launch();XCTAssertTrue(app.staticTexts["8 / 10 關"].waitForExistence(timeout:5))
        try selectTab("練習", in: app)
        for (level,id,total,chapter) in [(5,"quarter-rest",8,1),(6,"eighth-rest",20,1),(9,"offbeat",16,2)] {
            try reveal(app.buttons["journeyChapter.\(chapter)"],in:app);app.buttons["journeyChapter.\(chapter)"].tap()
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 \(level) 關"));capture(app,"GAME29 level\(level) preparation")
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            assertWholeGameVisible(app,dual:level != 5)
            let pad=app.buttons[level == 5 ? "practiceTapPad" : "practiceTapPad.right"]
            XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / \(total)")
            let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
            XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed,"Observe actual count-in; independent native targets verify rest gaps")
            capture(app,"GAME29 level\(level) actual rest cell")
            pad.tap(withNumberOfTaps:10,numberOfTouches:1)
            XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "),"Actual post-count-in touches must match at least one authored note")
            capture(app,"GAME29 level\(level) actual touch")
            app.buttons["stopPractice"].tap()
            XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["journeyProgress"].label,"8 / 10 關完成")
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            XCTAssertTrue(pad.waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / \(total)")
            app.buttons["stopPractice"].tap()
        }
        try reveal(app.buttons["journeyLesson.mixed"],in:app,requiresHit:false);XCTAssertFalse(app.buttons["journeyLesson.mixed"].isEnabled)
    }
    @MainActor
    func testOffbeatActualZeroResultDoesNotUnlockAndRetryKeeps16Notes() throws {
        continueAfterFailure=false
        let app=XCUIApplication();app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.RestZero"
        app.launch();XCTAssertTrue(app.staticTexts["8 / 10 關"].waitForExistence(timeout:5))
        try reveal(app.buttons["dailyPractice"],in:app);app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5));XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 9 關"))
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:25))
        XCTAssertEqual(app.otherElements["practiceStars"].label,"這次得到 0 顆星");XCTAssertFalse(app.buttons["nextLesson"].exists)
        capture(app,"GAME29 ninth zero result")
        try reveal(app.buttons["retryLesson"],in:app);app.buttons["retryLesson"].tap()
        assertWholeGameVisible(app,dual:true);XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 16")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["journeyProgress"].label,"8 / 10 關完成")
    }

    @MainActor
    func testDenseLevelsActualTouchesCancelAnd32IslandRestart() throws {
        continueAfterFailure = false
        let app=XCUIApplication()
        // External reviewed prior-level fixture only. No injected hits/routes.
        app.launchEnvironment["BEATLAB_UI_TEST_SUITE"]="BeatLabUITests.DenseLevels"
        app.launch()
        XCTAssertTrue(app.staticTexts["3 / 10 關"].waitForExistence(timeout:5))
        try selectTab("練習", in: app)
        for (level,id) in [(3,"eighth"),(4,"eighth-hands")] {
            try reveal(app.buttons["journeyChapter.1"],in:app);app.buttons["journeyChapter.1"].tap()
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
            XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 \(level) 關"))
            capture(app,"GAME27 level\(level) preparation")
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            let pad=app.buttons[level == 3 ? "practiceTapPad" : "practiceTapPad.right"]
            XCTAssertTrue(pad.waitForExistence(timeout:5));XCTAssertGreaterThanOrEqual(pad.frame.height,44)
            if level == 4 {XCTAssertTrue(app.buttons["practiceTapPad.left"].isHittable)}
            XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 32")
            XCTAssertTrue(app.staticTexts["activeLessonNumber"].label.hasPrefix("第 \(level) 關"))
            let stageHeight=app.otherElements["eggMissionScene"].firstMatch.frame.height
            // Observe the real four-beat count-in; input before it must be ignored.
            let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
            XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
            if level == 4 {
                pad.tap(withNumberOfTaps:5,numberOfTouches:1)
                app.buttons["practiceTapPad.left"].tap(withNumberOfTaps:5,numberOfTouches:1)
            } else {pad.tap(withNumberOfTaps:10,numberOfTouches:1)}
            XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "),"Actual UIKit input after count-in must match dense targets")
            XCTAssertEqual(app.otherElements["eggMissionScene"].firstMatch.frame.height,stageHeight,accuracy:0.1,"Accepted/extra feedback cannot resize the stage")
            capture(app,"GAME27 level\(level) live touches")
            app.buttons["stopPractice"].tap()
            XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
            XCTAssertEqual(app.staticTexts["journeyProgress"].label,"3 / 10 關完成")
            try reveal(app.buttons["journeyLesson.quarter-rest"],in:app,requiresHit:false)
            XCTAssertFalse(app.buttons["journeyLesson.quarter-rest"].isEnabled)
            try reveal(app.buttons["journeyLesson.\(id)"],in:app);app.buttons["journeyLesson.\(id)"].tap()
            try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
            XCTAssertTrue(pad.waitForExistence(timeout:5))
            XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 32")
            app.buttons["stopPractice"].tap()
        }
    }

    @MainActor
    private func secondLevelApp(largestText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        // External fixture saves ONLY a reviewed first-level result in this
        // isolated suite. Production unlock/start code still runs unchanged.
        app.launchEnvironment["BEATLAB_UI_TEST_SUITE"] = "BeatLabUITests.SecondLevel"
        if largestText {
            app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        XCTAssertTrue(app.staticTexts["1 / 10 關"].waitForExistence(timeout:5),"Requires explicit saved-first fixture")
        return app
    }
    @MainActor
    func testSecondLevelActualDualTouchesCancelAndRestart() throws {
        let app = secondLevelApp()
        app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["preparedLessonNumber"].label,"第 2 關 · 左右輪流")
        XCTAssertEqual(app.staticTexts["oneStarGoal"].label,"一星：跟上 12 / 16 拍，最多多按 4 次")
        capture(app,"GAME26 second preparation")
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        let right=app.buttons["practiceTapPad.right"],left=app.buttons["practiceTapPad.left"]
        XCTAssertTrue(right.waitForExistence(timeout:5));XCTAssertTrue(left.isHittable)
        XCTAssertEqual(app.staticTexts["activeLessonNumber"].label,"第 2 關 · 節奏冒險")
        XCTAssertTrue(app.staticTexts["65 BPM"].exists)
        XCTAssertGreaterThanOrEqual(right.frame.height,44);XCTAssertGreaterThanOrEqual(left.frame.height,44)
        XCTAssertLessThanOrEqual(left.frame.maxX,right.frame.minX,"Left-hand pad must be physically left of the right-hand pad")
        XCTAssertEqual(left.label,"左手 L 跟拍區");XCTAssertEqual(right.label,"右手 R 跟拍區")
        let counter=app.staticTexts["jumpMatches"]
        for i in 0..<12 {
            (i%2==0 ? right : left).tap()
            if i>2 && !counter.label.hasPrefix("命中 0 ") {break}
        }
        XCTAssertFalse(counter.label.hasPrefix("命中 0 "),"Actual UIKit dual-pad touches must be matched")
        capture(app,"GAME26 actual dual-pad live game")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label,"1 / 10 關完成")
        try reveal(app.buttons["journeyChapter.1"],in:app);app.buttons["journeyChapter.1"].tap()
        try reveal(app.buttons["journeyLesson.eighth"],in:app,requiresHit:false)
        XCTAssertFalse(app.buttons["journeyLesson.eighth"].isEnabled)
        try reveal(app.buttons["journeyChapter.0"],in:app);app.buttons["journeyChapter.0"].tap()
        try reveal(app.buttons["journeyLesson.quarter-hands"],in:app);app.buttons["journeyLesson.quarter-hands"].tap()
        try reveal(app.buttons["startLesson"],in:app);app.buttons["startLesson"].tap()
        XCTAssertTrue(counter.waitForExistence(timeout:5));XCTAssertEqual(counter.label,"命中 0 / 16")
        app.buttons["stopPractice"].tap()
    }
    @MainActor
    func testSecondLevelLargestTextZeroInputFailureKeepsThirdLocked() throws {
        let app = secondLevelApp(largestText:true)
        app.buttons["dailyPractice"].tap()
        try reveal(app.buttons["startLesson"],in:app);capture(app,"GAME26 largest preparation")
        app.buttons["startLesson"].tap()
        let right=app.buttons["practiceTapPad.right"],left=app.buttons["practiceTapPad.left"],stop=app.buttons["stopPractice"]
        XCTAssertTrue(right.waitForExistence(timeout:5));XCTAssertTrue(left.isHittable);XCTAssertTrue(stop.isHittable)
        XCTAssertGreaterThanOrEqual(right.frame.height,44);XCTAssertGreaterThanOrEqual(left.frame.height,44)
        XCTAssertLessThanOrEqual(left.frame.maxX,right.frame.minX,"Large text preserves physical left/right placement")
        XCTAssertEqual(left.label,"左手 L 跟拍區");XCTAssertEqual(right.label,"右手 R 跟拍區")
        XCTAssertLessThanOrEqual(stop.frame.maxY,right.frame.minY)
        capture(app,"GAME26 largest dual-pad controls")
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:25))
        XCTAssertEqual(app.otherElements["practiceStars"].label,"這次得到 0 顆星")
        XCTAssertFalse(app.buttons["nextLesson"].exists);capture(app,"GAME26 actual zero-input failure")
        try reveal(app.buttons["retryLesson"],in:app);app.buttons["retryLesson"].tap()
        XCTAssertTrue(right.waitForExistence(timeout:5));XCTAssertTrue(left.exists)
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 16")
        stop.tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        try reveal(app.buttons["journeyChapter.1"],in:app);app.buttons["journeyChapter.1"].tap()
        try reveal(app.buttons["journeyLesson.eighth"],in:app,requiresHit:false)
        XCTAssertFalse(app.buttons["journeyLesson.eighth"].isEnabled)
    }

    @MainActor
    func testNewDualLaneActualTouchesPauseResumeRestartAndExit() throws {
        let app = freshApp()
        try selectTab("練習", in: app)
        try openFirstCompanionLesson(in: app)
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        let right=app.buttons["practiceTapPad"],left=app.buttons["practiceTapPad.left"]
        XCTAssertTrue(right.waitForExistence(timeout:5)); XCTAssertTrue(left.isHittable)
        XCTAssertLessThan(left.frame.maxX,right.frame.minX)
        XCTAssertGreaterThanOrEqual(left.frame.height,44); XCTAssertGreaterThanOrEqual(right.frame.width,44)
        let field = app.descendants(matching: .any).matching(identifier: "rhythmPlayfield").firstMatch
        if !field.exists { print("RHYTHM_PLAYFIELD_AX_DIAGNOSTIC",app.debugDescription) }
        XCTAssertTrue(field.exists)
        XCTAssertGreaterThanOrEqual(field.frame.height,44)
        XCTAssertLessThanOrEqual(field.frame.maxY,right.frame.minY)
        capture(app,"new A fixed lanes and pads")
        app.buttons["pausePractice"].tap()
        XCTAssertTrue(app.buttons["resumePractice"].waitForExistence(timeout:5))
        app.buttons["resumePractice"].tap()
        XCTAssertTrue(right.waitForExistence(timeout:5))
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
        // A rapid multi-tap batch may fit entirely between legal windows.
        // Send real individual touches and observe actual matcher output;
        // no score injection, clock override or wider window is involved.
        for _ in 0..<12 {
            right.tap()
            if !app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 ") { break }
        }
        capture(app, "A actual individual touch judgment")
        XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "))
        app.buttons["pausePractice"].tap()
        XCTAssertTrue(app.buttons["restartPractice"].waitForExistence(timeout:5))
        capture(app,"new pause controls")
        app.buttons["restartPractice"].tap()
        XCTAssertTrue(app.staticTexts["jumpMatches"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 16")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
    }
    @MainActor
    func testNewLargestTextAResultRetryAndLocks() throws {
        let app=freshApp(largestText:true)
        try selectTab("練習", in: app); try openFirstCompanionLesson(in:app)
        capture(app,"new preparation maximum text")
        try reveal(app.buttons["startLesson"],in:app); app.buttons["startLesson"].tap()
        let left=app.buttons["practiceTapPad.left"],right=app.buttons["practiceTapPad"]
        XCTAssertTrue(right.waitForExistence(timeout:5)); XCTAssertTrue(left.isHittable)
        XCTAssertLessThanOrEqual(left.frame.maxY,app.windows.firstMatch.frame.maxY)
        XCTAssertGreaterThanOrEqual(left.frame.height,44)
        capture(app,"new A maximum text live")
        app.buttons["pausePractice"].tap()
        XCTAssertTrue(app.buttons["resumePractice"].waitForExistence(timeout:5))
        try reveal(app.buttons["resumePractice"],in:app)
        capture(app,"new pause maximum text scroll controls")
        app.buttons["resumePractice"].tap()
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:30))
        XCTAssertEqual(app.otherElements["practiceStars"].label,"這次得到 0 顆星")
        XCTAssertFalse(app.buttons["nextLesson"].exists)
        try reveal(app.buttons["retryLesson"],in:app); capture(app,"new zero result maximum text")
        app.buttons["retryLesson"].tap()
        XCTAssertTrue(right.waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 16")
        app.buttons["stopPractice"].tap()
    }
    @MainActor
    func testNewPausedBackgroundCancelsAndKeepsProgressLocked() throws {
        let app=freshApp()
        try selectTab("練習", in: app); try openFirstCompanionLesson(in:app)
        try reveal(app.buttons["startLesson"],in:app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.buttons["pausePractice"].waitForExistence(timeout:5)); app.buttons["pausePractice"].tap()
        XCTAssertTrue(app.buttons["resumePractice"].waitForExistence(timeout:5))
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["resumePractice"].exists)
        try reveal(app.buttons["backToJourney"],in:app); app.buttons["backToJourney"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label,"0 / 10 關完成")
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
        XCTAssertFalse(app.buttons["resumePractice"].exists)
        capture(app,"new actual OS background cancels paused session")
    }
    @MainActor
    func testNewRunnerComparisonActualInputAndIsolatedExit() throws {
        let app=freshApp()
        try selectTab("練習", in: app)
        app.buttons["practiceSettings"].tap()
        let comparison=app.buttons["comparison.quarter-hands.runner"]
        try reveal(comparison,in:app); comparison.tap()
        let right=app.buttons["practiceTapPad.right"]
        XCTAssertTrue(right.waitForExistence(timeout:5))
        let field = app.descendants(matching: .any).matching(identifier: "rhythmPlayfield").firstMatch
        if !field.exists { print("RHYTHM_PLAYFIELD_AX_DIAGNOSTIC",app.debugDescription) }
        XCTAssertTrue(field.exists)
        XCTAssertGreaterThanOrEqual(field.frame.height,44)
        XCTAssertLessThanOrEqual(field.frame.maxY,right.frame.minY)
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
        right.tap(withNumberOfTaps:8,numberOfTouches:1)
        capture(app,"new B time based approach")
        XCTAssertFalse(app.staticTexts["jumpMatches"].label.hasPrefix("命中 0 "))
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
        try selectTab("首頁", in: app)
        try reveal(app.buttons["dailyPractice"],in:app); app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout:5))
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].label.hasPrefix("第 1 關 ·"),"Home must open its actual recommended lesson, never retain the locked trial selection")
        try reveal(app.buttons["startLesson"],in:app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.buttons["practiceTapPad"].waitForExistence(timeout:5))
        app.buttons["stopPractice"].tap()
    }

    @MainActor
    private func waitForCompanionDismissal(in app: XCUIApplication) throws {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: app.navigationBars["選擇夥伴"])
        guard XCTWaiter.wait(for: [gone], timeout: 5) == .completed else {
            throw NSError(domain: "PracticeUITransition", code: 1, userInfo: [NSLocalizedDescriptionKey: "Companion sheet did not actually dismiss"])
        }
    }
    @MainActor
    private func selectTab(_ title: String, in app: XCUIApplication) throws {
        let button = app.buttons[title]
        if button.exists && button.isHittable { button.tap(); return }
        // iPadOS18 floating tabs are exported as Other, unlike iPhone TabBar.
        // Resolve the actual visible label/geometry rather than assume a type.
        let item = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
        guard item.waitForExistence(timeout: 5), item.isHittable else {
            print("TAB_AX_DIAGNOSTIC", app.debugDescription)
            throw NSError(domain: "PracticeUITab", code: 1, userInfo: [NSLocalizedDescriptionKey: "Visible tab missing: \(title)"])
        }
        item.tap()
    }
    @MainActor
    private func freshApp(largestText: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["BEATLAB_UI_TEST_SUITE"] = "BeatLabUITests.\(UUID().uuidString)"
        app.launchArguments = ["--reset-test-settings"]
        if largestText {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch(); return app
    }
    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    @MainActor
    private func reveal(_ element: XCUIElement, in app: XCUIApplication, requiresHit: Bool = true) throws {
        let window = app.windows.firstMatch
        XCTAssertGreaterThan(window.frame.width, 300, "A real primary window is required for scrolling")
        let course = app.navigationBars["節奏挑戰"]
        if course.exists {
            let scroll = app.scrollViews.firstMatch
            let top = course.frame.maxY
            let bottom = window.frame.maxY
            for _ in 0..<24 {
                XCTAssertTrue(course.exists, "Course sheet must remain presented while scrolling")
                let frame = element.exists ? element.frame : .zero
                let visibleHeight = max(0, min(bottom, frame.maxY) - max(top, frame.minY))
                if element.exists && frame.midY >= top + 22 && frame.midY <= bottom - 22 && visibleHeight >= 44 && (!requiresHit || element.isHittable) { return }
                // A full-height fling can oscillate past a short row. Move a
                // bounded distance with no held press, retaining a44pt visible
                // activation area and asserting the exact prepared lesson.
                let middle = (top + bottom) / 2
                let shift = element.exists ? min(160, max(-160, middle - frame.midY)) : -160
                let origin = scroll.coordinate(withNormalizedOffset: .zero)
                let localMiddle = middle - scroll.frame.minY
                origin.withOffset(CGVector(dx: scroll.frame.width * 0.9, dy: localMiddle - shift / 2))
                    .press(forDuration: 0, thenDragTo: origin.withOffset(CGVector(dx: scroll.frame.width * 0.9, dy: localMiddle + shift / 2)), withVelocity: .slow, thenHoldForDuration: 0)
            }
            capture(app, "Course visibility failure \(element.identifier)")
            print("COURSE_AX_DIAGNOSTIC", element.debugDescription, scroll.frame)
            throw NSError(domain: "PracticeUIVisibility", code: 2, userInfo: [NSLocalizedDescriptionKey: "Course row not visible: \(element.identifier)"])
        }
        let picker = app.navigationBars["選擇夥伴"]
        if picker.exists {
            let scroll = app.scrollViews.firstMatch
            let top = picker.frame.maxY, bottom = window.frame.maxY
            for _ in 0..<24 {
                XCTAssertTrue(picker.exists, "Companion picker must remain open while revealing a row")
                let frame = element.exists ? element.frame : .zero
                if element.exists && frame.minY >= top && frame.maxY <= bottom && (!requiresHit || element.isHittable) { return }
                // A held coordinate drag can select a plain button instead of
                // revealing it. Use the actual scroll view's scrolling gesture.
                if element.exists && frame.midY < (top + bottom) / 2 { scroll.swipeDown(velocity: .slow) }
                else { scroll.swipeUp(velocity: .slow) }
            }
            throw NSError(domain: "PracticeUIVisibility", code: 4, userInfo: [NSLocalizedDescriptionKey: "Companion row not visible: \(element.identifier)"])
        }
        let inPicker = false
        let top = app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.frame.maxY : app.statusBars.firstMatch.exists ? app.statusBars.firstMatch.frame.maxY : window.frame.minY
        // A presented sheet covers the underlying tab bar; use its own viewport.
        // The SE has no bottom home-indicator inset. Do not invent a 30pt
        // exclusion zone: use the observed tab bar or actual app viewport.
        let bottom = !inPicker && app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame.minY : window.frame.maxY
        // At XXXL, selecting a companion leaves the first lesson more than
        // eight capped drags away. Recheck after reaching it instead of failing
        // immediately after the last gesture made the frame fully visible.
        for _ in 0..<24 {
            guard element.exists else { throw NSError(domain: "PracticeUIVisibility", code: 3, userInfo: [NSLocalizedDescriptionKey: "Control disappeared before scrolling: \(element.identifier)"]) }
            let frame = element.exists ? element.frame : .zero
            // Offscreen UIKit accessibility pads can throw when asked for an
            // activation point. Observe the viewport before querying the hit
            // point; retain both conditions once the control is on screen.
            if element.exists && frame.minY >= top && frame.maxY <= bottom && (!requiresHit || element.isHittable) { return }
            // Use the observed primary window and explicit center pixels.
            // The application accessibility root may have no geometry.
            let origin = window.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: window.frame.width / 2, dy: 0))
            let middle = (top + bottom) / 2
            // Center the observed element with a slow, held drag. A fixed fling
            // can jump over the fully visible range of a tall Dynamic Type row.
            let shift = element.exists ? min(220, max(-220, middle - frame.midY)) : -180
            origin.withOffset(CGVector(dx: 0, dy: middle - shift / 2)).press(forDuration: 0.05,
                thenDragTo: origin.withOffset(CGVector(dx: 0, dy: middle + shift / 2)),
                withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        capture(app, "Visibility failure \(element.identifier)")
        print("GAME13_VISIBILITY_FAILURE \(element.debugDescription)")
        throw NSError(domain: "PracticeUIVisibility", code: 1, userInfo: [NSLocalizedDescriptionKey:
            "Control not visible: \(element.identifier), frame \(element.exists ? element.frame : .zero), viewport \(top)...\(bottom)"])
    }
    @MainActor
    func testDailyLessonOpensLaneAndCanStopWithoutUnlockingNextLesson() async throws {
        let app = freshApp()
        let daily = app.buttons["dailyPractice"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5)); daily.tap()
        XCTAssertTrue(app.navigationBars["練習"].waitForExistence(timeout: 5))
        let start = app.buttons["startLesson"]
        try reveal(start, in: app)
        capture(app, "Journey lesson preparation")
        start.tap()
        let pad = app.buttons["practiceTapPad"]
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        XCTAssertFalse(app.tabBars.buttons["節拍器"].isHittable, "Challenge must not expose tab navigation")
        capture(app, "Journey live drum pad and count-in")
        XCTAssertTrue(app.staticTexts["jumpMatches"].exists)
        XCTAssertTrue(app.staticTexts["jumpCue"].exists)
        pad.tap()
        let stop = app.buttons["stopPractice"]
        try reveal(stop, in: app)
        stop.tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
        let browse = app.buttons["browseLessons"]
        try reveal(browse, in: app)
        browse.tap()
        let second = app.buttons["lesson.quarter-hands"]
        for _ in 0..<6 where !second.isHittable { app.swipeUp() }
        XCTAssertFalse(second.isEnabled)
        XCTAssertFalse(app.staticTexts["practiceSummary"].exists)
    }
    @MainActor
    func testJourneyChaptersLocksSettingsAndHomePreparation() async throws {
        let app = freshApp()
        try selectTab("練習", in: app)
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
        capture(app, "Native rhythm journey map")
        XCTAssertEqual(app.staticTexts["adventureCompanion"].label, "恐龍準備好了！")
        for (key, title) in [("robot", "機器人"), ("dinosaur", "恐龍")] {
            try reveal(app.buttons["chooseCompanion"], in: app); app.buttons["chooseCompanion"].tap()
            XCTAssertTrue(app.navigationBars["選擇夥伴"].waitForExistence(timeout: 5))
            try reveal(app.buttons["companion.\(key)"], in: app); capture(app, "Companion picker \(key)"); app.buttons["companion.\(key)"].tap()
            try waitForCompanionDismissal(in: app)
            XCTAssertTrue(app.staticTexts["adventureCompanion"].waitForExistence(timeout: 5))
            XCTAssertEqual(app.staticTexts["adventureCompanion"].label, "\(title)準備好了！")
            XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
            capture(app, "Selected \(key) adventure companion")
        }
        XCTAssertEqual(app.staticTexts["adventureDestination"].label, "起拍小島")
        XCTAssertEqual(app.otherElements["adventureSticker.0"].value as? String, "完成篇章後獲得")
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
        XCTAssertEqual(app.buttons["journeyLesson.quarter-hands"].value as? String, "完成第 1 關後解鎖")
        try reveal(app.buttons["journeyChapter.1"], in: app); app.buttons["journeyChapter.1"].tap()
        XCTAssertEqual(app.staticTexts["adventureDestination"].label, "回聲森林")
        try reveal(app.staticTexts["adventureDestination"], in: app)
        capture(app, "Adventure echo forest")
        try reveal(app.buttons["journeyChapter.1"],in:app);app.buttons["journeyChapter.1"].tap()
        try reveal(app.buttons["journeyLesson.eighth"],in:app,requiresHit:false)
        XCTAssertFalse(app.buttons["journeyLesson.eighth"].isEnabled)
        XCTAssertEqual(app.buttons["journeyLesson.eighth"].value as? String, "完成第 2 關後解鎖")
        try reveal(app.buttons["journeyChapter.2"], in: app); app.buttons["journeyChapter.2"].tap()
        XCTAssertEqual(app.staticTexts["adventureDestination"].label, "星光舞台")
        try reveal(app.staticTexts["adventureDestination"], in: app)
        capture(app, "Adventure starlight stage")
        try reveal(app.buttons["journeyChapter.0"], in: app); app.buttons["journeyChapter.0"].tap()
        try reveal(app.buttons["journeyLesson.first-beat"], in: app); app.buttons["journeyLesson.first-beat"].tap()
        XCTAssertTrue(app.buttons["startLesson"].waitForExistence(timeout: 5))
        app.buttons["practiceSettings"].tap()
        XCTAssertTrue(app.navigationBars["練習設定"].waitForExistence(timeout: 5))
        app.segmentedControls["interfaceMode"].buttons["標準"].tap()
        app.navigationBars.buttons["完成"].tap()
        XCTAssertTrue(app.steppers.firstMatch.exists, "Standard mode retains adjustable challenge BPM")
        try reveal(app.buttons["backToJourney"], in: app); app.buttons["backToJourney"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].exists)
        try selectTab("首頁", in: app)
        try reveal(app.buttons["dailyPractice"], in: app); app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.buttons["startLesson"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["journeyProgress"].exists, "Home must open selected preparation rather than remain on the map")
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.otherElements["eggMissionScene"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["jumpMatches"].exists)
        try reveal(app.staticTexts["jumpMatches"], in: app)
        capture(app, "Selected dinosaur rhythm jump challenge")
        try reveal(app.buttons["stopPractice"], in: app); app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
    }
    @MainActor
    func testNoTapChallengeShowsRealFailureAndKeepsNextLocked() async throws {
        let app = freshApp()
        app.buttons["dailyPractice"].tap()
        XCTAssertTrue(app.staticTexts["把恐龍蛋帶回家"].exists)
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["practiceSummary"].label.contains("再"))
        XCTAssertEqual(app.otherElements["practiceStars"].label, "這次得到 0 顆星")
        XCTAssertFalse(app.buttons["nextLesson"].exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "漏拍", "16")).firstMatch.exists)
        capture(app, "Native actual no-input result")
        try reveal(app.buttons["retryLesson"], in: app); app.buttons["retryLesson"].tap()
        let counter = app.staticTexts["jumpMatches"]
        XCTAssertTrue(counter.waitForExistence(timeout: 5)); XCTAssertEqual(counter.label, "命中 0 / 16")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        // Reopen the preparation; failed/retried/cancelled runs keep next locked.
        let first = app.buttons["journeyLesson.first-beat"]
        try reveal(first, in: app); first.tap()
        try reveal(app.buttons["backToJourney"], in: app); app.buttons["backToJourney"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
        XCTAssertEqual(app.otherElements["adventureSticker.0"].value as? String, "完成篇章後獲得", "A failed run must not award a chapter sticker")
    }
    @MainActor
    func testRunnerCuesAndJumpControlNeverCoverEachOther() async throws {
        let app = freshApp()
        app.buttons["dailyPractice"].tap()
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        let pad = app.buttons["practiceTapPad"]
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        let cue = app.staticTexts["jumpCue"]
        let stop = app.buttons["stopPractice"]
        let appFrame = app.windows.firstMatch.frame
        let navigationBottom = app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.frame.maxY : app.statusBars.firstMatch.exists ? app.statusBars.firstMatch.frame.maxY : appFrame.minY
        let viewport = CGRect(x: 0, y: navigationBottom, width: appFrame.width, height: appFrame.maxY - navigationBottom)
        let cueFrame = cue.frame, padFrame = pad.frame, stopFrame = stop.frame
        for (name, frame) in [("cue", cueFrame), ("pad", padFrame), ("stop", stopFrame)] {
            XCTAssertGreaterThan(frame.height, 0)
            XCTAssertTrue(viewport.contains(frame), "Clipped \(name): \(frame)")
        }
        // SwiftUI can expose both a container and inherited child IDs. Measure
        // the union of all lane frames rather than silently picking a child.
        let laneElements = app.descendants(matching: .any).matching(identifier: "rhythmPlayfield").allElementsBoundByIndex
        XCTAssertFalse(laneElements.isEmpty)
        let laneFrame = laneElements.reduce(CGRect.null) { $0.union($1.frame) }
        XCTAssertTrue(viewport.contains(laneFrame), "Clipped rhythm lane: \(laneFrame)")
        XCTAssertLessThanOrEqual(laneFrame.maxY, padFrame.minY, "Rhythm cannot be hidden beneath jump pad")
        XCTAssertLessThanOrEqual(stopFrame.maxY, padFrame.minY)
        capture(app, "Runner complete viewport")
        // Keep a viewport test inside the real twenty-second lesson. Actual
        // matched touch/restart is a separate runtime test; duplicate/extra is
        // covered through the real matcher and browser clock-cued inputs.
        stop.tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label, "0 / 10 關完成")
    }

    @MainActor
    func testRunnerLargeTextCanReachSceneRhythmJumpAndStop() async throws {
        // Independent actual runs: fixed footer must be reachable immediately.
        // Avoid generic preparation scroll queries consuming the live20s course.
        for region in ["stop", "jump", "scene", "rhythm"] {
            let app = freshApp(largestText: true)
            app.buttons["dailyPractice"].tap()
            try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
            if region == "stop" {
                let stop = app.buttons["stopPractice"]
                XCTAssertTrue(stop.waitForExistence(timeout: 5)); stop.tap()
                XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
            } else if region == "jump" {
                let pad = app.buttons["practiceTapPad"]
                XCTAssertTrue(pad.waitForExistence(timeout: 5)); XCTAssertTrue(pad.isHittable)
                pad.tap(); capture(app, "Cross-island large-text jump footer")
            } else {
                let control = app.otherElements[region == "scene" ? "rhythmGameStage" : "rhythmPlayfield"].firstMatch
                XCTAssertTrue(control.waitForExistence(timeout: 5))
                let window = app.windows.firstMatch.frame
                XCTAssertTrue(window.contains(control.frame), "Rhythm must remain inside the real fixed game viewport")
                capture(app, "Cross-island large-text \(region)")
            }
            app.terminate()
        }
    }

    @MainActor
    func testRealTouchesClearObstaclesAndNewRunStartsEmpty() async throws {
        let app = freshApp()
        app.buttons["dailyPractice"].tap()
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        let pad = app.buttons["practiceTapPad"]
        XCTAssertTrue(pad.waitForExistence(timeout: 5))
        let counter = app.staticTexts["jumpMatches"]
        // Real UI touches, no injected TimingHit or fake clock. This proves
        // visual clearance can follow actual matching, not timing precision.
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT label BEGINSWITH %@", "先聽"), object: app.staticTexts["jumpCue"])
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
        for _ in 0..<10 {
            if counter.exists && !counter.label.hasPrefix("命中 0 ") { break }
            pad.tap()
        }
        XCTAssertTrue(counter.exists)
        XCTAssertFalse(counter.label.hasPrefix("命中 0 "), "Actual matched touches must clear an obstacle")
        assertEssentialGameRows(in: app)
        capture(app, "Runner actual matched touch clearance")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))
        let first = app.buttons["journeyLesson.first-beat"]
        try reveal(first, in: app); first.tap()
        try reveal(app.buttons["startLesson"], in: app); app.buttons["startLesson"].tap()
        XCTAssertTrue(counter.waitForExistence(timeout: 5))
        XCTAssertEqual(counter.label, "命中 0 / 16")
        app.buttons["stopPractice"].tap()
    }

    @MainActor
    func testDrummerActualInputPauseRetryAndIsolatedZeroResult() throws {
        let app=freshApp();try openDrummerTrial(in:app)
        let right=app.buttons["practiceTapPad.right"],left=app.buttons["practiceTapPad.left"]
        XCTAssertTrue(right.waitForExistence(timeout:5))
        app.buttons["pausePractice"].tap()
        XCTAssertTrue(app.buttons["restartPractice"].waitForExistence(timeout:5));capture(app,"Drummer paused before expiry")
        app.buttons["restartPractice"].tap();XCTAssertTrue(right.waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 32")
        XCTAssertTrue(app.staticTexts["practiceSummary"].waitForExistence(timeout:26))
        XCTAssertEqual(app.otherElements["practiceStars"].label,"這次得到 0 顆星")
        XCTAssertFalse(app.buttons["nextLesson"].exists);capture(app,"Drummer zero-input real result")
        try reveal(app.buttons["retryLesson"],in:app);app.buttons["retryLesson"].tap()
        // DRUM-02: retry replays the dinosaur's demo bar first; skip it to reach the judged run.
        if app.buttons["drummer.demo.skip"].waitForExistence(timeout:3) { app.buttons["drummer.demo.skip"].tap() }
        XCTAssertTrue(right.waitForExistence(timeout:5));XCTAssertTrue(left.isHittable)
        XCTAssertLessThan(left.frame.maxX,right.frame.minX+1);XCTAssertGreaterThanOrEqual(right.frame.height,44)
        let ready=XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT label BEGINSWITH %@","先聽"),object:app.staticTexts["jumpCue"])
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:8),.completed)
        let matches=app.staticTexts["jumpMatches"]
        for _ in 0..<12 {
            guard right.exists else { break }
            right.tap()
            if matches.exists, matches.label.range(of:"命中 [1-9][0-9]* / 32",options:.regularExpression) != nil { break }
        }
        XCTAssertTrue(matches.exists,"An expired field cannot count as evidence of a successful touch")
        XCTAssertNotNil(matches.label.range(of:"命中 [1-9][0-9]* / 32",options:.regularExpression))
        capture(app,"Drummer actual individual touch and judged feedback")
        app.buttons["stopPractice"].tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label,"0 / 10 關完成")
        XCTAssertFalse(app.buttons["journeyLesson.quarter-hands"].isEnabled)
    }
    @MainActor
    func testDrummerMaximumTextControlsAndNoWriteOnExit() throws {
        let app=freshApp(largestText:true);try openDrummerTrial(in:app)
        let left=app.buttons["practiceTapPad.left"],right=app.buttons["practiceTapPad.right"]
        XCTAssertTrue(left.waitForExistence(timeout:5));XCTAssertTrue(right.isHittable)
        XCTAssertLessThanOrEqual(right.frame.maxY,app.windows.firstMatch.frame.maxY)
        XCTAssertGreaterThanOrEqual(right.frame.height,44);capture(app,"Drummer maximum text live")
        app.buttons["pausePractice"].tap();try reveal(app.buttons["resumePractice"],in:app)
        app.buttons["resumePractice"].tap();XCTAssertTrue(right.waitForExistence(timeout:5))
        app.buttons["stopPractice"].tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
        XCTAssertEqual(app.staticTexts["journeyProgress"].label,"0 / 10 關完成")
    }
    @MainActor
    func testDrummerDemoPlaysThenHandsOverToJudgedRun() throws {
        // DRUM-02: the dinosaur's demo bar is not judged and ends on its own.
        let app=freshApp();try selectTab("練習",in:app);app.buttons["practiceSettings"].tap()
        let trial=app.buttons["comparison.eighth.drummer"];try reveal(trial,in:app);trial.tap()
        let replay=app.buttons["drummer.demo.replay"],skip=app.buttons["drummer.demo.skip"]
        XCTAssertTrue(replay.waitForExistence(timeout:5));XCTAssertTrue(skip.isHittable)
        Thread.sleep(forTimeInterval:1.6);capture(app,"Drummer demo listening")
        let right=app.buttons["practiceTapPad.right"]
        if right.exists { right.tap() }
        // No judged session exists during the demo, so a tap cannot score.
        XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 0")
        Thread.sleep(forTimeInterval:2.9);capture(app,"Drummer demo your turn")
        let gone=XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:skip)
        XCTAssertEqual(XCTWaiter.wait(for:[gone],timeout:8),.completed)
        XCTAssertTrue(right.waitForExistence(timeout:5));XCTAssertEqual(app.staticTexts["jumpMatches"].label,"命中 0 / 32")
        capture(app,"Drummer judged run after demo")
        app.buttons["stopPractice"].tap();XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout:5))
    }
    @MainActor
    private func openDrummerTrial(in app:XCUIApplication) throws {
        try selectTab("練習",in:app);app.buttons["practiceSettings"].tap()
        let trial=app.buttons["comparison.eighth.drummer"];try reveal(trial,in:app);trial.tap()
        let skip=app.buttons["drummer.demo.skip"]
        if skip.waitForExistence(timeout:3) { skip.tap() }
    }

    @MainActor
    func testChapterOneFormalLessonStartsOnDrummerStageAndHandsOverFromDemo() throws {
        let app = freshApp()
        try selectTab("練習", in: app)
        let lesson = app.buttons["journeyLesson.first-beat"]
        try reveal(lesson, in: app)
        lesson.tap()
        let start = app.buttons["startLesson"]
        try reveal(start, in: app)
        start.tap()

        XCTAssertTrue(app.otherElements["drummerPlayfield"].waitForExistence(timeout: 5))
        let skip = app.buttons["drummer.demo.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        capture(app, "Chapter 1 Lesson 1 drummer demo")

        skip.tap()
        let matches = app.staticTexts["jumpMatches"]
        let playing = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "命中 0 / 16"), object: matches)
        XCTAssertEqual(XCTWaiter.wait(for: [playing], timeout: 5), .completed)
        XCTAssertEqual(matches.label, "命中 0 / 16")
        let right = app.buttons["practiceTapPad.right"]
        XCTAssertTrue(right.waitForExistence(timeout: 5))
        XCTAssertTrue(right.isHittable)
        let number = app.staticTexts["activeLessonNumber"]
        XCTAssertTrue(number.exists)
        XCTAssertEqual(number.label, "第 1 關")
        capture(app, "Chapter 1 Lesson 1 drummer playing")

        app.buttons["stopPractice"].tap()
        let progress = app.staticTexts["journeyProgress"]
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertEqual(progress.label, "0 / 10 關完成")
    }

    @MainActor
    func testDRUM08BaselineFivePages() throws {
        let app = freshApp()
        capture(app, "DRUM08A Home top")

        // Scroll to the final lesson node while retaining the floating tab bar in view.
        let lastLesson = app.buttons["journeyLesson.mixed"]
        for _ in 0..<20 where !lastLesson.isHittable { app.swipeUp() }
        if lastLesson.exists { capture(app, "DRUM08A Home bottom last lesson and tab bar") }
        else { capture(app, "DRUM08A Home bottom unavailable without seeded lessons") }

        try selectTab("節拍器", in: app)
        capture(app, "DRUM08A Metronome idle top")
        for _ in 0..<12 { app.swipeUp() }
        capture(app, "DRUM08A Metronome bottom fixed transport and beat cards")

        // A fresh unseeded install exposes the first lesson through the journey.
        try selectTab("練習", in: app)
        let first = app.buttons["journeyLesson.first-beat"]
        try reveal(first, in: app)
        first.tap()
        XCTAssertTrue(app.staticTexts["preparedLessonNumber"].waitForExistence(timeout: 5))
        capture(app, "DRUM08A first lesson preparation")
        // The owner's 65 BPM eighth-note alternating-hands lesson has an
        // unseeded preview entry in the existing Practice Settings sheet.
        try selectTab("練習", in: app)
        app.buttons["practiceSettings"].tap()
        let fourth = app.buttons["comparison.eighth-hands.drummer"]
        try reveal(fourth, in: app)
        fourth.tap()
        // The preview entry may open preparation or go straight to the stage.
        let prepared = app.staticTexts["preparedLessonNumber"]
        if prepared.waitForExistence(timeout: 3) {
            XCTAssertTrue(prepared.label.hasPrefix("第 4 關"))
            capture(app, "DRUM08A Lesson 4 65 BPM preparation")
            try reveal(app.buttons["startLesson"], in: app)
            app.buttons["startLesson"].tap()
        }
        XCTAssertTrue(app.buttons["drummer.demo.skip"].waitForExistence(timeout: 5))
        capture(app, "DRUM08A Lesson 4 drummer demo")
        // The capture can outlast the short demo; skip only if it is still up.
        if app.buttons["drummer.demo.skip"].exists { app.buttons["drummer.demo.skip"].tap() }
        let right = app.buttons["practiceTapPad.right"]
        let left = app.buttons["practiceTapPad.left"]
        XCTAssertTrue(right.waitForExistence(timeout: 5)); XCTAssertTrue(left.isHittable)
        let cue = app.staticTexts["jumpCue"]
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "NOT label BEGINSWITH %@", "先聽"), object: cue)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
        let matches = app.staticTexts["jumpMatches"]
        for _ in 0..<16 {
            right.tap(); left.tap()
            if matches.label.range(of: "命中 [1-9][0-9]* / 32", options: .regularExpression) != nil { break }
        }
        XCTAssertNotNil(matches.label.range(of: "命中 [1-9][0-9]* / 32", options: .regularExpression))
        capture(app, "DRUM08A Lesson 4 judged preview after alternating taps")
        app.buttons["stopPractice"].tap()
        XCTAssertTrue(app.staticTexts["journeyProgress"].waitForExistence(timeout: 5))

    }

    @MainActor
    func testDRUM08BaselineLargestText() throws {
        let app = freshApp(largestText: true)
        capture(app, "DRUM08A XXXL Home")
        try selectTab("節拍器", in: app)
        capture(app, "DRUM08A XXXL Metronome")
        try selectTab("練習", in: app)
        app.buttons["practiceSettings"].tap()
        let fourth = app.buttons["comparison.eighth-hands.drummer"]
        try reveal(fourth, in: app)
        fourth.tap()
        XCTAssertTrue(app.buttons["drummer.demo.skip"].waitForExistence(timeout: 5))
        capture(app, "DRUM08A XXXL drummer stage demo")
    }

    /// DRUM-08 evidence only: lesson 4 (65 BPM eighth-note alternating hands)
    /// played continuously so a screen recording shows the drummer motion.
    @MainActor
    func testDRUM08RecordLessonFourDrumming() throws {
        let app = freshApp()
        try selectTab("練習", in: app)
        app.buttons["practiceSettings"].tap()
        let fourth = app.buttons["comparison.eighth-hands.drummer"]
        try reveal(fourth, in: app)
        fourth.tap()
        if app.staticTexts["preparedLessonNumber"].waitForExistence(timeout: 3) {
            try reveal(app.buttons["startLesson"], in: app)
            app.buttons["startLesson"].tap()
        }
        let skip = app.buttons["drummer.demo.skip"]
        if skip.waitForExistence(timeout: 5) { Thread.sleep(forTimeInterval: 4); if skip.exists { skip.tap() } }
        let left = app.buttons["practiceTapPad.left"], right = app.buttons["practiceTapPad.right"]
        XCTAssertTrue(right.waitForExistence(timeout: 5))
        let end = Date().addingTimeInterval(20)
        var useRight = true
        while Date() < end, right.exists, right.isHittable { (useRight ? right : left).tap(); useRight.toggle() }
        capture(app, "DRUM08 lesson 4 after continuous drumming")
    }
}
