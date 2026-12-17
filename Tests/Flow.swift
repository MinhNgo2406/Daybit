import XCTest

final class Flow: XCTestCase {
    @MainActor func testDailyFlow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["DAYBIT_TEST"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        func tap(_ name: String) {
            let button = app.buttons[name].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), name)
            button.tap()
        }
        tap("Add habit")
        let field = app.textFields.firstMatch
        field.tap()
        field.typeText("Walk")
        tap("Save")
        tap("Walk")
        XCTAssertTrue(app.staticTexts["1/1 completed"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["1/1 completed"].waitForExistence(timeout: 5))
        tap("Statistics")
        tap("30 days")
        XCTAssertTrue(app.staticTexts["Perfect days"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        tap("Walk")
        XCTAssertTrue(app.staticTexts["0/1 completed"].waitForExistence(timeout: 5))
        tap("Edit")
        field.tap()
        field.typeText(" daily")
        tap("Save")
        XCTAssertTrue(app.buttons["Walk daily"].waitForExistence(timeout: 5))
        tap("Edit")
        app.swipeUp()
        tap("Stop tracking")
        tap("Confirm")
        XCTAssertFalse(app.buttons["Walk daily"].waitForExistence(timeout: 2))
    }

    @MainActor func testVietnamese() {
        let app = XCUIApplication()
        app.launchEnvironment["DAYBIT_TEST"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(vi)", "-AppleLocale", "vi_VN"]
        app.launch()
        let add = app.buttons["Thêm thói quen"]
        XCTAssertTrue(add.waitForExistence(timeout: 6))
        add.tap()
        XCTAssertFalse(app.buttons["Lưu"].isEnabled)
        app.buttons["Hủy"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 6))
    }

    @MainActor func testGallery() {
        continueAfterFailure = false
        for lang in ["vi", "en"] {
            let app = XCUIApplication()
            app.launchEnvironment["DAYBIT_TEST"] = UUID().uuidString
            app.launchEnvironment["DAYBIT_DEMO"] = lang
            app.launchArguments = ["-AppleLanguages", "(" + lang + ")", "-AppleLocale", lang == "vi" ? "vi_VN" : "en_US"]
            app.launch()
            func capture(_ name: String) {
                let photo = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                photo.name = lang + "-" + name
                photo.lifetime = .keepAlways
                self.add(photo)
            }
            let statistics = app.buttons[lang == "vi" ? "Thống kê" : "Statistics"]
            XCTAssertTrue(statistics.waitForExistence(timeout: 8))
            capture("Home")
            statistics.tap()
            app.buttons[lang == "vi" ? "30 ngày" : "30 days"].tap()
            capture("History")
            app.navigationBars.buttons.firstMatch.tap()
            app.buttons[lang == "vi" ? "Chỉnh sửa" : "Edit"].firstMatch.tap()
            XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 4))
            capture("Edit")
            app.terminate()
        }
    }
}
