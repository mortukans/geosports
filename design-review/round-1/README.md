# GeoSports: design review, round 1

Real screenshots from the running app (iPhone 17 Pro simulator, build 1.0.0 (2), 10 Dec 2026), saved by automated UI tests. File names start with the board number from the design package. `contact-sheet.png` shows all of them.

The app currently runs on an in-app database (no server yet), which explains some differences below. Demo data: user "martins", clock pinned to Thu 24 Dec 2026 (Matchday 15), two weeks of played days.

## Screens

| File | Board | Notes |
|---|---|---|
| 01_onboarding_kickoff | 01 | Floodlights, globe, wordmark wipe, crowd wave as specified. |
| 01a_onboarding_read_the_clue | 01a | Sport ticker and word-by-word clue. Missing: the four floating sport icons and the "Points to exactly one place" chip. |
| 01b_onboarding_plant_your_flag | 01b | The 6 s loop, captured near its end. Shown at 74% size in a rounded window so the copy fits below. |
| 01c_onboarding_get_the_story | 01c | Ticket, story card, run chip. Built from the board (the starter code had placeholders). |
| 01d_onboarding_your_sports | 01d | 14 chips with SF Symbols icons. |
| 01e_sign_in, 01e_sign_in_from_settings | 01e | **Only Sign in with Apple and guest.** Google and email (01f, 01g) need the server and are hidden for now. The live "flags planted today" count is also hidden. Body copy changed to say online accounts are on the way. |
| 02_today, 02_today_scrolled, 02_today_first_day | 02 | Flag on the Matchday number is not drawn. Second small card is "Best day" instead of "Friends today" (no friends yet). |
| 02_today_finished, 02_today_after_full_time | 02 | Hero card becomes the Full time card: score, tiles, countdown, Share. |
| 02b_special_detail, 02b_special_round | 02b | Pre-rendered hero art. Missing: flags dropping on host cities, rotating text ring on the stamp (a dashed ring with a lock instead). |
| 02c_specials_all | spec only | "See all" list. Specials without atlas art use big poster type from a `poster` text (e.g. "1974", "21"). |
| 03a_clue_aiming, 03a_clue2_aiming | 03a | Home camera as on the canvas (Atlantic centred, world 1,000 pt wide). |
| 04_flag_planted | 04 | Coordinates + "Tap again to move it" + LOCK IT IN. |
| 05_reveal, 05_reveal_clue4 | 05 | Great-circle chalk line, km tag, tier lower-third, split-flap score. Friends' pennants not shown (no friends yet). The quip is generic per tier, not per place. |
| 06_story | 06 | Year watermark is solid lime at low opacity, not outlined. |
| 07_full_time, 07_full_time_past_day | 07 | "Better than 81%" replaced by "Best flag: …" (no other players yet). No friends' rank row. No tab bar: Full time closes back to Today. |
| 08_share | 08 | One ticket (no tear-off stub). Copy text / Share image. |
| 09_table_friends | 09 | Only your own row, plus a card saying friends' tables open with online accounts. |
| 10_table_world | 10 | A plain card saying the world table opens with online play (no blurred rows, no purchase button). |
| 09b_how_scoring_works | spec only | New sheet, reachable from Table and Settings. |
| 11_archive | 11 | Calendar, legend, Extra time. |
| 12_season_ticket | 12 | Prices come from the App Store; the products don't exist yet, so it shows "Price loading" and a disabled button. Third benefit reads "The world table, when it opens". |
| 13_me, 13_me_scrolled | 13 | Flag map is drawn live from the atlas data. Stamps row added (spec only). "Keep your run safe" card for guests. |
| 14_settings, 14_settings_scrolled | 14 | As the board, plus version and map credits at the bottom. |
| 14b_report_a_bug, 14c_request_a_feature, 14d_feedback_sent, 14e_shake_to_report | 14b–14e | "Reply to me by email" is removed from the bug form and "Tell me when it ships" carries a note, because replies need the server. Sent copy says the report is saved with its ticket number. |
| 15_save_your_run | 15 | Username check shows the format rule only ("Looks good"), not availability. |
| 16_daily_reminder | 16 | Notification text is generic (no Matchday number or run length), because it is one repeating local notification. |

## Not built yet

01f and 01g (email sign in), 17 as full screens (offline and run-ended exist as cards), 18 Widgets (v1.1), the perfect-1000 moment, the floodlight sweep on Full time, the stamp slam animation.

## Questions for the designer

1. Specials without atlas art: is big poster type acceptable, or will each Special get its own art?
2. Full time has no tab bar in the app (it sits over the round). Keep, or move Full time into the Today tab as on board 07?
3. Round home view shows the Atlantic half of the world; Asia and Oceania need a pan. Is that intended?
