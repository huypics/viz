extension Viz60UITests {
    func testRound103PreciseRulerMatrix() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TouchSeekFixture", "-Viz60TimelineTestID", testNamespace]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]; XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let controls = app.buttons["timeline.zoom.open"], time = app.staticTexts["timeline.time"], preview = app.images["timeline.preview.frame"]
        let ruler = app.descendants(matching: .any)["timeline.ruler"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10)); XCTAssertTrue(ruler.waitForExistence(timeout: 10))
        for (index, target) in [0.0, 18.3, 45.75, 78.69, 91.5, 137.25, 164.7, 183.0].enumerated() {
            controls.tap()
            let zoom = app.sliders["timeline.zoom"]; XCTAssertTrue(zoom.waitForExistence(timeout: 10))
            zoom.adjust(toNormalizedSliderPosition: index.isMultiple(of: 2) ? 0 : 1)
            let initial = target == 183 ? target - 0.2 : target + 0.2
            let field = app.textFields["timeline.seek.exact"]; XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap()
            let existing = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + String(format: "%.2f", initial))
            app.buttons["timeline.seek.go"].tap()
            expectation(for: NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - initial) < 0.001 } ?? false
            }, evaluatedWith: nil); waitForExpectations(timeout: 20)
            let point = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let distance: CGFloat = index.isMultiple(of: 2) ? 5 : 20
            point.press(forDuration: 0.15, thenDragTo: point.withOffset(CGVector(dx: target == 183 ? -distance : distance, dy: 0)))
            let settled = NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) <= 1.0 / 30.0 } ?? false
            }
            expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
            expectation(for: NSPredicate { _, _ in
                guard !app.staticTexts["timeline.preview.pending"].exists,
                      let submitted = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                return abs(submitted - target) <= 1.0 / 30.0
            }, evaluatedWith: nil); waitForExpectations(timeout: 30)
            print("VIZ103_RULER target=\(target) zoom=\(index.isMultiple(of: 2) ? 25 : 100) model=\(time.value ?? "nil") submitted=\(preview.value ?? "nil")")
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "ruler-matrix-\(index)"; capture.lifetime = .keepAlways; add(capture)
        }
    }

    func testRound103PreciseRulerShortProject() throws {
        let app = makeApp()
        app.launchArguments = ["-Viz60TimelineFixture", "-Viz60TimelineTestID", testNamespace]
        app.launch()
        let open = app.buttons["Open timeline editor"]; XCTAssertTrue(open.waitForExistence(timeout: 20)); open.tap()
        let owner = app.staticTexts["timeline.test.projectID"]; XCTAssertTrue(owner.waitForExistence(timeout: 20)); XCTAssertEqual(owner.label.uppercased(), testNamespace.uppercased())
        let clips = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "timeline.clip."))
        expectation(for: NSPredicate(format: "count == 2"), evaluatedWith: clips); waitForExpectations(timeout: 45)
        let controls = app.buttons["timeline.zoom.open"], time = app.staticTexts["timeline.time"], preview = app.images["timeline.preview.frame"]
        let ruler = app.descendants(matching: .any)["timeline.ruler"]
        XCTAssertTrue(controls.waitForExistence(timeout: 10)); XCTAssertTrue(ruler.waitForExistence(timeout: 10))
        for (index, target) in [0.0, 0.6, 1.5, 2.58, 3.0, 4.5, 5.4, 6.0].enumerated() {
            controls.tap()
            let zoom = app.sliders["timeline.zoom"]; XCTAssertTrue(zoom.waitForExistence(timeout: 10))
            zoom.adjust(toNormalizedSliderPosition: index.isMultiple(of: 2) ? 0 : 1)
            let initial = target == 6 ? target - 0.2 : target + 0.2
            let field = app.textFields["timeline.seek.exact"]; XCTAssertTrue(field.waitForExistence(timeout: 10)); field.tap()
            let existing = field.value as? String ?? ""
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count) + String(format: "%.2f", initial))
            app.buttons["timeline.seek.go"].tap()
            expectation(for: NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - initial) < 0.001 } ?? false
            }, evaluatedWith: nil); waitForExpectations(timeout: 20)
            let point = ruler.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let distance: CGFloat = index.isMultiple(of: 2) ? 5 : 20
            point.press(forDuration: 0.15, thenDragTo: point.withOffset(CGVector(dx: target == 6 ? -distance : distance, dy: 0)))
            let settled = NSPredicate { _, _ in
                let value = Double((time.value as? String ?? "").replacingOccurrences(of: ",", with: "."))
                return value.map { abs($0 - target) <= 1.0 / 30.0 } ?? false
            }
            expectation(for: settled, evaluatedWith: nil); waitForExpectations(timeout: 20)
            expectation(for: NSPredicate { _, _ in
                guard !app.staticTexts["timeline.preview.pending"].exists,
                      let submitted = Double((preview.value as? String ?? "").replacingOccurrences(of: ",", with: ".")) else { return false }
                return abs(submitted - target) <= 1.0 / 30.0
            }, evaluatedWith: nil); waitForExpectations(timeout: 30)
            print("VIZ103_RULER_SHORT target=\(target) zoom=\(index.isMultiple(of: 2) ? 25 : 100) model=\(time.value ?? "nil") submitted=\(preview.value ?? "nil")")
            let capture = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); capture.name = "ruler-matrix-\(index)"; capture.lifetime = .keepAlways; add(capture)
        }
    }
}
