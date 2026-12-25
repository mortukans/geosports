import XCTest

/// Saves a real simulator screenshot (attachment + file in SCREENSHOT_DIR on CI).
enum Shot {
    static func save(_ app: XCUIApplication, _ name: String) {
        let png = app.screenshot().pngRepresentation
        let attachment = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        attachment.name = name
        attachment.lifetime = .keepAlways
        XCTContext.runActivity(named: "shot \(name)") { $0.add(attachment) }
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return }
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }
}

/// Walks every screen and saves a screenshot of each, named by the board number in the design package
/// (handoff/package/GeoSports/design) so the designer can match them one to one.
/// Launch arguments are documented in app/GeoSports/Core/LaunchConfig.swift.
final class ScreensUITests: XCTestCase {

    override func setUp() { continueAfterFailure = true }

    private func launch(_ extra: [String] = [], seed: String = "demo", onboarded: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest"] + extra + ["-now", "2026-12-24T10:00", "-seed", seed, "-gsOnboarded", onboarded ? "YES" : "NO"]   // first value wins
        app.launch()
        return app
    }
    private func settle(_ seconds: Double = 1.0) { Thread.sleep(forTimeInterval: seconds) }
    private func tap(_ el: XCUIElement, _ timeout: TimeInterval = 10, file: StaticString = #filePath, line: UInt = #line) {
        if el.waitForExistence(timeout: timeout) { el.tap() } else { XCTFail("missing \(el)", file: file, line: line) }
    }
    private func tapMap(_ app: XCUIApplication, _ x: CGFloat, _ y: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
    }

    // MARK: 01 — onboarding and sign in

    func test01_Onboarding() {
        let app = launch(seed: "fresh", onboarded: false)
        XCTAssertTrue(app.buttons["onb.getStarted"].waitForExistence(timeout: 20))
        settle(2.6)
        Shot.save(app, "01_onboarding_kickoff")
        app.buttons["onb.getStarted"].tap()
        settle(2.4)
        Shot.save(app, "01a_onboarding_read_the_clue")
        tap(app.buttons["onb.primary"]); settle(4.6)
        Shot.save(app, "01b_onboarding_plant_your_flag")
        tap(app.buttons["onb.primary"]); settle(2.6)
        Shot.save(app, "01c_onboarding_get_the_story")
        tap(app.buttons["onb.primary"]); settle(1.6)
        Shot.save(app, "01d_onboarding_your_sports")
        tap(app.buttons["onb.primary"]); settle(2.4)
        Shot.save(app, "01e_sign_in")
        tap(app.buttons["login.guest"])
        XCTAssertTrue(app.buttons["today.kickoff"].waitForExistence(timeout: 10), "a guest lands on Today")
        settle(1.5)
        Shot.save(app, "02_today_first_day")
    }

    // MARK: 02–08 — the daily game, played through: Next on some clues, Read the story on others

