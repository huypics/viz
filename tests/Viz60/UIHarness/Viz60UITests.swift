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
        if !cancel.waitForExistence(timeout: 10) {
            if app.buttons["Share export"].exists { throw XCTSkip("Export completed before the cancellation control could be exercised; in-flight cancellation remains unverified.") }
            XCTFail("Neither active export nor completed output became visible")
            return
        }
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
        let testID = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        let two = NSPredicate(format: "count == 2")
        expectation(for: two, evaluatedWith: clips)
        waitForExpectations(timeout: 30)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(before.count, 2)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch.waitForExistence(timeout: 15))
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
        app.terminate(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]; app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: swapped, evaluatedWith: nil); waitForExpectations(timeout: 20)
    }
}

extension Viz60UITests {
    func testTimelineDirectDragAndTrim() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let testID = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(before.count, 2)
        clips.element(boundBy: 1).tap()
        let start = app.descendants(matching: .any)["timeline.trim.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        let oldLabel = clips.element(boundBy: 1).label
        let from = start.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 20, dy: 0)))
        let changed = NSPredicate { _, _ in clips.element(boundBy: 1).label != oldLabel }
        expectation(for: changed, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let end = app.descendants(matching: .any)["timeline.trim.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 10))
        let afterStart = clips.element(boundBy: 1).label
        let endPoint = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        endPoint.press(forDuration: 0.1, thenDragTo: endPoint.withOffset(CGVector(dx: -15, dy: 0)))
        expectation(for: NSPredicate { _, _ in clips.element(boundBy: 1).label != afterStart }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
        let source = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let target = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        source.press(forDuration: 1.0, thenDragTo: target)
        let swapped = NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before.reversed() }
        expectation(for: swapped, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let playhead = app.sliders["timeline.playhead"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 10)); playhead.adjust(toNormalizedSliderPosition: 0.2)
        let split = app.buttons["Split"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: split); waitForExpectations(timeout: 10)
        split.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 10))
        print("VIZ60_AUDIO_FRAME \(audio.frame) label=\(audio.label)")
        let oldAudio = audio.label
        let audioPoint = audio.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioPoint.press(forDuration: 0.1, thenDragTo: audioPoint.withOffset(CGVector(dx: 20, dy: 0)))
        expectation(for: NSPredicate { _, _ in audio.label != oldAudio }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let movedAudio = audio.label
        audio.tap()
        let audioEnd = app.descendants(matching: .any)["timeline.audio.trim.end"]
        XCTAssertTrue(audioEnd.waitForExistence(timeout: 10))
        let audioEndPoint = audioEnd.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioEndPoint.press(forDuration: 0.1, thenDragTo: audioEndPoint.withOffset(CGVector(dx: -15, dy: 0)))
        expectation(for: NSPredicate { _, _ in audio.label != movedAudio }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let beforeStartValue = audio.value as? String ?? ""
        let audioStart = app.descendants(matching: .any)["timeline.audio.trim.start"]
        XCTAssertTrue(audioStart.waitForExistence(timeout: 10))
        let audioStartPoint = audioStart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioStartPoint.press(forDuration: 0.1, thenDragTo: audioStartPoint.withOffset(CGVector(dx: 10, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != beforeStartValue }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let afterStartValue = audio.value as? String ?? ""
        func numericValues(_ input: String) -> [Double] {
            let regex = try! NSRegularExpression(pattern: "[0-9]+(?:[.,][0-9]+)?")
            let range = NSRange(input.startIndex..., in: input)
            return regex.matches(in: input, range: range).compactMap { match in
                guard let range = Range(match.range, in: input) else { return nil }
                return Double(input[range].replacingOccurrences(of: ",", with: "."))
            }
        }
        let oldValues = numericValues(beforeStartValue), newValues = numericValues(afterStartValue)
        XCTAssertEqual(oldValues.count, 3); XCTAssertEqual(newValues.count, 3)
        if oldValues.count == 3 && newValues.count == 3 {
            XCTAssertEqual(newValues[0] - oldValues[0], 0.25, accuracy: 0.08, "Audio start must follow the 10-point drag at 40 points/s")
            XCTAssertEqual(newValues[1] - oldValues[1], 0.25, accuracy: 0.08)
            XCTAssertEqual(newValues[2] - oldValues[2], -0.25, accuracy: 0.08)
        }
        app.buttons["Undo"].tap()
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") == beforeStartValue }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.buttons["Redo"].tap()
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") == afterStartValue }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let finalAudio = audio.value as? String
        let finalClips = clips.allElementsBoundByIndex.map(\.identifier)
        app.buttons["Export timeline"].tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 30))
        app.terminate(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]; app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == finalClips }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        XCTAssertEqual(audio.value as? String, finalAudio)
    }
}

extension Viz60UITests {
    func testTimelineDragBothDirections() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let testID = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(before.count, 2)
        let first = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let last = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        first.press(forDuration: 1, thenDragTo: last)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before.reversed() }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
        let right = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let left = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        right.press(forDuration: 1, thenDragTo: left)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
    }
}

extension Viz60UITests {
    func testTimelineTwoFilesPickerImport() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let testID = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", testID]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        func pick(_ name: String) {
            let add = app.buttons["Add video"]
            XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
            let browse = app.buttons["Browse"]
            if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]
            if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(file.waitForExistence(timeout: 15), "Expected synthetic file in the actual Files provider")
            file.tap()
        }
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        pick("viz60-import-A")
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        pick("viz60-import-B")
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let ids = clips.allElementsBoundByIndex.map(\.identifier)
        let right = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let left = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        right.press(forDuration: 1, thenDragTo: left)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids.reversed() }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
        app.buttons["Export timeline"].tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 30))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids.reversed() }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
    }
}

