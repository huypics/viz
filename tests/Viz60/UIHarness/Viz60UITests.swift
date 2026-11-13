import XCTest

final class Viz60UITests: XCTestCase {
    /// Files lazily materializes grid cells; search the visible collection rather than
    /// assuming every named fixture is already on screen. The caller still asserts selection.
    private func pickerCell(_ app: XCUIApplication, named name: String) -> XCUIElement {
        let cell = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", name)).firstMatch
        if cell.exists { return cell }
        let grid = app.collectionViews["File View"]
        guard grid.waitForExistence(timeout: 10) else { return cell }
        for _ in 0..<6 { if cell.exists { return cell }; grid.swipeUp() }
        for _ in 0..<6 { if cell.exists { return cell }; grid.swipeDown() }
        return cell
    }
    func testVFRPreviewViaFiles() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-vfr-source")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); file.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10)); slider.adjust(toNormalizedSliderPosition: 0.35)
        let preview = app.images["timeline.preview.frame"], time = app.staticTexts["timeline.time"]
        XCTAssertTrue(preview.waitForExistence(timeout: 20))
        let ready = NSPredicate { _, _ in
            let requested = Double(time.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? "")
            let frame = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
            return requested != nil && requested! > 0.5 && requested! < 1.4 && frame != nil &&
                (abs(frame! - requested!) < 0.1 || abs(frame! - 0.5) < 0.001) &&
                !app.staticTexts["timeline.preview.pending"].exists
        }
        expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
        XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
        print("VIZ60_VFR_SCREEN target=\(time.label) submitted=\(preview.value ?? "nil") rect=\(preview.frame)")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        capture.name = "vfr-preview"; capture.lifetime = .keepAlways; self.add(capture)
        clips.firstMatch.tap()
        let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 10)); enabled.tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.6)
        app.buttons["clip.effect.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 60))
    }

    /// Screen pixels are checked separately against independently decoded source frames.
    func testAlternatingVFRDisplayedFrames() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let addVideo = app.buttons["Add video"]
        XCTAssertTrue(addVideo.waitForExistence(timeout: 20)); addVideo.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-vfr-source")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); file.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"], preview = app.images["timeline.preview.frame"]
        let label = app.staticTexts["timeline.time"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        for (index, fraction) in [0.1, 0.9, 0.25, 0.75, 0.1, 0.9, 0.25, 0.75, 0.1, 0.9].enumerated() {
            slider.adjust(toNormalizedSliderPosition: fraction)
            let ready = NSPredicate { _, _ in
                guard preview.exists, !app.staticTexts["timeline.preview.pending"].exists,
                      !app.staticTexts["timeline.preview.failed"].exists,
                      let requested = Double(label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""),
                      let submitted = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                return abs(requested - submitted) <= 0.1
            }
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
            print("VIZ60_SCREEN_SAMPLE index=\(index) fraction=\(fraction) requested=\(label.label) submitted=\(preview.value ?? "nil") rect=\(preview.frame)")
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = "alternating-vfr-\(index)"; capture.lifetime = .keepAlways; self.add(capture)
        }
    }

    func testOverlappingVFRScreenRequests() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60PreviewTrace", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-overlap-vfr")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); file.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"], preview = app.images["timeline.preview.frame"]
        let label = app.staticTexts["timeline.time"], counter = app.staticTexts["timeline.preview.supersessions"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10)); XCTAssertTrue(counter.waitForExistence(timeout: 10))
        for index in 0..<150 {
            let left = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
            let right = slider.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
            if index.isMultiple(of: 2) { left.press(forDuration: 0.05, thenDragTo: right) }
            else { right.press(forDuration: 0.05, thenDragTo: left) }
            if index % 10 == 4 || index % 10 == 9 {
                let ready = NSPredicate { _, _ in
                    guard preview.exists, !app.staticTexts["timeline.preview.pending"].exists,
                          !app.staticTexts["timeline.preview.failed"].exists,
                          let requested = Double(label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""),
                          let submitted = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                    return abs(requested - submitted) <= 0.1
                }
                expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
                print("VIZ60_OVERLAP_SCREEN index=\(index) requested=\(label.label) submitted=\(preview.value ?? "nil") rect=\(preview.frame) superseded=\(counter.label)")
                let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                capture.name = "overlap-vfr-\(index)"; capture.lifetime = .keepAlways; self.add(capture)
            }
        }
        let count = Int(counter.label) ?? -1
        print("VIZ60_INFLIGHT_SUPERSESSIONS \(count)")
        XCTAssertGreaterThanOrEqual(count, 100, "The test must exercise 100 supersessions while decode is in flight")
    }

    func testRepeatedEditorLifecycle() throws { try exerciseEditorLifecycle(cycles: 5) }

    func testThirtyCycleEditorMemory() throws { try exerciseEditorLifecycle(cycles: 30) }

    private func exerciseEditorLifecycle(cycles: Int) throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        print("VIZ60_MEMORY_MARK launch \(Date().timeIntervalSince1970)")
        let open = app.buttons["Open timeline editor"]
        for cycle in 0..<cycles {
            XCTAssertTrue(open.waitForExistence(timeout: 30)); open.tap()
            let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
            expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
            let slider = app.sliders["timeline.playhead"]; XCTAssertTrue(slider.waitForExistence(timeout: 15))
            for fraction in [0.2, 0.8, 0.4] { slider.adjust(toNormalizedSliderPosition: fraction) }
            clips.element(boundBy: 0).tap()
            let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); adjust.tap()
            let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 15)); enabled.tap()
            app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.7)
            app.buttons["Cancel"].tap()
            let export = app.buttons["Export timeline"]; XCTAssertTrue(export.waitForExistence(timeout: 15))
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
            export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
            print("VIZ60_MEMORY_MARK cycle_\(cycle)_exported \(Date().timeIntervalSince1970)")
            let back = app.navigationBars["Timeline"].buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 15)); back.tap()
            XCTAssertTrue(open.waitForExistence(timeout: 20))
            print("VIZ60_MEMORY_MARK cycle_\(cycle)_closed \(Date().timeIntervalSince1970)")
        }
    }

    func testPausedPreviewAfterTouchSeek() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 40))
        let preview = app.images["timeline.preview.frame"]
        for position in [0.15, 0.8, 0.3] {
            slider.adjust(toNormalizedSliderPosition: position)
            XCTAssertTrue(preview.waitForExistence(timeout: 20), "A paused preview frame should be submitted")
            let timelineTime = app.staticTexts["timeline.time"]
            let matches = NSPredicate { _, _ in
                let requested = Double(timelineTime.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? "")
                let actual = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return requested != nil && actual != nil && abs(requested! - actual!) <= 0.1
                    && !app.staticTexts["timeline.preview.pending"].exists
            }
            expectation(for: matches, evaluatedWith: nil); waitForExpectations(timeout: 20)
            XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = "paused-preview-\(position)"; capture.lifetime = .keepAlways; add(capture)
        }
        let play = app.buttons["timeline.preview.play"]
        XCTAssertTrue(play.exists); play.tap()
        expectation(for: NSPredicate { _, _ in !play.exists }, evaluatedWith: nil); waitForExpectations(timeout: 15)
        slider.adjust(toNormalizedSliderPosition: 0.65)
        expectation(for: NSPredicate { _, _ in !play.exists && !app.staticTexts["timeline.preview.pending"].exists }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
        XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
    }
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
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        let file = app.staticTexts["viz60-picker-fixture"]
        if !file.waitForExistence(timeout: 8) { print("VIZ60_PICKER_HIERARCHY \(app.debugDescription)") }
        XCTAssertTrue(file.exists, "Synthetic fixture must be selectable in Files")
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
        app.launchArguments = ["-Viz60Fixture", "-Viz60ControlledCancel"]
        app.launch()
        let preview = app.descendants(matching: .any)["preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let imported = app.buttons["import"]
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: imported)
        waitForExpectations(timeout: 30)
        let beforeMedia = imported.value as? String
        let beforeStart = app.sliders["trim.start"].value as? String
        let beforeEnd = app.sliders["trim.end"].value as? String
        app.buttons["export"].tap()
        let status = app.staticTexts["export.test.status"]
        expectation(for: NSPredicate(format: "label == %@", "held-with-partial"), evaluatedWith: status)
        waitForExpectations(timeout: 20)
        let cancel = app.buttons["export.cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 10)); cancel.tap()
        expectation(for: NSPredicate(format: "label == %@", "cancelled-clean"), evaluatedWith: status)
        waitForExpectations(timeout: 30)
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: imported)
        waitForExpectations(timeout: 30)
        XCTAssertFalse(app.buttons["Share export"].exists, "Cancelled output must not be presented")
        XCTAssertEqual(imported.value as? String, beforeMedia)
        XCTAssertEqual(app.sliders["trim.start"].value as? String, beforeStart)
        XCTAssertEqual(app.sliders["trim.end"].value as? String, beforeEnd)
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Cancellation must not remove the project")
        XCTAssertEqual(app.sliders["trim.start"].value as? String, beforeStart)
        XCTAssertEqual(app.sliders["trim.end"].value as? String, beforeEnd)
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 60), "A subsequent real export must finish")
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
        // The order must survive a real process restart, not merely appear in the current view.
        app.terminate(); app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before }, evaluatedWith: nil)
        waitForExpectations(timeout: 30)
    }
}

