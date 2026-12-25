import XCTest

/// The whole way of the daily reminder: turned on in Settings, allowed in the system question, app closed, and then it has to
/// show up on the Home Screen. The Mac script runs this on phones set to the Gregorian, Buddhist and Japanese calendar.
final class ReminderArrivesUITests: XCTestCase {
    func testTheReminderArrives() {
        continueAfterFailure = false
        var c: DateComponents
        repeat {                                                    // the reminder must still fall on today
            c = Calendar(identifier: .gregorian).dateComponents([.hour, .minute], from: Date().addingTimeInterval(300))
            if c.hour == 0 && c.minute! < 6 { Thread.sleep(forTimeInterval: 30) }
        } while c.hour == 0 && c.minute! < 6
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-tab", "me", "-seed", "demo", "-gsOnboarded", "YES", "-remindAt", String(format: "%02d:%02d", c.hour!, c.minute!)]
        app.launch()
        let gear = app.buttons["me.settings"]
        XCTAssertTrue(gear.waitForExistence(timeout: 60)); gear.tap()
        let toggle = app.switches.firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 2)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        for _ in 0..<3 where !alert.exists && toggle.value as? String != "1" {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            _ = alert.waitForExistence(timeout: 45)
        }
        if alert.exists { alert.buttons.element(boundBy: alert.buttons.count - 1).tap() }       // Allow, in any language
        for _ in 0..<20 where app.switches.firstMatch.value as? String != "1" { Thread.sleep(forTimeInterval: 0.5) }
        Shot.save(app, "16_reminder_on")
        XCTAssertEqual(app.switches.firstMatch.value as? String, "1", "the reminder is on")
        // the phone needs a moment to register the permission; the app plans again every time it comes and goes
        for _ in 0..<2 {
            Thread.sleep(forTimeInterval: 10)
            XCUIDevice.shared.press(.home)
            Thread.sleep(forTimeInterval: 5)
            app.activate()
        }
        Thread.sleep(forTimeInterval: 3)
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Matchday'")).firstMatch
        let came = banner.waitForExistence(timeout: 330)
        Shot.save(springboard, "16_reminder_on_the_home_screen")
        XCTAssertTrue(came, "the reminder never came")
        print("REMINDER-CALENDAR arrived", Calendar.current.identifier, Date(), banner.label)
    }
}
