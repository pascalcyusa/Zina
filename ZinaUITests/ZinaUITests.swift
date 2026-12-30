//
//  ZinaUITests.swift
//  ZinaUITests
//
//  Created by Pascal Cyusa on 12/24/24.
//

import XCTest

/// Real touches on a throwaway sample sky. Nothing here opens saved data.
@MainActor
final class ZinaUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-sampleSky", "YES"]
        app.launch()
        XCTAssertTrue(map.waitForExistence(timeout: 20))
    }

    // MARK: Finding things

    private var map: XCUIElement { app.descendants(matching: .any)["map"].firstMatch }
    private var card: XCUIElement { app.descendants(matching: .any)["card"].firstMatch }

    private func text(_ containing: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", containing)).firstMatch
    }

    private func see(_ element: XCUIElement, _ message: String = "", line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 6), "Missing: \(element) \(message)", line: line)
    }

    private func gone(_ element: XCUIElement, line: UInt = #line) {
        XCTAssertTrue(element.waitForNonExistence(timeout: 6), "Still there: \(element)", line: line)
    }

    /// The same geometry as SkyLayout, before any zoom. Orbit 1 to 4, degrees clockwise from the right.
    private func place(orbit: Double, degrees: Double) -> XCUICoordinate {
        let size = map.frame.size
        let outer = max(80, min(size.width, size.height) / 2 - 38), inner = outer * 0.32
        let r = inner + (outer - inner) / 3 * (orbit - 1), a = degrees * .pi / 180
        return map.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: r * cos(a), dy: r * sin(a)))
    }

    private func tapMaya() { place(orbit: 1, degrees: 250).tap() }

    // MARK: Tests

    func testTappingAStarOpensItsCardAndEmptySkyClosesIt() {
        tapMaya()
        see(card)
        see(card.staticTexts["Maya Lindqvist"])
        map.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.96)).tap()
        gone(card)
    }

    func testLogCanBeUndone() {
        tapMaya()
        see(card.staticTexts["In touch, last contact 2d ago"])
        card.buttons["Log"].tap()
        see(app.staticTexts["Logged with Maya"])
        app.buttons["Undo"].tap()
        gone(app.staticTexts["Logged with Maya"])
        tapMaya()
        see(card.staticTexts["In touch, last contact 2d ago"])
    }

    func testLogStaysWithoutUndo() {
        tapMaya()
        card.buttons["Log"].tap()
        gone(card)
        tapMaya()
        see(card.staticTexts["In touch, last contact today"])
    }

    func testMovingToAnotherOrbitByTap() {
        tapMaya()
        see(card.staticTexts["Inner orbit"])
        card.buttons["Move"].tap()
        see(text("Drag or tap to place Maya"))
        place(orbit: 4, degrees: 170).tap()
        see(text("Maya to Outer"))
        app.buttons["Place"].tap()
        gone(app.buttons["Place"])
        see(card.staticTexts["Outer orbit"])
        XCTAssertTrue(card.staticTexts["Maya Lindqvist"].exists)
        // Her star is really there: touching it closes her card, touching it again opens it.
        place(orbit: 4, degrees: 170).tap()
        gone(card)
        place(orbit: 4, degrees: 170).tap()
        see(card.staticTexts["Maya Lindqvist"])
    }

    func testMovingToAnotherOrbitByDrag() {
        tapMaya()
        card.buttons["Move"].tap()
        see(text("Drag or tap to place Maya"))
        place(orbit: 1, degrees: 250).press(forDuration: 0.1, thenDragTo: place(orbit: 3, degrees: 170))
        see(text("Maya to Circle"))
        app.buttons["Place"].tap()
        gone(app.buttons["Place"])
        see(card.staticTexts["Circle orbit"])
        XCTAssertTrue(card.staticTexts["Maya Lindqvist"].exists)
    }

    func testQuickLogReachesTheTimeline() {
        let field = app.textFields["Quick log"]
        field.tap()
        field.typeText("Coffee with Maya")
        see(app.buttons["Maya Lindqvist"], "name chip")
        field.typeText("\n")
        see(app.staticTexts["Logged with Maya"])
        tapMaya()
        see(card.staticTexts["In touch, last contact today"])
        card.buttons["Profile"].tap()
        let entry = app.staticTexts["Coffee with Maya"]
        see(app.staticTexts["Remember"])
        for _ in 0..<4 where !entry.exists { app.swipeUp() }
        see(entry)
    }

    func testPinchThenRecenter() {
        XCTAssertFalse(app.buttons["Recenter"].exists)
        map.pinch(withScale: 2, velocity: 2)
        see(app.buttons["Recenter"])
        app.buttons["Recenter"].tap()
        gone(app.buttons["Recenter"])
        tapMaya()
        see(card.staticTexts["Maya Lindqvist"])
    }

    func testDraggingPansTheSky() {
        let start = map.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.9))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 90, dy: -60)))
        see(app.buttons["Recenter"])
        XCTAssertFalse(card.exists)
    }

    func testProximityToggle() {
        let toggle = app.buttons["Proximity"]
        toggle.tap()
        see(app.staticTexts["Drifting"])
        XCTAssertTrue(toggle.isSelected)
        toggle.tap()
        gone(app.staticTexts["Drifting"])
        XCTAssertFalse(toggle.isSelected)
    }

    func testColourFilterAndClear() {
        app.buttons["Sky menu"].tap()
        see(app.buttons["Coral"])
        app.buttons["Coral"].tap()
        app.buttons["Done"].tap()
        let clear = app.buttons["4 of 15 shown. Clear"]
        see(clear)
        clear.tap()
        gone(clear)
    }

    func testAddingSomeoneByHand() {
        app.buttons["Add"].tap()
        see(app.buttons["New person"])
        app.buttons["New person"].tap()
        let name = app.textFields["Name"]
        see(name)
        XCTAssertFalse(app.buttons["Save"].isEnabled)
        name.tap()
        name.typeText("Zed Testperson")
        app.buttons["Save"].tap()
        gone(name)
        see(text("16"), "people count")
        app.buttons["People"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Zed Testperson'")).firstMatch
        for _ in 0..<5 where !row.exists { app.swipeUp() }
        see(row)
    }

    func testSearchFindsAStarAndNarrowsTheList() {
        let field = app.textFields["Search"]
        field.tap()
        field.typeText("Theo\n")
        see(card.staticTexts["Theo Marsh"])
        app.buttons["People"].tap()
        see(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Theo Marsh'")).firstMatch)
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Maya Lindqvist'")).firstMatch.exists)
        app.buttons["Clear search"].tap()
        see(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Maya Lindqvist'")).firstMatch)
    }
}

/// Launch time, next to one of Apple's own apps so a slow simulator can be told from a slow app.
@MainActor
final class LaunchTimeTests: XCTestCase {
    func testZinaLaunch() {
        measure(metrics: [XCTApplicationLaunchMetric()]) { XCUIApplication().launch() }
    }

    func testContactsLaunchForComparison() {
        let contacts = XCUIApplication(bundleIdentifier: "com.apple.MobileAddressBook")
        measure(metrics: [XCTApplicationLaunchMetric()]) { contacts.launch() }
    }
}
