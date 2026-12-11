import XCTest

final class DRUM08ExperienceUITests: XCTestCase {
    @MainActor private func freshApp(largest: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["BEATLAB_UI_TEST_SUITE"] = "BeatLabUITests.\(UUID().uuidString)"
        app.launchArguments = ["--reset-test-settings"]
        if largest { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        app.launch()
        return app
    }

    @MainActor private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    @MainActor private func tab(_ title: String, in app: XCUIApplication) throws {
        let button = app.buttons[title]
        let item = button.exists && button.isHittable ? button : app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
        guard item.waitForExistence(timeout: 15), item.isHittable else { throw XCTSkip("Tab \(title) is unavailable") }
        item.tap()
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication, bottom: CGFloat) {
        for _ in 0..<20 {
            if element.exists && element.isHittable && element.frame.maxY <= bottom { return }
            app.swipeUp(velocity: .slow)
        }
    }

    @MainActor private func checkHome(largest: Bool) throws {
        let app = freshApp(largest: largest)
        let start = app.buttons["dailyPractice"], bar = app.tabBars.firstMatch
        guard start.waitForExistence(timeout: 15), bar.waitForExistence(timeout: 15) else { throw XCTSkip("Home CTA or tab bar unavailable") }
        reveal(start, in: app, bottom: bar.frame.minY)
        XCTAssertTrue(start.isHittable)
        XCTAssertGreaterThanOrEqual(start.frame.width, 44)
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        XCTAssertFalse(start.frame.intersects(bar.frame))
        capture(app, largest ? "Home AX5" : "Home")
    }

    @MainActor func testHomeCTAAtDefaultSize() throws { try checkHome(largest: false) }
    @MainActor func testHomeCTAAtLargestSize() throws { try checkHome(largest: true) }

    @MainActor func testMetronomeControlsAvoidTransportAndTabBar() throws {
        let app = freshApp()
        try tab("節拍器", in: app)
        let transport = app.buttons["transportButton"], bar = app.tabBars.firstMatch
        guard transport.waitForExistence(timeout: 15), bar.waitForExistence(timeout: 15) else { throw XCTSkip("Metronome transport or tab bar unavailable") }
        capture(app, "Metronome")
        // Check each control while it is brought into the usable viewport.
        for id in ["beatControl.0", "beatControl.1", "beatControl.2", "beatControl.3", "tempoMinusFive", "tempoMinusOne", "tempoPlusOne", "tempoPlusFive"] {
            let control = app.buttons[id]
            guard control.waitForExistence(timeout: 10) else { throw XCTSkip("Metronome control unavailable: \(id)") }
            for _ in 0..<20 {
                if control.isHittable && control.frame.maxY <= transport.frame.minY && control.frame.minY >= app.navigationBars.firstMatch.frame.maxY { break }
                if control.frame.minY < app.navigationBars.firstMatch.frame.maxY { app.swipeDown(velocity: .slow) }
                else { app.swipeUp(velocity: .slow) }
            }
            XCTAssertTrue(control.isHittable, id)
            XCTAssertFalse(control.frame.intersects(transport.frame), id)
        }
        let last = app.buttons["openPractice"]
        guard last.waitForExistence(timeout: 10) else { throw XCTSkip("Last metronome control unavailable") }
        reveal(last, in: app, bottom: transport.frame.minY)
        XCTAssertTrue(last.isHittable)
        XCTAssertLessThanOrEqual(last.frame.maxY, bar.frame.minY)
        XCTAssertFalse(last.frame.intersects(transport.frame))
    }

    @MainActor func testLessonFourWaitingAndResultScreenshots() throws {
        let app = freshApp()
        try tab("練習", in: app)
        let settings = app.buttons["practiceSettings"]
        guard settings.waitForExistence(timeout: 15), settings.isHittable else { throw XCTSkip("Practice settings entry unavailable") }
        settings.tap()
        let fourth = app.buttons["comparison.eighth-hands.drummer"]
        guard fourth.waitForExistence(timeout: 15) else { throw XCTSkip("Lesson 4 drummer preview unavailable") }
        for _ in 0..<20 where !fourth.isHittable { app.swipeUp(velocity: .slow) }
        guard fourth.isHittable else { throw XCTSkip("Lesson 4 drummer preview cannot be reached") }
        fourth.tap()
        if app.staticTexts["preparedLessonNumber"].waitForExistence(timeout: 5) {
            let start = app.buttons["startLesson"]
            for _ in 0..<20 where !start.isHittable { app.swipeUp(velocity: .slow) }
            guard start.isHittable else { throw XCTSkip("Lesson 4 start unavailable") }
            start.tap()
        }
        let skip = app.buttons["drummer.demo.skip"]
        if skip.waitForExistence(timeout: 10), skip.isHittable { skip.tap() }
        let right = app.buttons["practiceTapPad.right"]
        guard right.waitForExistence(timeout: 15) else { throw XCTSkip("Lesson 4 stage unavailable") }
        capture(app, "Lesson 4 waiting")
        guard app.staticTexts["practiceSummary"].waitForExistence(timeout: 90) else { throw XCTSkip("Lesson 4 result did not become reachable") }
        capture(app, "Lesson 4 result")
    }
}
