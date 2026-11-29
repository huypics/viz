import XCTest

final class Viz60UITests: XCTestCase {
    private let testNamespace = UUID().uuidString
    override func setUpWithError() throws {
        try super.setUpWithError()
        // A failed fixture/target assertion must stop the test before later taps.
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }
    func testStudioNamedToolsContextAndLayerFeedback() throws {
        let app = reviewApp()
        let title = app.staticTexts["timeline.context.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 5), "The workspace must explain the current editing context")
        XCTAssertEqual(title.label, "Your edit")
        studioScreenshot("studio-default")
        for (id, name) in [("timeline.addMedia", "Media"), ("timeline.overlay.addText", "Text"), ("timeline.addAudio", "Sound")] {
            let tool = app.buttons[id]
            XCTAssertTrue(tool.isHittable)
            XCTAssertTrue(tool.staticTexts[name].exists, "Primary tools need visible names")
        }
        let clip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip.")).firstMatch
        clip.tap()
        XCTAssertTrue(title.label.contains("Clip 01"))
        XCTAssertEqual(app.buttons["timeline.context.back"].label, "Done")
        studioScreenshot("studio-clip-context")
        app.buttons["timeline.tools.clipMore"].tap()
        studioScreenshot("studio-grouped-actions")
        XCTAssertTrue(app.buttons["Speed"].waitForExistence(timeout: 5))
        app.buttons["Speed"].tap()
        XCTAssertTrue(app.buttons["clip.speed.apply"].waitForExistence(timeout: 10))
        app.buttons["clip.speed.apply"].tap()
        app.buttons["timeline.context.back"].tap()
        app.buttons["timeline.overlay.addText"].tap()
        XCTAssertTrue(app.buttons["overlay.cancel"].waitForExistence(timeout: 10))
        app.buttons["overlay.cancel"].tap()
        XCTAssertEqual(title.label, "Your edit")
        XCTAssertEqual(app.buttons["timeline.layers.toggle"].value as? String, "Off")
        app.buttons["timeline.overlay.addText"].tap()
        let text = app.textFields["overlay.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 10)); text.tap()
        let previous = text.value as? String ?? ""
        text.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count) + "A slower morning")
        app.buttons["overlay.text.done"].tap()
        app.buttons["overlay.apply"].tap()
        XCTAssertTrue(app.buttons["timeline.context.back"].waitForExistence(timeout: 15))
        XCTAssertEqual(title.label, "Text")
        let selectedTrack = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.overlay\\.[0-9A-Fa-f-]{36}")).firstMatch
        XCTAssertTrue(selectedTrack.isSelected, "The selected layer must be identified on the timeline")
        XCTAssertEqual(app.buttons["timeline.layers.toggle"].value as? String, "On")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "studio-text-context"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["timeline.context.back"].tap()
        XCTAssertEqual(title.label, "Your edit")
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].isHittable)
        app.terminate()
    }
    private func studioScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testStudioAdaptiveLayoutAndAudioContext() throws {
        let app = reviewApp()
        let screen = app.windows.firstMatch.frame
        for id in ["timeline.addMedia", "timeline.overlay.addText", "timeline.addAudio", "timeline.tool.sticker", "timeline.tools.more"] {
            let tool = app.buttons[id]
            XCTAssertTrue(tool.isHittable, "Tool must be immediately reachable: \(id)")
            XCTAssertGreaterThanOrEqual(tool.frame.width, 44)
            XCTAssertGreaterThanOrEqual(tool.frame.height, 44)
            XCTAssertGreaterThanOrEqual(tool.frame.minX, screen.minX)
            XCTAssertLessThanOrEqual(tool.frame.maxX, screen.maxX)
            XCTAssertTrue(app.scrollViews["timeline.contextTools"].frame.contains(tool.frame))
        }
        studioScreenshot("studio-adaptive-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let strip = app.scrollViews["timeline.contextTools"]
        expectation(for: NSPredicate { _, _ in
            let window = app.windows.firstMatch.frame
            let toolbar = strip.frame
            return window.width > window.height && toolbar.width >= 300 && window.contains(toolbar)
                && toolbar.contains(app.buttons["timeline.overlay.addText"].frame)
        }, evaluatedWith: strip)
        waitForExpectations(timeout: 10)
        studioScreenshot("studio-adaptive-landscape")
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].isHittable)
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].isHittable)
        for id in ["timeline.addMedia", "timeline.overlay.addText", "timeline.addAudio", "timeline.tool.sticker", "timeline.tools.more"] {
            XCTAssertTrue(app.scrollViews["timeline.contextTools"].frame.contains(app.buttons[id].frame), "Landscape toolbar must expose every primary tool")
        }
        XCUIDevice.shared.orientation = .portrait
        app.buttons["timeline.addAudio"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("Cat caffe")
        let add = app.buttons["sound.add.tad_cat_caffe.mp3"]
        XCTAssertTrue(add.waitForExistence(timeout: 15)); add.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.buttons["Close sound library"])
        waitForExpectations(timeout: 15)
        let layers = app.buttons["timeline.layers.toggle"]
        XCTAssertEqual(layers.value as? String, "On")
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 10)); audio.tap()
        XCTAssertEqual(app.staticTexts["timeline.context.title"].label, "Audio")
        XCTAssertTrue(app.buttons["timeline.audio.edit"].isHittable)
        studioScreenshot("studio-audio-context")
        app.buttons["timeline.context.back"].tap()
        layers.tap()
        XCTAssertEqual(layers.value as? String, "Off")
        app.buttons["timeline.back"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "projects.options.")).firstMatch.isHittable)
        XCTAssertTrue(app.buttons["tab.projects"].waitForExistence(timeout: 10))
        studioScreenshot("studio-projects")
        app.terminate()
    }

    func testStudioLayersPersistAndExport() throws {
        let app = reviewApp()
        app.buttons["timeline.addAudio"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("Cat caffe")
        let sound = app.buttons["sound.add.tad_cat_caffe.mp3"]
        XCTAssertTrue(sound.waitForExistence(timeout: 15)); sound.tap()
        app.buttons["timeline.overlay.addText"].tap()
        XCTAssertTrue(app.buttons["overlay.apply"].waitForExistence(timeout: 10)); app.buttons["overlay.apply"].tap()
        XCTAssertTrue(app.buttons["Hide overlay"].waitForExistence(timeout: 15)); app.buttons["Hide overlay"].tap()
        XCTAssertTrue(app.buttons["Show overlay"].waitForExistence(timeout: 10)); app.buttons["Show overlay"].tap()
        app.buttons["timeline.context.back"].tap()
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}")).firstMatch
        XCTAssertTrue(audio.isHittable); audio.tap()
        app.buttons["timeline.audio.edit"].tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.6)
        app.buttons["audio.mix.apply"].tap()
        app.buttons["timeline.context.back"].tap()
        app.buttons["Export and output settings"].tap()
        app.buttons["HD"].tap(); app.buttons["30 fps"].tap()
        app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120))
        app.buttons["Cancel"].tap()
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        print("VIZ_STUDIO_MIXED_EXPORT \(app.staticTexts["timeline.test.exportURL"].label)")
        let identity = app.staticTexts["timeline.test.projectID"].label
        app.buttons["timeline.back"].tap()
        app.buttons["projects.open." + identity].tap()
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].waitForExistence(timeout: 15))
        let layers = app.buttons["timeline.layers.toggle"]
        if layers.value as? String == "Off" { layers.tap() }
        XCTAssertTrue(audio.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Your text"].exists)
        studioScreenshot("studio-reopened-layers")
        app.terminate()
    }

    func testStudioLargeTextKeepsControlsReachable() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60ReviewMedia", "viz-review-input.mp4", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["timeline.context.title"].waitForExistence(timeout: 45))
        studioScreenshot("studio-accessibility-entry")
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].isHittable)
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].isHittable)
        let strip = app.scrollViews["timeline.contextTools"]
        strip.swipeLeft()
        XCTAssertTrue(app.buttons["timeline.tools.more"].isHittable)
        studioScreenshot("studio-accessibility-text")
        app.terminate()
    }

    func testLayerToolbarSwipeAndVisibleExportOptions() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60ReviewMedia", "viz-review-input.mp4"]
        app.launch()
        let clip = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip.")).firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 45)); clip.tap()
        let tools = app.scrollViews["timeline.contextTools"]
        XCTAssertTrue(tools.waitForExistence(timeout: 10))
        let back = app.buttons["timeline.context.back"]
        let layers = app.buttons["timeline.layers.toggle"]
        XCTAssertTrue(back.isHittable)
        XCTAssertFalse(tools.buttons["timeline.context.back"].exists)
        XCTAssertTrue(app.staticTexts["timeline.context.title"].label.contains("Clip 01"))
        app.buttons["timeline.tools.clipMore"].tap()
        XCTAssertTrue(app.buttons["Duplicate clip"].isHittable)
        app.buttons["Duplicate clip"].tap()
        XCTAssertTrue(back.isHittable)
        XCTAssertTrue(layers.isHittable)
        back.tap()
        XCTAssertFalse(back.exists)
        let play = app.buttons["timeline.playback.toggle"]
        XCTAssertTrue(play.isHittable)
        XCTAssertLessThan(app.buttons["timeline.time"].frame.midX, play.frame.midX)
        XCTAssertGreaterThan(app.staticTexts["timeline.duration"].frame.midX, play.frame.midX)
        XCTAssertFalse(app.buttons["timeline.tools.clipMore"].exists)
        app.buttons["Export and output settings"].tap()
        XCTAssertTrue(app.buttons["HD"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["2K"].exists); XCTAssertTrue(app.buttons["4K"].exists)
        XCTAssertTrue(app.buttons["30 fps"].exists); XCTAssertTrue(app.buttons["60 fps"].exists)
        XCTAssertFalse(app.buttons["Options"].exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "export-options-visible"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["timeline.export.close"].tap()
        app.terminate()
    }

    /// The review runner stages exactly one user-selected file in the isolated
    /// app's Documents directory; the video is never a bundled test resource.
    func testReviewMediaWorkspaceJourney() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60ReviewMedia", "viz-review-input.mp4"]
        app.launch()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 60))
        XCTAssertEqual(clips.count, 1)
        print("VIZ_AUDIT namespace=\(testNamespace) project=\(app.staticTexts["timeline.test.projectID"].label) \(app.staticTexts["timeline.test.performance"].label)")
        let timeline = app.scrollViews["timeline.centeredScroll"]
        XCTAssertTrue(timeline.isHittable, "The timeline must be visible on entry")
        let playback = app.buttons["timeline.playback.toggle"]
        XCTAssertTrue(playback.isHittable)
        let editorShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        editorShot.name = "review-editor"; editorShot.lifetime = .keepAlways; add(editorShot)
        playback.tap()
        expectation(for: NSPredicate(format: "label == %@", "Pause"), evaluatedWith: playback)
        waitForExpectations(timeout: 10)
        XCTAssertTrue(timeline.isHittable, "Playback must preserve the editing layout")
        XCTAssertTrue(app.buttons["timeline.back"].isHittable)
        playback.tap()
        expectation(for: NSPredicate(format: "label == %@", "Play"), evaluatedWith: playback)
        waitForExpectations(timeout: 10)

        // Enter a precise interior time, split the real video, then verify history.
        app.buttons["timeline.time"].tap()
        let field = app.textFields["timeline.seek.exact"]
        XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap()
        let oldValue = field.value as? String ?? ""
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: oldValue.count) + "1.5")
        app.buttons["Go"].tap()
        clips.firstMatch.tap()
        let split = app.buttons["timeline.tool.trim"]
        XCTAssertTrue(split.waitForExistence(timeout: 10)); XCTAssertTrue(split.isEnabled)
        split.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips)
        waitForExpectations(timeout: 20)
        app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips)
        waitForExpectations(timeout: 20)
        app.buttons["Redo"].tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips)
        waitForExpectations(timeout: 20)
        app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips)
        waitForExpectations(timeout: 20)
        if app.buttons["timeline.context.back"].exists { app.buttons["timeline.context.back"].tap() }
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].isHittable)

        app.buttons["Export and output settings"].tap()
        XCTAssertTrue(app.buttons["timeline.export.confirm"].waitForExistence(timeout: 10))
        let exportShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        exportShot.name = "review-export"; exportShot.lifetime = .keepAlways; add(exportShot)
        app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120))
        XCTAssertFalse(app.buttons["Share timeline export"].exists)
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        app.buttons["Cancel"].tap()
        print("VIZ_AUDIT original \(app.staticTexts["timeline.test.performance"].label)")

        let identity = app.staticTexts["timeline.test.projectID"].label
        app.buttons["timeline.back"].tap()
        XCTAssertTrue(app.staticTexts["projects.title"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["projects.import"].isHittable)
        let homeShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        homeShot.name = "review-projects"; homeShot.lifetime = .keepAlways; add(homeShot)
        app.buttons["projects.open." + identity].tap()
        XCTAssertTrue(playback.waitForExistence(timeout: 20))
        XCTAssertEqual(app.staticTexts["timeline.test.projectID"].label, identity)
        XCTAssertEqual(clips.count, 1)
        app.terminate()
    }

    func testReviewProjectDuplicateDeleteAndReopen() throws {
        let app = reviewApp()
        let identity = app.staticTexts["timeline.test.projectID"]
        let originalID = identity.label
        app.buttons["timeline.back"].tap()
        let original = app.buttons["projects.open." + originalID]
        XCTAssertTrue(original.waitForExistence(timeout: 15))
        original.press(forDuration: 1)
        app.buttons["Duplicate"].tap()
        let projects = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "projects.open."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: projects); waitForExpectations(timeout: 20)
        let copyIdentifier = try XCTUnwrap(projects.allElementsBoundByIndex.first { $0.identifier != original.identifier }?.identifier)
        let copy = app.buttons[copyIdentifier]
        let copyID = copyIdentifier.replacingOccurrences(of: "projects.open.", with: "")
        copy.tap()
        XCTAssertTrue(identity.waitForExistence(timeout: 15)); XCTAssertEqual(identity.label, copyID)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip.")).count, 1)
        app.buttons["timeline.back"].tap()
        original.tap()
        XCTAssertTrue(identity.waitForExistence(timeout: 15)); XCTAssertEqual(identity.label, originalID)
        app.buttons["timeline.back"].tap()
        copy.press(forDuration: 1)
        app.buttons["Delete"].tap()
        let confirm = app.buttons["Delete Project"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10)); confirm.tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: projects); waitForExpectations(timeout: 15)
        app.terminate()
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(original.waitForExistence(timeout: 20)); XCTAssertFalse(copy.exists)
        app.terminate()
    }

    func testDuplicateProjectKeepsIndependentMediaAndEdits() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]
        app.launch()
        let projects = app.buttons["projects.new"]
        XCTAssertTrue(projects.waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["projects.new"].waitForExistence(timeout: 10)); app.buttons["projects.new"].tap()
        let name = app.textFields["projects.create.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5)); name.tap(); name.typeText("Media original")
        app.buttons["projects.create.confirm"].tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(identity.waitForExistence(timeout: 20)); let originalID = identity.label
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let originalLabel = clips.element(boundBy: 0).label
        app.buttons["timeline.back"].tap()
        let originalOptions = app.buttons["projects.options." + originalID]
        XCTAssertTrue(originalOptions.waitForExistence(timeout: 10)); originalOptions.tap(); app.buttons["Duplicate"].tap()
        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "projects.options."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: options); waitForExpectations(timeout: 15)
        let copied = options.allElementsBoundByIndex.first { $0.identifier != originalOptions.identifier }
        let copiedID = try XCTUnwrap(copied?.identifier.replacingOccurrences(of: "projects.options.", with: ""))
        XCTAssertNotEqual(copiedID, originalID)
        print("VIZ102_PROJECT_COPY namespace=\(testNamespace) original=\(originalID) copy=\(copiedID)")
        app.buttons["projects.open." + copiedID].tap()
        XCTAssertTrue(identity.waitForExistence(timeout: 20)); XCTAssertEqual(identity.label, copiedID)
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let clip = clips.element(boundBy: 0); XCTAssertEqual(clip.label, originalLabel); clip.tap()
        let trim = app.buttons["timeline.tool.trim"]
        XCTAssertTrue(trim.waitForExistence(timeout: 10)); trim.tap()
        let start = app.steppers["clip.precision.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        for _ in 0..<4 { start.buttons["clip.precision.start-Increment"].tap() }
        app.buttons["clip.precision.apply"].tap()
        expectation(for: NSPredicate { _, _ in clip.label != originalLabel }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["projects.open." + originalID].waitForExistence(timeout: 10)); app.buttons["projects.open." + originalID].tap()
        XCTAssertTrue(identity.waitForExistence(timeout: 20)); XCTAssertEqual(identity.label, originalID)
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        XCTAssertEqual(clips.element(boundBy: 0).label, originalLabel)
    }

    func testProjectsHomeAfterQuickTrimRestore() throws {
        let app = makeApp(); app.launch()
        let home = app.buttons["projects.new"]
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        let pick = app.buttons["import"]; XCTAssertTrue(pick.exists); pick.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-import-A")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        XCTAssertTrue(app.otherElements["preview"].waitForExistence(timeout: 30) || app.descendants(matching: .any)["preview"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Back to Projects"].exists); app.buttons["Back to Projects"].tap()
        XCTAssertTrue(home.waitForExistence(timeout: 10))
    }

    func testTimelinePinchZoomPreservesPlayhead() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(identity.waitForExistence(timeout: 20)); XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased())
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 20)); slider.adjust(toNormalizedSliderPosition: 0.4)
        let time = app.staticTexts["timeline.time"]
        func seconds() -> Double? { Double(time.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? "") }
        let before = try XCTUnwrap(seconds())
        let zoom = app.buttons["timeline.zoom.open"]; XCTAssertTrue(zoom.exists); let initial = zoom.value as? String
        let timeline = app.scrollViews["timeline.centeredScroll"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 10)); timeline.pinch(withScale: 1.6, velocity: 1)
        expectation(for: NSPredicate { _, _ in (zoom.value as? String) != initial }, evaluatedWith: nil); waitForExpectations(timeout: 10)
        XCTAssertEqual(try XCTUnwrap(seconds()), before, accuracy: 0.15)
        let enlarged = zoom.value as? String
        timeline.pinch(withScale: 0.65, velocity: -1)
        expectation(for: NSPredicate { _, _ in (zoom.value as? String) != enlarged }, evaluatedWith: nil); waitForExpectations(timeout: 10)
        XCTAssertEqual(try XCTUnwrap(seconds()), before, accuracy: 0.15)
    }

    private func adjustTimelineZoom(_ app: XCUIApplication, to value: CGFloat) {
        let open = app.buttons["timeline.zoom.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10)); open.tap()
        let zoom = app.sliders["timeline.zoom"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 10)); zoom.adjust(toNormalizedSliderPosition: value)
        app.buttons["timeline.zoom.done"].tap()
    }

    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite.uitest")
        app.launchEnvironment["VIZ60_UI_TEST_NAMESPACE"] = testNamespace
        return app
    }

    private func reviewApp() -> XCUIApplication {
        let app = makeApp()
        app.launchArguments = ["-Viz60ReviewMedia", "viz-review-input.mp4"]
        app.launch()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip.")).firstMatch.waitForExistence(timeout: 45))
        print("VIZ_AUDIT namespace=\(testNamespace) project=\(app.staticTexts["timeline.test.projectID"].label) \(app.staticTexts["timeline.test.performance"].label)")
        return app
    }

    /// The dedicated review simulator contains the selected B612 movie and one
    /// synthetic SDR photo. Exercise the real Photos provider and emoji search.
    func testReviewPhotosImportAndSystemSticker() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewPicker"]
        app.launch()
        let grid = app.images.matching(identifier: "PXGGridLayout-Info")
        let videos = grid.matching(NSPredicate(format: "label BEGINSWITH %@", "Video"))
        let photos = grid.matching(NSPredicate(format: "NOT (label BEGINSWITH %@)", "Video"))
        XCTAssertTrue(videos.firstMatch.waitForExistence(timeout: 20))
        XCTAssertTrue(photos.firstMatch.exists)
        photos.firstMatch.tap(); videos.firstMatch.tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10)); app.buttons["Done"].tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        clips.firstMatch.tap()
        XCTAssertTrue(app.buttons["timeline.photo.lengthen"].waitForExistence(timeout: 10))
        app.buttons["timeline.photo.lengthen"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 15)); app.buttons["Undo"].tap()
        app.buttons["timeline.context.back"].tap()
        app.buttons["timeline.tool.sticker"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15))
        let search = app.textFields["Search Emoji"].exists ? app.textFields["Search Emoji"] : app.searchFields.firstMatch
        if !search.exists { print("VIZ_AUDIT_STICKER \(app.debugDescription)") }
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("heart")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "native-sticker-search"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["Close stickers"].tap()
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].waitForExistence(timeout: 15))
        app.buttons["Export and output settings"].tap(); app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120)); app.buttons["Cancel"].tap()
        print("VIZ_AUDIT Photos mixed project=\(app.staticTexts["timeline.test.projectID"].label) namespace=\(testNamespace)")
        app.terminate()
    }

    func testReviewHomeFilesCancel() throws {
        let app = makeApp(); app.launch()
        let add = app.buttons["projects.import"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        studioScreenshot("studio-empty-projects")
        add.tap()
        app.buttons["Files"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 15)); app.buttons["Cancel"].tap()
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        app.terminate()
    }

    func testReviewEmojiSearchAddsLayer() throws {
        let app = reviewApp()
        app.buttons["timeline.tool.sticker"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 15))
        let search = app.textFields["Search Emoji"].exists ? app.textFields["Search Emoji"] : app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("heart")
        let heart = app.cells.matching(identifier: "❤️").firstMatch
        if !heart.waitForExistence(timeout: 15) { print("VIZ_AUDIT_EMOJI_RESULTS \(app.debugDescription)") }
        XCTAssertTrue(heart.exists); heart.tap()
        XCTAssertTrue(app.buttons["Hide overlay"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "native-emoji-added"; shot.lifetime = .keepAlways; add(shot)
        app.terminate()
    }

    private func revealReviewTool(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let tool = app.buttons[id]
        if tool.exists && tool.isHittable { return tool }
        let more = app.buttons["timeline.tools.clipMore"]
        XCTAssertTrue(more.isHittable, "Clip actions must have a visible entry point")
        more.tap()
        let menuNames = ["timeline.adjust": "Adjust", "timeline.speed": "Speed", "timeline.transition": "Fade"]
        let action = app.buttons[menuNames[id] ?? id]
        XCTAssertTrue(action.waitForExistence(timeout: 5), "Grouped action must be reachable: \(id)")
        XCTAssertTrue(action.isHittable)
        return action
    }

    func testReviewClipEditsAndRenderedExport() throws {
        let app = reviewApp()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        clips.firstMatch.tap()
        revealReviewTool(app, "timeline.adjust").tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.58)
        app.buttons["clip.effect.cancel"].tap()
        revealReviewTool(app, "timeline.adjust").tap()
        app.sliders["clip.effect.saturation"].adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["clip.effect.apply"].tap()
        revealReviewTool(app, "timeline.filters").tap()
        app.buttons["clip.filter.Saigon Chrome"].tap()
        app.buttons["clip.filter.apply"].tap()
        revealReviewTool(app, "timeline.frame").tap()
        app.buttons["clip.frame.rotate"].tap()
        app.buttons["clip.frame.apply"].tap()
        revealReviewTool(app, "timeline.speed").tap()
        app.buttons["clip.speed.preset.2.0"].tap()
        app.buttons["clip.speed.apply"].tap()
        revealReviewTool(app, "timeline.sourceAudio.mix").tap()
        app.sliders["audio.mix.volume"].adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["audio.mix.apply"].tap()
        revealReviewTool(app, "timeline.transition").tap()
        app.buttons["0.35 s"].tap()
        app.buttons["clip.transition.apply"].tap()
        revealReviewTool(app, "Duplicate clip").tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        revealReviewTool(app, "Move earlier").tap()
        revealReviewTool(app, "Delete").tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        app.buttons["Redo"].tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 20)
        if app.buttons["timeline.context.back"].exists { app.buttons["timeline.context.back"].tap() }
        app.buttons["timeline.playback.toggle"].tap()
        XCTAssertEqual(app.buttons["timeline.playback.toggle"].label, "Pause")
        app.buttons["timeline.playback.toggle"].tap()
        app.buttons["Export and output settings"].tap()
        app.buttons["60 fps"].tap()
        app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120))
        app.buttons["Cancel"].tap()
        print("VIZ_AUDIT rendered \(app.staticTexts["timeline.test.performance"].label)")
        print("VIZ_AUDIT_FILE rendered \(app.staticTexts["timeline.test.exportURL"].label)")
        XCTAssertTrue(app.staticTexts["timeline.test.performance"].label.contains("original=0"))
        let identity = app.staticTexts["timeline.test.projectID"].label
        app.buttons["timeline.back"].tap()
        app.buttons["projects.open." + identity].tap()
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].waitForExistence(timeout: 20))
        XCTAssertTrue(clips.firstMatch.label.replacingOccurrences(of: ",", with: ".").contains("4.7"))
        app.terminate()
    }

    func testReviewOutputSizesCancelAndRetry() throws {
        let app = reviewApp()
        app.buttons["Export and output settings"].tap()
        for (choice, size) in [("2K", "1440x2560@30"), ("4K", "2160x3840@30")] {
            app.buttons[choice].tap()
            expectation(for: NSPredicate(format: "label == %@", size), evaluatedWith: app.staticTexts["timeline.test.output"])
            waitForExpectations(timeout: 20)
        }
        app.buttons["60 fps"].tap()
        app.buttons["timeline.export.confirm"].tap()
        let cancel = app.buttons["timeline.export.cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 15))
        let exporting = app.otherElements["timeline.transfer.export"]
        XCTAssertTrue(exporting.exists)
        XCTAssertTrue(app.staticTexts["timeline.transfer.keepOpen"].exists)
        // AX reports the safe-area content bounds; the black background also
        // covers the Dynamic Island and home-indicator regions.
        XCTAssertGreaterThan(exporting.frame.height, app.windows.firstMatch.frame.height * 0.85)
        let progress = app.progressIndicators["timeline.transfer.progress"]
        XCTAssertTrue(progress.exists)
        expectation(for: NSPredicate { _, _ in
            let value = progress.value as? String ?? "0%"
            return value != "0%" && value != ""
        }, evaluatedWith: progress)
        waitForExpectations(timeout: 15)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "fullscreen-export-progress"; shot.lifetime = .keepAlways; add(shot)
        cancel.tap()
        XCTAssertTrue(app.buttons["Export and output settings"].waitForExistence(timeout: 30))
        app.buttons["Export and output settings"].tap()
        app.buttons["HD"].tap()
        app.buttons["30 fps"].tap()
        expectation(for: NSPredicate(format: "label == %@", "720x1280@30"), evaluatedWith: app.staticTexts["timeline.test.output"])
        waitForExpectations(timeout: 20)
        app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 30)); app.buttons["Cancel"].tap()
        print("VIZ_AUDIT retry \(app.staticTexts["timeline.test.performance"].label)")
        XCTAssertTrue(app.staticTexts["timeline.test.performance"].label.contains("original=1"))
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        app.buttons["Export and output settings"].tap()
        app.buttons["4K"].tap()
        expectation(for: NSPredicate(format: "label == %@", "2160x3840@30"), evaluatedWith: app.staticTexts["timeline.test.output"])
        waitForExpectations(timeout: 20)
        app.buttons["60 fps"].tap()
        app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120)); app.buttons["Cancel"].tap()
        print("VIZ_AUDIT 4k60 \(app.staticTexts["timeline.test.performance"].label)")
        print("VIZ_AUDIT_FILE 4k60 \(app.staticTexts["timeline.test.exportURL"].label)")
        XCTAssertTrue(app.staticTexts["timeline.test.performance"].label.contains("original=0"))
        app.terminate()
    }

    func testReviewTextSoundAndVoiceLayers() throws {
        let app = reviewApp()
        app.buttons["timeline.addAudio"].tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10)); search.tap(); search.typeText("Cat caffe")
        let addSound = app.buttons["sound.add.tad_cat_caffe.mp3"]
        XCTAssertTrue(addSound.waitForExistence(timeout: 20))
        app.buttons["sound.preview.tad_cat_caffe.mp3"].tap()
        addSound.tap()
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].waitForExistence(timeout: 20))
        app.buttons["timeline.overlay.addText"].tap()
        let text = app.textFields["overlay.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 10)); text.tap()
        let initial = text.value as? String ?? ""
        text.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: initial.count))
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        XCTAssertFalse(app.buttons["overlay.apply"].isEnabled)
        app.buttons["overlay.cancel"].tap()
        XCTAssertTrue(app.buttons["timeline.overlay.addText"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["timeline.test.selectedOverlay"].label, "none")
        app.buttons["timeline.overlay.addText"].tap()
        XCTAssertTrue(text.waitForExistence(timeout: 10)); text.tap()
        let old = text.value as? String ?? ""
        text.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + "Viz QA")
        app.buttons["overlay.text.done"].tap()
        app.buttons["overlay.apply"].tap()
        XCTAssertTrue(app.buttons["timeline.context.back"].waitForExistence(timeout: 20))
        app.buttons["Hide overlay"].tap()
        XCTAssertTrue(app.buttons["Show overlay"].waitForExistence(timeout: 15)); app.buttons["Show overlay"].tap()
        app.buttons["timeline.context.back"].tap()
        app.buttons["timeline.tools.more"].tap()
        app.buttons["Voice recording"].tap()
        let start = app.buttons["Start voice recording"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: start); waitForExpectations(timeout: 10)
        start.tap()
        let add = app.buttons["Add voice recording"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: add); waitForExpectations(timeout: 10)
        app.buttons["Stop recording"].tap(); add.tap()
        let layers = app.buttons["timeline.layers.toggle"]
        XCTAssertTrue(layers.waitForExistence(timeout: 20))
        XCTAssertEqual(layers.value as? String, "On", "New layers must be visible immediately")
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}"))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: audio); waitForExpectations(timeout: 20)
        audio.firstMatch.tap()
        app.buttons["timeline.audio.mute"].tap()
        expectation(for: NSPredicate(format: "label CONTAINS[c] %@", "Unmute"), evaluatedWith: app.buttons["timeline.audio.mute"]); waitForExpectations(timeout: 15)
        app.buttons["timeline.audio.edit"].tap()
        app.sliders["audio.mix.fadeIn"].adjust(toNormalizedSliderPosition: 0.25)
        app.buttons["audio.mix.apply"].tap()
        app.buttons["timeline.context.back"].tap()
        layers.tap()
        XCTAssertEqual(audio.count, 0)
        app.buttons["Export and output settings"].tap(); app.buttons["timeline.export.confirm"].tap()
        XCTAssertTrue(app.buttons["Save"].waitForExistence(timeout: 120)); app.buttons["Cancel"].tap()
        print("VIZ_AUDIT layers \(app.staticTexts["timeline.test.performance"].label)")
        XCTAssertFalse(app.alerts["Unable to continue"].exists)
        app.terminate()
    }

    func testCurrentEditorTimelineAndTransitionControls() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewFixtureProject", "-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "source-audio-fixture.mp4"]
        app.launch()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 45))
        XCTAssertTrue(app.buttons["timeline.playback.toggle"].exists)
        XCTAssertTrue(app.buttons["timeline.layers.toggle"].exists)
        clips.firstMatch.tap()
        app.buttons["timeline.sourceAudio.mix"].tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.7)
        app.buttons["audio.mix.apply"].tap()
        let fade = app.buttons["timeline.transition"]
        XCTAssertTrue(fade.waitForExistence(timeout: 10)); fade.tap()
        XCTAssertTrue(app.staticTexts["Clip fade"].waitForExistence(timeout: 10))
        app.buttons["0.35 s"].tap()
        app.buttons["clip.transition.apply"].tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 10))
        let expand = app.buttons["timeline.layers.toggle"]
        expand.tap()
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio."))
        XCTAssertTrue(audio.firstMatch.waitForExistence(timeout: 10))
        audio.firstMatch.tap()
        let mute = app.buttons["timeline.audio.mute"]
        XCTAssertTrue(mute.waitForExistence(timeout: 10)); mute.tap()
        XCTAssertTrue(mute.label.localizedCaseInsensitiveContains("Unmute"))
        app.buttons["timeline.context.back"].tap()
        app.buttons["Back to Projects"].tap()
        XCTAssertTrue(app.staticTexts["projects.title"].waitForExistence(timeout: 15))
        app.terminate()
    }

    func testOutputResolutionFrameRateAndExport() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewFixtureProject", "-Viz60TimelineFixture"]
        app.launch()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 45))
        app.buttons["Export and output settings"].tap()
        XCTAssertTrue(app.buttons["HD"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["2K"].exists); XCTAssertTrue(app.buttons["4K"].exists)
        app.buttons["60 fps"].tap()
        XCTAssertTrue(app.buttons["30 fps"].exists)
        app.buttons["Export video"].tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        app.terminate()
    }

    func testRepeatedEditorBackNavigation() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewFixtureProject", "-Viz60TimelineFixture"]
        for _ in 0..<3 {
            app.launch()
            let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
            XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 45))
            app.buttons["Back to Projects"].tap()
            XCTAssertTrue(app.staticTexts["projects.title"].waitForExistence(timeout: 15))
            app.terminate()
        }
    }

    func testVoiceRecordingCreatesAudioLayer() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewFixtureProject", "-Viz60TimelineFixture"]
        app.launch()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 45))
        app.buttons["timeline.addAudio"].tap()
        app.buttons["Record voiceover"].tap()
        let start = app.buttons["Start voice recording"]
        XCTAssertTrue(start.waitForExistence(timeout: 15)); start.tap()
        Thread.sleep(forTimeInterval: 0.8)
        app.buttons["Stop recording"].tap()
        let add = app.buttons["Add voice recording"]
        XCTAssertTrue(add.waitForExistence(timeout: 10)); add.tap()
        app.buttons["timeline.layers.toggle"].tap()
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}"))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: audio)
        waitForExpectations(timeout: 30)
        app.terminate()
    }

    func testAdjustmentFilterTextAndProjectBack() throws {
        let app = makeApp()
        app.launchArguments = ["-VizVisualReviewFixtureProject", "-Viz60TimelineFixture"]
        app.launch()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 45)); clips.firstMatch.tap()

        app.buttons["timeline.adjust"].tap()
        let brightness = app.sliders["clip.effect.brightness"]
        XCTAssertTrue(brightness.waitForExistence(timeout: 10)); brightness.adjust(toNormalizedSliderPosition: 0.68)
        app.buttons["clip.effect.apply"].tap()

        let backToTools = app.buttons["timeline.context.back"]
        XCTAssertTrue(backToTools.waitForExistence(timeout: 10)); backToTools.tap()
        app.buttons["timeline.filters"].tap()
        app.switches["Apply to all clips"].tap()
        app.buttons["clip.filter.Saigon Chrome"].tap()
        app.buttons["clip.filter.apply"].tap()

        app.buttons["timeline.context.back"].tap()
        app.buttons["timeline.tool.text"].tap()
        let text = app.textFields["overlay.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 10)); text.typeText("A new title")
        app.buttons["overlay.apply"].tap()

        app.buttons["Back to Projects"].tap()
        XCTAssertTrue(app.staticTexts["projects.title"].waitForExistence(timeout: 15))
        app.terminate()
    }

    /// Files can report an off-screen cell as existing. Bring the entire cell
    /// into the collection viewport before returning it; callers still assert
    /// both the target and the resulting import.
    private func pickerCell(_ app: XCUIApplication, named name: String) -> XCUIElement {
        // Files appends the media kind after a comma. Include that delimiter:
        // a prefix match on the name alone could select a different fixture.
        let matches = app.cells.matching(NSPredicate(format: "identifier BEGINSWITH %@", name + ","))
        let cell = matches.firstMatch
        let grid = app.collectionViews["File View"]
        guard grid.waitForExistence(timeout: 10) else {
            XCTFail("The Files collection is unavailable; refusing to select a fixture")
            return cell
        }
        for _ in 0..<12 {
            guard matches.count <= 1 else { XCTFail("Ambiguous Files fixture name: \(name)"); return cell }
            if cell.exists {
                let viewport = grid.frame.intersection(app.windows.firstMatch.frame)
                let bounds = cell.frame
                if !viewport.isNull, viewport.contains(bounds), cell.isHittable { return cell }
                if bounds.minY < viewport.minY { grid.swipeDown() }
                else { grid.swipeUp() }
            } else {
                grid.swipeUp()
            }
        }
        for _ in 0..<6 {
            guard matches.count <= 1 else { XCTFail("Ambiguous Files fixture name: \(name)"); return cell }
            if cell.exists, grid.frame.intersection(app.windows.firstMatch.frame).contains(cell.frame), cell.isHittable { return cell }
            grid.swipeDown()
        }
        XCTFail("The dedicated Files fixture \(name) could not be brought fully into view")
        return cell
    }
    private func tapPickerThumbnail(_ cell: XCUIElement) {
        let thumbnail = cell.images.firstMatch
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10), "Files must expose the selected fixture thumbnail")
        XCTAssertTrue(cell.isHittable, "The containing Files cell must be hittable")
        XCTAssertTrue(cell.frame.contains(thumbnail.frame), "The thumbnail must lie within its cell")
        thumbnail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    func testVFRPreviewViaFiles() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-vfr-source")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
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
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let addVideo = app.buttons["Add video"]
        XCTAssertTrue(addVideo.waitForExistence(timeout: 20)); addVideo.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-vfr-source")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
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
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60PreviewTrace", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]; XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-overlap-vfr")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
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

    /// Allocation stacks are enabled only in this test process; it is a
    /// diagnostic workload, not an RSS or performance acceptance measurement.
    func testFiveCycleAllocationTrace() throws { try exerciseEditorLifecycle(cycles: 5, allocationStacks: true) }

    private func exerciseEditorLifecycle(cycles: Int, allocationStacks: Bool = false) throws {
        let app = makeApp()
        if allocationStacks {
            app.launchEnvironment["MallocStackLogging"] = "1"
        }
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
        let app = makeApp()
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
        let app = makeApp()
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
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Stored edit should reopen")
        XCTAssertEqual(start.value as? String, savedStart, "Start boundary should persist")
        XCTAssertEqual(end.value as? String, savedEnd, "End boundary should persist")
    }
}

