# GeoSports

**Plant your flag on the world of sport.** A daily geography game: five sport clues, five flags on a map, five true stories, about a minute a day. iPhone, native SwiftUI, iOS 17+.

| Path | What |
|---|---|
| `app/` | The app. `project.yml` is an XcodeGen spec; the Xcode project is generated on the build machine, never committed. |
| `app/GeoSports/Resources/content.json` | The question bank: places, the daily schedule, Specials and packs. Checked by `tools/validate-content.mjs`. |
| `handoff/package/` | The design and developer package from the designer (docs, boards, brand, map data and tools). Source of truth for look and behaviour. |
| `handoff/earlier-draft/` | The first brand and plan draft, kept for reference. |
| `tools/` | Content validator, string-key checker. |
| `.github/workflows/ios-ci.yml` | Every push: build, unit tests, UI tests that save a screenshot of every screen. |
| `.github/workflows/testflight.yml` | Manual: signed build → TestFlight. |

## Where the data lives

The game currently runs on an **in-app database** (`Core/LocalStore.swift`, one JSON document on the phone) with the rules in `Core/LocalGameAPI.swift`. The views only talk to the `GameAPI` protocol, so moving to Supabase means writing a second implementation of that protocol (RPCs `get_day`, `submit_guess`, … in `handoff/package/GeoSports/docs/04-tech-plan.md`) and copying the tables across. Until then: no friends' or world table, sign-in is Sign in with Apple stored locally, and feedback is saved to an outbox on the phone.