extension Viz60UITests {
    func testTimelineSelfDropRepeated() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let initial = clips.allElementsBoundByIndex.map(\.identifier)
        for index in 0..<50 {
            let clip = clips.element(boundBy: 0)
            let from = clip.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.5))
            let to = clip.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.5))
            from.press(forDuration: 1, thenDragTo: to)
            XCTAssertEqual(clips.allElementsBoundByIndex.map(\.identifier), initial, "Self-drop changed order at iteration \(index)")
        }
        app.terminate(); app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == initial }, evaluatedWith: nil)
        waitForExpectations(timeout: 30)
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
            let file = pickerCell(app, named: name)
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
    func testProductionPickerOverlappingAudio() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        func pick(_ button: String, _ name: String) {
            let control = app.buttons[button]; XCTAssertTrue(control.waitForExistence(timeout: 20)); control.tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); file.tap()
        }
        pick("Add video", "viz60-r3-marker-source")
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let photosButton = app.buttons["timeline.photos"]; XCTAssertTrue(photosButton.waitForExistence(timeout: 20)); photosButton.tap()
        let photos = app.images.matching(identifier: "PXGGridLayout-Info").matching(NSPredicate(format: "NOT (label BEGINSWITH %@)", "Video"))
        let photo = photos.firstMatch; XCTAssertTrue(photo.waitForExistence(timeout: 20))
        guard photo.label.contains("22:12") else { XCTFail("Expected dedicated synthetic photo fixture"); return }
        photo.tap(); let done = app.buttons["Done"]; XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 120)
        pick("Add audio", "viz60-r3-independent-long")
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 40))
        XCTAssertTrue((audio.value as? String ?? "").replacingOccurrences(of: ",", with: ".").contains("0.500"), "Independent audio must begin at 0.5 seconds")
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 15)); enabled.tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.6)
        app.buttons["clip.effect.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        let saved = audio.value as? String
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(audio.waitForExistence(timeout: 40)); XCTAssertEqual(audio.value as? String, saved)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
    }

    func testLandscapeCanvasExportAndReopen() throws {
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
        let landscape = app.buttons["16:9"]; XCTAssertTrue(landscape.waitForExistence(timeout: 10)); landscape.tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 40))
    }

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