extension Viz60UITests {
    func testCenteredTimelineScrollSeeksAndKeepsPlayheadFixed() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let scroll = app.scrollViews["timeline.centeredScroll"], time = app.staticTexts["timeline.time"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 30)); XCTAssertTrue(time.exists)
        let ruler = app.descendants(matching: .any)["timeline.ruler"]
        XCTAssertTrue(ruler.waitForExistence(timeout: 10), "The actual scrub band must be exposed")
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let before = clips.element(boundBy: 0).frame.minX
        print("VIZ_CENTER_BEFORE scroll=\(scroll.frame) time=\(time.label) clip0=\(clips.element(boundBy: 0).frame) clip1=\(clips.element(boundBy: 1).frame)")
        let beforeCapture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); beforeCapture.name = "centered-before"; beforeCapture.lifetime = .keepAlways; add(beforeCapture)
        let start = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: -80, dy: 0)))
        print("VIZ_CENTER_AFTER scroll=\(scroll.frame) time=\(time.label) clip0=\(clips.element(boundBy: 0).frame) clip1=\(clips.element(boundBy: 1).frame)")
        let afterCapture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); afterCapture.name = "centered-after"; afterCapture.lifetime = .keepAlways; add(afterCapture)
        expectation(for: NSPredicate { _, _ in
            let value = Double(time.label.replacingOccurrences(of: ",", with: ".").split(separator: " ").first ?? "") ?? -1
            return abs(value - 2.0) <= 0.15
        }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let after = clips.element(boundBy: 0).frame.minX
        XCTAssertEqual(after, before - 80, accuracy: 6, "The content must move under the fixed playhead")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "centered-timeline"; capture.lifetime = .keepAlways; add(capture)
        let right = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        right.press(forDuration: 0.15, thenDragTo: right.withOffset(CGVector(dx: 80, dy: 0)))
        expectation(for: NSPredicate { _, _ in
            let value = Double(time.label.replacingOccurrences(of: ",", with: ".").split(separator: " ").first ?? "") ?? -1
            return abs(value) <= 0.15
        }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        adjustTimelineZoom(app, to: 1)
        let zoomStart = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5))
        zoomStart.press(forDuration: 0.15, thenDragTo: zoomStart.withOffset(CGVector(dx: -80, dy: 0)))
        expectation(for: NSPredicate { _, _ in
            let value = Double(time.label.replacingOccurrences(of: ",", with: ".").split(separator: " ").first ?? "") ?? -1
            return abs(value - 0.8) <= 0.15
        }, evaluatedWith: nil); waitForExpectations(timeout: 30)
    }
    func testContextualClipToolsFollowSelection() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let viewport = app.scrollViews["timeline.centeredScroll"]
        let audioRow = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audioRow.waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(audioRow.frame.maxY, viewport.frame.maxY, "The first audio row must be fully visible without vertical scrolling")
        XCTAssertFalse(app.buttons["Split"].exists)
        XCTAssertTrue(app.buttons["timeline.overlays"].exists)
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); before.name = "workspace-no-selection"; before.lifetime = .keepAlways; add(before)
        clips.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Split"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["timeline.speed"].exists)
        XCTAssertTrue(app.buttons["timeline.frame"].exists)
        let toolbar = app.scrollViews["timeline.contextTools"]
        XCTAssertTrue(toolbar.waitForExistence(timeout: 10))
        for name in ["Split", "timeline.tool.trim", "timeline.speed", "timeline.frame"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.exists)
            XCTAssertTrue(toolbar.frame.contains(button.frame), "The initial contextual action \(name) must be fully visible")
        }
        for name in ["Delete", "Move earlier", "Move later"] { XCTAssertTrue(app.buttons[name].exists) }
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); after.name = "workspace-video-selected"; after.lifetime = .keepAlways; add(after)
        app.buttons["timeline.tool.trim"].tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10), "Trim must open the precision editor")
        app.buttons["Cancel"].tap()
    }
    func testPrecisionTrimShortClipUndoAndReopen() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let addVideo = app.buttons["Add video"]; XCTAssertTrue(addVideo.waitForExistence(timeout: 20)); addVideo.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz60-import-A"); XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let clip = clips.element(boundBy: 0); clip.tap()
        let speed = app.buttons["timeline.speed"]; XCTAssertTrue(speed.waitForExistence(timeout: 10)); speed.tap()
        let slider = app.sliders["clip.speed.value"]; XCTAssertTrue(slider.waitForExistence(timeout: 10)); slider.adjust(toNormalizedSliderPosition: 1)
        app.buttons["clip.speed.apply"].tap()
        let precision = app.buttons["timeline.precisionTrim"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: precision); waitForExpectations(timeout: 30)
        let original = clip.label
        XCTAssertTrue(original.contains("0,3") || original.contains("0.3"), "Expected a clip shorter than half a second: \(original)")
        precision.tap()
        let start = app.steppers["clip.precision.start"], end = app.steppers["clip.precision.end"]
        XCTAssertTrue(start.waitForExistence(timeout: 10)); XCTAssertTrue(end.exists)
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        capture.name = "precision-trim-short-clip"; capture.lifetime = .keepAlways; add(capture)
        XCTAssertTrue(start.buttons["clip.precision.start-Increment"].isHittable)
        XCTAssertTrue(end.buttons["clip.precision.end-Increment"].isHittable)
        start.buttons["clip.precision.start-Increment"].tap(); end.buttons["clip.precision.end-Increment"].tap()
        let apply = app.buttons["clip.precision.apply"]; XCTAssertTrue(apply.isEnabled); apply.tap()
        expectation(for: NSPredicate { _, _ in clip.label != original }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let trimmed = clip.label
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30); undo.tap()
        expectation(for: NSPredicate { _, _ in clip.label == original }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 30); redo.tap()
        expectation(for: NSPredicate { _, _ in clip.label == trimmed }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        print("VIZ60_PRECISION_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        XCTAssertEqual(clips.element(boundBy: 0).label, trimmed)
    }
    func testCropRectanglePersistsAndExports() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let frame = app.buttons["timeline.frame"]; XCTAssertTrue(frame.waitForExistence(timeout: 10)); frame.tap()
        let crop = app.buttons["clip.frame.crop"]; XCTAssertTrue(crop.waitForExistence(timeout: 10)); crop.tap()
        let rectangle = app.descendants(matching: .any)["clip.crop.move"]
        let handle = app.descendants(matching: .any)["clip.crop.bottomRight"]
        XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let before = rectangle.value as? String
        let point = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: -55, dy: -35)))
        expectation(for: NSPredicate { _, _ in (rectangle.value as? String) != before }, evaluatedWith: nil); waitForExpectations(timeout: 10)
        let changed = try XCTUnwrap(rectangle.value as? String)
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "crop-rectangle"; capture.lifetime = .keepAlways; add(capture)
        app.buttons["Cancel crop"].tap(); crop.tap()
        XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertEqual(rectangle.value as? String, before, "Cancelling crop must restore the previous rectangle")
        let secondPoint = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        secondPoint.press(forDuration: 0.1, thenDragTo: secondPoint.withOffset(CGVector(dx: -55, dy: -35)))
        expectation(for: NSPredicate { _, _ in (rectangle.value as? String) == changed }, evaluatedWith: nil); waitForExpectations(timeout: 10)
        app.buttons["clip.frame.crop.done"].tap(); app.buttons["clip.frame.apply"].tap()
        let undo = app.buttons["Undo"]; XCTAssertTrue(undo.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30); undo.tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 20)); frame.tap(); crop.tap()
        XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertEqual(rectangle.value as? String, before)
        app.buttons["Cancel crop"].tap(); app.buttons["Cancel"].tap()
        let redo = app.buttons["Redo"]; XCTAssertTrue(redo.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 30); redo.tap()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); XCTAssertTrue(frame.waitForExistence(timeout: 10)); frame.tap(); crop.tap()
        XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertEqual(rectangle.value as? String, changed)
        app.buttons["Cancel crop"].tap(); app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]; XCTAssertTrue(export.waitForExistence(timeout: 10)); export.tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
        print("VIZ103_CROP_NAMESPACE \(testNamespace) rectangle=\(changed)")
    }

    func testFramingRotationPersistsAndExports() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let frame = app.buttons["timeline.frame"]; XCTAssertTrue(frame.waitForExistence(timeout: 10)); frame.tap()
        let rotate = app.buttons["clip.frame.rotate"]; XCTAssertTrue(rotate.waitForExistence(timeout: 10))
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); before.name = "rotation-before"; before.lifetime = .keepAlways; add(before)
        rotate.tap(); XCTAssertEqual(rotate.value as? String, "90 degrees")
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); after.name = "rotation-after"; after.lifetime = .keepAlways; add(after)
        app.buttons["clip.frame.apply"].tap()
        let undo = app.buttons["Undo"]; XCTAssertTrue(undo.waitForExistence(timeout: 10)); undo.tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 20)); frame.tap()
        XCTAssertTrue(rotate.waitForExistence(timeout: 10)); XCTAssertEqual(rotate.value as? String, "0 degrees")
        app.buttons["Cancel"].tap()
        let redo = app.buttons["Redo"]; XCTAssertTrue(redo.waitForExistence(timeout: 10)); redo.tap()
        XCTAssertTrue(frame.waitForExistence(timeout: 20)); frame.tap()
        XCTAssertTrue(rotate.waitForExistence(timeout: 10)); XCTAssertEqual(rotate.value as? String, "90 degrees")
        rotate.tap(); XCTAssertEqual(rotate.value as? String, "180 degrees")
        rotate.tap(); XCTAssertEqual(rotate.value as? String, "270 degrees")
        rotate.tap(); XCTAssertEqual(rotate.value as? String, "0 degrees")
        app.buttons["Cancel"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); XCTAssertTrue(frame.waitForExistence(timeout: 10)); frame.tap()
        XCTAssertTrue(rotate.waitForExistence(timeout: 10)); XCTAssertEqual(rotate.value as? String, "90 degrees")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]; XCTAssertTrue(export.waitForExistence(timeout: 10)); export.tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
        print("VIZ103_ROTATION_NAMESPACE \(testNamespace)")
    }
    func testFramingGestureDraftCancel() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let frame = app.buttons["timeline.frame"]; XCTAssertTrue(frame.waitForExistence(timeout: 10)); frame.tap()
        let preview = app.descendants(matching: .any)["clip.frame.preview"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10)); XCTAssertTrue(preview.isHittable)
        let zoom = app.sliders["clip.frame.zoom"], x = app.sliders["clip.frame.x"]
        XCTAssertTrue(zoom.exists); XCTAssertTrue(x.exists)
        let initialZoom = zoom.value as? String, initialX = x.value as? String
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); before.name = "framing-gesture-before"; before.lifetime = .keepAlways; add(before)
        let center = preview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        center.press(forDuration: 0.1, thenDragTo: center.withOffset(CGVector(dx: 35, dy: 0)))
        expectation(for: NSPredicate { _, _ in (x.value as? String) != initialX }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        preview.pinch(withScale: 1.5, velocity: 1)
        expectation(for: NSPredicate { _, _ in (zoom.value as? String) != initialZoom }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "framing-gesture-draft"; capture.lifetime = .keepAlways; add(capture)
        app.buttons["Cancel"].tap(); XCTAssertTrue(frame.waitForExistence(timeout: 20)); frame.tap()
        XCTAssertEqual(zoom.value as? String, initialZoom); XCTAssertEqual(x.value as? String, initialX)
        app.buttons["Cancel"].tap()
    }
    func testClipSpeedTrimPersistsRange() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture"]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let first = clips.element(boundBy: 0); first.tap()
        let speed = app.buttons["timeline.speed"]; XCTAssertTrue(speed.waitForExistence(timeout: 10)); speed.tap()
        let speedPanel = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); speedPanel.name = "speed-panel"; speedPanel.lifetime = .keepAlways; add(speedPanel)
        let value = app.sliders["clip.speed.value"]; XCTAssertTrue(value.waitForExistence(timeout: 10)); value.adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["clip.speed.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: speed); waitForExpectations(timeout: 30)
        let end = app.descendants(matching: .any)["timeline.trim.end"]
        expectation(for: NSPredicate(format: "exists == true"), evaluatedWith: end); waitForExpectations(timeout: 30)
        let before = first.label
        let start = app.descendants(matching: .any)["timeline.trim.start"]
        print("VIZ60_SPEED_TRIM_DIAGNOSTIC owner=\(testNamespace) before=\(before) clip=\(first.frame) start=\(start.frame) end=\(end.frame) endHittable=\(end.isHittable) tree=\(first.debugDescription)")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "speed-trim-handles"; capture.lifetime = .keepAlways; add(capture)
        let point = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: -10, dy: 0)))
        expectation(for: NSPredicate { _, _ in first.label != before }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let trimmed = first.label
        print("VIZ60_SPEED_TRIM_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        XCTAssertEqual(clips.element(boundBy: 0).label, trimmed)
    }
    func testClipSpeedSplitPersistsRanges() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture"]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); let speed = app.buttons["timeline.speed"]
        XCTAssertTrue(speed.waitForExistence(timeout: 10)); speed.tap()
        let value = app.sliders["clip.speed.value"]; XCTAssertTrue(value.waitForExistence(timeout: 10)); value.adjust(toNormalizedSliderPosition: 0.65)
        app.buttons["clip.speed.apply"].tap()
        let playhead = app.sliders["timeline.playhead"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: playhead); waitForExpectations(timeout: 30)
        playhead.adjust(toNormalizedSliderPosition: 0.1)
        let split = app.buttons["Split"]; expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 20); split.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let export = app.buttons["Export timeline"]; expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 60))
        print("VIZ60_SPEED_SPLIT_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
    }
    func testClipSpeedUndoSplitAndReopen() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture"]; app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let first = clips.element(boundBy: 0); first.tap(); let original = first.label
        let speed = app.buttons["timeline.speed"]; XCTAssertTrue(speed.waitForExistence(timeout: 10)); speed.tap()
        let slider = app.sliders["clip.speed.value"]; XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 0.65); let saved = slider.value as? String
        app.buttons["clip.speed.apply"].tap()
        expectation(for: NSPredicate { _, _ in first.label != original }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let changed = first.label
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30); undo.tap()
        expectation(for: NSPredicate { _, _ in first.label == original }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 30); redo.tap()
        expectation(for: NSPredicate { _, _ in first.label == changed }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let playhead = app.sliders["timeline.playhead"]; playhead.adjust(toNormalizedSliderPosition: 0.1)
        let split = app.buttons["Split"]; expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 20)
        split.tap(); expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let export = app.buttons["Export timeline"]; expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 60))
        print("VIZ60_SPEED_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); speed.tap(); XCTAssertTrue(slider.waitForExistence(timeout: 10))
        XCTAssertEqual(slider.value as? String, saved)
    }
    func testClipFramingPersistsUndoAndExport() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture"]; app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let canvas = app.buttons["timeline.canvas"]; canvas.tap(); app.buttons["9:16"].tap()
        let frame = app.buttons["timeline.frame"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: frame); waitForExpectations(timeout: 30)
        frame.tap()
        let fill = app.buttons["Fill"]; XCTAssertTrue(fill.waitForExistence(timeout: 10)); fill.tap()
        let zoom = app.sliders["clip.frame.zoom"]; XCTAssertTrue(zoom.exists); zoom.adjust(toNormalizedSliderPosition: 0.25)
        let saved = zoom.value as? String
        let horizontal = app.sliders["clip.frame.x"]; XCTAssertTrue(horizontal.exists); horizontal.adjust(toNormalizedSliderPosition: 0.6)
        let savedHorizontal = horizontal.value as? String
        app.buttons["clip.frame.apply"].tap()
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30); undo.tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: redo); waitForExpectations(timeout: 30)
        frame.tap(); XCTAssertTrue(fill.waitForExistence(timeout: 10)); XCTAssertFalse(fill.isSelected, "Undo must restore fit mode")
        app.buttons["Cancel"].tap(); redo.tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: frame); waitForExpectations(timeout: 30)
        frame.tap(); XCTAssertTrue(fill.waitForExistence(timeout: 10)); XCTAssertTrue(fill.isSelected, "Redo must restore fill mode")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 60))
        print("VIZ60_FRAMING_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); frame.tap()
        XCTAssertEqual(zoom.value as? String, saved)
        XCTAssertEqual(horizontal.value as? String, savedHorizontal)
        XCTAssertTrue(fill.isSelected, "Fill mode must survive reopening")
    }
    func testFilesPickerSimilarNameSelectsExactFixture() throws {
        let app = makeApp(); app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let neighbor = pickerCell(app, named: "viz60-picker-fixture-neighbor")
        XCTAssertTrue(neighbor.waitForExistence(timeout: 20))
        XCTAssertEqual(neighbor.identifier, "viz60-picker-fixture-neighbor, mp4")
        let target = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertEqual(target.identifier, "viz60-picker-fixture, mp4")
        tapPickerThumbnail(target)
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        print("VIZ60_SIMILAR_NAME_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch()
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    // Exercise the system picker's supported List-view filename path, including
    // restoration. The Icons-view filename diagnostics remain separate.
    func testFilesPickerListFilenameReopens() throws {
        let app = makeApp(); app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let initial = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(initial.waitForExistence(timeout: 20))
        let more = app.buttons["TopOverflowBarButtonItem"]
        XCTAssertTrue(more.waitForExistence(timeout: 10)); more.tap()
        let list = app.buttons["List"]; XCTAssertTrue(list.waitForExistence(timeout: 10)); list.tap()
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(cell.waitForExistence(timeout: 20)); XCTAssertTrue(cell.isHittable)
        XCTAssertEqual(cell.identifier, "viz60-picker-fixture, mp4")
        let filename = app.staticTexts["viz60-picker-fixture"]
        XCTAssertTrue(filename.waitForExistence(timeout: 10)); XCTAssertTrue(cell.frame.contains(filename.frame))
        filename.tap()
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        print("VIZ60_LIST_NAMESPACE \(testNamespace)")
        app.terminate(); app.launch()
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        // Restore the disposable picker's original Icons presentation so
        // subsequent diagnostics exercise their intended picker state.
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let restoredBrowse = app.buttons["Browse"]; if restoredBrowse.waitForExistence(timeout: 3) { restoredBrowse.tap() }
        let restoredPhone = app.staticTexts["On My iPhone"]; if restoredPhone.waitForExistence(timeout: 5) { restoredPhone.tap() }
        let restoredCell = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(restoredCell.waitForExistence(timeout: 20))
        let restoredMore = app.buttons["TopOverflowBarButtonItem"]
        XCTAssertTrue(restoredMore.waitForExistence(timeout: 10)); restoredMore.tap()
        let icons = app.buttons["Icons"]; XCTAssertTrue(icons.waitForExistence(timeout: 10)); icons.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
    }
    // Diagnostic: activate the system-owned file cell, not its static-text
    // child. Keep the filename-target tests separately so their evidence stays visible.
    func testFilesPickerNamedCellActivation() throws {
        let app = makeApp(); app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(cell.waitForExistence(timeout: 20)); XCTAssertTrue(cell.isHittable)
        XCTAssertEqual(cell.identifier, "viz60-picker-fixture, mp4")
        print("VIZ60_NAMED_CELL_ACTIVATION \(cell.debugDescription)")
        print("VIZ60_FILES_APPLICATION_HIERARCHY \(app.debugDescription)")
        cell.tap()
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    // Compare Files' thumbnail accessibility target with its cell and filename
    // targets. This diagnostic must still complete the production import.
    func testFilesPickerThumbnailTarget() throws {
        let app = makeApp()
        app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]
        if phone.waitForExistence(timeout: 5) { phone.tap() }
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(cell.waitForExistence(timeout: 20))
        print("VIZ60_PICKER_THUMBNAIL_TREE \(cell.debugDescription)")
        let thumbnail = cell.images.firstMatch
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10), "Files must expose a thumbnail target")
        XCTAssertTrue(cell.isHittable, "The containing Files cell must be hittable")
        XCTAssertTrue(cell.frame.contains(thumbnail.frame), "The thumbnail must lie within its cell")
        // The image is a passive accessibility child, so target its actual
        // visible center without requiring it to be independently actionable.
        thumbnail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    // Diagnostic companion: exercise the visible filename's accessibility target
    // independently of the enclosing Files cell's computed hit point.
    func testFilesPickerFilenameTarget() throws {
        let app = makeApp()
        app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]
        if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]
        if phone.waitForExistence(timeout: 5) { phone.tap() }
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        let filename = app.staticTexts["viz60-picker-fixture"]
        XCTAssertTrue(filename.waitForExistence(timeout: 10))
        XCTAssertTrue(cell.frame.contains(filename.frame), "The filename must lie within its cell")
        print("VIZ60_FILENAME_TARGET cell=\(cell.frame) filename=\(filename.frame) hittable=\(filename.isHittable) grid=\(app.collectionViews["File View"].frame)")
        print("VIZ60_FILENAME_CELL_HIERARCHY \(cell.debugDescription)")
        let before = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        before.name = "files-filename-before"; before.lifetime = .keepAlways; add(before)
        filename.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let after = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        after.name = "files-filename-after"; after.lifetime = .keepAlways; add(after)
        print("VIZ60_FILENAME_AFTER filename_exists=\(filename.exists) grid_exists=\(app.collectionViews["File View"].exists)")
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    // Keep the coordinate-tap regression above intact; this independently
    // checks XCTest element-tap targeting for the same visible filename.
    func testFilesPickerFilenameElementTap() throws {
        let app = makeApp(); app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let cell = pickerCell(app, named: "viz60-picker-fixture")
        let filename = app.staticTexts["viz60-picker-fixture"]
        XCTAssertTrue(filename.waitForExistence(timeout: 10))
        XCTAssertTrue(cell.frame.contains(filename.frame))
        XCTAssertTrue(filename.isHittable)
        filename.tap()
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    // Cross-check the two source files against the other production importer.
    func testTimelinePickerStandardFixture() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineIsolated"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]
        XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let file = pickerCell(app, named: "viz60-picker-fixture")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips)
        waitForExpectations(timeout: 45)
    }
    func testSingleClipPickerVFRFixture() throws {
        let app = makeApp(); app.launch()
        let button = app.buttons["import"]
        XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let file = pickerCell(app, named: "viz60-overlap-vfr")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "value CONTAINS %@", "|completed"), evaluatedWith: button)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
    func testRealFilesPickerSelection() throws {
        let app = makeApp()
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
        tapPickerThumbnail(cell)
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
        let app = makeApp()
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
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 20), "Cancellation must not remove the project")
        XCTAssertEqual(app.sliders["trim.start"].value as? String, beforeStart)
        XCTAssertEqual(app.sliders["trim.end"].value as? String, beforeEnd)
        app.buttons["export"].tap()
        XCTAssertTrue(app.buttons["Share export"].waitForExistence(timeout: 60), "A subsequent real export must finish")
    }
}