    func test02_PlayAMatchday() {
        let app = launch()
        XCTAssertTrue(app.buttons["today.kickoff"].waitForExistence(timeout: 20))
        settle(1.8)
        Shot.save(app, "02_today")
        app.swipeUp(); settle(1.0)
        Shot.save(app, "02_today_scrolled")
        app.swipeDown(); settle(0.8)

        app.buttons["today.kickoff"].tap()
        XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 10))
        settle(1.5)
        Shot.save(app, "03a_clue_aiming")

        let spots: [(CGFloat, CGFloat)] = [(0.30, 0.63), (0.55, 0.55), (0.52, 0.60), (0.22, 0.56), (0.70, 0.52)]   // inside the whole-world band
        for (i, spot) in spots.enumerated() {
            tapMap(app, spot.0, spot.1)
            XCTAssertTrue(app.buttons["round.lockIn"].waitForExistence(timeout: 6), "clue \(i + 1): LOCK IT IN appears after planting")
            settle(1.0)
            if i == 0 { Shot.save(app, "04_flag_planted") }
            app.buttons["round.lockIn"].tap()
            XCTAssertTrue(app.buttons["round.next"].waitForExistence(timeout: 8), "clue \(i + 1): the reveal sheet with Next")
            XCTAssertTrue(app.buttons["round.readStory"].exists, "clue \(i + 1): Read the story beside Next")
            settle(3.2)
            if i == 0 { Shot.save(app, "05_reveal_next_and_story") }
            if i == 4 { Shot.save(app, "05_reveal_last_clue") }
            if i % 2 == 0 {
                // the fast path: straight on, no story; a double tap must still move only one clue
                app.buttons["round.next"].doubleTap()
            } else {
                app.buttons["round.readStory"].tap()
                XCTAssertTrue(app.buttons["story.next"].waitForExistence(timeout: 6))
                settle(1.0)
                if i == 1 { Shot.save(app, "06_story") }
                app.buttons["story.next"].tap()
            }
            settle(1.8)
            if i == 0 {
                Shot.save(app, "03a_clue2_after_next")
                XCTAssertTrue(app.staticTexts["2/5"].exists, "one tap on Next = one clue on")
            }
        }
        XCTAssertTrue(app.buttons["fulltime.share"].waitForExistence(timeout: 8), "Full time after five clues")
        settle(1.0)
        Shot.save(app, "07_full_time_motion_mid")
        settle(2.0)
        Shot.save(app, "07_full_time")
        app.buttons["fulltime.share"].tap()
        settle(3.0)
        Shot.save(app, "08_share_sheet_native")
    }

    func test02c_ShareCard() {
        let app = launch(["-open", "sharecard"])
        settle(3.0)
        Shot.save(app, "08_share_card_image")
    }

    // MARK: 02b — Specials

    func test03_Specials() {
        let app = launch(["-open", "special"])
        XCTAssertTrue(app.buttons["special.play"].waitForExistence(timeout: 20))
        settle(2.0)
        Shot.save(app, "02b_special_detail")
        app.buttons["special.play"].tap()
        XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 10))
        settle(1.5)
        Shot.save(app, "02b_special_round")
        app.terminate()

        let list = launch()
        tap(list.buttons["specials.seeAll"], 20)
        settle(1.2)
        Shot.save(list, "02c_specials_all")
    }

    /// The Christmas row sits above the free Specials in season, and its bundles open and play.
    func test03b_ChristmasSpecials() {
        let app = launch()
        let first = app.buttons["special.christmas-day-classics"]
        XCTAssertTrue(first.waitForExistence(timeout: 20))
        let regular = app.buttons["specials.seeAll"]
        XCTAssertTrue(regular.exists)
        XCTAssertLessThan(first.frame.minY, regular.frame.minY, "Christmas row is above the free Specials")
        app.swipeUp(velocity: .slow); settle(1.5)
        Shot.save(app, "02d_christmas_row")
        let rowY = first.frame.midY
        for id in ["christmas-day-classics", "boxing-day-blockbusters", "christmas-on-the-map"] {
            let card = app.buttons["special.\(id)"]
            // cards further along are outside the screen: drag the row (asking such a card if it is hittable fails the test)
            for _ in 0..<3 where !(card.exists && card.frame.minX >= 0 && card.frame.midX < app.frame.maxX - 20) {
                let y = rowY / app.frame.height
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: y))
                    .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: y)))
                settle(1.0)
            }
            tap(card)
            XCTAssertTrue(app.buttons["special.play"].waitForExistence(timeout: 10), id)
            settle(2.0)
            Shot.save(app, "02d_\(id)")
            if id == "christmas-on-the-map" { break }
            app.buttons["Close"].firstMatch.tap(); settle(1.0)
        }
        app.buttons["special.play"].tap()
        XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 10))
        settle(1.5)
        Shot.save(app, "02d_christmas_round")
        app.terminate()

        let after = launch(["-now", "2027-01-07T10:00"])
        XCTAssertTrue(after.buttons["specials.seeAll"].waitForExistence(timeout: 20))
        XCTAssertFalse(after.staticTexts["Christmas Specials"].exists, "the row is gone after 6 January")
    }

    /// The pop-ups on the front page: Christmas opens a Special, the update offer can be put off.
    func test03c_PopUps() {
        let app = launch(["-promo", "christmas"])
        XCTAssertTrue(app.buttons["promo.cta"].waitForExistence(timeout: 20))
        settle(1.5)
        Shot.save(app, "02e_popup_christmas")
        app.buttons["promo.cta"].tap()
        XCTAssertTrue(app.buttons["special.play"].waitForExistence(timeout: 10), "Play now opens a Christmas Special")
        app.terminate()

        let update = launch(["-promo", "update"])
        XCTAssertTrue(update.buttons["promo.later"].waitForExistence(timeout: 20))
        settle(1.5)
        Shot.save(update, "02e_popup_update")
        update.buttons["promo.later"].tap()
        settle(1.0)
        XCTAssertFalse(update.buttons["promo.later"].exists)
        XCTAssertTrue(update.buttons["today.kickoff"].isHittable)
    }

    // MARK: 09–14 — around the game

    func test04_Tabs() {
        let app = launch(seed: "done")
        tap(app.buttons["tab.table"], 20); settle(1.0)
        Shot.save(app, "09_table_friends")
        tap(app.buttons["table.scope.1"]); settle(0.8)
        Shot.save(app, "10_table_world")
        tap(app.buttons["table.howScoring"]); settle(1.0)
        Shot.save(app, "09b_how_scoring_works")
        tap(app.buttons["scoring.close"]); settle(1.0)

        tap(app.buttons["tab.archive"]); settle(1.0)
        Shot.save(app, "11_archive")
        app.swipeUp(); settle(0.8)
        Shot.save(app, "11_archive_extra_time")
        app.swipeDown(); settle(0.6)
        tap(app.buttons["archive.random"]); settle(1.5)
        Shot.save(app, "12_season_ticket")
        tap(app.buttons["paywall.close"]); settle(1.0)

        tap(app.buttons["tab.me"]); settle(1.2)
        Shot.save(app, "13_me")
        app.swipeUp(); settle(0.8)
        Shot.save(app, "13_me_scrolled")
        app.swipeDown(); settle(0.6)
        tap(app.buttons["me.settings"]); settle(1.0)
        Shot.save(app, "14_settings")
        app.swipeUp(); settle(0.8)
        Shot.save(app, "14_settings_scrolled")
    }

    func test05_FullTimeOfAFinishedDay() {
        let app = launch(seed: "done")
        XCTAssertTrue(app.buttons["today.share"].waitForExistence(timeout: 20))
        settle(1.2)
        Shot.save(app, "02_today_finished")
        tap(app.buttons["tab.archive"]); settle(0.8)
        tap(app.buttons["archive.day.2026-12-20"]); settle(2.0)
        Shot.save(app, "07_full_time_past_day")
    }

    // MARK: 14b–14e, 15, 16 — feedback, save your run, reminder

    func test06_Feedback() {
        var app = launch(["-open", "bug"])
        XCTAssertTrue(app.buttons["fb.send"].waitForExistence(timeout: 20))
        settle(1.0)
        Shot.save(app, "14b_report_a_bug")
        app.swipeUp(); settle(0.6)
        tap(app.buttons["fb.send"])
        XCTAssertTrue(app.buttons["fb.done"].waitForExistence(timeout: 8), "the Sent screen with a ticket")
        settle(2.0)
        Shot.save(app, "14d_feedback_sent")
        app.terminate()

        app = launch(["-open", "feature"])
        XCTAssertTrue(app.buttons["fb.send"].waitForExistence(timeout: 20))
        settle(1.0)
        Shot.save(app, "14c_request_a_feature")
        app.terminate()

        app = launch(["-open", "shake"])
        XCTAssertTrue(app.buttons["shake.bug"].waitForExistence(timeout: 20))
        settle(1.2)
        Shot.save(app, "14e_shake_to_report")
        app.terminate()

        app = launch(["-open", "savearun"], seed: "fresh")
        XCTAssertTrue(app.buttons["save.notNow"].waitForExistence(timeout: 20))
        settle(1.0)
        Shot.save(app, "15_save_your_run")
        app.terminate()

        app = launch(["-open", "reminder"])
        settle(4.0)
        Shot.save(app, "16_daily_reminder")
        app.terminate()

        app = launch(["-open", "login"])
        XCTAssertTrue(app.buttons["login.close"].waitForExistence(timeout: 20))
        settle(2.4)
        Shot.save(app, "01e_sign_in_from_settings")
    }

    // MARK: 14f — map styles (designer package 2)

    func test07_MapStyles() {
        let app = launch(["-tab", "me", "-open", "settings"])
        tap(app.buttons["settings.mapStyle"], 20)
        XCTAssertTrue(app.buttons["mapStyle.paper"].waitForExistence(timeout: 8))
        settle(1.5)
        Shot.save(app, "14f_map_style_atlas")
        app.buttons["mapStyle.paper"].tap(); settle(1.2)
        Shot.save(app, "14f_map_style_paper")
        app.buttons["mapStyle.pitch"].tap(); settle(1.2)
        Shot.save(app, "14f_map_style_pitch")
        tap(app.buttons["mapStyle.back"]); settle(1.0)
        Shot.save(app, "14_settings_map_style_row")
    }

    func test08_RoundInEachStyle() {
        for style in ["paper", "pitch"] {
            let app = launch(["-mapStyle", style])
            tap(app.buttons["today.kickoff"], 20)
            XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 10))
            settle(1.5)
            Shot.save(app, "03a_round_\(style)")
            tapMap(app, 0.30, 0.63)
            tap(app.buttons["round.lockIn"])
            XCTAssertTrue(app.buttons["round.next"].waitForExistence(timeout: 8))
            settle(3.0)
            Shot.save(app, "05_reveal_\(style)")
            app.terminate()
        }
        let today = launch(["-mapStyle", "pitch"])
        XCTAssertTrue(today.buttons["today.kickoff"].waitForExistence(timeout: 20))
        settle(2.0)
        Shot.save(today, "02_today_pitch_globe")
    }

    // MARK: AdMob banner bay (placeholder of real size; the SDK never loads in tests)

    func test09_AdBanner() {
        let app = launch(["-open", "round", "-adsDemo", "YES"])
        XCTAssertTrue(app.buttons["round.close"].waitForExistence(timeout: 20))
        let bay = app.otherElements["round.adBay"]
        XCTAssertTrue(bay.waitForExistence(timeout: 6), "free player: the ad bay shows on the clue screen")
        settle(1.5)
        Shot.save(app, "18_ad_clue_aiming")
        tapMap(app, 0.5, 0.45)
        XCTAssertTrue(app.buttons["round.lockIn"].waitForExistence(timeout: 6))
        settle(1.0)
        Shot.save(app, "18_ad_flag_planted")
        let gap = bay.frame.minY - app.buttons["round.lockIn"].frame.maxY
        XCTAssertGreaterThanOrEqual(gap, 18 + 16, "LOCK IT IN keeps clear of the ad (button inside its card)")
        app.buttons["round.lockIn"].tap()
        XCTAssertTrue(app.buttons["round.next"].waitForExistence(timeout: 8))
        settle(2.5)
        Shot.save(app, "18_ad_hidden_on_reveal")
        XCTAssertFalse(bay.isHittable, "no ad on the reveal")
        app.terminate()

        let paid = launch(["-open", "round", "-adsDemo", "YES", "-pro", "YES"])
        XCTAssertTrue(paid.buttons["round.close"].waitForExistence(timeout: 20))
        settle(2.0)
        XCTAssertFalse(paid.otherElements["round.adBay"].exists, "Season Ticket: no ads")
        Shot.save(paid, "18_ad_paid_player")
        paid.terminate()

        let wall = launch(["-open", "paywall"])
        settle(2.5)
        Shot.save(wall, "12_season_ticket_no_ads")
        XCTAssertTrue(wall.buttons["Restore"].isHittable && wall.buttons["Privacy"].isHittable, "Restore and the legal links are on screen, on every iPhone")
    }
}
