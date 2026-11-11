import XCTest

final class EditorInteractionUITests: XCTestCase {
    private func fixture(start: Double, seek: Double) throws -> (XCUIApplication, String) {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizGestureTrace", "-VizUIFixtureCreate", "-VizFixtureStart", "\(start)", "-VizUISeek", "\(seek)", "-VizUIScreen", "layers"]
        app.launch()
        let status = app.staticTexts["fixture.status"]
        XCTAssertTrue(status.waitForExistence(timeout: 35), "Synthetic fixture creation did not finish")
        let id = status.label
        XCTAssertNotNil(UUID(uuidString: id), "Fixture creation failed: \(id)")
        addTeardownBlock {
            app.terminate()
            app.launchArguments = ["-VizUIFixtureDelete", id]
            app.launch()
            let result = app.staticTexts["fixture.status"]
            XCTAssertTrue(result.waitForExistence(timeout: 15))
            XCTAssertEqual(result.label, "deleted", "Only the test's own fixture should be removed")
            app.terminate()
        }
        return (app, id)
    }

    private func controls(_ app: XCUIApplication) -> (XCUIElement, XCUIElement) {
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.layer.")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 20))
        return (timeline, layer)
    }

    private func times(_ element: XCUIElement) -> [Double] {
        (element.value as? String ?? "").split(separator: ",").compactMap { Double($0) }
    }

    func testOpenSyntheticEditor() throws {
        let (app, _) = try fixture(start: 1, seek: 0)
        _ = controls(app)
        XCTAssertTrue(app.buttons["editor.playback"].exists)
        XCTAssertTrue(app.buttons["timeline.layers.toggle"].exists)
    }