extension Viz60UITests {
    func testSelectedAudioControlsUndoAndReopen() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        func requireOwned() {
            XCTAssertTrue(identity.waitForExistence(timeout: 20))
            XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased())
        }
        let tracks = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}"))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: tracks); waitForExpectations(timeout: 30)
        let originalID = tracks.firstMatch.identifier
        requireOwned(); tracks.firstMatch.tap()
        XCTAssertTrue(app.buttons["timeline.audio.edit"].waitForExistence(timeout: 10))
        let mute = app.buttons["timeline.audio.mute"]
        XCTAssertTrue(mute.waitForExistence(timeout: 10)); requireOwned(); mute.tap()
        expectation(for: NSPredicate(format: "label CONTAINS[c] %@", "Unmute"), evaluatedWith: mute); waitForExpectations(timeout: 20)
        requireOwned(); app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "label CONTAINS[c] %@", "Mute"), evaluatedWith: mute); waitForExpectations(timeout: 20)
        let delete = app.buttons["timeline.audio.delete"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10)); requireOwned(); delete.tap()
        let confirm = app.buttons["Delete audio"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10)); requireOwned(); confirm.tap()
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: tracks); waitForExpectations(timeout: 20)
        requireOwned(); app.buttons["Undo"].tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: tracks); waitForExpectations(timeout: 20)
        XCTAssertEqual(tracks.firstMatch.identifier, originalID)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap(); requireOwned()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: tracks); waitForExpectations(timeout: 30)
        XCTAssertEqual(tracks.firstMatch.identifier, originalID)
    }

    func testTimelineReorderUndoReopenAndExport() throws {
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
            tapPickerThumbnail(file)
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
        let app = makeApp()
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
    func testClipLooksCancelApplyAndReopen() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap()
        let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        let looks = app.buttons["Looks"]; XCTAssertTrue(looks.waitForExistence(timeout: 10)); looks.tap()
        let mono = app.buttons["clip.look.mono"]
        XCTAssertTrue(mono.waitForExistence(timeout: 10))
        XCTAssertTrue(app.images["clip.look.preview.mono"].waitForExistence(timeout: 30), "A rendered thumbnail must be available")
        mono.tap(); XCTAssertEqual(mono.value as? String, "Selected")
        let compare = app.buttons["clip.effect.compare"]
        XCTAssertTrue(compare.waitForExistence(timeout: 10)); compare.tap()
        XCTAssertEqual(compare.label, "Show edit")
        mono.tap()
        XCTAssertEqual(compare.label, "Compare", "Selecting a look must return the preview to the edit")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "looks-mono-draft"; capture.lifetime = .keepAlways; add(capture)
        app.buttons["Cancel"].tap(); XCTAssertTrue(adjust.waitForExistence(timeout: 20)); adjust.tap()
        XCTAssertTrue(looks.waitForExistence(timeout: 10)); looks.tap()
        XCTAssertTrue(mono.waitForExistence(timeout: 10)); XCTAssertEqual(mono.value as? String, "Not selected", "Cancel must discard the look")
        mono.tap(); app.buttons["clip.effect.apply"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 0).tap(); XCTAssertTrue(adjust.waitForExistence(timeout: 10)); adjust.tap()
        XCTAssertTrue(looks.waitForExistence(timeout: 10)); looks.tap()
        XCTAssertTrue(mono.waitForExistence(timeout: 10)); XCTAssertEqual(mono.value as? String, "Selected")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]; XCTAssertTrue(export.waitForExistence(timeout: 10)); export.tap()
        XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
        print("VIZ103_LOOKS_NAMESPACE \(testNamespace)")
    }
    func testTimelineClipAdjustmentsPersistAndExport() throws {
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
        let editedValue = String(describing: slider.value ?? "nil")
        let compare = app.buttons["clip.effect.compare"]
        XCTAssertTrue(compare.waitForExistence(timeout: 10)); compare.tap()
        XCTAssertEqual(compare.label, "Show edit")
        XCTAssertEqual(String(describing: slider.value ?? "nil"), editedValue)
        let comparison = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); comparison.name = "draft-comparison"; comparison.lifetime = .keepAlways; add(comparison)
        compare.tap(); XCTAssertEqual(compare.label, "Compare")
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
        let app = makeApp()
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
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        func pick(_ button: String, _ name: String) {
            let control = app.buttons[button]; XCTAssertTrue(control.waitForExistence(timeout: 20)); control.tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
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
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
            XCTAssertTrue(cell.waitForExistence(timeout: 20), "Dedicated Files fixture \(name) must exist"); tapPickerThumbnail(cell)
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
        adjustTimelineZoom(app, to: 0.65)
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
        let app = makeApp()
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
            XCTFail("The seeded synthetic photo/video fixtures are not identifiable; no media was selected. First: \(first.label); third: \(third.label); photo: \(photo.label)")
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
        XCTAssertTrue(audioFile.waitForExistence(timeout: 20)); tapPickerThumbnail(audioFile)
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
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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

    func testExactTimelineSeekShortProject() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]; app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let controls = app.buttons["timeline.zoom.open"], time = app.staticTexts["timeline.time"], preview = app.images["timeline.preview.frame"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10))
        for (index, target) in [0.0, 0.6, 1.5, 2.58, 3.0, 4.5, 5.4, 6.0].enumerated() {
            controls.tap()
            let zoom = app.sliders["timeline.zoom"]; XCTAssertTrue(zoom.waitForExistence(timeout: 10))
            zoom.adjust(toNormalizedSliderPosition: index.isMultiple(of: 2) ? 0 : 1)
            let field = app.textFields["timeline.seek.exact"]; XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap()
            let existing = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + String(format: "%.2f", target))
            app.buttons["timeline.seek.go"].tap()
            expectation(for: NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) < 0.001 } ?? false
            }, evaluatedWith: nil); waitForExpectations(timeout: 20)
            expectation(for: NSPredicate { _, _ in
                let value = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) <= 1.0 / 30.0 + 0.001 } ?? false
            }, evaluatedWith: nil); waitForExpectations(timeout: 30)
            print("VIZ60_EXACT_SHORT requested=\(target) model=\(time.value ?? "nil") submitted=\(preview.value ?? "nil")")
        }
    }

    func testExactTimelineSeekPreservesRequestedTime() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let controls = app.buttons["timeline.zoom.open"]; XCTAssertTrue(controls.waitForExistence(timeout: 10))
        let time = app.staticTexts["timeline.time"]
        let preview = app.images["timeline.preview.frame"]
        for (index, target) in [0.0, 18.3, 45.75, 78.69, 91.5, 137.25, 164.7, 183.0].enumerated() {
            controls.tap()
            let zoom = app.sliders["timeline.zoom"]; XCTAssertTrue(zoom.waitForExistence(timeout: 10))
            zoom.adjust(toNormalizedSliderPosition: index.isMultiple(of: 2) ? 0 : 1)
            let field = app.textFields["timeline.seek.exact"]; XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap()
            let existing = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + String(format: "%.2f", target))
            app.buttons["timeline.seek.go"].tap()
            let requested = NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) < 0.001 } ?? false
            }
            expectation(for: requested, evaluatedWith: nil); waitForExpectations(timeout: 20)
            let ready = NSPredicate { _, _ in
                let value = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) <= 1.0 / 30.0 + 0.001 } ?? false
            }
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 30)
            print("VIZ60_EXACT_SEEK requested=\(target) model=\(time.value ?? "nil") submitted=\(preview.value ?? "nil")")
            if target == 78.69 {
                let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "exact-seek"; capture.lifetime = .keepAlways; add(capture)
            }
        }
    }

    func testTimelineSeekTargetPosition() throws {
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
        // A rejected replacement must leave the restored edit usable immediately,
        // without relying on a second app relaunch to restore it.
        let resume = app.buttons["Resume quick trim"]
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
        XCTAssertTrue((importButton.value as? String ?? "").hasPrefix(original))
        app.terminate(); app.launchArguments = []; app.launch()
        XCTAssertTrue(importButton.waitForExistence(timeout: 20))
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", original), evaluatedWith: importButton); waitForExpectations(timeout: 30)
        XCTAssertTrue(resume.waitForExistence(timeout: 20)); resume.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview"].waitForExistence(timeout: 20))
    }
}

