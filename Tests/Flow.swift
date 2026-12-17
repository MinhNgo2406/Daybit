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
        app.tabBars.buttons["Statistics"].tap()
        tap("30 days")
        XCTAssertTrue(app.staticTexts["Perfect days"].exists)
        app.tabBars.buttons["Today"].tap()
        tap("Walk")
        XCTAssertTrue(app.staticTexts["0/1 completed"].waitForExistence(timeout: 5))
        tap("editHabit")
        field.tap()
        field.typeText(" daily")
        tap("Save")
        XCTAssertTrue(app.buttons["Walk daily"].waitForExistence(timeout: 5))
        tap("editHabit")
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
            let statistics = app.tabBars.buttons[lang == "vi" ? "Thống kê" : "Statistics"]
            XCTAssertTrue(statistics.waitForExistence(timeout: 8))
            capture("Home")
            statistics.tap()
            app.buttons[lang == "vi" ? "30 ngày" : "30 days"].tap()
            capture("History")
            app.tabBars.buttons[lang == "vi" ? "Hoạt động" : "Activity"].tap()
            XCTAssertTrue(app.buttons["previousYear"].waitForExistence(timeout: 6))
            capture("Activity")
            app.tabBars.buttons[lang == "vi" ? "Hôm nay" : "Today"].tap()
            app.buttons["editHabit"].firstMatch.tap()
            XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 4))
            capture("Edit")
            app.terminate()
        }
    }

    @MainActor func testActivityAndStyle() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["DAYBIT_TEST"] = UUID().uuidString
        app.launchEnvironment["DAYBIT_DEMO"] = "en"
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        func tap(_ id: String) {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 8), id)
            button.tap()
        }
        tap("editHabit")
        tap("Personalize")
        tap("icon.leaf.fill")
        tap("color.3")
        tap("Save")
        app.tabBars.buttons["Settings"].tap()
        tap("color.1")
        app.tabBars.buttons["Activity"].tap()
        tap("previousYear")
        XCTAssertTrue(app.buttons["nextYear"].isEnabled)
        tap("nextYear")
        XCTAssertFalse(app.buttons["nextYear"].isEnabled)
        tap("habitFilter")
        tap("Read 10 pages")
        tap("export")
        XCTAssertTrue(app.buttons["Share"].waitForExistence(timeout: 8))
        app.terminate()
        app.launch()
        tap("editHabit")
        tap("Personalize")
        XCTAssertTrue(app.buttons["color.3"].isSelected)
        app.buttons["Cancel"].tap()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["color.1"].isSelected)
    }
}

extension Flow {
    @MainActor func testMoveAndSelectDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment["DAYBIT_TEST"] = UUID().uuidString
        app.launchEnvironment["DAYBIT_DEMO"] = "en"
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let first = app.buttons["Read 10 pages"]
        let second = app.buttons["Walk for 20 minutes"]
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        app.navigationBars.buttons["Edit"].tap()
        let handle = first.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: app.frame.width - first.frame.minX - 46, dy: 0))
        handle.press(forDuration: 0.7, thenDragTo: handle.withOffset(CGVector(dx: 0, dy: second.frame.minY - first.frame.minY + 15)))
        app.navigationBars.buttons["Done"].tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        XCTAssertGreaterThan(first.frame.minY, second.frame.minY)
        app.tabBars.buttons["Activity"].tap()
        let calendar = Calendar(identifier: .gregorian)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: .now)!
        if calendar.component(.year, from: yesterday) != calendar.component(.year, from: .now) {
            app.buttons["previousYear"].tap()
        }
        let parts = calendar.dateComponents([.year, .month, .day], from: yesterday)
        let key = parts.year! * 10000 + parts.month! * 100 + parts.day!
        let cell = app.descendants(matching: .any)["day-\(key)"].firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 6))
        cell.tap()
        let label = app.staticTexts["focusDate"]
        XCTAssertTrue(label.waitForExistence(timeout: 4))
        XCTAssertTrue(label.label.contains(String(parts.day!)))
    }
}
