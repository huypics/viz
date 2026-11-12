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

extension Viz60UITests {
    func testRealFilesPickerSelection() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        button.tap()
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]
        if phone.waitForExistence(timeout: 5) { phone.tap() }
        let folder = app.staticTexts["Viz 6 Preview"]
        if folder.waitForExistence(timeout: 5) { folder.tap() }
        let file = app.staticTexts["viz60-picker-fixture"]
        if !file.waitForExistence(timeout: 8) { print("VIZ60_PICKER_HIERARCHY \(app.debugDescription)") }
        XCTAssertTrue(file.exists, "Synthetic fixture must be selectable in Files")
        let cell = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", "viz60-picker-fixture")).firstMatch
        XCTAssertTrue(cell.exists)
        cell.tap()
        sleep(2)
        print("VIZ60_IMPORT_TRACE \(button.value ?? "nil")")
        let changed = NSPredicate(format: "value CONTAINS %@", "|completed")
        expectation(for: changed, evaluatedWith: button)
        waitForExpectations(timeout: 20)
        let imported = button.value as? String
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        app.terminate(); app.launch()
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        let restoredName = (imported ?? "").components(separatedBy: "|").first ?? ""
        let restored = NSPredicate(format: "value BEGINSWITH %@", restoredName)
        expectation(for: restored, evaluatedWith: button)
        waitForExpectations(timeout: 20)
    }
}

extension Viz60UITests {
    func testCancelExportKeepsProject() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60Fixture"]
        app.launch()
        let preview = app.descendants(matching: .any)["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let loaded = NSPredicate(format: "value CONTAINS %@", "|completed")
        expectation(for: loaded, evaluatedWith: app.buttons["import"])
        waitForExpectations(timeout: 30)
        app.buttons["export"].tap()
        let cancel = app.buttons["export.cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10), "Export must remain active long enough to cancel")
        cancel.tap()
        XCTAssertTrue(app.buttons["import"].waitForExistence(timeout: 20))
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: app.buttons["import"])
        waitForExpectations(timeout: 30)
        XCTAssertFalse(app.buttons["Share export"].exists, "Cancelled output must not be presented")
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Cancellation must not remove the project")
    }
}

extension Viz60UITests {
    func testTimelineReorderUndoReopenAndExport() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        let two = NSPredicate(format: "count == 2")
        expectation(for: two, evaluatedWith: clips)
        waitForExpectations(timeout: 30)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(before.count, 2)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Audio ·")).firstMatch.waitForExistence(timeout: 15))
        clips.element(boundBy: 1).tap()
        app.buttons["Move earlier"].tap()
        let swapped = NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before.reversed() }
        expectation(for: swapped, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.buttons["Undo"].tap()
        let restored = NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before }
        expectation(for: restored, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.buttons["Redo"].tap()
        expectation(for: swapped, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.buttons["Export timeline"].tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 30))
        app.terminate(); app.launchArguments = ["-Viz60TimelineFixture"]; app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: swapped, evaluatedWith: nil); waitForExpectations(timeout: 20)
    }
}