extension Viz60UITests {
    func testPhotosPickerCancelKeepsTimeline() throws {
        let app = makeApp()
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
        let app = makeApp()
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
        let app = makeApp()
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
            XCTFail("The two explicitly seeded synthetic Photos fixtures are not at the expected positions; no media was selected. First: \(first.label); second: \(second.label)")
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
    func testSplitPreservesSourceFadeBoundaries() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "source-audio-fixture.mp4"]
        print("VIZ60_SPLIT_FADE_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"], source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(controls.waitForExistence(timeout: 20)); controls.tap()
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let fadeIn = app.sliders["audio.mix.fadeIn"], fadeOut = app.sliders["audio.mix.fadeOut"]
        XCTAssertTrue(fadeIn.waitForExistence(timeout: 10)); fadeIn.adjust(toNormalizedSliderPosition: 0.2)
        fadeOut.adjust(toNormalizedSliderPosition: 0.2)
        app.buttons["audio.mix.apply"].tap()
        let playhead = app.sliders["timeline.playhead"], split = app.buttons["Split"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 10)); playhead.adjust(toNormalizedSliderPosition: 0.25)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 30)
        split.tap(); expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 60)
    }
    func testSplitRejectsUnrepresentableSourceFade() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "source-audio-fixture.mp4"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"], source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(controls.waitForExistence(timeout: 20)); controls.tap()
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let fadeIn = app.sliders["audio.mix.fadeIn"]
        XCTAssertTrue(fadeIn.waitForExistence(timeout: 10)); fadeIn.adjust(toNormalizedSliderPosition: 0.9)
        app.buttons["audio.mix.apply"].tap()
        let playhead = app.sliders["timeline.playhead"], split = app.buttons["Split"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 10)); playhead.adjust(toNormalizedSliderPosition: 0.25)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 30)
        split.tap()
        let alert = app.alerts["Unable to continue"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["This split would change an audio fade. Shorten the fade or choose another split point."].exists)
        alert.buttons["OK"].tap()
        XCTAssertEqual(clips.count, 2, "Rejected split must leave the project intact")
    }
    func testSplitPreservesSourceAudioGain() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "source-audio-fixture.mp4"]
        print("VIZ60_SPLIT_AUDIO_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"], source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(controls.waitForExistence(timeout: 20)); controls.tap()
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.5)
        app.buttons["audio.mix.apply"].tap()
        let split = app.buttons["Split"]
        let playhead = app.sliders["timeline.playhead"]
        XCTAssertTrue(playhead.waitForExistence(timeout: 10)); playhead.adjust(toNormalizedSliderPosition: 0.25)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 30)
        split.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        clips.element(boundBy: 1).tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: controls); waitForExpectations(timeout: 30)
        controls.tap(); XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        XCTAssertTrue(volume.waitForExistence(timeout: 10))
        XCTAssertTrue((volume.value as? String ?? "").contains("50"), "The second segment must retain the 50% source gain; got \(volume.value ?? "nil")")
        app.buttons["Cancel"].tap()
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 20)
        undo.tap(); expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 3"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 1).tap(); controls.tap(); XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        XCTAssertTrue(volume.waitForExistence(timeout: 10))
        XCTAssertTrue((volume.value as? String ?? "").contains("50"), "The split gain must survive reopening")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
    }
    func testSilentVideoAudioControlsReportUnavailable() throws {
        let app = makeApp(); app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10)); controls.tap()
        let source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let alert = app.alerts["Unable to continue"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        XCTAssertTrue(alert.staticTexts["This clip has no source audio."].exists)
    }
    func testSourceAudioFixtureControls() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "source-audio-fixture.mp4"]
        print("VIZ60_SOURCE_AUDIO_FIXTURE_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"]
        XCTAssertTrue(controls.waitForExistence(timeout: 20)); controls.tap()
        let source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeIn"].adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeOut"].adjust(toNormalizedSliderPosition: 0.5)
        app.buttons["audio.mix.apply"].tap()
        let undo = app.buttons["Undo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30)
        undo.tap(); app.buttons["Redo"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        clips.element(boundBy: 0).tap(); controls.tap()
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        XCTAssertTrue(volume.waitForExistence(timeout: 10))
        guard let value = volume.value as? String else { XCTFail("Missing source volume"); return }
        XCTAssertTrue(value.contains("50"), "Restored source volume: \(value)")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
    }
    func testSourceVideoAudioMixPersistsAndExports() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineIsolated"]
        print("VIZ60_SOURCE_AUDIO_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let add = app.buttons["Add video"]
        XCTAssertTrue(add.waitForExistence(timeout: 20)); add.tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 5) { phone.tap() }
        let file = pickerCell(app, named: "viz60-r3-marker-source")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        clips.element(boundBy: 0).tap()
        let controls = app.buttons["timeline.audioControls"]
        XCTAssertTrue(controls.waitForExistence(timeout: 20)); controls.tap()
        let source = app.buttons["timeline.sourceAudio"]
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        let volume = app.sliders["audio.mix.volume"]
        XCTAssertTrue(volume.waitForExistence(timeout: 10)); volume.adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeIn"].adjust(toNormalizedSliderPosition: 0.5)
        app.sliders["audio.mix.fadeOut"].adjust(toNormalizedSliderPosition: 0.5)
        app.buttons["audio.mix.apply"].tap()
        let undo = app.buttons["Undo"]; XCTAssertTrue(undo.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30)
        undo.tap(); app.buttons["Redo"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 1"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        clips.element(boundBy: 0).tap(); controls.tap()
        XCTAssertTrue(source.waitForExistence(timeout: 10)); source.tap()
        XCTAssertTrue(volume.waitForExistence(timeout: 10))
        guard let value = volume.value as? String else { XCTFail("Missing source volume"); return }
        XCTAssertTrue(value.contains("50"), "Restored source volume: \(value)")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
    }
    func testAudioMixControlsPersistAndExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let controls = app.buttons["timeline.audioControls"]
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

extension Viz60UITests {
    func testMissingOrInvalidTestNamespaceCannotOpenEditor() throws {
        // Deliberately bypass makeApp to verify the application's fail-closed boundary.
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor.rewrite.uitest")
        app.launchArguments = []
        app.launch()
        XCTAssertTrue(app.staticTexts["test.isolation.invalid"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Open timeline editor"].exists)
        app.terminate()
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launchEnvironment["VIZ60_UI_TEST_NAMESPACE"] = "not-a-uuid"
        app.launch()
        XCTAssertTrue(app.staticTexts["test.isolation.invalid"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Open timeline editor"].exists)
    }
}

extension Viz60UITests {
    func testMissingTimelineFixtureDoesNotCreateProject() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineFirstFixture", "missing-viz60-isolation-fixture.mp4"]
        print("VIZ60_ISOLATION_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let alert = app.alerts["Unable to continue"]
        XCTAssertTrue(alert.waitForExistence(timeout: 20))
        XCTAssertTrue(alert.staticTexts["Test fixture is missing; no project was created."].exists)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip.")).count, 0)
    }
}

extension Viz60UITests {
    func testNewOverlayLivePreviewCancelDoesNotCreateLayer() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30)); menu.tap()
        let addText = app.buttons["Add text"]; XCTAssertTrue(addText.waitForExistence(timeout: 10)); addText.tap()
        XCTAssertTrue(app.descendants(matching: .any)["overlay.livePreview"].waitForExistence(timeout: 10))
        let field = app.textFields["overlay.text"]; XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("DRAFT ONLY")
        let done = app.buttons["overlay.text.done"]; XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        let preview = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); preview.name = "overlay-live-draft"; preview.lifetime = .keepAlways; add(preview)
        app.buttons["Cancel"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 20))
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).count, 0)
        let restored = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); restored.name = "overlay-live-cancelled"; restored.lifetime = .keepAlways; add(restored)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).count, 0)
    }
    func testTextOverlayPreviewReopenExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60OverlayTrace", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap()
        let addButton = app.buttons["Add text"]; XCTAssertTrue(addButton.waitForExistence(timeout: 10)); addButton.tap()
        XCTAssertTrue(app.descendants(matching: .any)["overlay.livePreview"].waitForExistence(timeout: 10))
        let text = app.textFields["overlay.text"]
        XCTAssertTrue(text.waitForExistence(timeout: 10)); text.tap()
        let value = text.value as? String ?? ""
        text.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: value.count) + "VIZ MARK")
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must match immediately after typing")
        let done = app.buttons["overlay.text.done"]
        XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
        expectation(for: NSPredicate { _, _ in !app.keyboards.firstMatch.exists }, evaluatedWith: nil); waitForExpectations(timeout: 10)
        let font = app.buttons["overlay.font"]
        XCTAssertTrue(font.waitForExistence(timeout: 10)); font.tap(); app.buttons["Serif"].tap()
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must remain exact after changing focus")
        let weight = app.buttons["overlay.weight"]
        XCTAssertTrue(weight.waitForExistence(timeout: 10)); weight.tap(); app.buttons["Bold"].tap()
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must remain exact after weight change")
        let color = app.buttons["overlay.color"]
        XCTAssertTrue(color.waitForExistence(timeout: 10)); color.tap(); app.buttons["Yellow"].tap()
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must remain exact after color change")
        let alignment = app.buttons["overlay.alignment"]
        XCTAssertTrue(alignment.waitForExistence(timeout: 10)); alignment.tap(); app.buttons["Right"].tap()
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must remain exact after alignment change")
        let size = app.sliders["overlay.textsize"]
        for _ in 0..<3 where !size.exists { app.swipeUp() }
        XCTAssertTrue(size.waitForExistence(timeout: 10)); size.adjust(toNormalizedSliderPosition: 0.4)
        let savedSize = size.value as? String; XCTAssertNotNil(savedSize)
        let fade = app.sliders["overlay.fadein"]
        for _ in 0..<4 where !fade.exists { app.swipeUp() }
        XCTAssertTrue(fade.waitForExistence(timeout: 10)); fade.adjust(toNormalizedSliderPosition: 0.5)
        let savedFade = fade.value as? String; XCTAssertNotNil(savedFade)
        for _ in 0..<6 where !text.exists { app.swipeDown() }
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.value as? String, "VIZ MARK", "Text must remain exact before applying")
        app.buttons["overlay.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        let track = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 20))
        let viewport = app.scrollViews["timeline.centeredScroll"]
        XCTAssertLessThanOrEqual(track.frame.maxY, viewport.frame.maxY, "The first overlay row must be fully visible below the audio row")
        let audioRow = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audioRow.exists)
        XCTAssertLessThanOrEqual(audioRow.frame.maxY, track.frame.minY, "Audio and overlay rows must not overlap")
        let initialTiming = track.value as? String ?? ""
        XCTAssertFalse(initialTiming.isEmpty)
        print("VIZ60_OVERLAY_TRACK frame=\(track.frame) initial=\(initialTiming)")
        track.tap()
        XCTAssertTrue(app.textFields["overlay.text"].waitForExistence(timeout: 10), "Tapping a layer must open its editor")
        let existingText = app.textFields["overlay.text"]
        existingText.tap(); existingText.typeText(" CHANGED")
        app.buttons["overlay.text.done"].tap()
        app.buttons["Cancel"].tap()
        track.tap()
        XCTAssertTrue(existingText.waitForExistence(timeout: 10))
        XCTAssertEqual(existingText.value as? String, "VIZ MARK", "Cancel must restore the saved overlay")
        app.buttons["Cancel"].tap()
        func timing(_ value: String) -> [Double] {
            let pattern = try! NSRegularExpression(pattern: "-?[0-9]+[.,][0-9]+")
            let range = NSRange(value.startIndex..., in: value)
            return pattern.matches(in: value, range: range).compactMap { match in
                guard let span = Range(match.range, in: value) else { return nil }
                return Double(value[span].replacingOccurrences(of: ",", with: "."))
            }
        }
        let point = track.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: 40, dy: 0)))
        expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") != initialTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let movedTiming = track.value as? String ?? ""
        let initialValues = timing(initialTiming), movedValues = timing(movedTiming)
        XCTAssertEqual(initialValues.count, 2); XCTAssertEqual(movedValues.count, 2)
        if initialValues.count == 2 && movedValues.count == 2 { XCTAssertEqual(movedValues[0] - initialValues[0], 1.0, accuracy: 0.15) }
        let trim = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "overlay.trim.end.")).firstMatch
        XCTAssertTrue(trim.waitForExistence(timeout: 10))
        let edge = trim.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        edge.press(forDuration: 0.1, thenDragTo: edge.withOffset(CGVector(dx: -20, dy: 0)))
        print("VIZ60_OVERLAY_TRIM_TRACE \(app.staticTexts["overlay.gesture.trace"].label) frame=\(trim.frame)")
        expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") != movedTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let trimmedValues = timing(track.value as? String ?? "")
        XCTAssertEqual(trimmedValues.count, 2)
        if movedValues.count == 2 && trimmedValues.count == 2 { XCTAssertEqual(movedValues[1] - trimmedValues[1], 0.5, accuracy: 0.15) }
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        undo.tap(); expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") == movedTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") == initialTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") == movedTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in (track.value as? String ?? "") == initialTiming }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10)); slider.adjust(toNormalizedSliderPosition: 0.2)
        let preview = app.images["timeline.preview.frame"]
        XCTAssertTrue(preview.waitForExistence(timeout: 20))
        expectation(for: NSPredicate { _, _ in !app.staticTexts["timeline.preview.pending"].exists && !app.staticTexts["timeline.preview.failed"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "overlay-text-preview"; capture.lifetime = .keepAlways; add(capture)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap()
        let edit = app.buttons["Edit overlay 1"]; XCTAssertTrue(edit.waitForExistence(timeout: 10)); edit.tap()
        XCTAssertEqual(app.textFields["overlay.text"].value as? String, "VIZ MARK")
        for _ in 0..<3 where !app.sliders["overlay.textsize"].exists { app.swipeUp() }
        XCTAssertEqual(app.sliders["overlay.textsize"].value as? String, savedSize)
        for _ in 0..<4 where !app.sliders["overlay.fadein"].exists { app.swipeUp() }
        XCTAssertEqual(app.sliders["overlay.fadein"].value as? String, savedFade)
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testOverlayCanvasTransformsPersistAndExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture"]
        print("VIZ60_CANVAS_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-static")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let track = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 40))
        let id = String(track.identifier.dropFirst("timeline.overlay.".count))
        let item = app.descendants(matching: .any)["overlay.canvas.\(id)"]
        XCTAssertTrue(item.waitForExistence(timeout: 30))
        let before = item.value as? String ?? ""
        XCTAssertFalse(before.isEmpty)
        item.tap()
        let resize = app.descendants(matching: .any)["overlay.canvas.resize.\(id)"]
        let rotate = app.descendants(matching: .any)["overlay.canvas.rotate.\(id)"]
        XCTAssertTrue(resize.waitForExistence(timeout: 10)); XCTAssertTrue(rotate.exists)
        let from = item.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 35, dy: 20)))
        expectation(for: NSPredicate { _, _ in (item.value as? String ?? "") != before }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let moved = item.value as? String ?? ""
        let resizeStart = resize.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        resizeStart.press(forDuration: 0.1, thenDragTo: resizeStart.withOffset(CGVector(dx: 20, dy: 0)))
        expectation(for: NSPredicate { _, _ in (item.value as? String ?? "") != moved }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let resized = item.value as? String ?? ""
        let rotateStart = rotate.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        rotateStart.press(forDuration: 0.1, thenDragTo: rotateStart.withOffset(CGVector(dx: 30, dy: 20)))
        expectation(for: NSPredicate { _, _ in (item.value as? String ?? "") != resized }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let final = item.value as? String ?? ""
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: undo); waitForExpectations(timeout: 30)
        undo.tap(); expectation(for: NSPredicate { _, _ in (item.value as? String ?? "") == resized }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        redo.tap(); expectation(for: NSPredicate { _, _ in (item.value as? String ?? "") == final }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(item.waitForExistence(timeout: 40)); XCTAssertEqual(item.value as? String, final)
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
    func testPlaybackControlsWithVisibleOverlay() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-static")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "overlay.canvas.")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 40))
        let play = app.buttons["timeline.preview.play"]
        XCTAssertTrue(play.waitForExistence(timeout: 30)); play.tap()
        expectation(for: NSPredicate { _, _ in !play.exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let pause = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", "pause")).firstMatch
        if !pause.waitForExistence(timeout: 10) { print("VIZ60_OVERLAY_PLAYBACK_HIERARCHY \(app.debugDescription)") }
        XCTAssertTrue(pause.exists, "Playback must expose a pause control with an overlay visible")
        pause.tap()
        XCTAssertTrue(play.waitForExistence(timeout: 20), "Pause must restore the paused preview control")
    }
    func testRepeatedGIFOverlayPauseScrubPlay() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-animation")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let slider = app.sliders["timeline.playhead"], preview = app.images["timeline.preview.frame"]
        let time = app.staticTexts["timeline.time"], play = app.buttons["timeline.preview.play"]
        let pause = app.buttons["timeline.preview.pause"]
        XCTAssertTrue(slider.waitForExistence(timeout: 40))
        for index in 0..<50 {
            // The six-second fixture's video boundary is at three seconds.
            slider.adjust(toNormalizedSliderPosition: index.isMultiple(of: 2) ? 0.44 : 0.56)
            let ready = NSPredicate { _, _ in
                guard preview.exists, !app.staticTexts["timeline.preview.pending"].exists,
                      let requested = Double(time.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""),
                      let submitted = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                return abs(requested - submitted) <= 0.1
            }
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
            XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = "gif-handoff-before-\(index)"; capture.lifetime = .keepAlways; add(capture)
            XCTAssertTrue(play.waitForExistence(timeout: 10)); play.tap()
            XCTAssertTrue(pause.waitForExistence(timeout: 10)); pause.tap()
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
            XCTAssertTrue(play.waitForExistence(timeout: 10))
            print("VIZ60_GIF_HANDOFF index=\(index) time=\(time.label) submitted=\(preview.value ?? "nil")")
        }
    }
    func testImageAndGIFOverlayReopenExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_OVERLAY_IMAGE_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        func importFixture(_ name: String) {
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
            menu.tap(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        }
        importFixture("viz-r5-overlay-static")
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); let edit = app.buttons["Edit overlay 1"]; XCTAssertTrue(edit.waitForExistence(timeout: 15)); edit.tap()
        let position = app.sliders["overlay.horizontalposition"]
        XCTAssertTrue(position.waitForExistence(timeout: 10)); position.adjust(toNormalizedSliderPosition: 0.25)
        let positionLabel = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Horizontal position:")).firstMatch
        let labelValue = Double(positionLabel.label.components(separatedBy: ":").last?.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".") ?? "")
        XCTAssertNotNil(labelValue)
        if let labelValue { XCTAssertLessThanOrEqual(abs(labelValue - 0.25), 0.03, "Position must follow the requested touch within 3% of canvas width") }
        app.buttons["overlay.apply"].tap()
        importFixture("viz-r5-overlay-animation")
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); XCTAssertTrue(app.buttons["Edit overlay 2"].waitForExistence(timeout: 20))
        app.navigationBars["Timeline"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap()
        XCTAssertTrue(app.buttons["Edit overlay 1"].exists); XCTAssertTrue(app.buttons["Edit overlay 2"].exists)
        app.navigationBars["Timeline"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testMultipleOverlayLayersReopenAndExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_MULTI_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        func openMenu() {
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
            menu.tap()
        }
        func importFixture(_ name: String) {
            openMenu(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        }
        importFixture("viz-r5-overlay-static")
        openMenu(); let first = app.buttons["Edit overlay 1"]; XCTAssertTrue(first.waitForExistence(timeout: 15)); first.tap()
        let x = app.sliders["overlay.horizontalposition"]
        XCTAssertTrue(x.waitForExistence(timeout: 10)); x.adjust(toNormalizedSliderPosition: 0.25)
        app.buttons["overlay.apply"].tap()
        importFixture("viz-r5-overlay-animation")
        openMenu(); XCTAssertTrue(first.waitForExistence(timeout: 15)); first.tap()
        let duplicate = app.buttons["Duplicate"]
        for _ in 0..<6 where !duplicate.exists { app.swipeUp() }
        XCTAssertTrue(duplicate.waitForExistence(timeout: 10)); duplicate.tap()
        func addText(_ value: String, vertical: Double, startFraction: Double) {
            openMenu(); app.buttons["Add text"].tap()
            let field = app.textFields["overlay.text"]; XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap(); field.typeText(value)
            let done = app.buttons["overlay.text.done"]
            XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
            expectation(for: NSPredicate { _, _ in !app.keyboards.firstMatch.exists }, evaluatedWith: nil); waitForExpectations(timeout: 10)
            let horizontal = app.sliders["overlay.horizontalposition"], y = app.sliders["overlay.verticalposition"]
            for _ in 0..<5 where !horizontal.exists || !y.exists { app.swipeUp() }
            XCTAssertTrue(horizontal.waitForExistence(timeout: 10)); horizontal.adjust(toNormalizedSliderPosition: 0.8)
            XCTAssertTrue(y.waitForExistence(timeout: 10)); y.adjust(toNormalizedSliderPosition: vertical)
            if startFraction > 0 {
                let start = app.sliders["overlay.start"]
                for _ in 0..<5 where !start.exists { app.swipeUp() }
                XCTAssertTrue(start.waitForExistence(timeout: 10)); start.adjust(toNormalizedSliderPosition: startFraction)
            }
            app.buttons["overlay.apply"].tap()
        }
        addText("FIRST", vertical: 0.2, startFraction: 0)
        addText("SECOND", vertical: 0.8, startFraction: 0.17)
        openMenu(); XCTAssertTrue(app.buttons["Edit overlay 5"].waitForExistence(timeout: 20))
        app.navigationBars["Timeline"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        openMenu(); XCTAssertTrue(app.buttons["Edit overlay 5"].waitForExistence(timeout: 30))
        app.navigationBars["Timeline"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testPartialFrameGIFOverlayExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_DELTA_GIF_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-delta")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); XCTAssertTrue(app.buttons["Edit overlay 1"].waitForExistence(timeout: 20)); app.navigationBars["Timeline"].tap()
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); XCTAssertTrue(app.buttons["Edit overlay 1"].waitForExistence(timeout: 20)); app.navigationBars["Timeline"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testFiniteLoopGIFOverlayExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_FINITE_GIF_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-finite")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); XCTAssertTrue(app.buttons["Edit overlay 1"].waitForExistence(timeout: 20)); app.navigationBars["Timeline"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testStaticOverlayRotationExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_ROTATED_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-static")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); let edit = app.buttons["Edit overlay 1"]; XCTAssertTrue(edit.waitForExistence(timeout: 20)); edit.tap()
        let rotation = app.sliders["overlay.rotation"]
        for _ in 0..<4 where !rotation.exists { app.swipeUp() }
        XCTAssertTrue(rotation.waitForExistence(timeout: 10)); rotation.adjust(toNormalizedSliderPosition: 0.375)
        let label = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Rotation:")).firstMatch
        let value = Double(label.label.components(separatedBy: ":").last?.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".") ?? "")
        XCTAssertNotNil(value); if let value { XCTAssertEqual(value, -Double.pi / 4, accuracy: 0.2) }
        app.buttons["overlay.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testCorruptOverlayImportPreservesProject() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_CORRUPT_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 40)
        let before = clips.allElementsBoundByIndex.map(\.identifier)
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10)); menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-corrupt")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        let alert = app.alerts["Unable to continue"]
        XCTAssertTrue(alert.waitForExistence(timeout: 30)); alert.buttons["OK"].tap()
        XCTAssertEqual(clips.allElementsBoundByIndex.map(\.identifier), before)
        XCTAssertEqual(app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).count, 0)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        XCTAssertEqual(clips.allElementsBoundByIndex.map(\.identifier), before)
    }
}

