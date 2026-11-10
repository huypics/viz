import XCTest

final class EditorInteractionUITests: XCTestCase {
    func testOpenSyntheticEditor() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizUIScreen", "layers"]
        app.launch()
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20), "Synthetic editor timeline did not appear")
        XCTAssertTrue(app.buttons["editor.playback"].exists)
        XCTAssertTrue(app.buttons["timeline.layers.toggle"].exists)
    }
}

extension EditorInteractionUITests {
    func testLongPressMovesLayer() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizUIScreen", "layers"]
        app.launch()
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.layer.")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 20))
        print("VIZ_TEST_FRAMES layer=\(layer.frame) timeline=\(timeline.frame)")
        let before = layer.value as? String ?? ""
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2 + 80, dy: 20))
        let destination = source.withOffset(CGVector(dx: 45, dy: 0))
        source.press(forDuration: 0.6, thenDragTo: destination)
        let after = layer.value as? String ?? ""
        XCTAssertNotEqual(before, after, "Layer timing must change after a long-press drag (before=\(before), after=\(after))")
        let times = after.split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(times.count, 2)
        if times.count == 2 { XCTAssertEqual(times[1] - times[0], 2, accuracy: 0.01) }
    }
}

extension EditorInteractionUITests {
    func testRightEdgeAutoScroll() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizUIScreen", "layers"]
        app.launch()
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.layer.")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2 + 80, dy: 20))
        let edge = timeline.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -4, dy: 20))
        start.press(forDuration: 0.6, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 2)
        print("VIZ_EDGE_RESULT \(layer.value ?? "none")")
        let times = (layer.value as? String ?? "").split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(times.count, 2)
        if times.count == 2 { XCTAssertGreaterThan(times[0], 3); XCTAssertEqual(times[1] - times[0], 2, accuracy: 0.01) }
        app.buttons["Undo"].tap()
        XCTAssertEqual(layer.value as? String, "1.000,3.000")
        app.buttons["Redo"].tap()
        XCTAssertEqual(layer.value as? String, "13.000,15.000")
        app.terminate(); app.launch()
        let reopened = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.layer.")).firstMatch
        XCTAssertTrue(reopened.waitForExistence(timeout: 20))
        XCTAssertEqual(reopened.value as? String, "13.000,15.000")
    }
}

extension EditorInteractionUITests {
    func testLeftEdgeAutoScroll() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizUISeek", "14", "-VizUIScreen", "layers"]
        app.launch()
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.layer.")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2, dy: 20))
        let edge = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: 20))
        start.press(forDuration: 0.6, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 2)
        print("VIZ_LEFT_RESULT \(layer.value ?? "none")")
        let times = (layer.value as? String ?? "").split(separator: ",").compactMap { Double($0) }
        XCTAssertEqual(times.count, 2)
        if times.count == 2 { XCTAssertLessThan(times[0], 10); XCTAssertEqual(times[1] - times[0], 2, accuracy: 0.01) }
    }
}
