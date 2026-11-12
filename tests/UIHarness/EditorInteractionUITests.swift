import XCTest
import UIKit

final class EditorInteractionUITests: XCTestCase {
    private func fixture(start: Double, seek: Double, screen: String = "layers", imageFirst: Bool = false, patterned: Bool = false, evidence: Bool = false, concept: String? = nil, stress: String? = nil, noAudio: Bool = false, volumeZero: Bool = false) throws -> (XCUIApplication, String) {
        let app = XCUIApplication(bundleIdentifier: "studio.viz.videoeditor")
        app.launchArguments = ["-VizGestureTrace", "-VizUIFixtureCreate"] + (imageFirst ? ["-VizFixtureImage"] : []) + (patterned ? ["-VizFixturePattern"] : []) + (evidence ? ["-VizTrimEvidence", "-VizTrimTrace"] : []) + (concept.map { ["-Viz43Concept", $0] } ?? []) + (stress.map { ["-VizStressPreset", $0] } ?? []) + (noAudio ? ["-VizStressNoAudio"] : []) + (volumeZero ? ["-VizStressVolumeZero"] : []) + ["-VizFixtureStart", "\(start)", "-VizUISeek", "\(seek)", "-VizUIScreen", screen]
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
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND NOT identifier CONTAINS %@", "timeline.layer.", ".trim.")).firstMatch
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

    func testLayerAccessibilityGeometry() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        print("VIZ434_AX before timeline=\(timeline.frame) layer=\(layer.frame)")
        XCTAssertEqual(layer.frame.width, 120, accuracy: 2, "Accessibility frame should describe the two-second segment")
        XCTAssertEqual(layer.frame.midX, timeline.frame.midX, accuracy: 3)
        layer.tap()
        print("VIZ434_AX selected layer=\(layer.frame)")
        XCTAssertEqual(layer.frame.width, 120, accuracy: 2)
        XCTAssertTrue(layer.isHittable)
        let identifier = layer.identifier
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: identifier + ".trim.start").firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: identifier + ".trim.end").firstMatch.exists)
    }

    func testLayerAccessibilityOffscreen() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        let strip = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -28))
        for _ in 0..<3 {
            strip.press(forDuration: 0.05, thenDragTo: strip.withOffset(CGVector(dx: -100, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.05)
        }
        print("VIZ435_OFFSCREEN timeline=\(timeline.frame) layer=\(layer.frame)")
        XCTAssertFalse(layer.frame.intersects(timeline.frame), "Offscreen layer geometry must not cover the viewport")
        XCTAssertFalse(layer.isHittable)
    }

    func testLayerAccessibilityPartiallyClipped() throws {
        let (app, _) = try fixture(start: 1.4, seek: 0)
        let (timeline, layer) = controls(app)
        print("VIZ436_PARTIAL viewport=\(timeline.frame) segment=\(layer.frame)")
        XCTAssertTrue(layer.frame.intersects(timeline.frame))
        XCTAssertGreaterThan(layer.frame.maxX, timeline.frame.maxX)
        XCTAssertTrue(layer.isHittable)
        XCTAssertEqual(layer.frame.width, 120, accuracy: 2)
    }

    func testShortSoundAccessibilityGeometry() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        let layers = app.scrollViews["timeline.layers.scroll"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 20)); XCTAssertTrue(layers.waitForExistence(timeout: 10))
        layers.swipeUp()
        let sound = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Pop")).firstMatch
        XCTAssertTrue(sound.waitForExistence(timeout: 10))
        print("VIZ436_SOUND viewport=\(timeline.frame) segment=\(sound.frame) value=\(sound.value ?? "unavailable")")
        XCTAssertEqual(sound.frame.width, 20, accuracy: 2)
        XCTAssertTrue(sound.frame.intersects(timeline.frame))
        XCTAssertTrue(sound.isHittable)
        XCTAssertEqual(times(sound).count, 2)
    }

    private func verifyStress(_ preset: String, expected: String, noAudio: Bool = false, playing: Bool = false, volumeZero: Bool = false) throws {
        let (app, _) = try fixture(start: 1, seek: 1, stress: preset, noAudio: noAudio, volumeZero: volumeZero)
        if playing { app.buttons["editor.playback"].tap() }
        let summary = app.staticTexts["fixture.summary"]
        XCTAssertTrue(summary.waitForExistence(timeout: 40))
        XCTAssertEqual(summary.label, expected)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        let offset = app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch
        let metrics = app.descendants(matching: .any).matching(identifier: "timeline.debug.metrics").firstMatch
        let seekDetail = app.descendants(matching: .any).matching(identifier: "timeline.debug.seekdetail").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 30)); XCTAssertTrue(offset.waitForExistence(timeout: 10))
        XCTAssertTrue(metrics.waitForExistence(timeout: 10))
        XCTAssertTrue(seekDetail.waitForExistence(timeout: 10))
        let countersBefore = metrics.value as? String ?? "unavailable"
        let detailBefore = seekDetail.value as? String ?? "unavailable"
        let initialMidX = timeline.frame.midX
        let filmstrip = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -28))
        func readOffset() -> Double { Double(offset.value as? String ?? "") ?? .nan }
        var observations: [[Double]] = []
        for _ in 0..<10 {
            let before = readOffset()
            filmstrip.press(forDuration: 0.05, thenDragTo: filmstrip.withOffset(CGVector(dx: -100, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.05)
            let later = readOffset()
            filmstrip.press(forDuration: 0.05, thenDragTo: filmstrip.withOffset(CGVector(dx: 100, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.05)
            let earlier = readOffset()
            observations.append([before, later, earlier])
            XCTAssertEqual(timeline.frame.midX, initialMidX, accuracy: 0.5)
            XCTAssertTrue(before.isFinite && later.isFinite && earlier.isFinite)
            XCTAssertGreaterThan(later, before + 10, "Forward flick should move the timeline")
            XCTAssertLessThan(earlier, later - 10, "Reverse flick should move the timeline back")
        }
        var farthest = readOffset()
        for _ in 0..<10 {
            filmstrip.press(forDuration: 0.05, thenDragTo: filmstrip.withOffset(CGVector(dx: -100, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.05)
            farthest = max(farthest, readOffset())
        }
        let duration = Double(expected.split(separator: ",").last ?? "0") ?? 0
        XCTAssertGreaterThan(farthest, min(duration * 60 * 0.3, 4000), "Repeated flicks should travel across clip boundaries")
        for _ in 0..<25 {
            if farthest >= duration * 60 - 1 { break }
            filmstrip.press(forDuration: 0.05, thenDragTo: filmstrip.withOffset(CGVector(dx: -100, dy: 0)), withVelocity: .fast, thenHoldForDuration: 0.05)
            farthest = max(farthest, readOffset())
        }
        XCTAssertLessThanOrEqual(farthest, duration * 60 + 1, "The playhead must not scroll past the project end")
        XCTAssertEqual(farthest, duration * 60, accuracy: 1, "Flicks should reach the project end")
        if preset == "A" {
            XCTAssertTrue(app.buttons["Add video or photo"].isHittable, "Add-media remains accessible at the project end")
        }
        print("VIZ433_STRESS \(preset) summary=\(summary.label) countersBefore=\(countersBefore) countersAfter=\(metrics.value ?? "unavailable") farthest=\(farthest) offsets=\(observations)")
        print("VIZ434_SEEKDETAIL \(preset) before=\(detailBefore) after=\(seekDetail.value ?? "unavailable")")
        let stale = app.descendants(matching: .any).matching(identifier: "timeline.debug.staleseeks").firstMatch
        print("VIZ436_STALE_SEEKS \(preset) value=\(stale.value ?? "unavailable")")
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = "Viz433 stress \(preset)"; attachment.lifetime = .keepAlways; add(attachment)
    }
    func testStressProjectA() throws { try verifyStress("A", expected: "3,5,15") }
    func testStressProjectB() throws { try verifyStress("B", expected: "12,10,60") }
    func testStressProjectC() throws { try verifyStress("C", expected: "30,20,180") }
    func testStressProjectCNoAudio() throws { try verifyStress("C", expected: "30,20,180", noAudio: true) }
    func testStressProjectCZeroVolume() throws { try verifyStress("C", expected: "30,20,180", volumeZero: true) }
    func testStressProjectCPlaying() throws { try verifyStress("C", expected: "30,20,180", playing: true) }

    func testSelectedLayerRepeatedMovement() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        let center = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        center.tap()
        let original = times(layer)
        XCTAssertEqual(original.count, 2)
        for iteration in 0..<10 {
            let before = times(layer)
            center.press(forDuration: 0.6, thenDragTo: center.withOffset(CGVector(dx: 30, dy: 0)))
            let forward = times(layer)
            XCTAssertEqual(forward.count, 2)
            if before.count == 2, forward.count == 2 {
                XCTAssertGreaterThan(forward[0], before[0] + 0.2, "Forward drag \(iteration)")
                XCTAssertEqual(forward[1] - forward[0], before[1] - before[0], accuracy: 0.01)
            }
            center.withOffset(CGVector(dx: 30, dy: 0)).press(forDuration: 0.6, thenDragTo: center)
            let back = times(layer)
            XCTAssertEqual(back.count, 2)
            if before.count == 2, back.count == 2 { XCTAssertEqual(back[0], before[0], accuracy: 0.15, "Reverse drag \(iteration)") }
        }
    }

    func testScreenshotRepeatObservation() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        _ = controls(app)
        for index in 0..<10 {
            let attachment = XCTAttachment(screenshot: app.screenshot())
            attachment.name = "Viz433 screenshot \(index)"; attachment.lifetime = .keepAlways; add(attachment)
            let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            screen.name = "Viz433 screen \(index)"; screen.lifetime = .keepAlways; add(screen)
        }
    }

    func testRepeatedAdjacentReorder() throws {
        continueAfterFailure = false
        let (app, id) = try fixture(start: 1, seek: 5, imageFirst: true)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let clips = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        func orderedIDs() -> [String] {
            var result: [String] = []
            for element in clips.allElementsBoundByIndex.sorted(by: { $0.frame.minX < $1.frame.minX }) where !result.contains(element.identifier) { result.append(element.identifier) }
            return result
        }
        for iteration in 0..<10 {
            let before = orderedIDs()
            XCTAssertEqual(before.count, 3)
            let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: -65, dy: -25))
            source.press(forDuration: 1, thenDragTo: source.withOffset(CGVector(dx: 130, dy: 0)))
            let after = orderedIDs()
            print("VIZ433_REORDER iteration=\(iteration) before=\(before) after=\(after)")
            if before.count == 3 { XCTAssertEqual(after, [before[1], before[0], before[2]]) }
        }
        let finalOrder = orderedIDs()
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "layers", "-VizUISeek", "5"]; app.launch()
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        XCTAssertEqual(orderedIDs(), finalOrder)
    }

    func testSelectedClipDeleteAndUndo() throws {
        let (app, _) = try fixture(start: 1, seek: 5, imageFirst: true)
        let clips = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 20))
        let before = Set(clips.allElementsBoundByIndex.map(\.identifier))
        XCTAssertEqual(before.count, 3)
        clips.firstMatch.tap()
        let dock = app.scrollViews["editor.toolDock"]
        for _ in 0..<4 { dock.swipeLeft() }
        let delete = app.buttons["Delete clip"]
        XCTAssertTrue(delete.waitForExistence(timeout: 10))
        XCTAssertTrue(delete.isHittable)
        delete.tap()
        XCTAssertEqual(Set(clips.allElementsBoundByIndex.map(\.identifier)).count, 2)
        app.buttons["Undo"].tap()
        XCTAssertEqual(Set(clips.allElementsBoundByIndex.map(\.identifier)), before)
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
        let frame = timeline.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let start = origin.withOffset(CGVector(dx: frame.midX + 80, dy: frame.minY + 20))
        let edge = origin.withOffset(CGVector(dx: frame.maxX - 4, dy: frame.minY + 20))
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
        print("VIZ434_LAYER_VIEWPORT before=\(layers.frame)")
        layers.swipeUp()
        let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Pop")).firstMatch
        XCTAssertTrue(layer.waitForExistence(timeout: 10))
        let before = times(layer)
        print("VIZ434_SOUND_FRAME timeline=\(timeline.frame) layer=\(layer.frame) offset=\(app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch.value ?? "unavailable")")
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
        let offset = app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch
        XCTAssertTrue(offset.waitForExistence(timeout: 10))
        let beforeOffset = Double(offset.value as? String ?? "")
        XCTAssertNotNil(beforeOffset)
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        let destination = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 4, dy: 20))
        source.press(forDuration: 0.6, thenDragTo: destination, withVelocity: .slow, thenHoldForDuration: 1.7)
        let actual = times(layer)
        let afterOffset = Double(offset.value as? String ?? "")
        print("VIZ_THIRTEEN_TO_ONE \(actual) offsets=\(String(describing: beforeOffset)),\(String(describing: afterOffset))")
        XCTAssertEqual(actual.count, 2)
        XCTAssertNotNil(afterOffset)
        if actual.count == 2, let beforeOffset, let afterOffset {
            XCTAssertLessThan(afterOffset, beforeOffset - 60, "Holding at the left edge should scroll by more than one second")
            let fingerDelta = 4 - timeline.frame.width / 2
            let expected = max(0, min(13, 13 + (Double(fingerDelta) + afterOffset - beforeOffset) / 60))
            XCTAssertEqual(actual[0], expected, accuracy: 0.12, "Layer must preserve its grab offset after scrolling")
            XCTAssertEqual(actual[1] - actual[0], 2, accuracy: 0.01)
        }
    }

    func testUnselectedTextLayerLongPress() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let (timeline, layer) = controls(app)
        let before = times(layer)
        let start = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 30, dy: 20))
        start.press(forDuration: 0.6, thenDragTo: start.withOffset(CGVector(dx: 48, dy: 0)))
        let after = times(layer)
        XCTAssertEqual(after.count, 2)
        if before.count == 2, after.count == 2 {
            XCTAssertGreaterThan(after[0] - before[0], 0.5)
            XCTAssertLessThan(after[0] - before[0], 1.0)
            XCTAssertEqual(after[1] - after[0], before[1] - before[0], accuracy: 0.01)
        }
    }

    func testClipReorderGesture() throws {
        let (app, id) = try fixture(start: 1, seek: 5, imageFirst: true)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let clips = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertGreaterThanOrEqual(clips.count, 2)
        func orderedIDs() -> [String] {
            clips.allElementsBoundByIndex.sorted { $0.frame.minX < $1.frame.minX }.map(\.identifier)
        }
        let before = orderedIDs()
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: -65, dy: -25))
        let target = source.withOffset(CGVector(dx: 130, dy: 0))
        source.press(forDuration: 1, thenDragTo: target)
        let after = orderedIDs()
        print("VIZ432_REORDER before=\(before) after=\(after)")
        XCTAssertNotEqual(before, after, "A long press and drop on another clip should change clip order")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Viz432 reordered clips"; attachment.lifetime = .keepAlways; add(attachment)
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "layers", "-VizUISeek", "5"]; app.launch()
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        XCTAssertEqual(orderedIDs(), after, "Reopened project should preserve clip order")
        app.terminate(); app.launchArguments = ["-VizUIOrderExportCheck", id]; app.launch()
        let report = app.staticTexts["fixture.status"]
        XCTAssertTrue(report.waitForExistence(timeout: 120))
        print("VIZ432_ORDER_EXPORT \(report.label)")
        XCTAssertTrue(report.label.hasPrefix("PASS"), report.label)
    }

    func testClipSelfDropDoesNotChangeOrder() throws {
        let (app, _) = try fixture(start: 1, seek: 5, imageFirst: true)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let clips = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        func orderedIDs() -> [String] { clips.allElementsBoundByIndex.sorted { $0.frame.minX < $1.frame.minX }.map(\.identifier) }
        let before = orderedIDs()
        let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: -110, dy: -25))
        print("VIZ_FINAL_SELF_DROP clip=\(before.first ?? "unknown")")
        source.press(forDuration: 1, thenDragTo: source.withOffset(CGVector(dx: 35, dy: 0)))
        XCTAssertEqual(orderedIDs(), before, "Dropping within the same clip must not reorder the project")
    }

    func testScrubAndReverse() throws {
        let (app, _) = try fixture(start: 1, seek: 7)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        let offset = app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        XCTAssertTrue(offset.waitForExistence(timeout: 10))
        func readOffset() -> Double { Double(offset.value as? String ?? "") ?? .nan }
        let center = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -28))
        let before = readOffset()
        center.press(forDuration: 0.05, thenDragTo: center.withOffset(CGVector(dx: -80, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        let forward = readOffset()
        center.press(forDuration: 0.05, thenDragTo: center.withOffset(CGVector(dx: 80, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        let backward = readOffset()
        print("VIZ432_SCRUB offsets=\(before),\(forward),\(backward)")
        XCTAssertGreaterThan(forward, before + 20)
        XCTAssertLessThan(backward, forward - 20)
    }

    func testLayersControlDoesNotObstructTimeline() throws {
        let (app, _) = try fixture(start: 1, seek: 1)
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        let toggle = app.buttons["timeline.layers.toggle"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertFalse(toggle.frame.intersects(timeline.frame), "Layers control must not cover the timeline's drag area")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Viz432 unobstructed timeline"; attachment.lifetime = .keepAlways; add(attachment)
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

    func testTrimPreviewDoesNotJumpTimelineOnRelease() throws {
        let (app, _) = try fixture(start: 1, seek: 0)
        let (_, layer) = controls(app)
        let offset = app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch
        XCTAssertTrue(offset.waitForExistence(timeout: 10))
        guard let initial = Double(offset.value as? String ?? "") else { XCTFail("Missing initial timeline offset"); return }
        layer.tap()
        let start = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.start").firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        let point = start.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        point.press(forDuration: 0.1, thenDragTo: point.withOffset(CGVector(dx: 30, dy: 0)))
        guard let after = Double(offset.value as? String ?? "") else { XCTFail("Missing final timeline offset"); return }
        let result = times(layer)
        print("VIZ_TRIM_PREVIEW_OFFSET initial=\(initial) after=\(after) timing=\(result)")
        XCTAssertEqual(after, initial, accuracy: 3, "Preview seeking should not move the timeline on release")
        XCTAssertGreaterThan(result.first ?? 0, 1.2)
    }

    func testTrimLayerLeftEdgeAutoScroll() throws {
        let (app, _) = try fixture(start: 13, seek: 14)
        let (timeline, layer) = controls(app)
        layer.tap()
        let handle = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.start").firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let from = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 1.5)
        let result = times(layer)
        print("VIZ_TRIM_LEFT_RESULT \(result)")
        XCTAssertEqual(result.count, 2)
        if result.count == 2 {
            XCTAssertLessThan(result[0], 12.0)
            XCTAssertEqual(result[1], 15, accuracy: 0.05)
        }
    }

    func testTrimLayerMinimumDuration() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (_, layer) = controls(app)
        layer.tap()
        let handle = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.end").firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let from = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: -130, dy: 0)))
        let result = times(layer)
        print("VIZ_TRIM_MINIMUM_RESULT \(result)")
        XCTAssertEqual(result.count, 2)
        if result.count == 2 {
            XCTAssertEqual(result[0], 1, accuracy: 0.05)
            XCTAssertEqual(result[1] - result[0], 0.05, accuracy: 0.02)
        }
    }

    func testTrimLayerRightEdgeAutoScroll() throws {
        let (app, _) = try fixture(start: 1, seek: 2)
        let (timeline, layer) = controls(app)
        layer.tap()
        let handle = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.end").firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let from = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let to = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0)).withOffset(CGVector(dx: 0, dy: 20))
        from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 1.5)
        let result = times(layer)
        print("VIZ_TRIM_EDGE_RESULT \(result)")
        XCTAssertEqual(result.count, 2)
        if result.count == 2 {
            XCTAssertEqual(result[0], 1, accuracy: 0.05)
            XCTAssertGreaterThan(result[1], 4.0, "A sustained edge drag should extend the layer and scroll the timeline")
        }
    }

    func testTextTrimUndoRedoReopen() throws {
        let (app, id) = try fixture(start: 1, seek: 2)
        let (_, layer) = controls(app)
        layer.tap()
        let handle = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.end").firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let a = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        a.press(forDuration: 0.1, thenDragTo: a.withOffset(CGVector(dx: -20, dy: 0)))
        let changed = times(layer)
        XCTAssertEqual(changed.count, 2)
        guard changed.count == 2 else { return }
        XCTAssertLessThan(changed[1], 2.9)
        app.buttons["Undo"].tap()
        XCTAssertEqual(times(layer).last ?? 0, 3, accuracy: 0.05)
        app.buttons["Redo"].tap()
        XCTAssertEqual(times(layer).last ?? 0, changed[1], accuracy: 0.05)
        let identifier = layer.identifier
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "layers", "-VizUISeek", "2"]; app.launch()
        let reopened = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(reopened.waitForExistence(timeout: 20))
        XCTAssertEqual(times(reopened).last ?? 0, changed[1], accuracy: 0.05)
    }

    func testTextTrimResumesPlayback() throws {
        let (app, _) = try fixture(start: 1, seek: 1.5)
        let (timeline, layer) = controls(app)
        layer.tap()
        let playback = app.buttons["editor.playback"]
        playback.tap()
        XCTAssertEqual(playback.label, "Pause")
        let handle = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.end").firstMatch
        XCTAssertTrue(handle.waitForExistence(timeout: 10))
        let a = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        a.press(forDuration: 0.1, thenDragTo: a.withOffset(CGVector(dx: -15, dy: 0)))
        print("VIZ_TRIM_PLAYBACK label=\(playback.label) timing=\(times(layer)) timeline=\(timeline.frame)")
        XCTAssertEqual(playback.label, "Pause", "Playback should resume after the trim interaction")
        XCTAssertLessThan(times(layer).last ?? 99, 2.9)
    }

    func testTrimEvidenceRecording() throws {
        let (app, _) = try fixture(start: 1, seek: 2.5, patterned: true, evidence: true)
        let (timeline, layer) = controls(app)
        let body = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -25))
        body.tap()
        let clips = app.images.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 10))
        guard let first = clips.allElementsBoundByIndex.sorted(by: { $0.frame.minX < $1.frame.minX }).first else { XCTFail("No clip"); return }
        let clipID = first.identifier
        func bounds() -> CGRect { app.images.matching(identifier: clipID).allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) } }
        let before = bounds().width
        let screen = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        let geometryID = clipID.replacingOccurrences(of: "timeline.clip.", with: "timeline.debug.clip.")
        let geometry = app.descendants(matching: .any).matching(identifier: geometryID).firstMatch
        XCTAssertTrue(geometry.waitForExistence(timeout: 10))
        func edge() -> Double? { (geometry.value as? String)?.split(separator: ",").first.flatMap { Double($0) } }
        guard let actualInitialEdge = edge() else { XCTFail("Missing clip geometry"); return }
        let initialEdge = bounds().minX
        let handle = screen.withOffset(CGVector(dx: initialEdge + 7, dy: timeline.frame.maxY - 25))
        handle.press(forDuration: 0.2, thenDragTo: handle.withOffset(CGVector(dx: 80, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertLessThan(bounds().width, before - 20)
        guard let actualFinalEdge = edge() else { XCTFail("Missing final clip geometry"); return }
        print("VIZ_TRIM_RELEASE_EDGE before=\(actualInitialEdge) after=\(actualFinalEdge)")
        XCTAssertEqual(actualFinalEdge, actualInitialEdge + 80, accuracy: 3, "Start edge should remain at its release position")
        layer.tap()
        let end = app.descendants(matching: .any).matching(identifier: layer.identifier + ".trim.end").firstMatch
        XCTAssertTrue(end.waitForExistence(timeout: 10))
        let drag = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        drag.press(forDuration: 0.2, thenDragTo: drag.withOffset(CGVector(dx: -35, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertLessThan(times(layer).last ?? 99, 2.9)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "Trim evidence"; shot.lifetime = .keepAlways; add(shot)
    }

    func testClipTrimBothEdges() throws {
        let (app, _) = try fixture(start: 1, seek: 2.5)
        let (timeline, _) = controls(app)
        let body = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 0, dy: -25))
        body.tap()
        let clips = app.images.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        XCTAssertTrue(clips.firstMatch.waitForExistence(timeout: 10))
        guard let firstClip = clips.allElementsBoundByIndex.sorted(by: { $0.frame.minX < $1.frame.minX }).first else {
            XCTFail("No visible clip thumbnails"); return
        }
        let clipID = firstClip.identifier
        func bounds() -> CGRect {
            app.images.matching(identifier: clipID).allElementsBoundByIndex.map(\.frame).reduce(CGRect.null) { $0.union($1) }
        }
        let before = bounds().width
        let screen = app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        func at(_ x: CGFloat) -> XCUICoordinate { screen.withOffset(CGVector(dx: x, dy: timeline.frame.maxY - 25)) }
        let first = at(bounds().minX + 7)
        first.press(forDuration: 0.1, thenDragTo: first.withOffset(CGVector(dx: 20, dy: 0)))
        let afterStart = bounds().width
        let scrub = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 1)).withOffset(CGVector(dx: 0, dy: -25))
        scrub.press(forDuration: 0.1, thenDragTo: scrub.withOffset(CGVector(dx: -140, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        let frame = bounds()
        XCTAssertTrue(timeline.frame.contains(CGPoint(x: frame.maxX - 7, y: timeline.frame.maxY - 25)), "End handle should be onscreen before the drag")
        let last = at(frame.maxX - 7)
        last.press(forDuration: 0.1, thenDragTo: last.withOffset(CGVector(dx: -20, dy: 0)))
        let afterEnd = bounds().width
        print("VIZ_CLIP_TRIM_WIDTHS \(before),\(afterStart),\(afterEnd)")
        XCTAssertLessThan(afterStart, before - 5)
        XCTAssertLessThan(afterEnd, afterStart - 5)
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = "Trimmed clip"; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testCropDraftAndPinch() throws {
        let (app, id) = try fixture(start: 1, seek: 1, screen: "crop")
        let square = app.buttons["crop.ratio.square"]
        XCTAssertTrue(square.waitForExistence(timeout: 25))
        square.tap()
        XCTAssertEqual(square.value as? String, "Selected")
        let slider = app.sliders["crop.rotation"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 0.625)
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 20))
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = "Crop preview"; attachment.lifetime = .keepAlways; add(attachment)
        preview.pinch(withScale: 1.5, velocity: 1)
        print("VIZ_CROP_PINCH \(preview.value ?? "none")")
        let pinchValue = preview.value as? String ?? ""
        let zoom = pinchValue.split(separator: " ").dropFirst().first.flatMap { Double($0) } ?? 0
        XCTAssertGreaterThan(zoom, 1.1)
        app.buttons["Cancel"].tap()
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "crop"]; app.launch()
        let original = app.buttons["crop.ratio.original"]
        XCTAssertTrue(original.waitForExistence(timeout: 20)); XCTAssertEqual(original.value as? String, "Selected")
        let again = app.buttons["crop.ratio.square"]; again.tap()
        let secondPreview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(secondPreview.waitForExistence(timeout: 20))
        secondPreview.pinch(withScale: 1.5, velocity: 1)
        app.sliders["crop.rotation"].adjust(toNormalizedSliderPosition: 0.625)
        app.buttons["Apply"].tap()
        app.buttons["Undo"].tap()
        app.buttons["Redo"].tap()
        app.terminate(); app.launch()
        let persisted = app.buttons["crop.ratio.square"]
        XCTAssertTrue(persisted.waitForExistence(timeout: 20)); XCTAssertEqual(persisted.value as? String, "Selected")
        let restoredPreview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(restoredPreview.waitForExistence(timeout: 20))
        let restored = (restoredPreview.value as? String ?? "").split(separator: " ")
        let restoredZoom = restored.count > 1 ? Double(restored[1]) ?? 0 : 0
        let restoredAngle = restored.count > 7 ? Double(restored[7]) ?? 0 : 0
        print("VIZ_CROP_REOPEN zoom=\(restoredZoom) angle=\(restoredAngle)")
        XCTAssertGreaterThan(restoredZoom, 1.1); XCTAssertGreaterThan(abs(restoredAngle), 30)
    }

    func testCropRatiosAndReset() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "crop")
        for ratio in ["landscape", "portrait", "square", "twoThree", "threeTwo", "custom"] {
            let button = app.buttons["crop.ratio.\(ratio)"]
            XCTAssertTrue(button.waitForExistence(timeout: 20)); button.tap()
            XCTAssertEqual(button.value as? String, "Selected")
        }
        app.buttons["crop.reset"].tap()
        XCTAssertEqual(app.buttons["crop.ratio.original"].value as? String, "Selected")
    }

    func testImageCropApplyReopen() throws {
        let (app, id) = try fixture(start: 1, seek: 1, screen: "crop", imageFirst: true)
        let square = app.buttons["crop.ratio.square"]
        XCTAssertTrue(square.waitForExistence(timeout: 25)); square.tap()
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 20))
        app.buttons["Apply"].tap()
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "crop"]; app.launch()
        let restored = app.buttons["crop.ratio.square"]
        XCTAssertTrue(restored.waitForExistence(timeout: 20)); XCTAssertEqual(restored.value as? String, "Selected")
    }

    func testCropLivePlaybackAndSeek() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "crop")
        let play = app.buttons["crop.playback"]
        XCTAssertTrue(play.waitForExistence(timeout: 30))
        let ready = NSPredicate(format: "isEnabled == true")
        expectation(for: ready, evaluatedWith: play)
        waitForExpectations(timeout: 30)
        let seek = app.sliders["crop.seek"]
        XCTAssertTrue(seek.waitForExistence(timeout: 10))
        seek.adjust(toNormalizedSliderPosition: 0)
        play.tap()
        XCTAssertEqual(play.label, "Pause")
        let first = XCTAttachment(screenshot: app.screenshot()); first.name = "Crop live early"; first.lifetime = .keepAlways; add(first)
        sleep(3)
        let second = XCTAttachment(screenshot: app.screenshot()); second.name = "Crop live later"; second.lifetime = .keepAlways; add(second)
        XCTAssertEqual(play.label, "Pause")
        play.tap()
        XCTAssertEqual(play.label, "Play")
        seek.adjust(toNormalizedSliderPosition: 0.7)
        app.buttons["Cancel"].tap()
    }

    private func pixelBrightness(_ app: XCUIApplication, at point: CGPoint) -> Int {
        let screenshot = app.screenshot().image
        guard let cg = screenshot.cgImage else { return -1 }
        let scaleX = CGFloat(cg.width) / app.frame.width, scaleY = CGFloat(cg.height) / app.frame.height
        let x = Int(point.x * scaleX), y = Int(point.y * scaleY)
        guard let cut = cg.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return -1 }
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return -1 }
        context.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return Int(max(pixel[0], pixel[1], pixel[2]))
    }

    func testCropDraftChangesDisplayedPixels() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "crop")
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let point = CGPoint(x: preview.frame.minX + preview.frame.width * 0.12, y: preview.frame.minY + preview.frame.height * 0.12)
        let original = app.buttons["crop.ratio.original"], square = app.buttons["crop.ratio.square"]
        let before = pixelBrightness(app, at: point)
        square.tap(); sleep(2)
        let paused = pixelBrightness(app, at: point)
        print("VIZ_CROP_PAUSED_PIXELS before=\(before) square=\(paused)")
        XCTAssertGreaterThan(before, 100); XCTAssertLessThan(paused, 80)
        original.tap(); sleep(1)
        let playback = app.buttons["crop.playback"]
        XCTAssertTrue(playback.waitForExistence(timeout: 20))
        let ready = NSPredicate(format: "isEnabled == true"); expectation(for: ready, evaluatedWith: playback); waitForExpectations(timeout: 30)
        app.sliders["crop.seek"].adjust(toNormalizedSliderPosition: 0)
        playback.tap(); XCTAssertEqual(playback.label, "Pause")
        let playingBefore = pixelBrightness(app, at: point)
        square.tap(); sleep(1)
        let playingSquare = pixelBrightness(app, at: point)
        print("VIZ_CROP_PLAY_PIXELS before=\(playingBefore) square=\(playingSquare)")
        XCTAssertGreaterThan(playingBefore, 100); XCTAssertLessThan(playingSquare, 80)
        app.buttons["Cancel"].tap()
    }

    private func pixelGreenDominance(_ app: XCUIApplication, at point: CGPoint) -> Int {
        let image = app.screenshot().image.cgImage!
        let x = Int(point.x * CGFloat(image.width) / app.frame.width), y = Int(point.y * CGFloat(image.height) / app.frame.height)
        guard let cut = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return 0 }
        var p = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        context.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1)); return Int(p[1]) - max(Int(p[0]), Int(p[2]))
    }

    func testCropRotationVisibleDuringPlaybackAndPause() throws {
        let (app, _) = try fixture(start: 1, seek: 0.5, screen: "crop", patterned: true)
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let point = CGPoint(x: preview.frame.minX + preview.frame.width * 0.2, y: preview.frame.minY + preview.frame.height * 0.2)
        let slider = app.sliders["crop.rotation"]
        let before = pixelGreenDominance(app, at: point)
        slider.adjust(toNormalizedSliderPosition: 1); sleep(2)
        let rotated = pixelGreenDominance(app, at: point)
        print("VIZ_CROP_PAUSED_ROTATION greenBefore=\(before) greenAfter=\(rotated)")
        XCTAssertGreaterThan(before, 100); XCTAssertLessThan(rotated, 30)
        app.buttons["crop.reset"].tap(); sleep(1)
        let play = app.buttons["crop.playback"]
        XCTAssertTrue(play.waitForExistence(timeout: 20))
        let ready = NSPredicate(format: "isEnabled == true"); expectation(for: ready, evaluatedWith: play); waitForExpectations(timeout: 30)
        app.sliders["crop.seek"].adjust(toNormalizedSliderPosition: 0)
        play.tap(); XCTAssertEqual(play.label, "Pause")
        let playingBefore = pixelGreenDominance(app, at: point)
        slider.adjust(toNormalizedSliderPosition: 1); sleep(1)
        let playingAfter = pixelGreenDominance(app, at: point)
        print("VIZ_CROP_PLAY_ROTATION greenBefore=\(playingBefore) greenAfter=\(playingAfter)")
        XCTAssertGreaterThan(playingBefore, 100); XCTAssertLessThan(playingAfter, 30)
        app.buttons["Cancel"].tap()
    }

    private func pixelYellowDominance(_ app: XCUIApplication, at point: CGPoint) -> Int {
        let image = app.screenshot().image.cgImage!
        let x = Int(point.x * CGFloat(image.width) / app.frame.width), y = Int(point.y * CGFloat(image.height) / app.frame.height)
        guard let cut = image.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)) else { return 0 }
        var p = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return 0 }
        context.draw(cut, in: CGRect(x: 0, y: 0, width: 1, height: 1)); return min(Int(p[0]), Int(p[1])) - Int(p[2])
    }

    func testCropPinchChangesDisplayedPixels() throws {
        let (app, _) = try fixture(start: 1, seek: 0.5, screen: "crop", patterned: true)
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let point = CGPoint(x: preview.frame.minX + preview.frame.width * 0.57, y: preview.frame.minY + preview.frame.height * 0.93)
        let before = pixelYellowDominance(app, at: point)
        preview.pinch(withScale: 2, velocity: 1); sleep(2)
        let after = pixelYellowDominance(app, at: point)
        print("VIZ_CROP_PINCH_PIXELS yellowBefore=\(before) yellowAfter=\(after)")
        XCTAssertGreaterThan(before, 100); XCTAssertLessThan(after, 50)
        app.buttons["Cancel"].tap()
    }

    func testCropPausedUpdateObservation() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "crop")
        let preview = app.descendants(matching: .any).matching(identifier: "crop.preview").firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 30))
        let point = CGPoint(x: preview.frame.minX + preview.frame.width * 0.12, y: preview.frame.minY + preview.frame.height * 0.12)
        var observations: [Double] = []
        for index in 0..<6 {
            let square = index % 2 == 0
            app.buttons[square ? "crop.ratio.square" : "crop.ratio.original"].tap()
            let start = Date()
            var matched = false
            for _ in 0..<20 {
                let value = pixelBrightness(app, at: point)
                if square ? value < 80 : value > 100 { matched = true; break }
                usleep(100_000)
            }
            observations.append(Date().timeIntervalSince(start) * 1000)
            XCTAssertTrue(matched, "Expected crop pixels were not observed")
        }
        print("VIZ_CROP_OBSERVED_AFTER_TAP_MS \(observations)")
        app.buttons["Cancel"].tap()
    }

    func testViz43ConceptInteractions() throws {
        for concept in ["A", "B", "C"] {
            let (app, _) = try fixture(start: 1, seek: 1, screen: "editor", concept: concept)
            let playback = app.buttons["editor.playback"]
            XCTAssertTrue(playback.waitForExistence(timeout: 25))
            let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
            XCTAssertTrue(timeline.waitForExistence(timeout: 20))
            let screenshot = XCTAttachment(screenshot: app.screenshot())
            screenshot.name = "Viz43 concept \(concept)"; screenshot.lifetime = .keepAlways; add(screenshot)
            print("VIZ43_GEOMETRY \(concept) screen=\(app.frame) timeline=\(timeline.frame) playback=\(playback.frame)")
            playback.tap(); XCTAssertEqual(playback.label, "Pause")
            playback.tap(); XCTAssertEqual(playback.label, "Play")
            let layers = app.buttons["timeline.layers.toggle"]
            XCTAssertTrue(layers.waitForExistence(timeout: 10))
            if concept != "B" { layers.tap() }
            let layer = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND NOT identifier CONTAINS %@", "timeline.layer.", ".trim.")).firstMatch
            XCTAssertTrue(layer.waitForExistence(timeout: 10))
            let expanded = XCTAttachment(screenshot: app.screenshot())
            expanded.name = "Viz43 expanded \(concept)"; expanded.lifetime = .keepAlways; add(expanded)
            app.buttons["Export"].tap()
            XCTAssertTrue(app.buttons["Export video"].waitForExistence(timeout: 15))
            app.buttons["Done"].tap()
            app.terminate()
        }
    }

    func testViz43SwitchingPreservesPlayhead() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "editor", concept: "A")
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let original = timeline.value as? String
        let switcher = app.buttons["editor.concept"]
        XCTAssertTrue(switcher.waitForExistence(timeout: 10))
        switcher.tap(); app.buttons["Timeline First"].tap()
        XCTAssertGreaterThan(timeline.frame.height, 100)
        XCTAssertEqual(timeline.value as? String, original)
        switcher.tap(); app.buttons["Focus Mode"].tap()
        XCTAssertLessThan(timeline.frame.height, 100)
        XCTAssertEqual(timeline.value as? String, original)
    }

    func testViz43ClipToolsAcrossConcepts() throws {
        for concept in ["A", "B", "C"] {
            let (app, _) = try fixture(start: 1, seek: 1, screen: "editor", concept: concept)
            let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
            XCTAssertTrue(timeline.waitForExistence(timeout: 20))
            let center = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 15, dy: -29))
            center.tap()
            let dock = app.descendants(matching: .any).matching(identifier: "editor.toolDock").firstMatch
            XCTAssertTrue(dock.waitForExistence(timeout: 10))
            let split = app.buttons["Split"]
            XCTAssertTrue(split.waitForExistence(timeout: 10))
            if !dock.frame.contains(split.frame) { dock.swipeRight() }
            XCTAssertTrue(split.isEnabled); split.tap()
            let filters = app.buttons["Filters"]
            XCTAssertTrue(filters.waitForExistence(timeout: 10)); filters.tap()
            XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10)); app.buttons["Cancel"].tap()
            dock.swipeLeft()
            let crop = app.buttons["Crop"]
            XCTAssertTrue(crop.waitForExistence(timeout: 10)); crop.tap()
            let apply = app.buttons["Apply"]
            XCTAssertTrue(apply.waitForExistence(timeout: 20))
            let ready = NSPredicate(format: "isEnabled == true"); expectation(for: ready, evaluatedWith: apply); waitForExpectations(timeout: 30)
            apply.tap()
            app.terminate()
        }
    }

    func testViz43LayerDragAcrossConcepts() throws {
        for concept in ["A", "B", "C"] {
            let (app, _) = try fixture(start: 1, seek: 0, screen: "layers", concept: concept)
            let (timeline, layer) = controls(app)
            let before = times(layer)
            let source = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: timeline.frame.width / 2 + 80, dy: 20))
            source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: 45, dy: 0)))
            let after = times(layer)
            print("VIZ43_LAYER_DRAG \(concept) before=\(before) after=\(after)")
            XCTAssertEqual(before.count, 2); XCTAssertEqual(after.count, 2)
            if before.count == 2 && after.count == 2 { XCTAssertGreaterThan(after[0], before[0] + 0.3); XCTAssertEqual(after[1] - after[0], 2, accuracy: 0.01) }
            app.terminate()
        }
    }

    func testViz43ScrubAcrossConcepts() throws {
        for concept in ["A", "B", "C"] {
            let (app, _) = try fixture(start: 1, seek: 0, screen: "editor", concept: concept)
            let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
            XCTAssertTrue(timeline.waitForExistence(timeout: 20))
            let before = timeline.value as? String ?? ""
            let point = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 1)).withOffset(CGVector(dx: 0, dy: -29))
            point.press(forDuration: 0.05, thenDragTo: point.withOffset(CGVector(dx: -100, dy: 0)))
            sleep(1)
            let after = timeline.value as? String ?? ""
            print("VIZ43_SCRUB \(concept) before=\(before) after=\(after)")
            XCTAssertNotEqual(before, after)
            app.terminate()
        }
    }

    func testViz431AudioFocus() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "layers")
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20))
        let audio = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Ambient")).firstMatch
        XCTAssertTrue(audio.waitForExistence(timeout: 10)); audio.tap()
        let sound = app.buttons["Sound"]
        XCTAssertTrue(sound.waitForExistence(timeout: 10)); sound.tap()
        XCTAssertTrue(app.buttons["Music and Sound"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["Volume"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "Viz431 audio focus"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["Cancel"].tap()
    }

    func testViz431ContinuousJourney() throws {
        let (app, id) = try fixture(start: 1, seek: 1, screen: "editor")
        func capture(_ name: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a) }
        let timeline = app.descendants(matching: .any).matching(identifier: "timeline.scroll").firstMatch
        XCTAssertTrue(timeline.waitForExistence(timeout: 20)); capture("Viz431 editor")
        let playback = app.buttons["editor.playback"]
        playback.tap(); XCTAssertEqual(playback.label, "Pause"); playback.tap(); XCTAssertEqual(playback.label, "Play")
        let swipe = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 1)).withOffset(CGVector(dx: 0, dy: -29))
        swipe.press(forDuration: 0.05, thenDragTo: swipe.withOffset(CGVector(dx: -30, dy: 0)))
        let clip = timeline.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1)).withOffset(CGVector(dx: 15, dy: -29))
        clip.tap(); capture("Viz431 selected clip")
        let dock = app.descendants(matching: .any).matching(identifier: "editor.toolDock").firstMatch
        let split = app.buttons["Split"]; XCTAssertTrue(split.waitForExistence(timeout: 10))
        if !dock.frame.contains(split.frame) { dock.swipeRight() }
        XCTAssertTrue(split.isEnabled); split.tap()
        let filters = app.buttons["Filters"]; XCTAssertTrue(filters.waitForExistence(timeout: 10)); filters.tap()
        let look = app.buttons["Saigon Chrome"]; XCTAssertTrue(look.waitForExistence(timeout: 15)); look.tap(); capture("Viz431 filters")
        app.buttons["Apply"].tap()
        dock.swipeLeft(); let crop = app.buttons["Crop"]; XCTAssertTrue(crop.waitForExistence(timeout: 10)); crop.tap()
        let ratio = app.buttons["crop.ratio.square"]; XCTAssertTrue(ratio.waitForExistence(timeout: 20)); ratio.tap(); capture("Viz431 crop")
        let applyCrop = app.buttons["Apply"]; let ready = NSPredicate(format: "isEnabled == true"); expectation(for: ready, evaluatedWith: applyCrop); waitForExpectations(timeout: 30); applyCrop.tap()
        dock.swipeRight(); dock.swipeRight(); let text = app.buttons["Text"]; XCTAssertTrue(text.waitForExistence(timeout: 10)); text.tap()
        let addText = app.buttons["Add another"]; XCTAssertTrue(addText.waitForExistence(timeout: 15)); addText.tap(); capture("Viz431 text")
        app.buttons["Apply"].tap()
        let sound = app.buttons["Sound"]; XCTAssertTrue(sound.waitForExistence(timeout: 10)); sound.tap()
        let addAudio = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Add", "Ambient")).firstMatch
        if !addAudio.isHittable { app.swipeUp() }
        XCTAssertTrue(addAudio.waitForExistence(timeout: 15)); addAudio.tap(); capture("Viz431 sound")
        let applyAudio = app.buttons["Apply"]; expectation(for: ready, evaluatedWith: applyAudio); waitForExpectations(timeout: 30); applyAudio.tap()
        let layers = app.buttons["timeline.layers.toggle"]; XCTAssertTrue(layers.waitForExistence(timeout: 10)); layers.tap(); capture("Viz431 expanded")
        let first = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "timeline.layer.", "Your text")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10)); let identifier = first.identifier; let before = times(first)
        first.tap()
        print("VIZ433_JOURNEY_DRAG layerFrame=\(first.frame) timelineFrame=\(timeline.frame) before=\(before)")
        capture("Viz433 journey selected layer")
        let offsetElement = app.descendants(matching: .any).matching(identifier: "timeline.debug.offset").firstMatch
        let offset = Double(offsetElement.value as? String ?? "") ?? .nan
        XCTAssertTrue(offset.isFinite); XCTAssertEqual(before.count, 2)
        guard offset.isFinite, before.count == 2 else { return }
        let left = timeline.frame.midX + CGFloat(before[0] * 60 - offset)
        let right = timeline.frame.midX + CGFloat(before[1] * 60 - offset)
        let visibleLeft = max(timeline.frame.minX, left)
        let visibleRight = min(timeline.frame.maxX, right)
        XCTAssertGreaterThan(visibleRight - visibleLeft, 24, "The selected segment must have a visible drag target")
        let source = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: (visibleLeft + visibleRight) / 2, dy: first.frame.midY))
        source.press(forDuration: 0.6, thenDragTo: source.withOffset(CGVector(dx: -45, dy: 0)))
        let after = times(first); XCTAssertEqual(after.count, 2)
        if before.count == 2 && after.count == 2 { XCTAssertLessThan(after[0], before[0] - 0.3) }
        let moved = first.value as? String
        app.buttons["Undo"].tap(); app.buttons["Redo"].tap()
        app.terminate(); app.launchArguments = ["-VizUIProject", id, "-VizUIScreen", "layers"]; app.launch()
        let restored = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        XCTAssertTrue(restored.waitForExistence(timeout: 20)); XCTAssertEqual(restored.value as? String, moved)
        app.buttons["Export"].tap(); XCTAssertTrue(app.buttons["Export video"].waitForExistence(timeout: 15)); capture("Viz431 export")
    }

    func testViz431LayerExpansionObservation() throws {
        let (app, _) = try fixture(start: 1, seek: 1, screen: "editor")
        let control = app.buttons["timeline.layers.toggle"]
        XCTAssertTrue(control.waitForExistence(timeout: 20))
        var values: [Double] = []
        for _ in 0..<6 {
            let start = Date(); control.tap(); values.append(Date().timeIntervalSince(start) * 1000)
        }
        print("VIZ431_XCT_LAYER_TAP_MS \(values)")
    }

}