extension Viz60UITests {
    func testStaticOverlayOpacityExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_OPACITY_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-static")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); let edit = app.buttons["Edit overlay 1"]; XCTAssertTrue(edit.waitForExistence(timeout: 20)); edit.tap()
        let opacity = app.sliders["overlay.opacity"]
        for _ in 0..<5 where !opacity.exists { app.swipeUp() }
        XCTAssertTrue(opacity.waitForExistence(timeout: 10)); opacity.adjust(toNormalizedSliderPosition: 0.5)
        let label = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Opacity:")).firstMatch
        let value = Double(label.label.components(separatedBy: ":").last?.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".") ?? "")
        XCTAssertNotNil(value); if let value { XCTAssertEqual(value, 0.5, accuracy: 0.03) }
        app.buttons["overlay.apply"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}

extension Viz60UITests {
    func testHiddenOverlayReopenExport() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        print("VIZ60_HIDDEN_OVERLAY_NAMESPACE \(testNamespace)")
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); app.buttons["Import image or GIF"].tap()
        let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
        let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
        let file = pickerCell(app, named: "viz-r5-overlay-static")
        XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); let edit = app.buttons["Edit overlay 1"]; XCTAssertTrue(edit.waitForExistence(timeout: 20)); edit.tap()
        let visible = app.switches["overlay.visible"]
        XCTAssertTrue(visible.waitForExistence(timeout: 10)); visible.tap(); XCTAssertEqual(visible.value as? String, "0")
        app.buttons["overlay.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        menu.tap(); XCTAssertTrue(edit.waitForExistence(timeout: 10)); edit.tap()
        XCTAssertEqual(visible.value as? String, "0")
        app.buttons["Cancel"].tap()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
    }
}
extension Viz60UITests {
    /// Same open/scrub/edit/export/close workload as the baseline, with owned
    /// static, GIF and text resources retained by the saved project. A passing
    /// UI loop is not a memory verdict: sample the same app process separately.
    func testTwoCycleOverlayMemory() throws { try exerciseOverlayMemory(cycles: 2) }
    func testThirtyCycleOverlayMemory() throws { try exerciseOverlayMemory(cycles: 30) }
    private func exerciseOverlayMemory(cycles: Int) throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture", "-Viz60TimelineTestID", UUID().uuidString]
        app.launch()
        print("VIZ60_OVERLAY_MEMORY_MARK launch \(Date().timeIntervalSince1970)")
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 30)); open.tap()
        let menu = app.buttons["timeline.overlays"]
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        func requireOwnedProject() {
            let identity = app.staticTexts["timeline.test.projectID"]
            XCTAssertTrue(identity.waitForExistence(timeout: 20), "Refusing a mutation without project identity")
            XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased(), "Refusing to edit a different project")
        }
        requireOwnedProject()
        func menuReady() {
            requireOwnedProject()
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
            menu.tap()
        }
        func addFile(_ name: String) {
            menuReady(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
            requireOwnedProject()
        }
        addFile("viz-r5-overlay-static")
        addFile("viz-r5-overlay-animation")
        for text in ["MEMORY A", "MEMORY B"] {
            menuReady(); app.buttons["Add text"].tap()
            let field = app.textFields["overlay.text"]; XCTAssertTrue(field.waitForExistence(timeout: 15))
            field.tap(); field.typeText(text)
            let done = app.buttons["overlay.text.done"]; XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
            expectation(for: NSPredicate { _, _ in !app.keyboards.firstMatch.exists }, evaluatedWith: nil); waitForExpectations(timeout: 10)
            app.buttons["overlay.apply"].tap()
        }
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        requireOwnedProject()
        let initialClips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(initialClips.firstMatch.waitForExistence(timeout: 20)); initialClips.firstMatch.tap()
        let initialAdjust = app.buttons["timeline.adjust"]; XCTAssertTrue(initialAdjust.waitForExistence(timeout: 15)); initialAdjust.tap()
        let initialEnabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(initialEnabled.waitForExistence(timeout: 15)); initialEnabled.tap()
        app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.6)
        app.buttons["clip.effect.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
        let back = app.navigationBars["Timeline"].buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 15)); back.tap()
        XCTAssertTrue(open.waitForExistence(timeout: 20))
        print("VIZ60_OVERLAY_MEMORY_MARK warmup_ready \(Date().timeIntervalSince1970)")
        for cycle in 0..<cycles {
            XCTAssertTrue(open.waitForExistence(timeout: 30)); open.tap()
            requireOwnedProject()
            let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
            expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
            let layers = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay."))
            expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: layers); waitForExpectations(timeout: 40)
            let slider = app.sliders["timeline.playhead"]; XCTAssertTrue(slider.waitForExistence(timeout: 15))
            for fraction in [0.2, 0.8, 0.4] { slider.adjust(toNormalizedSliderPosition: fraction) }
            requireOwnedProject(); clips.element(boundBy: 0).tap()
            requireOwnedProject()
            let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); adjust.tap()
            let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 15)); enabled.tap()
            app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: 0.7)
            app.buttons["Cancel"].tap()
            requireOwnedProject()
            let export = app.buttons["Export timeline"]; XCTAssertTrue(export.waitForExistence(timeout: 15))
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
            export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
            print("VIZ60_OVERLAY_MEMORY_MARK cycle_\(cycle)_exported \(Date().timeIntervalSince1970)")
            let back = app.navigationBars["Timeline"].buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 15)); back.tap()
            XCTAssertTrue(open.waitForExistence(timeout: 20))
            print("VIZ60_OVERLAY_MEMORY_MARK cycle_\(cycle)_closed \(Date().timeIntervalSince1970)")
        }
    }
}

