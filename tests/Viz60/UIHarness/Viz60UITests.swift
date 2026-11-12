import XCTest

final class Viz60UITests: XCTestCase {
    func testPickerCancelAndTouchTrim() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60Fixture"]
        app.launch()
        let preview = app.descendants(matching: .any)["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Fixture should import")
        let start = app.sliders["trim.start"]
        let end = app.sliders["trim.end"]
        XCTAssertTrue(start.waitForExistence(timeout: 10)); XCTAssertTrue(end.exists)
        let before = start.value as? String
        start.adjust(toNormalizedSliderPosition: 0.25)
        XCTAssertNotEqual(start.value as? String, before)
        end.adjust(toNormalizedSliderPosition: 0.75)
        let savedStart = start.value as? String
        let savedEnd = end.value as? String
        app.buttons["import"].tap()
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "System Files picker should open")
        cancel.tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 10), "Cancel should preserve the edit")
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 40), "Export should finish")
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Stored edit should reopen")
        XCTAssertEqual(start.value as? String, savedStart, "Start boundary should persist")
        XCTAssertEqual(end.value as? String, savedEnd, "End boundary should persist")
    }
}
