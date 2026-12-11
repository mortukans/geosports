# GeoSports: design and developer package

**Plant your flag on the world of sport.** A daily geography game: five sport clues, five flags on a map, five true stories, about a minute a day.

- iPhone, native SwiftUI, iOS 17+, light theme, English
- Free daily game; Season Ticket subscription (€4.99 a month or €29.99 a year, 7-day free trial on yearly)

## The design canvas (source of truth)

https://claude.ai/artifact/Ehsa9hD8SWakXLjRwmHDBM

Open it, zoom around, and click the interactive boards. **03 · Round** is a working prototype: tap the map to plant a flag, press LOCK IT IN, read the story, play all five clues through to Full time. PNG copies of every board are in `design/`, but motion only shows on the canvas.

| Row | Boards |
|---|---|
| Brand | B1 Idea and logo · B2 Colour and score tiers · B3 Type, numbers and voice · B4 Map, markers and motion (press Replay) · Tab bar component |
| Onboarding and sign in | 01 Kick-off splash (interactive: tap through all pages) · 01a Read the clue · 01b Plant your flag (6 s loop) · 01c Get the story · 01d Your sports · 01e Sign in · 01f Email (interactive) · 01g Code |
| The daily game | 02 Today (full scroll: yesterday's best flag, Matchday ticket, Specials) · Today options A–E (E chosen) · 02b Special: World Cup 2026 · 03 Round (prototype) · 03a Aiming · 04 Flag planted · 05 Reveal · 06 Story · 07 Full time · 08 Share |
| Around the game | 09 Table: friends · 10 Table: world · 11 Archive · 12 Season Ticket · 13 Me · 14 Settings · 15 Save your run · 16 Reminder · 17 States · 18 Widgets (v1.1) |
| Help, feedback and map style | 14b Report a bug · 14c Request a feature · 14d Sent · 14e Shake to report · 14f Map style (interactive) |

## What is in this folder

| Path | What |
|---|---|
| `docs/01-product-plan.md` | What the game is, every feature, free vs Season Ticket, scoring, streak, content rules, metrics, releases |
| `docs/02-screens.md` | Every screen: layout, content, states, behaviour, accessibility |
| `docs/03-motion-and-haptics.md` | Every animation with timing curves, and every haptic |
| `docs/04-tech-plan.md` | Architecture, the atlas map and labels, data model, RPCs, fair play, StoreKit, feedback and shake to report, build order |
| `docs/05-strings.md` | All English UI copy with string keys, for `Localizable.xcstrings` |
| `design/` | PNG of every board |
| `brand/` | Logo marks, lock-ups, wordmark (SVG) and the 1024 app icon (PNG + SVG) |
| `fonts/` | Big Shoulders Display Bold, ExtraBold, Black (TTF, SIL Open Font License) |
| `map/atlas-110m.json`, `map/atlas-50m.json` | Map geometry for the app (countries with colour index, US state lines), pre-projected to Equal Earth units |
| `map/globe-110m.json` | Lon/lat countries and lakes for the small Today globe |
| `map/labels.json` | Countries, US states, 400+ cities in 4 tiers, seas, with label points |
| `map/tools/` | Node scripts that rebuild all map data and the canvas SVGs from Natural Earth (world-atlas, us-atlas, all-the-cities) |
| `map/art/` | Pre-rendered atlas images used on static screens (onboarding, Specials, Me) and the white world silhouette for sign in |
| `ios/GeoSports/` | SwiftUI starter code (see below) |

## Swift starter code

| File | What it gives you |
|---|---|
| `DesignSystem/Theme.swift` | Palette, radii, spacing, fonts, `ScoreTier`, `GSButtonStyle`, `GSLabel`, `SeaDots`, `TierBanner` (lower-third with wipe) |
| `DesignSystem/Scoreboard.swift` | Split-flap scoreboard number with count-up, flip and haptic |
| `Game/Geo.swift` | Equal Earth projection (forward and inverse), distance and scoring |
| `Game/RoundModel.swift` | Round state machine: loading → aiming → planted → submitting → revealed → story → full time |
| `Map/AtlasMap.swift` | The atlas map: camera, vector drawing with constant line widths, zoom-dependent labels with collision avoidance, pan, pinch, double-tap, fly-to, tap to plant |
| `Map/Markers.swift` | Flag pin (plant with thud and ripples, flutter), answer spot, friend pennants, chalk line |
| `Feedback/ShakeToReport.swift` | Shake detection, `FeedbackCenter`, the shake prompt, the on/off setting |
| `Feedback/FeedbackForm.swift` | Report a bug, Request a feature, Sent screen |
| `Today/YesterdayBestFlag.swift` | Top of Today: floating orthographic globe turned to yesterday's best flag, tier chip, empty states |
| `Settings/MapStylePicker.swift` | Settings row and the Map style picker (Atlas, Paper, Pitch) with a live preview |
| `Onboarding/OnboardingView.swift` | Splash (floodlights, globe, crowd wave), the three how-it-works pages with their animations, sports picker |
| `Auth/LoginView.swift` | Sign in: Apple, Google, email with 6-digit code tiles, guest; `AuthModel` stubs for Supabase |
| `Specials/Specials.swift` | Special model, Today shelf, card, detail screen, stamp |

**Important:** this code was written without a Swift compiler, so expect small fixes when you add it to Xcode. Treat it as a precise reference for behaviour and look, not finished production code. Networking calls are marked `TODO(dev)`.

## Setup notes

1. Add the three TTFs to the target and list them under `UIAppFonts` in Info.plist. PostScript names: `BigShouldersDisplay-Bold`, `-ExtraBold`, `-Black`.
2. Add `map/atlas-110m.json`, `map/atlas-50m.json` and `map/labels.json` to the app bundle (Copy Bundle Resources).
3. Add `brand/mark-white.svg` and everything in `map/art/` to the asset catalog (SVGs with Preserve Vector Data on).
4. App icon: `brand/app-icon-1024.png` (single-size icon in Xcode 15+).
5. Decisions already made with the owner: name stays **GeoSports**, content is **all sport**, English only at launch, prices in **EUR** with a 7-day trial on yearly.