extension Viz60UITests {
    // UI-only predeclared checks: exact imported/edited clip and audio counts,
    // stable IDs after reopen, 50 pause/scrub/play transitions, and a submitted
    // timestamp within 0.1 s of the rounded accessibility time. The latter is
    // only a readiness guard: screenshot pixel/timestamp and decoded A/V
    // comparison are separate acceptance gates and cannot be inferred here.
    func testFullMixedMediaOverlayJourney() throws { try exerciseFullMixedMediaJourney(requireAccessibleMove: true) }
    /// Separate physical-gesture coverage; the strict accessibility case above
    /// remains in the suite and is not treated as passing by this variant.
    func testFullMixedMediaOverlayJourneyPhysical() throws { try exerciseFullMixedMediaJourney(requireAccessibleMove: false) }
    func testFullMixedMediaOverlayJourneyCatalog() throws { try exerciseFullMixedMediaJourney(requireAccessibleMove: false, catalog: true) }
    private func exerciseFullMixedMediaJourney(requireAccessibleMove: Bool, catalog: Bool = false) throws {
        let app = makeApp()
        let id = testNamespace
        app.launchArguments = ["-Viz60TimelineIsolated", "-Viz60CapturePreviewParity", "-Viz60TimelineTestID", id]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        print("VIZ60_FULL_JOURNEY_NAMESPACE \(testNamespace)")
        var expectedProject = testNamespace
        if catalog {
            let create = app.buttons["projects.new"]
            XCTAssertTrue(create.waitForExistence(timeout: 20)); create.tap()
            let name = app.textFields["projects.create.name"]
            XCTAssertTrue(name.waitForExistence(timeout: 10)); name.tap(); name.typeText("Mixed media")
            app.buttons["projects.create.confirm"].tap()
            let identity = app.staticTexts["timeline.test.projectID"]
            XCTAssertTrue(identity.waitForExistence(timeout: 20)); expectedProject = identity.label
            XCTAssertNotNil(UUID(uuidString: expectedProject)); XCTAssertNotEqual(expectedProject.uppercased(), testNamespace.uppercased())
            print("VIZ102_CATALOG_JOURNEY_PROJECT \(expectedProject)")
        } else {
            XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        }
        func requireOwned() {
            let identity = app.staticTexts["timeline.test.projectID"]
            if !identity.exists { XCTAssertTrue(identity.waitForExistence(timeout: 20), "Missing project identity; refusing edit") }
            XCTAssertEqual(identity.label.uppercased(), expectedProject.uppercased(), "Wrong project; refusing edit")
        }
        requireOwned()
        let photosButton = app.buttons["timeline.photos"]
        XCTAssertTrue(photosButton.waitForExistence(timeout: 20)); requireOwned(); photosButton.tap()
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
            requireOwned()
            let control = app.buttons[button]; XCTAssertTrue(control.waitForExistence(timeout: 20)); control.tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let cell = pickerCell(app, named: name)
            XCTAssertTrue(cell.waitForExistence(timeout: 20), "Dedicated Files fixture \(name) must exist"); tapPickerThumbnail(cell)
        }
        pickFile(button: "Add video", name: "viz60-import-AudioPortrait")
        expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 90)
        pickFile(button: "Add audio", name: "viz60-audio-marker")
        pickFile(button: "Add audio", name: "viz60-r3-independent-long")
        let audioTracks = app.descendants(matching: .any).matching(NSPredicate(format: "identifier MATCHES %@", "timeline\\.audio\\.[0-9A-Fa-f-]{36}"))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: audioTracks); waitForExpectations(timeout: 40)
        requireOwned()
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.audio.")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 40))
        let canvas = app.buttons["timeline.canvas"]; XCTAssertTrue(canvas.waitForExistence(timeout: 15)); requireOwned(); canvas.tap()
        let portrait = app.buttons["9:16"]; XCTAssertTrue(portrait.waitForExistence(timeout: 10)); portrait.tap()
        var editedClipID: String?
        var savedSpeed: String?
        var savedFrameZoom: String?
        var savedFrameX: String?
        var savedCrop: String?
        if catalog {
            let firstClip = clips.element(boundBy: 0)
            editedClipID = firstClip.identifier
            requireOwned(); firstClip.tap()
            let speed = app.buttons["timeline.speed"]
            XCTAssertTrue(speed.waitForExistence(timeout: 15)); requireOwned(); speed.tap()
            let speedSlider = app.sliders["clip.speed.value"]
            XCTAssertTrue(speedSlider.waitForExistence(timeout: 10))
            let initialSpeed = speedSlider.value as? String
            requireOwned(); speedSlider.adjust(toNormalizedSliderPosition: 0.55)
            savedSpeed = speedSlider.value as? String
            XCTAssertNotEqual(savedSpeed, initialSpeed)
            requireOwned(); app.buttons["clip.speed.apply"].tap()
            let frameButton = app.buttons["timeline.frame"]
            XCTAssertTrue(frameButton.waitForExistence(timeout: 15)); requireOwned(); frameButton.tap()
            let framePreview = app.descendants(matching: .any)["clip.frame.preview"]
            let zoom = app.sliders["clip.frame.zoom"], x = app.sliders["clip.frame.x"]
            XCTAssertTrue(framePreview.waitForExistence(timeout: 15)); XCTAssertTrue(zoom.exists); XCTAssertTrue(x.exists)
            let initialZoom = zoom.value as? String, initialX = x.value as? String
            let center = framePreview.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            requireOwned(); center.press(forDuration: 0.1, thenDragTo: center.withOffset(CGVector(dx: 30, dy: 0)))
            expectation(for: NSPredicate { _, _ in (x.value as? String) != initialX }, evaluatedWith: nil); waitForExpectations(timeout: 20)
            requireOwned(); framePreview.pinch(withScale: 1.4, velocity: 1)
            expectation(for: NSPredicate { _, _ in (zoom.value as? String) != initialZoom }, evaluatedWith: nil); waitForExpectations(timeout: 20)
            savedFrameZoom = zoom.value as? String; savedFrameX = x.value as? String
            let rotate = app.buttons["clip.frame.rotate"]; XCTAssertTrue(rotate.waitForExistence(timeout: 10)); requireOwned(); rotate.tap()
            XCTAssertEqual(rotate.value as? String, "90 degrees")
            let crop = app.buttons["clip.frame.crop"]; XCTAssertTrue(crop.waitForExistence(timeout: 10)); requireOwned(); crop.tap()
            let rectangle = app.descendants(matching: .any)["clip.crop.move"]
            let handle = app.descendants(matching: .any)["clip.crop.bottomRight"]
            XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertTrue(handle.waitForExistence(timeout: 10))
            let originalCrop = rectangle.value as? String
            let cropPoint = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            requireOwned(); cropPoint.press(forDuration: 0.1, thenDragTo: cropPoint.withOffset(CGVector(dx: -20, dy: -30)))
            expectation(for: NSPredicate { _, _ in (rectangle.value as? String) != originalCrop }, evaluatedWith: nil); waitForExpectations(timeout: 10)
            savedCrop = rectangle.value as? String
            requireOwned(); app.buttons["clip.frame.crop.done"].tap()
            requireOwned(); app.buttons["clip.frame.apply"].tap()
        }
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        let original = clips.allElementsBoundByIndex.map(\.identifier)
        let first = clips.element(boundBy: 0).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let second = clips.element(boundBy: 1).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); first.press(forDuration: 1, thenDragTo: second)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == [original[1], original[0], original[2], original[3]] }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        requireOwned(); clips.element(boundBy: 0).tap()
        let extend = app.buttons["timeline.photo.extend"]; XCTAssertTrue(extend.waitForExistence(timeout: 15)); requireOwned(); extend.tap()
        let photoDuration = app.staticTexts["timeline.photo.duration"]
        expectation(for: NSPredicate { _, _ in photoDuration.label.replacingOccurrences(of: ",", with: ".").contains("3.5") }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        for index in [1, 2] {
            let clip = clips.element(boundBy: index); requireOwned(); clip.tap()
            let oldLabel = clip.label
            let end = app.descendants(matching: .any)["timeline.trim.end"]
            XCTAssertTrue(end.waitForExistence(timeout: 10))
            let point = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            requireOwned(); point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: -15, dy: 0)))
            expectation(for: NSPredicate { _, _ in clip.label != oldLabel }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        }
        let audioBefore = audio.value as? String ?? ""
        let audioPoint = audio.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); audioPoint.press(forDuration: 0.1, thenDragTo: audioPoint.withOffset(CGVector(dx: 80, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioBefore }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        let audioEndMatches = audio.descendants(matching: .any).matching(identifier: "timeline.audio.trim.end")
        XCTAssertEqual(audioEndMatches.count, 1, "The selected audio track must own exactly one end handle")
        let audioEnd = audioEndMatches.element
        XCTAssertTrue(audioEnd.waitForExistence(timeout: 10))
        let audioBeforeTrim = audio.value as? String ?? ""
        let audioEndPoint = audioEnd.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); audioEndPoint.press(forDuration: 0.1, thenDragTo: audioEndPoint.withOffset(CGVector(dx: -15, dy: 0)))
        expectation(for: NSPredicate { _, _ in (audio.value as? String ?? "") != audioBeforeTrim }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        for (index, value) in [(1, 0.7), (2, 0.35)] {
            requireOwned(); clips.element(boundBy: index).tap()
            let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); adjust.tap()
            let enabled = app.switches["clip.effect.enabled"]; XCTAssertTrue(enabled.waitForExistence(timeout: 15)); enabled.tap()
            app.sliders["clip.effect.brightness"].adjust(toNormalizedSliderPosition: value)
            app.buttons["clip.effect.apply"].tap()
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        }
        if catalog {
            requireOwned(); clips.element(boundBy: 0).tap()
            let adjust = app.buttons["timeline.adjust"]; XCTAssertTrue(adjust.waitForExistence(timeout: 15)); requireOwned(); adjust.tap()
            let looks = app.buttons["Looks"]; XCTAssertTrue(looks.waitForExistence(timeout: 10)); looks.tap()
            let vivid = app.buttons["clip.look.vivid"]; XCTAssertTrue(vivid.waitForExistence(timeout: 15))
            XCTAssertTrue(app.images["clip.look.preview.vivid"].waitForExistence(timeout: 30))
            vivid.tap(); XCTAssertEqual(vivid.value as? String, "Selected")
            requireOwned(); app.buttons["clip.effect.apply"].tap()
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        }
        requireOwned()
        let audioControls = app.buttons["timeline.audioControls"]
        XCTAssertTrue(audioControls.waitForExistence(timeout: 20)); audioControls.tap()
        let secondAudio = app.buttons["Audio 2"]; XCTAssertTrue(secondAudio.waitForExistence(timeout: 10)); secondAudio.tap()
        let volume = app.sliders["audio.mix.volume"], fadeIn = app.sliders["audio.mix.fadeIn"], fadeOut = app.sliders["audio.mix.fadeOut"]
        XCTAssertTrue(volume.waitForExistence(timeout: 15)); volume.adjust(toNormalizedSliderPosition: 0.5)
        XCTAssertTrue(fadeIn.exists); fadeIn.adjust(toNormalizedSliderPosition: 0.25)
        XCTAssertTrue(fadeOut.exists); fadeOut.adjust(toNormalizedSliderPosition: 0.25)
        app.buttons["audio.mix.apply"].tap()
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 40)
        let slider = app.sliders["timeline.playhead"]
        for value in [0.1, 0.35, 0.6, 0.9] { slider.adjust(toNormalizedSliderPosition: value) }
        requireOwned(); clips.element(boundBy: 2).tap()
        let split = app.buttons["Split"]
        slider.adjust(toNormalizedSliderPosition: 0.65)
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: split); waitForExpectations(timeout: 20)
        requireOwned(); split.tap(); expectation(for: NSPredicate(format: "count == 5"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let undo = app.buttons["Undo"], redo = app.buttons["Redo"]
        requireOwned(); undo.tap(); expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        requireOwned(); redo.tap(); expectation(for: NSPredicate(format: "count == 5"), evaluatedWith: clips); waitForExpectations(timeout: 30)
        let splitIDs = clips.allElementsBoundByIndex.map(\.identifier)
        requireOwned(); clips.element(boundBy: 0).tap()
        let duplicatePhoto = app.buttons["timeline.photo.duplicate"]
        XCTAssertTrue(duplicatePhoto.waitForExistence(timeout: 20)); requireOwned(); duplicatePhoto.tap()
        expectation(for: NSPredicate(format: "count == 6"), evaluatedWith: clips); waitForExpectations(timeout: 40)
        let removeClip = app.buttons["Delete"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: removeClip); waitForExpectations(timeout: 30)
        requireOwned(); removeClip.tap()
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == splitIDs }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        requireOwned()
        let overlayMenu = app.buttons["timeline.overlays"]
        func openOverlayMenu() {
            requireOwned()
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: overlayMenu); waitForExpectations(timeout: 40)
            overlayMenu.tap()
        }
        func importOverlay(_ name: String) {
            openOverlayMenu(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: name)
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
            requireOwned()
        }
        slider.adjust(toNormalizedSliderPosition: 0.1)
        importOverlay("viz-r5-overlay-static")
        let staticTrack = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay.")).firstMatch
        XCTAssertTrue(staticTrack.waitForExistence(timeout: 30))
        let staticID = String(staticTrack.identifier.dropFirst("timeline.overlay.".count))
        let ownedStaticTrack = app.descendants(matching: .any)["timeline.overlay.\(staticID)"]
        importOverlay("viz-r5-overlay-animation")
        for label in ["FIRST", "SECOND"] {
            openOverlayMenu(); app.buttons["Add text"].tap()
            let field = app.textFields["overlay.text"]; XCTAssertTrue(field.waitForExistence(timeout: 10))
            field.tap()
            let prior = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: prior.count) + label)
            XCTAssertEqual(field.value as? String, label, "Text entry must match the requested layer")
            let done = app.buttons["overlay.text.done"]; XCTAssertTrue(done.waitForExistence(timeout: 10)); done.tap()
            expectation(for: NSPredicate { _, _ in !app.keyboards.firstMatch.exists }, evaluatedWith: nil); waitForExpectations(timeout: 10)
            if label == "FIRST" {
                let font = app.buttons["overlay.font"]; XCTAssertTrue(font.waitForExistence(timeout: 10)); font.tap(); app.buttons["Serif"].tap()
                let color = app.buttons["overlay.color"]; XCTAssertTrue(color.waitForExistence(timeout: 10)); color.tap(); app.buttons["Yellow"].tap()
                let fade = app.sliders["overlay.fadein"]
                for _ in 0..<5 where !fade.exists { app.swipeUp() }
                XCTAssertTrue(fade.waitForExistence(timeout: 10)); fade.adjust(toNormalizedSliderPosition: 0.4)
            }
            app.buttons["overlay.apply"].tap()
        }
        openOverlayMenu(); XCTAssertTrue(app.buttons["Edit overlay 4"].waitForExistence(timeout: 20))
        app.buttons["Edit overlay 1"].tap()
        let moveForward = app.buttons["Move forward"]
        for _ in 0..<6 where !moveForward.exists { app.swipeUp() }
        XCTAssertTrue(moveForward.waitForExistence(timeout: 10)); moveForward.tap()
        openOverlayMenu(); app.buttons["Edit overlay 2"].tap()
        let duplicate = app.buttons["Duplicate"]
        for _ in 0..<6 where !duplicate.exists { app.swipeUp() }
        XCTAssertTrue(duplicate.waitForExistence(timeout: 10)); duplicate.tap()
        openOverlayMenu(); XCTAssertTrue(app.buttons["Edit overlay 5"].waitForExistence(timeout: 20)); app.buttons["Edit overlay 5"].tap()
        let delete = app.buttons["overlay.delete"]
        for _ in 0..<6 where !delete.isHittable { app.swipeUp() }
        XCTAssertTrue(delete.waitForExistence(timeout: 10)); XCTAssertTrue(delete.isHittable)
        delete.tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let remainingLayers = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay."))
        expectation(for: NSPredicate(format: "count == 4"), evaluatedWith: remainingLayers); waitForExpectations(timeout: 40)
        requireOwned()
        slider.adjust(toNormalizedSliderPosition: 0.1)
        // Select the covered layer via its timeline track. Its controls must
        // become interactive above overlapping controls without changing z-order.
        XCTAssertTrue(ownedStaticTrack.waitForExistence(timeout: 20)); requireOwned(); ownedStaticTrack.tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let selectedMarker = app.staticTexts["timeline.test.selectedOverlay"]
        XCTAssertTrue(selectedMarker.waitForExistence(timeout: 10))
        XCTAssertEqual(selectedMarker.label.uppercased(), staticID.uppercased(), "The timeline selection must target the original imported image")
        let layer = app.descendants(matching: .any)["overlay.canvas.\(staticID)"]
        XCTAssertTrue(layer.waitForExistence(timeout: 40))
        print("VIZ60_FULL_JOURNEY_LAYER frame=\(layer.frame) hittable=\(layer.isHittable) window=\(app.windows.firstMatch.frame) preview=\(app.images["timeline.preview.frame"].frame)")
        let layerCapture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        layerCapture.name = "full-journey-layer-hit-test"; layerCapture.lifetime = .keepAlways; add(layerCapture)
        let moveSurface = app.descendants(matching: .any)["overlay.canvas.move.\(staticID)"]
        XCTAssertTrue(moveSurface.waitForExistence(timeout: 10))
        if requireAccessibleMove { XCTAssertTrue(moveSurface.isHittable, "Selected overlay move surface must accept touch") }
        else { print("VIZ60_JOURNEY_MOVE_HITTABLE \(moveSurface.isHittable)") }
        let oldPosition = layer.value as? String ?? ""; XCTAssertFalse(oldPosition.isEmpty)
        requireOwned(); let layerPoint = moveSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        layerPoint.press(forDuration: 0.1, thenDragTo: layerPoint.withOffset(CGVector(dx: 20, dy: 10)))
        expectation(for: NSPredicate { _, _ in (layer.value as? String ?? "") != oldPosition }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let layerID = staticID
        let resize = app.descendants(matching: .any)["overlay.canvas.resize.\(layerID)"]
        let rotate = app.descendants(matching: .any)["overlay.canvas.rotate.\(layerID)"]
        XCTAssertTrue(resize.waitForExistence(timeout: 10)); XCTAssertTrue(rotate.exists)
        let movedPosition = layer.value as? String ?? ""
        let resizePoint = resize.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); resizePoint.press(forDuration: 0.1, thenDragTo: resizePoint.withOffset(CGVector(dx: 15, dy: 0)))
        expectation(for: NSPredicate { _, _ in (layer.value as? String ?? "") != movedPosition }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let resized = layer.value as? String ?? ""
        let rotatePoint = rotate.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); rotatePoint.press(forDuration: 0.1, thenDragTo: rotatePoint.withOffset(CGVector(dx: 20, dy: 12)))
        expectation(for: NSPredicate { _, _ in (layer.value as? String ?? "") != resized }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let initialTiming = ownedStaticTrack.value as? String ?? ""
        XCTAssertFalse(initialTiming.isEmpty)
        let trackViewport = app.scrollViews["timeline.centeredScroll"]
        print("VIZ60_JOURNEY_TRACK frame=\(ownedStaticTrack.frame) hittable=\(ownedStaticTrack.isHittable) viewport=\(trackViewport.frame) value=\(initialTiming)")
        XCTAssertTrue(ownedStaticTrack.isHittable, "The selected overlay track must remain reachable after canvas edits")
        XCTAssertTrue(trackViewport.frame.contains(CGPoint(x: ownedStaticTrack.frame.midX, y: ownedStaticTrack.frame.midY)), "The overlay drag target must be inside the track viewport")
        let trackCapture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        trackCapture.name = "journey-before-track-drag"; trackCapture.lifetime = .keepAlways; add(trackCapture)
        let trackPoint = ownedStaticTrack.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); trackPoint.press(forDuration: 0.1, thenDragTo: trackPoint.withOffset(CGVector(dx: 25, dy: 0)))
        expectation(for: NSPredicate { _, _ in (ownedStaticTrack.value as? String ?? "") != initialTiming }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let movedTiming = ownedStaticTrack.value as? String ?? ""
        let overlayEnd = app.descendants(matching: .any)["overlay.trim.end.\(staticID)"]
        XCTAssertTrue(overlayEnd.waitForExistence(timeout: 15))
        print("VIZ60_JOURNEY_TRACK_END frame=\(overlayEnd.frame) hittable=\(overlayEnd.isHittable) track=\(ownedStaticTrack.frame) viewport=\(trackViewport.frame) value=\(movedTiming)")
        XCTAssertTrue(overlayEnd.isHittable, "The overlay trim handle must remain reachable after the timing move")
        let endCapture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        endCapture.name = "journey-before-track-trim"; endCapture.lifetime = .keepAlways; add(endCapture)
        let overlayEndPoint = overlayEnd.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); overlayEndPoint.press(forDuration: 0.1, thenDragTo: overlayEndPoint.withOffset(CGVector(dx: -15, dy: 0)))
        expectation(for: NSPredicate { _, _ in (ownedStaticTrack.value as? String ?? "") != movedTiming }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        requireOwned()
        adjustTimelineZoom(app, to: 0.65)
        // Deselect through the production control before parity captures so
        // editing handles are not mistaken for rendered video content.
        let deselect = app.buttons["overlay.canvas.deselect"]
        XCTAssertTrue(deselect.waitForExistence(timeout: 10)); requireOwned(); deselect.tap()
        expectation(for: NSPredicate { _, _ in selectedMarker.label == "none" }, evaluatedWith: nil); waitForExpectations(timeout: 20)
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
        let previewPlay = app.buttons["timeline.preview.play"], previewPause = app.buttons["timeline.preview.pause"]
        let durationPattern = try NSRegularExpression(pattern: "([0-9]+[.,][0-9]+) seconds")
        let durations: [Double] = clips.allElementsBoundByIndex.compactMap { clip in
            let label = clip.label
            let range = NSRange(label.startIndex..., in: label)
            guard let match = durationPattern.firstMatch(in: label, range: range),
                  let numberRange = Range(match.range(at: 1), in: label) else { return nil }
            return Double(label[numberRange].replacingOccurrences(of: ",", with: "."))
        }
        XCTAssertEqual(durations.count, 5, "Every visual segment must expose its duration")
        let total = durations.reduce(0, +)
        XCTAssertGreaterThan(total, 0)
        var boundary = 0.0
        var fractions: [Double] = []
        for duration in durations.dropLast() {
            boundary += duration
            // Durations in these UI labels are rounded to 0.1 s. Samples are
            // nominally 0.3 s on either side; independent saved-time validation
            // must confirm which exact segment each sample actually belongs to.
            fractions += [max(0, boundary - 0.3) / total, min(total, boundary + 0.3) / total]
        }
        print("VIZ60_JOURNEY_HANDOFF_TARGETS \(fractions)")
        for index in 0..<50 {
            requireOwned()
            slider.adjust(toNormalizedSliderPosition: fractions[index % fractions.count])
            let ready = NSPredicate { _, _ in
                guard preview.exists, !app.staticTexts["timeline.preview.pending"].exists,
                      let target = Double(timelineTime.label.replacingOccurrences(of: ",", with: ".").components(separatedBy: " ").first ?? ""),
                      let frame = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                return abs(target-frame) <= 0.1
            }
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            capture.name = "full-journey-handoff-\(index)"; capture.lifetime = .keepAlways; add(capture)
            XCTAssertTrue(previewPlay.waitForExistence(timeout: 10)); requireOwned(); previewPlay.tap()
            XCTAssertTrue(previewPause.waitForExistence(timeout: 10)); requireOwned(); previewPause.tap()
            expectation(for: ready, evaluatedWith: nil); waitForExpectations(timeout: 20)
            XCTAssertFalse(app.staticTexts["timeline.preview.failed"].exists)
        }
        let finalIDs = clips.allElementsBoundByIndex.map(\.identifier), finalAudio = audio.value as? String
        print("VIZ60_FULL_JOURNEY_FINAL_IDS \(finalIDs.joined(separator: ","))")
        print("VIZ60_FULL_JOURNEY_AUDIO \(finalAudio ?? "missing")")
        requireOwned(); export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90))
        app.terminate(); app.launch()
        if catalog {
            let project = app.buttons["projects.open." + expectedProject]
            XCTAssertTrue(project.waitForExistence(timeout: 20)); project.tap()
        } else { XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap() }
        requireOwned()
        openOverlayMenu(); XCTAssertTrue(app.buttons["Edit overlay 4"].waitForExistence(timeout: 30))
        app.navigationBars["Timeline"].tap()
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: audioTracks); waitForExpectations(timeout: 40)
        expectation(for: NSPredicate { _, _ in clips.allElementsBoundByIndex.map(\.identifier) == finalIDs }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        XCTAssertEqual(audio.value as? String, finalAudio)
        if catalog, let editedClipID {
            let edited = app.buttons[editedClipID]
            XCTAssertTrue(edited.waitForExistence(timeout: 20)); requireOwned(); edited.tap()
            XCTAssertTrue(app.buttons["timeline.speed"].waitForExistence(timeout: 10)); requireOwned(); app.buttons["timeline.speed"].tap()
            let speedSlider = app.sliders["clip.speed.value"]
            XCTAssertTrue(speedSlider.waitForExistence(timeout: 10)); XCTAssertEqual(speedSlider.value as? String, savedSpeed)
            app.buttons["Cancel"].tap()
            XCTAssertTrue(app.buttons["timeline.frame"].waitForExistence(timeout: 10)); requireOwned(); app.buttons["timeline.frame"].tap()
            let zoom = app.sliders["clip.frame.zoom"], x = app.sliders["clip.frame.x"]
            XCTAssertTrue(zoom.waitForExistence(timeout: 10)); XCTAssertEqual(zoom.value as? String, savedFrameZoom); XCTAssertEqual(x.value as? String, savedFrameX)
            let rotate = app.buttons["clip.frame.rotate"]; XCTAssertTrue(rotate.waitForExistence(timeout: 10)); XCTAssertEqual(rotate.value as? String, "90 degrees")
            let crop = app.buttons["clip.frame.crop"]; XCTAssertTrue(crop.waitForExistence(timeout: 10)); crop.tap()
            let rectangle = app.descendants(matching: .any)["clip.crop.move"]
            XCTAssertTrue(rectangle.waitForExistence(timeout: 10)); XCTAssertEqual(rectangle.value as? String, savedCrop)
            app.buttons["Cancel crop"].tap()
            app.buttons["Cancel"].tap()
        }
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 90), "Reopened project must export")
    }
}

