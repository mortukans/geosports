import XCTest

/// App Store screenshots: run on the largest iPhone (store-shots workflow input). Saved as store_NN_*.png.
/// `-nearFlags` plants believable near misses; `-demoTable` fills the table without a server.
final class StoreShotsUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func launch(_ extra: [String] = [], seed: String = "demo") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-now", "2026-12-24T10:00", "-seed", seed, "-gsOnboarded", "YES",
                               "-nearFlags", "YES", "-demoTable", "YES"] + extra
        app.launch()
        return app
    }
    private func settle(_ s: Double) { Thread.sleep(forTimeInterval: s) }

    func testStoreShots() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["STORE_SHOTS"] == "1", "store screenshots run only from the store-shots workflow input")
        let app = launch()
        XCTAssertTrue(app.buttons["today.kickoff"].waitForExistence(timeout: 20))
        settle(2.0)
        Shot.save(app, "store_05_today")
        app.buttons["today.kickoff"].tap()
        XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 10))
        settle(1.6)
        Shot.save(app, "store_01_clue")
        for i in 0..<5 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
            XCTAssertTrue(app.buttons["round.lockIn"].waitForExistence(timeout: 6))
            settle(1.0)
            if i == 0 { Shot.save(app, "store_02_planted") }
            app.buttons["round.lockIn"].tap()
            XCTAssertTrue(app.buttons["round.next"].waitForExistence(timeout: 8))
            settle(3.4)
            if i == 0 { Shot.save(app, "store_03_reveal") }
            if i == 1 {
                app.buttons["round.readStory"].tap()
                XCTAssertTrue(app.buttons["story.next"].waitForExistence(timeout: 6))
                settle(1.2)
                Shot.save(app, "store_04_story")
                app.buttons["story.next"].tap()
            } else {
                app.buttons["round.next"].tap()
            }
            settle(1.8)
        }
        XCTAssertTrue(app.buttons["fulltime.share"].waitForExistence(timeout: 8))
        settle(3.5)
        Shot.save(app, "store_06_full_time")
        app.terminate()

        let table = launch(["-tab", "table"], seed: "done")
        settle(3.0)
        Shot.save(table, "store_07_table")
        table.terminate()

        let special = launch(["-open", "special"])
        XCTAssertTrue(special.buttons["special.play"].waitForExistence(timeout: 20))
        settle(2.5)
        Shot.save(special, "store_08_special")
    }
}