extension Viz60UITests {
    func testThreeVideoPhotoAudioProductionJourney() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60CapturePreviewParity", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let photosButton = app.buttons["timeline.photos"]
        XCTAssertTrue(photosButton.waitForExistence(timeout: 20)); photosButton.tap()
        let grid = app.images.matching(identifier: "PXGGridLayout-Info")
        let videos = grid.matching(NSPredicate(format: "label BEGINSWITH %@", "Video"))
        let photos = grid.matching(NSPredicate(format: "NOT (label BEGINSWITH %@)", "Video"))
        expectation(for: NSPredicate(format: "count >= 3"), evaluatedWith: videos); waitForExpectations(timeout: 25)
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 10))
        let a = videos.element(boundBy: 0), b = videos.element(boundBy: 2), photo = photos.firstMatch
        guard a.label.contains("17:51"), b.label.contains("14:58"), photo.label.contains("22:12") else {
            XCTFail("Expected dedicated synthetic Photos fixtures"); return
        }
        a.tap(); photo.tap(); b.tap(); app.buttons["Done"].tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 120)
        func pickFile(button: String, name: String) {
            let control = app.buttons[button]; XCTAssertTrue(control.waitForExistence(timeout: 20)); control.tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let cell = pickerCell(app, named: name)
            XCTAssertTrue(cell.waitForExistence(timeout: 20), "Dedicated Files fixture \(name) must exist"); cell.tap()
        }
        pickFile(button: "Add video", name: "viz60-import-AudioPortrait")
        expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 90)
        pickFile(button: "Add audio", name: "viz60-audio-marker")
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 40))
        let canvas = app.buttons["timeline.canvas"]; XCTAssertTrue(canvas.waitForExistence(timeout: 15)); canvas.tap()
        let portrait = app.buttons["9:16"]; XCTAssertTrue(portrait.waitForExistence(timeout: 10)); portrait.tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        let original = clips.allElementsBoundByIndex.map(\.identifier)
        let first = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let second = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        first.press(forDuration: 1, thenDragTo: second)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == [original[1], original[0], original[2], original[3]] }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        clips.element(boundBy: 0).tap()
        let extend = app.buttons["timeline.photo.extend"]; XCTAssertTrue(extend.waitForExistence(timeout: 15)); extend.tap()
        let photoDuration = app.staticTexts["timeline.photo.duration"]
        expectation(for: NSPredicate { _, _ in photoDuration.label.replacingOccurrences(of: ",", with: ".").contains("3.5") }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        for index in [1, 2] {
            let clip = clips.element(boundBy: index); clip.tap()
            let oldLabel = clip.label
            let end = app.descendants(matching: .any)["timeline.trim.end"]
            XCTAssertTrue(end.waitForExistence(timeout: 10))
            let point = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: -15, dy: 0)))
            expectation(for: NSPredicate { _, _ in clip.label != oldLabel }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        }
        let audioBefore = audio.value as? String ?? ""
        let audioPoint = audio.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioPoint.press(forDuration: 0.1, thenDragTo: audioPoint.withOffset(CGVector(dx: 80, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioBefore }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let audioEnd = app.descendants(matching: .any)["timeline.audio.trim.end"]
        XCTAssertTrue(audioEnd.waitForExistence(timeout: 10))
        let audioBeforeTrim = audio.value as? String ?? ""
        let audioEndPoint = audioEnd.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioEndPoint.press(forDuration: 0.1, thenDragTo: audioEndPoint.withOffset(CGVector(dx: -15, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioBeforeTrim }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        for (index, value) in [(1, 0.7), (2, 0.35)] {
            clips.element(boundBy: index).tap()
            let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); adjust.tap()
            let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 15)); enabled.tap()
            app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: value)
            app.buttons["clip.effect.apply"].tap()
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        }
        let slider = app.sliders["timeline.playhead"]
        for value in [0.1, 0.35, 0.6, 0.9] { slider.adjust(toNormalizedSliderPosition: value) }
        clips.element(boundBy: 2).tap()
        let split = app.buttons["Split"]
        slider.adjust(toNormalizedSliderPosition: 0.65)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 20)
        split.tap(); expectation(for: NSPredicate(format: "count == 5"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        undo.tap(); expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate(format: "count == 5"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let zoom = app.sliders["timeline.zoom"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 10)); zoom.adjust(toNormalizedSliderPosition: 0.65)
        let preview = app.images["timeline.preview.frame"], timelineTime = app.staticTexts["timeline.time"]
        for value in [0.1, 0.4, 0.7, 0.9] {
            slider.adjust(toNormalizedSliderPosition: value)
            XCTAssertTrue(preview.waitForExistence(timeout: 20))
            let settled = NSPredicate { _, _ in
                let target = Double(timelineTime.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? "")
                let frame = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return target != nil && frame != nil && abs(target! - frame!) < 0.11 && !app.staticTexts["timeline.preview.pending"].exists
            }
            expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
            print("VIZ60_JOURNEY_FRAME fraction=\(value) timeline=\(timelineTime.label) frame=\(preview.value ?? "nil") rect=\(preview.frame)")
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = "journey-preview-\(value)"; capture.lifetime = .keepAlways; add(capture)
        }
        let previewPlay = app.buttons["timeline.preview.play"]
        XCTAssertTrue(previewPlay.waitForExistence(timeout: 10)); previewPlay.tap()
        expectation(for: NSPredicate { _, _ in !previewPlay.exists }, evaluatedWith: nil); waitForExpectations(timeout: 15)
        slider.adjust(toNormalizedSliderPosition: 0.7)
        expectation(for: NSPredicate { _, _ in !previewPlay.exists && !app.staticTexts["timeline.preview.pending"].exists }, evaluatedWith: nil)
        waitForExpectations(timeout: 20)
        XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
        let finalIDs = clips.allElementsBoundByIndex.map(\.identifier), finalAudio = audio.value as? String
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == finalIDs }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        XCTAssertEqual(audio.value as? String, finalAudio)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90), "Reopened project must export")
    }

    func testPhotosStillBetweenVideos() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60CapturePreviewParity", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let picker = app.buttons["timeline.photos"]
        XCTAssertTrue(picker.waitForExistence(timeout: 20)); picker.tap()
        let grid = app.images.matching(identifier: "PXGGridLayout-Info")
        let videos = grid.matching(NSPredicate(format: "label BEGINSWITH %@", "Video"))
        let photos = grid.matching(NSPredicate(format: "NOT (label BEGINSWITH %@)", "Video"))
        expectation(for: NSPredicate(format: "count >= 3"), evaluatedWith: videos); waitForExpectations(timeout: 25)
        XCTAssertTrue(photos.firstMatch.waitForExistence(timeout: 10))
        let first = videos.element(boundBy: 0), third = videos.element(boundBy: 2), photo = photos.firstMatch
        guard first.label.contains("17:51"), third.label.contains("14:58"), photo.label.contains("22:12") else {
            XCTFail("The seeded synthetic photo/video fixtures are not identifiable; no media was selected")
            return
        }
        first.tap(); photo.tap(); third.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 120)
        let ids = clips.allElementsBoundByIndex.map(\.identifier)
        let addAudio = app.buttons["Add audio"]
        XCTAssertTrue(addAudio.waitForExistence(timeout: 20)); addAudio.tap()
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]
        if phone.waitForExistence(timeout: 3) { phone.tap() }
        let audioFile = pickerCell(app, named: "viz60-audio-marker")
        XCTAssertTrue(audioFile.waitForExistence(timeout: 20)); audioFile.tap()
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 40))
        let audioInitial = audio.value as? String ?? ""
        let audioPoint = audio.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioPoint.press(forDuration: 0.1, thenDragTo: audioPoint.withOffset(CGVector(dx: 100, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioInitial }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let audioBeforeTrim = audio.value as? String ?? ""
        let audioEnd = app.descendants(matching: .any)["timeline.audio.trim.end"]
        XCTAssertTrue(audioEnd.waitForExistence(timeout: 10))
        let audioEndPoint = audioEnd.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        audioEndPoint.press(forDuration: 0.1, thenDragTo: audioEndPoint.withOffset(CGVector(dx: -20, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioBeforeTrim }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let savedAudio = audio.value as? String
        clips.element(boundBy: 1).tap()
        let duration = app.staticTexts["timeline.photo.duration"], extend = app.buttons["timeline.photo.extend"]
        XCTAssertTrue(extend.waitForExistence(timeout: 20)); extend.tap()
        let longer = NSPredicate { _, _ in duration.label.replacingOccurrences(of: ",", with: ".").contains("3.5") }
        expectation(for: longer, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let end = app.descendants(matching: .any)["timeline.trim.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 10))
        let endPoint = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        endPoint.press(forDuration: 0.1, thenDragTo: endPoint.withOffset(CGVector(dx: -20, dy: 0)))
        let trimmed = NSPredicate { _, _ in duration.label.replacingOccurrences(of: ",", with: ".").contains("3.0") }
        expectation(for: trimmed, evaluatedWith: nil); waitForExpectations(timeout: 30)
        extend.tap(); expectation(for: longer, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let photoPoint = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let firstClip = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        photoPoint.press(forDuration: 1, thenDragTo: firstClip)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == [ids[1], ids[0], ids[2]] }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let moved = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let secondClip = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        moved.press(forDuration: 1, thenDragTo: secondClip)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        clips.element(boundBy: 1).tap()
        let adjust = app.buttons["timeline.adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 10)); enabled.tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.7)
        app.buttons["clip.effect.apply"].tap()
        let playhead = app.sliders["timeline.playhead"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 20))
        playhead.coordinate(withNormalizedOffset: CGVector(dx: 4.0 / 9.5, dy: 0.5)).tap()
        let split = app.buttons["Split"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 30)
        split.tap(); expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        undo.tap(); expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        clips.element(boundBy: 1).tap()
        let duplicate = app.buttons["timeline.photo.duplicate"]
        XCTAssertTrue(duplicate.waitForExistence(timeout: 30)); duplicate.tap()
        expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 40)
        XCTAssertTrue(undo.waitForExistence(timeout: 10)); undo.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        clips.element(boundBy: 1).tap()
        let delete = app.buttons["Delete"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: delete); waitForExpectations(timeout: 20)
        delete.tap(); expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == ids }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        XCTAssertEqual(audio.value as? String, savedAudio, "Independent audio timing must survive reopening")
        clips.element(boundBy: 1).tap()
        XCTAssertTrue(duration.waitForExistence(timeout: 20))
        XCTAssertTrue(duration.label.replacingOccurrences(of: ",", with: ".").contains("3.5"))
        adjust.tap(); XCTAssertTrue(enabled.waitForExistence(timeout: 10)); XCTAssertEqual(enabled.value as? String, "1")
    }

    func testPhotosVideoImportPersists() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let photos = app.buttons["timeline.photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 20)); photos.tap()
        let video = app.images.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "PXGGridLayout-Info", "Video")).firstMatch
        XCTAssertTrue(video.waitForExistence(timeout: 20), "Seeded video must be present in the system Photos picker")
        video.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let identifiers = clips.allElementsBoundByIndex.map(\.identifier)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == identifiers }, evaluatedWith: nil); waitForExpectations(timeout: 30)
    }
}