extension Viz60UITests {
    /// A timeline selection must expose the covered layer's interaction controls
    /// while leaving the compositor's saved stacking order unchanged.
    func testSelectAndMoveCoveredOverlay() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        func requireOwned() {
            XCTAssertTrue(identity.waitForExistence(timeout: 20))
            XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased())
        }
        func importSticker() {
            requireOwned()
            let menu = app.buttons["timeline.overlays"]
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
            menu.tap(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: "viz-r5-overlay-static")
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        }
        importSticker(); importSticker()
        let tracks = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: tracks); waitForExpectations(timeout: 40)
        let order = tracks.allElementsBoundByIndex.map(\.identifier)
        let id = String(order[0].dropFirst("timeline.overlay.".count))
        let layer = app.descendants(matching: .any)["overlay.canvas.\(id)"]
        XCTAssertTrue(layer.waitForExistence(timeout: 20))
        requireOwned(); tracks.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let selectedMarker = app.staticTexts["timeline.test.selectedOverlay"]
        XCTAssertTrue(selectedMarker.waitForExistence(timeout: 10))
        print("VIZ60_SELECTED_OVERLAY expected=\(id) actual=\(selectedMarker.label)")
        XCTAssertEqual(selectedMarker.label.uppercased(), id.uppercased(), "The tapped timeline row must select its own layer")
        let upperID = String(order[1].dropFirst("timeline.overlay.".count))
        let upper = app.descendants(matching: .any)["overlay.canvas.\(upperID)"]
        print("VIZ60_COVERED_DIAGNOSTIC lower=\(layer.frame) lowerHit=\(layer.isHittable) upper=\(upper.exists ? upper.frame : .zero) upperHit=\(upper.exists && upper.isHittable) deselect=\(app.buttons["overlay.canvas.deselect"].exists) hierarchy=\(app.debugDescription)")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "covered-overlay-selection"; capture.lifetime = .keepAlways; add(capture)
        let moveSurface = app.descendants(matching: .any)["overlay.canvas.move.\(id)"]
        XCTAssertTrue(moveSurface.waitForExistence(timeout: 10)); XCTAssertTrue(moveSurface.isHittable, "Selected lower layer must be draggable despite overlap")
        let before = layer.value as? String ?? ""; XCTAssertFalse(before.isEmpty)
        let point = moveSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: 30, dy: 15)))
        expectation(for: NSPredicate { _, _ in (layer.value as? String ?? "") != before }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let after = layer.value as? String
        XCTAssertEqual(tracks.allElementsBoundByIndex.map(\.identifier), order, "Interaction must not reorder rendered layers")
        // The editor intentionally limits its track viewport. Scroll the empty
        // leading margin to reach a layer below the visible rows without
        // dragging or modifying any clip.
        let timeline = app.scrollViews["timeline.centeredScroll"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 10))
        let scrollFrom = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.85))
        requireOwned(); scrollFrom.press(forDuration: 0.1, thenDragTo: timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.25)))
        XCTAssertTrue(tracks.element(boundBy: 1).isHittable, "The additional layer must become reachable after scrolling")
        requireOwned(); tracks.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        XCTAssertEqual(selectedMarker.label.uppercased(), upperID.uppercased(), "Scrolling must preserve the identity of the selected layer")
        let otherMove = app.descendants(matching: .any)["overlay.canvas.move.\(upperID)"]
        XCTAssertTrue(otherMove.waitForExistence(timeout: 10)); XCTAssertTrue(otherMove.isHittable, "Choosing another timeline row must switch the active layer")
        let deselect = app.buttons["overlay.canvas.deselect"]
        XCTAssertTrue(deselect.waitForExistence(timeout: 10)); requireOwned(); deselect.tap()
        expectation(for: NSPredicate { _, _ in !deselect.exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap(); requireOwned()
        XCTAssertTrue(layer.waitForExistence(timeout: 40)); XCTAssertEqual(layer.value as? String, after)
        XCTAssertEqual(tracks.allElementsBoundByIndex.map(\.identifier), order)
    }
}

