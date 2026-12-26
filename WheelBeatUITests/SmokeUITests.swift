import XCTest

final class SmokeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    @MainActor
    private func waitForNowPlaying(_ app: XCUIApplication, timeout: TimeInterval = 60) {
        XCTAssertTrue(app.buttons["nowPlayingClose"].waitForExistence(timeout: timeout), "Now Playing should open")
    }

    @MainActor
    private func openNowPlaying(_ app: XCUIApplication) {
        if app.buttons["tryDemoButton"].waitForExistence(timeout: 4) {
            app.buttons["tryDemoButton"].tap()
        } else {
            let songsChip = app.buttons["Songs"]
            if songsChip.waitForExistence(timeout: 2) { songsChip.tap() }
            let track = app.staticTexts["First Spin"].firstMatch
            if track.waitForExistence(timeout: 5) {
                track.tap()
            } else {
                let album = app.buttons.matching(NSPredicate(format: "label CONTAINS 'First Spin'")).firstMatch
                if album.waitForExistence(timeout: 3) { album.tap() }
            }
        }
        waitForNowPlaying(app)
    }

    @MainActor
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    func testCaptureKeyScreens() throws {
        let app = launchApp()
        sleep(1)
        capture("01_home")
        openNowPlaying(app)
        sleep(1)
        capture("02_now_playing")
        app.buttons["chooseSkin"].tap()
        sleep(1)
        capture("03_skins")
        let modern = app.buttons["Modern Glass"]
        var attempts = 0
        while !(modern.exists && modern.isHittable) && attempts < 6 {
            app.swipeUp()
            attempts += 1
        }
        if modern.exists { modern.tap() }
        app.buttons["Done"].tap()
        sleep(1)
        capture("04_modern_glass")
        app.buttons["openLoopStudio"].tap()
        sleep(2)
        capture("05_loop_studio")
        app.swipeUp()
        capture("06_loop_studio_settings")
        app.buttons["Done"].tap()
        app.buttons["nowPlayingClose"].tap()
        app.tabBars.buttons["AI Lab"].tap()
        sleep(1)
        capture("07_ai_lab")
        app.tabBars.buttons["Settings"].tap()
        sleep(1)
        capture("08_settings")
        app.tabBars.buttons["Library"].tap()
        sleep(1)
        capture("09_library")
    }

    @MainActor
    func testDemoPlaybackABLoopAndLibrary() throws {
        let app = launchApp()
        XCTAssertTrue(app.staticTexts["Your pocket is empty."].waitForExistence(timeout: 20), "Empty state should show")
        let demo = app.buttons["tryDemoButton"]
        XCTAssertTrue(demo.waitForExistence(timeout: 5))
        demo.tap()
        waitForNowPlaying(app, timeout: 90)
        XCTAssertTrue(app.staticTexts["First Spin"].waitForExistence(timeout: 10), "Demo track should be loaded")
        let abCapsule = app.buttons["abCapsule"]
        XCTAssertTrue(abCapsule.waitForExistence(timeout: 5), "A-B capsule should be visible")
        abCapsule.tap()
        let setB = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Tap to set B'")).firstMatch
        XCTAssertTrue(setB.waitForExistence(timeout: 5), "Capsule should prompt for B")
        sleep(1)
        setB.tap()
        let looping = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Looping from'")).firstMatch
        XCTAssertTrue(looping.waitForExistence(timeout: 5), "Loop should be active")
        XCTAssertTrue(app.buttons["openLoopStudio"].exists)
        looping.tap()
        XCTAssertTrue(app.buttons["abCapsule"].waitForExistence(timeout: 5), "Loop should clear")
        app.buttons["nowPlayingClose"].tap()
        XCTAssertTrue(app.staticTexts["Recently Added"].waitForExistence(timeout: 10), "Library should show recently added")
    }

    @MainActor
    func testCaptureChineseLocalization() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        sleep(1)
        capture("zh_01_home")
        openNowPlaying(app)
        sleep(1)
        capture("zh_02_now_playing")
        app.buttons["openLoopStudio"].tap()
        sleep(2)
        capture("zh_03_loop_studio")
        let loopNav = app.navigationBars["Loop Studio"]
        XCTAssertTrue(loopNav.waitForExistence(timeout: 5))
        loopNav.buttons.element(boundBy: 0).tap()
        app.buttons["nowPlayingClose"].tap()
        app.tabBars.buttons.element(boundBy: 2).tap()
        sleep(1)
        capture("zh_04_ai_lab")
        app.tabBars.buttons.element(boundBy: 3).tap()
        sleep(1)
        capture("zh_05_settings")
        let upgrade = app.buttons.matching(NSPredicate(format: "label CONTAINS 'WheelBeat Pro'")).firstMatch
        if upgrade.waitForExistence(timeout: 3) { upgrade.tap() }
        sleep(1)
        capture("zh_06_paywall")
    }

    @MainActor
    func testPaywallShowsPlansAndLegalLinks() throws {
        let app = launchApp()
        app.tabBars.buttons["Settings"].tap()
        let upgrade = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Upgrade to WheelBeat Pro'")).firstMatch
        XCTAssertTrue(upgrade.waitForExistence(timeout: 5), "Upgrade row should exist")
        upgrade.tap()
        XCTAssertTrue(app.buttons["Start 7-Day Free Trial"].waitForExistence(timeout: 10), "Paywall should show trial CTA")
        capture("10_paywall")
        XCTAssertTrue(app.links["Privacy Policy"].exists || app.buttons["Privacy Policy"].exists, "Privacy link should exist")
        XCTAssertTrue(app.links["Terms of Use"].exists || app.buttons["Terms of Use"].exists, "Terms link should exist")
        XCTAssertTrue(app.buttons["Restore Purchases"].exists, "Restore Purchases should exist")
        app.buttons["Not now"].tap()
        XCTAssertTrue(app.tabBars.buttons["Settings"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testFeedbackFormSubmission() throws {
        let app = launchApp()
        app.tabBars.buttons["Settings"].tap()
        app.swipeUp()
        app.swipeUp()
        let contact = app.buttons["Contact Support"].firstMatch
        if contact.waitForExistence(timeout: 5) {
            contact.tap()
        } else {
            app.buttons["Contact Support"].firstMatch.tap()
        }
        XCTAssertTrue(app.navigationBars["Contact Support"].waitForExistence(timeout: 5))
        let nameField = app.textFields["Your name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5))
        nameField.tap()
        nameField.typeText("WheelBeat QA")
        let emailField = app.textFields["Your email"]
        emailField.tap()
        emailField.typeText("iocompile67692@gmail.com")
        let messageView = app.textViews["Your message"]
        if !messageView.exists {
            app.swipeUp()
        }
        XCTAssertTrue(app.textViews["Your message"].waitForExistence(timeout: 5))
        app.textViews["Your message"].tap()
        app.textViews["Your message"].typeText("Automated QA check for the WheelBeat in-app feedback form. Please ignore.")
        let done = app.buttons["Done"].firstMatch
        if done.exists && done.isHittable { done.tap() }
        app.swipeUp()
        let submit = app.buttons["Submit feedback"]
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        if !submit.isHittable { app.swipeUp() }
        XCTAssertTrue(submit.isEnabled, "Submit should be enabled when the form is valid")
        submit.tap()
        sleep(2)
        capture("11_feedback_after_submit")
        XCTAssertTrue(app.alerts["Thank you!"].waitForExistence(timeout: 20), "Success alert should appear")
        capture("11_feedback_success")
        app.alerts["Thank you!"].buttons["Done"].tap()
    }

    @MainActor
    func testLoopStudioOpensAndShowsEditor() throws {
        let app = launchApp()
        openNowPlaying(app)
        app.buttons["openLoopStudio"].tap()
        XCTAssertTrue(app.navigationBars["Loop Studio"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Fine tune"].waitForExistence(timeout: 10))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Loop behavior"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["Loop Trainer"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["nowPlayingClose"].waitForExistence(timeout: 5))
        app.buttons["nowPlayingClose"].tap()
    }

    @MainActor
    func testSkinsDrawerHasAllTwelveSkins() throws {
        let app = launchApp()
        openNowPlaying(app)
        let skins = ["Silver Classic", "Graphite Classic", "Sunrise", "Cassette Deck", "Compact Disc", "Pocket Disc", "Boombox", "Vinyl Table", "Receiver", "Neon EQ", "Split-Flap", "Modern Glass"]
        for name in skins {
            app.buttons["chooseSkin"].tap()
            XCTAssertTrue(app.navigationBars["Skins"].waitForExistence(timeout: 5), "Skin drawer should open")
            let tile = app.buttons[name]
            var attempts = 0
            while !(tile.exists && tile.isHittable) && attempts < 6 {
                app.swipeUp()
                attempts += 1
            }
            XCTAssertTrue(tile.exists, "Skin tile \(name) should exist")
            tile.tap()
            app.buttons["Done"].tap()
            XCTAssertTrue(app.buttons["nowPlayingClose"].waitForExistence(timeout: 5))
        }
        app.buttons["nowPlayingClose"].tap()
    }

    @MainActor
    func testAILabConsentAndLocalPass() throws {
        let app = launchApp()
        if app.staticTexts["Your pocket is empty."].waitForExistence(timeout: 4) {
            app.buttons["tryDemoButton"].tap()
            waitForNowPlaying(app, timeout: 90)
            app.buttons["nowPlayingClose"].tap()
        }
        app.tabBars.buttons["AI Lab"].tap()
        XCTAssertTrue(app.staticTexts["Fix My Library"].waitForExistence(timeout: 5))
        app.staticTexts["Fix My Library"].tap()
        XCTAssertTrue(app.navigationBars["Library Doctor"].waitForExistence(timeout: 10))
        let start = app.buttons["Start Scan"]
        if start.waitForExistence(timeout: 3) {
            start.tap()
        } else if app.buttons["Use On-Device Only"].waitForExistence(timeout: 3) {
            app.buttons["Use On-Device Only"].tap()
        }
        if app.buttons["Use On-Device Only"].waitForExistence(timeout: 5) {
            app.buttons["Use On-Device Only"].tap()
        }
        XCTAssertTrue(app.staticTexts["Instant local pass finished"].waitForExistence(timeout: 10), "Local pass should finish")
    }

    @MainActor
    func testSettingsAndContactSupport() throws {
        let app = launchApp()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["Upgrade to WheelBeat Pro"].waitForExistence(timeout: 5) || app.staticTexts["WheelBeat Pro Active"].waitForExistence(timeout: 2))
        app.swipeUp()
        app.swipeUp()
        let contact = app.buttons["Contact Support"].firstMatch
        if !contact.waitForExistence(timeout: 5) {
            app.buttons["Contact Support"].firstMatch.tap()
        } else {
            contact.tap()
        }
        XCTAssertTrue(app.navigationBars["Contact Support"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Submit feedback"].exists)
        XCTAssertTrue(app.buttons["General"].exists)
    }
}