extension Viz60UITests {
    func testTimelineCoordinateTapMatrix() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60SeekTrace", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"], label = app.staticTexts["timeline.time"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        // ±3 s on this fixture reflects at most 5.4 pt at 326 pt width,
        // rather than asserting frame-level precision from synthesized taps.
        for fraction in [0.0, 0.1, 0.25, 0.43, 0.5, 0.75, 0.9, 1.0] {
            let frame = slider.frame
            // The maximum boundary lies just outside UIView's hit-test rect.
            // Tap half a point inside it while retaining the 100% assertion.
            let hit = fraction == 1 ? 1 - 0.5 / frame.width : fraction
            slider.coordinate(withNormalizedOffset: CGVector(dx: hit, dy: 0.5)).tap()
            let expected = 183.0 * fraction
            let settled = NSPredicate { _, _ in
                let number = label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""
                return abs((Double(number) ?? -1000) - expected) < 3
            }
            let result = XCTWaiter.wait(for: [expectation(for: settled, evaluatedWith: nil)], timeout: 12)
            print("VIZ60_MATRIX fraction=\(fraction) expected=\(expected) actual=\(label.label) frame=\(frame) result=\(result.rawValue)")
            XCTAssertEqual(result, .completed, "Position \(fraction) did not settle near \(expected) seconds")
        }
    }

    func testTimelineSeekDirectTouch() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60SeekTrace", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.coordinate(withNormalizedOffset: CGVector(dx: 0.43, dy: 0.5)).tap()
        let label = app.staticTexts["timeline.time"]
        defer { print("VIZ60_TAP_FINAL_TIME: \(label.label); SLIDER: \(slider.value ?? "nil"); FRAME: \(slider.frame)") }
        let target = 183.0 * 0.43
        let settled = NSPredicate { _, _ in
            let number = label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""
            return abs((Double(number) ?? -1000) - target) < 3
        }
        expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
    }

    func testTimelineSeekTargetPosition() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60SeekTrace", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10)); slider.adjust(toNormalizedSliderPosition: 0.43)
        let label = app.staticTexts["timeline.time"]
        defer { print("VIZ60_TOUCH_FINAL_TIME: \(label.label); SLIDER: \(slider.value ?? "nil"); FRAME: \(slider.frame)") }
        let target = 183.0 * 0.43
        let settled = NSPredicate { _, _ in
            let number = label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""
            return abs((Double(number) ?? -1000) - target) < 3
        }
        expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let sliderPercent = (slider.value as? String ?? "").replacingOccurrences(of: "%", with: "").replacingOccurrences(of: ",", with: ".")
        XCTAssertLessThan(abs((Double(sliderPercent) ?? -1000) - 43), 2, "Slider accessibility value must agree with the playhead")
    }

    func testTimelineTouchSeekStress() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let playhead = app.sliders["timeline.playhead"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 10))
        for index in 0..<100 {
            let fraction = index.isMultiple(of: 2) ? Double((index * 17) % 95) / 100 : Double(95 - (index * 13) % 95) / 100
            playhead.adjust(toNormalizedSliderPosition: fraction)
        }
        XCTAssertTrue(app.descendants(matching: .any)["timeline.playhead"].exists)
        let label = app.staticTexts["timeline.time"]
        defer { print("VIZ60_TOUCH_FINAL_TIME: \(label.label)") }
        let target = 183.0 * 0.43
        let settled = NSPredicate { _, _ in
            let number = label.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""
            return abs((Double(number) ?? -1000) - target) < 3
        }
        expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
    }
}