    func testLongPressMovesLayer() throws {
        let (app, id) = try fixture(start: 1, seek: 0)
        let (timeline, layer) = controls(app)
        let before = times(layer)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2 + 80, dy: 20))
        source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: 45, dy: 0)))
        let after = times(layer)
        XCTAssertEqual(after.count, 2)
        if before.count == 2 && after.count == 2 {
            XCTAssertGreaterThan(after[0], before[0] + 0.3)
            XCTAssertEqual(after[1] - after[0], 2, accuracy: 0.01)
        }
        app.terminate(); app.launchArguments = ["-VizUIExportCheck", id]; app.launch()
        let report = app.staticTexts["fixture.status"]
        XCTAssertTrue(report.waitForExistence(timeout: 90))
        print("VIZ_EXPORT_RESULT \(report.label)")
        XCTAssertTrue(report.label.hasPrefix("PASS"), "Moved text export mismatch: \(report.label)")
    }

    func testRightEdgeAutoScroll() throws {
        let (app, id) = try fixture(start: 1, seek: 0)
        let (timeline, layer) = controls(app)
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2 + 80, dy: 20))
        let edge = timeline.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -4, dy: 20))
        start.press(forDuration: 0.6, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 3)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "Synthetic right-edge drag"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        print("VIZ_RIGHT_RESULT \(layer.value ?? "none")")
        XCTAssertEqual(timeline.value as? String, "00:15", "The playhead must match the scrolled timeline after the drag")
        let result = times(layer)
        XCTAssertEqual(result.count, 2)
        if result.count == 2 { XCTAssertEqual(result[0], 13, accuracy: 0.15); XCTAssertEqual(result[1] - result[0], 2, accuracy: 0.01) }
        let movedValue = layer.value as? String
        app.buttons["Undo"].tap()
        XCTAssertEqual(layer.value as? String, "1.000,3.000")
        app.buttons["Redo"].tap()
        XCTAssertEqual(layer.value as? String, movedValue)
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "layers"]; app.launch()
        let (_, reopened) = controls(app)
        XCTAssertEqual(reopened.value as? String, movedValue)
    }

    func testLeftEdgeAutoScroll() throws {
        let (app, _) = try fixture(start: 13, seek: 14)
        let (timeline, layer) = controls(app)
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2, dy: 20))
        let edge = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: 20))
        start.press(forDuration: 0.6, thenDragTo: edge, withVelocity: .slow, thenHoldForDuration: 2)
        print("VIZ_LEFT_RESULT \(layer.value ?? "none")")
        let result = times(layer)
        XCTAssertEqual(result.count, 2)
        if result.count == 2 { XCTAssertEqual(result[0], 0, accuracy: 0.15); XCTAssertEqual(result[1] - result[0], 2, accuracy: 0.01) }
    }
    func testMoveFromOneTowardFive() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        let destination = timeline.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0)).withOffset(CGVector(dx: -4, dy: 20))
        source.press(forDuration: 0.6, thenDragTo: destination, withVelocity: .fast, thenHoldForDuration: 0.25)
        let actual = times(layer)
        print("VIZ_ONE_TO_FIVE \(actual)")
        XCTAssertEqual(actual.count, 2)
        if actual.count == 2 { XCTAssertEqual(actual[0], 5, accuracy: 0.8); XCTAssertEqual(actual[1] - actual[0], 2, accuracy: 0.01) }
    }

    func testMoveFromFiveTowardTwo() throws {
        let (app, _) = try fixture(start: 5, seek: 6)
        let (timeline, layer) = controls(app)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        let destination = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: 20))
        source.press(forDuration: 0.6, thenDragTo: destination, withVelocity: .fast, thenHoldForDuration: 0.05)
        let actual = times(layer)
        print("VIZ_FIVE_TO_TWO \(actual)")
        XCTAssertEqual(actual.count, 2)
        if actual.count == 2 { XCTAssertEqual(actual[0], 2, accuracy: 0.8); XCTAssertEqual(actual[1] - actual[0], 2, accuracy: 0.01) }
    }

    func testGIFLayerDrag() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Synthetic GIF")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let before = times(layer)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 65))
        source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: 40, dy: 0)))
        let after = times(layer)
        print("VIZ_GIF_MOVE before=\(before) after=\(after)")
        XCTAssertEqual(before.count, 2); XCTAssertEqual(after.count, 2)
        if before.count == 2 && after.count == 2 {
            XCTAssertGreaterThan(after[0], before[0] + 0.3)
            XCTAssertEqual(after[1] - after[0], before[1] - before[0], accuracy: 0.01)
            let moved = source.withOffset(CGVector(dx: 40, dy: 0))
            moved.press(forDuration: 0.6, thenDragTo: source)
            let reversed = times(layer)
            print("VIZ_REVERSE before=\(before) result=\(reversed)")
            XCTAssertEqual(reversed.count, 2)
            if reversed.count == 2 { XCTAssertEqual(reversed[0], before[0], accuracy: 0.2); XCTAssertEqual(reversed[1] - reversed[0], before[1] - before[0], accuracy: 0.01) }
        }
    }

    private func verifyLayerDrag(label: String, rowY: CGFloat) throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", label)).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let before = times(layer)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: rowY))
        source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: 40, dy: 0)))
        let after = times(layer)
        print("VIZ_LAYER_MOVE \(label) before=\(before) after=\(after)")
        XCTAssertEqual(before.count, 2); XCTAssertEqual(after.count, 2)
        if before.count == 2 && after.count == 2 {
            XCTAssertGreaterThan(after[0], before[0] + 0.3)
            XCTAssertEqual(after[1] - after[0], before[1] - before[0], accuracy: 0.01)
            let moved = source.withOffset(CGVector(dx: 40, dy: 0))
            moved.press(forDuration: 0.6, thenDragTo: source)
            let reversed = times(layer)
            print("VIZ_REVERSE before=\(before) result=\(reversed)")
            XCTAssertEqual(reversed.count, 2)
            if reversed.count == 2 { XCTAssertEqual(reversed[0], before[0], accuracy: 0.2); XCTAssertEqual(reversed[1] - reversed[0], before[1] - before[0], accuracy: 0.01) }
        }
    }
    func testImageOverlayDrag() throws { try verifyLayerDrag(label: "Photo", rowY: 110) }
    func testMusicLayerDrag() throws { try verifyLayerDrag(label: "Ambient", rowY: 155) }

    func testSoundEffectLayerDrag() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        let layers = app.scrollViews["timeline.layers.scroll"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 20)); XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.swipeUp()
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Pop")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let before = times(layer)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: -50, dy: layer.frame.midY - timeline.frame.minY))
        source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: 40, dy: 0)))
        let after = times(layer)
        print("VIZ_SOUND_MOVE before=\(before) after=\(after)")
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = "Selected short sound layer"; attachment.lifetime = .keepAlways; add(attachment)
        XCTAssertEqual(before.count, 2); XCTAssertEqual(after.count, 2)
        if before.count == 2 && after.count == 2 {
            XCTAssertGreaterThan(after[0], before[0] + 0.3)
            XCTAssertEqual(after[1] - after[0], before[1] - before[0], accuracy: 0.01)
            let position = CGFloat(after[0] - 1) * 60 + 10
            let moved = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: position, dy: layer.frame.midY - timeline.frame.minY))
            moved.press(forDuration: 0.6, thenDragTo: moved.withOffset(CGVector(dx: -40, dy: 0)))
            let reversed = times(layer)
            print("VIZ_SOUND_REVERSE \(reversed)")
            XCTAssertEqual(reversed.count, 2)
            if reversed.count == 2 { XCTAssertEqual(reversed[0], before[0], accuracy: 0.2); XCTAssertEqual(reversed[1] - reversed[0], before[1] - before[0], accuracy: 0.01) }
        }
    }

    func testMoveFromThirteenTowardOne() throws {
        let (app, _) = try fixture(start: 13, seek: 14)
        let (timeline, layer) = controls(app)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        let destination = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: 20))
        source.press(forDuration: 0.6, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 1.7)
        let actual = times(layer)
        print("VIZ_THIRTEEN_TO_ONE \(actual)")
        XCTAssertEqual(actual.count, 2)
        if actual.count == 2 { XCTAssertEqual(actual[0], 1, accuracy: 0.6); XCTAssertEqual(actual[1] - actual[0], 2, accuracy: 0.01) }
    }

    func testTrimBothTextEdges() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        let center = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        center.tap()
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = "Text selection before trim"; attachment.lifetime = .keepAlways; add(attachment)
        let a = center.withOffset(CGVector(dx: -60, dy: 0))
        a.press(forDuration: 0.1, thenDragTo: a.withOffset(CGVector(dx: 20, dy: 0)))
        let b = center.withOffset(CGVector(dx: 60, dy: 0))
        b.press(forDuration: 0.1, thenDragTo: b.withOffset(CGVector(dx: -20, dy: 0)))
        let actual = times(layer)
        print("VIZ_TRIM_RESULT \(actual)")
        XCTAssertEqual(actual.count, 2)
        if actual.count == 2 { XCTAssertGreaterThan(actual[0], 1.1); XCTAssertLessThan(actual[1], 2.9); XCTAssertGreaterThan(actual[1], actual[0]) }
    }

}