extension Viz60UITests {
    func testProductionFilterPreviewAndExport() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60Fixture"]
        app.launch()
        let preview = app.descendants(matching: .any)["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: app.buttons["import"])
        waitForExpectations(timeout: 30)
        let treatment = app.switches["video.effect"]
        XCTAssertTrue(treatment.waitForExistence(timeout: 10))
        XCTAssertEqual(String(describing: treatment.value ?? "nil"), "0")
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        before.name = "filter-bypass-preview"; before.lifetime = .keepAlways; add(before)
        treatment.tap()
        XCTAssertEqual(treatment.value as? String, "1")
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        after.name = "filter-enabled-preview"; after.lifetime = .keepAlways; add(after)
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 60), "Filtered export must finish")
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        treatment.tap()
        XCTAssertEqual(treatment.value as? String, "0")
    }
}

extension Viz60UITests {
    func testTimelineClipAdjustmentsPersistAndExport() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let testID = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testID]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 10))
        enabled.tap()
        let brightness = app.sliders["clip.effect.brightness"]
        XCTAssertTrue(brightness.exists); brightness.adjust(toNormalizedSliderPosition: 0.75)
        let savedBrightness = brightness.value as? String
        app.buttons["clip.effect.apply"].tap()
        XCTAssertTrue(adjust.waitForExistence(timeout: 20))
        clips.element(boundBy: 1).tap(); adjust.tap()
        XCTAssertTrue(enabled.waitForExistence(timeout: 10))
        enabled.tap()
        let contrast = app.sliders["clip.effect.contrast"]
        contrast.adjust(toNormalizedSliderPosition: 0.75)
        let savedContrast = contrast.value as? String
        app.buttons["clip.effect.apply"].tap()
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30)
        undo.tap()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 30)
        redo.tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        let timeLabel = app.staticTexts["timeline.time"].label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""
        XCTAssertGreaterThanOrEqual(Double(timeLabel) ?? -1, 3.0, "Adjusting the second clip should focus its timeline interval")
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); adjust.tap()
        XCTAssertEqual(brightness.value as? String, savedBrightness)
        app.buttons["Cancel"].tap()
        clips.element(boundBy: 1).tap(); adjust.tap()
        XCTAssertEqual(contrast.value as? String, savedContrast)
        app.buttons["Cancel"].tap()
    }
}

extension Viz60UITests {
    func testRotatedMirrorEffectExports() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60Fixture", "-Viz60FixtureName", "rotated-mirror-fixture.mp4"]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 30))
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: app.buttons["import"])
        waitForExpectations(timeout: 30)
        let toggle = app.switches["video.effect"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10)); toggle.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 40))
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
    }
}

extension Viz60UITests {
    func testMixedGeometryReorderExportAndReopen() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60CapturePreviewParity", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let original = clips.allElementsBoundByIndex.map(\.identifier)
        let first = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let last = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        first.press(forDuration: 1, thenDragTo: last)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == original.reversed() }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 10)); enabled.tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["clip.effect.apply"].tap()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: adjust); waitForExpectations(timeout: 30)
        clips.element(boundBy: 1).tap(); adjust.tap()
        XCTAssertTrue(enabled.waitForExistence(timeout: 10)); enabled.tap()
        app.sliders["clip.effect.contrast"].adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["clip.effect.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == original.reversed() }, evaluatedWith: nil); waitForExpectations(timeout: 30)
    }
}

extension Viz60UITests {
    func testAdjustmentDraftCancelPreservesProject() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let toggle = app.switches["clip.effect.enabled"]; XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); before.name = "draft-before"; before.lifetime = .keepAlways; add(before)
        toggle.tap()
        let slider = app.sliders["clip.effect.brightness"]; XCTAssertTrue(slider.exists)
        slider.adjust(toNormalizedSliderPosition: 0.85)
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); after.name = "draft-after"; after.lifetime = .keepAlways; add(after)
        app.sliders["clip.effect.contrast"].adjust(toNormalizedSliderPosition: 0.8)
        let contrast = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); contrast.name = "draft-contrast"; contrast.lifetime = .keepAlways; add(contrast)
        app.sliders["clip.effect.saturation"].adjust(toNormalizedSliderPosition: 0.2)
        let saturation = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); saturation.name = "draft-saturation"; saturation.lifetime = .keepAlways; add(saturation)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(String(describing: toggle.value ?? "nil"), "0", "Cancel must leave the saved setting disabled")
        let restored = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); restored.name = "draft-restored"; restored.lifetime = .keepAlways; add(restored)
        app.buttons["Cancel"].tap()
    }
}

extension Viz60UITests {
    func testTimelineSequentialSeekStress() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60SeekStress", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let status = app.staticTexts["timeline.seekStress"]
        XCTAssertTrue(status.waitForExistence(timeout: 30))
        expectation(for: NSPredicate(format: "label == %@", "passed"), evaluatedWith: status)
        waitForExpectations(timeout: 180)
    }
}

extension Viz60UITests {
    func testSquareCanvasExportAndReopen() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let canvas = app.buttons["timeline.canvas"]
        XCTAssertTrue(canvas.waitForExistence(timeout: 10)); canvas.tap()
        let square = app.buttons["1:1"]; XCTAssertTrue(square.waitForExistence(timeout: 10)); square.tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
    }
}