extension Viz60UITests {
    func testTaggedHDRImportDoesNotReplaceProject() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60Fixture"]
        app.launch()
        let importButton = app.buttons["import"]
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: importButton); waitForExpectations(timeout: 30)
        let original = (importButton.value as? String ?? "").components(separatedBy: "|").first ?? ""
        XCTAssertFalse(original.isEmpty)
        app.terminate()
        app.launchArguments = ["-Viz60Fixture", "-Viz60FixtureName", "hlg-fixture.mp4"]
        app.launch()
        let alert = app.alerts["Unable to continue"]
        XCTAssertTrue(alert.waitForExistence(timeout: 30), "Tagged HDR must show an explicit error")
        XCTAssertTrue(alert.staticTexts["HDR and wide-gamut video are not supported yet. Choose an SDR video."].exists)
        alert.buttons["OK"].tap()
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(importButton.waitForExistence(timeout: 20))
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", original), evaluatedWith: importButton); waitForExpectations(timeout: 30)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
}

extension Viz60UITests {
    func testPhotosPickerCancelKeepsTimeline() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        let photos = app.buttons["timeline.photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 10)); photos.tap()
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 20)); cancel.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before }, evaluatedWith: nil); waitForExpectations(timeout: 20)
    }
}

extension Viz60UITests {
    func testTimelineRealExportCancellation() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let export = app.buttons["Export timeline"]
        XCTAssertTrue(export.waitForExistence(timeout: 30))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 60)
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        XCTAssertEqual(before.count, 2)
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]
        XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let enabled = app.switches["clip.effect.enabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 10)); enabled.tap()
        app.buttons["clip.effect.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 60)
        export.tap()
        let active = app.staticTexts["timeline.export.active"]
        guard active.waitForExistence(timeout: 10) else {
            throw XCTSkip("Export completed before an in-flight operation could be observed; real cancellation remains unverified.")
        }
        let cancel = app.buttons["timeline.export.cancel"]
        guard active.exists else {
            throw XCTSkip("Export completed before the in-flight cancel control could be used.")
        }
        XCTAssertTrue(cancel.exists && cancel.isHittable, "In-flight export must expose a hittable cancel control")
        guard cancel.exists && cancel.isHittable else { return }
        cancel.tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 60)
        XCTAssertFalse(app.buttons["Share timeline export"].exists, "A cancelled export must not publish output")
        XCTAssertEqual(clips.allElementsBoundByIndex.map(\.identifier), before)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == before }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        XCTAssertTrue(export.waitForExistence(timeout: 20)); export.tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 180), "A subsequent export must succeed")
    }

    func testPhotosOrderedVideoSelection() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        let id = UUID().uuidString
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let photos = app.buttons["timeline.photos"]
        XCTAssertTrue(photos.waitForExistence(timeout: 20)); photos.tap()
        let images = app.images.matching(NSPredicate(format: "identifier == %@ AND label BEGINSWITH %@", "PXGGridLayout-Info", "Video"))
        expectation(for: NSPredicate(format: "count >= 3"), evaluatedWith: images); waitForExpectations(timeout: 25)
        // The two distinct synthetic assets are at indices 0 and 2 in the seeded
        // simulator library; index 1 is a duplicate. Refuse an unknown library.
        let first = images.element(boundBy: 0), second = images.element(boundBy: 2)
        guard first.label.contains("17:51"), second.label.contains("14:58") else {
            XCTFail("The two explicitly seeded synthetic Photos fixtures are not at the expected positions; no media was selected")
            return
        }
        first.tap(); second.tap()
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        let order = clips.allElementsBoundByIndex.map(\.identifier)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == order }, evaluatedWith: nil); waitForExpectations(timeout: 30)
    }
}