extension Viz60UITests {
    func testCoveredOverlayActualGesture() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        func requireOwned() {
            XCTAssertTrue(identity.waitForExistence(timeout: 20))
            XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased())
        }
        func importSticker() {
            requireOwned()
            let menu = app.buttons["timeline.overlays"]
            expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: menu); waitForExpectations(timeout: 40)
            menu.tap(); app.buttons["Import image or GIF"].tap()
            let browse = app.buttons["Browse"]; if browse.waitForExistence(timeout: 3) { browse.tap() }
            let phone = app.staticTexts["On My iPhone"]; if phone.waitForExistence(timeout: 3) { phone.tap() }
            let file = pickerCell(app, named: "viz-r5-overlay-static")
            XCTAssertTrue(file.waitForExistence(timeout: 20)); tapPickerThumbnail(file)
        }
        importSticker(); importSticker()
        let tracks = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.overlay."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: tracks); waitForExpectations(timeout: 40)
        let order = tracks.allElementsBoundByIndex.map(\.identifier)
        let id = String(order[0].dropFirst("timeline.overlay.".count))
        let layer = app.descendants(matching: .any)["overlay.canvas.\(id)"]
        XCTAssertTrue(layer.waitForExistence(timeout: 20))
        requireOwned(); tracks.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let selectedMarker = app.staticTexts["timeline.test.selectedOverlay"]
        XCTAssertTrue(selectedMarker.waitForExistence(timeout: 10))
        print("VIZ60_SELECTED_OVERLAY expected=\(id) actual=\(selectedMarker.label)")
        XCTAssertEqual(selectedMarker.label.uppercased(), id.uppercased(), "The tapped timeline row must select its own layer")
        let upperID = String(order[1].dropFirst("timeline.overlay.".count))
        let upper = app.descendants(matching: .any)["overlay.canvas.\(upperID)"]
        print("VIZ60_COVERED_DIAGNOSTIC lower=\(layer.frame) lowerHit=\(layer.isHittable) upper=\(upper.exists ? upper.frame : .zero) upperHit=\(upper.exists && upper.isHittable) deselect=\(app.buttons["overlay.canvas.deselect"].exists) hierarchy=\(app.debugDescription)")
        let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "covered-overlay-selection"; capture.lifetime = .keepAlways; add(capture)
        let moveSurface = app.descendants(matching: .any)["overlay.canvas.move.\(id)"]
        XCTAssertTrue(moveSurface.waitForExistence(timeout: 10))
        print("VIZ60_COVERED_MOVE_SURFACE hittable=\(moveSurface.isHittable) frame=\(moveSurface.frame)")
        let before = layer.value as? String ?? ""; XCTAssertFalse(before.isEmpty)
        let point = moveSurface.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        requireOwned(); point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: 30, dy: 15)))
        expectation(for: NSPredicate { _, _ in (layer.value as? String ?? "") != before }, evaluatedWith: nil); waitForExpectations(timeout: 40)
        let after = layer.value as? String
        XCTAssertEqual(tracks.allElementsBoundByIndex.map(\.identifier), order, "Interaction must not reorder rendered layers")
        let otherCanvas = app.descendants(matching: .any)["overlay.canvas.move.\(upperID)"]
        XCTAssertTrue(otherCanvas.waitForExistence(timeout: 10))
        requireOwned(); otherCanvas.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.1)).tap()
        expectation(for: NSPredicate { _, _ in selectedMarker.label.uppercased() == upperID.uppercased() }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        // The fourth track is below the default three-row viewport. Reveal it
        // through the production scroll interaction before selecting it.
        let timeline = app.scrollViews["timeline.centeredScroll"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 10))
        let scrollFrom = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.85))
        requireOwned(); scrollFrom.press(forDuration: 0.1, thenDragTo: timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.25)))
        XCTAssertTrue(tracks.element(boundBy: 1).isHittable, "The additional layer must be reachable after scrolling")
        requireOwned(); tracks.element(boundBy: 1).tap()
        XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
        expectation(for: NSPredicate { _, _ in !app.buttons["overlay.apply"].exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        let otherMove = app.descendants(matching: .any)["overlay.canvas.move.\(upperID)"]
        XCTAssertTrue(otherMove.waitForExistence(timeout: 10))
        XCTAssertEqual(selectedMarker.label.uppercased(), upperID.uppercased(), "Choosing another timeline row must switch the active layer")
        let deselect = app.buttons["overlay.canvas.deselect"]
        XCTAssertTrue(deselect.waitForExistence(timeout: 10)); requireOwned(); deselect.tap()
        expectation(for: NSPredicate { _, _ in !deselect.exists }, evaluatedWith: nil); waitForExpectations(timeout: 20)
        app.terminate(); app.launch(); XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap(); requireOwned()
        XCTAssertTrue(layer.waitForExistence(timeout: 40)); XCTAssertEqual(layer.value as? String, after)
        XCTAssertEqual(tracks.allElementsBoundByIndex.map(\.identifier), order)
    }
}

extension Viz60UITests {
    /// Allocation-stack diagnostic, not an RSS acceptance measurement. Each
    /// marker describes an observed UI phase; an external sampler must report
    /// whether its snapshot actually preceded the next action.
    func testAllocationPhaseIsolation() throws {
        let app = makeApp()
        app.launchEnvironment["MallocStackLogging"] = "1"
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60MixedTimelineFixture"]
        app.launch()
        let open = app.buttons["Open timeline editor"]
        XCTAssertTrue(open.waitForExistence(timeout: 30))
        print("VIZ60_ALLOCATION_PHASE launch \(Date().timeIntervalSince1970)")
        XCTAssertTrue(open.waitForExistence(timeout: 10)); open.tap()
        let identity = app.staticTexts["timeline.test.projectID"]
        func owned() {
            XCTAssertTrue(identity.waitForExistence(timeout: 20))
            XCTAssertEqual(identity.label.uppercased(), testNamespace.uppercased())
        }
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 60)
        let preview = app.images["timeline.preview.frame"]
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        print("VIZ60_ALLOCATION_PHASE editor_open \(Date().timeIntervalSince1970)"); owned()
        let slider = app.sliders["timeline.playhead"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10)); owned(); slider.adjust(toNormalizedSliderPosition: 0.4)
        expectation(for: NSPredicate { _, _ in !app.staticTexts["timeline.preview.pending"].exists && preview.exists }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        print("VIZ60_ALLOCATION_PHASE seek_one \(Date().timeIntervalSince1970)"); owned()
        slider.adjust(toNormalizedSliderPosition: 0.8)
        expectation(for: NSPredicate { _, _ in !app.staticTexts["timeline.preview.pending"].exists && preview.exists }, evaluatedWith: nil); waitForExpectations(timeout: 30)
        print("VIZ60_ALLOCATION_PHASE seek_two \(Date().timeIntervalSince1970)"); owned()
        let export = app.buttons["Export timeline"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 30)
        owned(); export.tap(); XCTAssertTrue(app.buttons["Share timeline export"].waitForExistence(timeout: 120))
        print("VIZ60_ALLOCATION_PHASE export \(Date().timeIntervalSince1970)"); owned()
        let back = app.navigationBars["Timeline"].buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 15)); back.tap(); XCTAssertTrue(open.waitForExistence(timeout: 20))
        print("VIZ60_ALLOCATION_PHASE closed \(Date().timeIntervalSince1970)")
        XCTAssertTrue(open.waitForExistence(timeout: 10))
    }
}