extension Viz60UITests {
    func testAudioMixControlsPersistAndExport() throws {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite")
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let controls = app.buttons["timeline.audio.controls"]
        XCTAssertTrue(controls.waitForExistence(timeout: 40)); controls.tap()
        app.buttons["Audio 1"].tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeIn"].adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeOut"].adjust(toNormalizedSliderPosition: 0.5)
        let savedVolume = volume.value as? String
        let savedIn = app.sliders["audio.mix.fadeIn"].value as? String
        let savedOut = app.sliders["audio.mix.fadeOut"].value as? String
        XCTAssertNotNil(savedVolume); XCTAssertNotNil(savedIn); XCTAssertNotNil(savedOut)
        app.buttons["audio.mix.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        let undo = app.buttons["Undo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 40)
        undo.tap()
        let redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 40)
        controls.tap(); app.buttons["Audio 1"].tap()
        XCTAssertNotEqual(volume.value as? String, savedVolume)
        app.buttons["Cancel"].tap(); redo.tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(controls.waitForExistence(timeout: 40)); controls.tap(); app.buttons["Audio 1"].tap()
        XCTAssertEqual(volume.value as? String, savedVolume)
        XCTAssertEqual(app.sliders["audio.mix.fadeIn"].value as? String, savedIn)
        XCTAssertEqual(app.sliders["audio.mix.fadeOut"].value as? String, savedOut)
        app.buttons["Cancel"].tap(); export.tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
    }
}
