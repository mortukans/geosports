# GeoSports — screen spec

Visual reference: `design/geosports-brand-and-screens.html` (section 08). Numbers below match the mockups.
Tokens and shared components: `ios/GeoSports/DesignSystem/Theme.swift`.

## Navigation

```
App launch
 ├─ first launch ──► 01 Welcome ──► 03 Round (today)
 └─ later ─────────► TabView
        ├─ Today    02 Today (not played) ──► 03–06 Round ──► 07 Summary ──► 08 Share
        ├─ Ranks    09 Friends / 10 World (Pro)
        ├─ Archive  11 Archive, featured, random (Pro) ──► Round (archive mode)
        └─ Me       13 Me ──► 14 Settings
Sheets: 08 Share · 12 Paywall · 15 Save progress · 16 Reminder prompt
```

The round is a `fullScreenCover` over the tab bar. Closing it with ✕ asks "Leave? Your confirmed guesses are saved."

## Screens

| # | View | Purpose | Data | Main actions |
|---|---|---|---|---|
| 01 | `WelcomeView` | First launch. Explains the three steps. | none | Play → creates anonymous account, starts today's round |
| 02 | `TodayView` | Home before playing. | day number, date, category mix, streak, yesterday's result | Play |
| 03 | `RoundView` `.aiming` | Clue over a full-screen map. | question (clue, category) — **no coordinates** | Tap map → `.placed`; pinch, pan |
| 04 | `RoundView` `.placed` | Pin on map, adjustable. | local pin coordinate | Drag pin; Confirm → server call |
| 05 | `RoundView` `.revealed` | Answer, line, distance, score. | answer point, name, distance, score from server | Read the story |
| 06 | `StoryView` | The story. | title, story, source URL, score | Source ↗; Next clue / See results |
| 07 | `SummaryView` | Day result. Replaces 02 for the rest of the day. | five results, total, percentile, streak, countdown | Share; tap row → story |
| 08 | `ShareSheet` | Share card and text. | total, tiers, streak, day number | Copy text; Share image |
| 09 | `RanksView` `.friends` | Friends board (free). | friends' totals for today, week, all time | Invite a friend; switch period |
| 10 | `RanksView` `.world` | World board (Pro). | top 100 + own rank and percentile | Switch period |
| 11 | `ArchiveView` | Calendar of past days, featured packs, random. | per-day totals, pack list | Tap day/pack → round, or paywall |
| 12 | `PaywallView` | Subscribe. | StoreKit products, trial eligibility | Choose plan; Start trial; Restore |
| 13 | `ProfileView` | Stats. | streak, days played, average, tier counts, best category | Settings; Pro row |
| 14 | `SettingsView` | Preferences and account. | settings, entitlement | Toggles; delete account |
| 15 | `AccountPromptView` | Username + Sign in with Apple. | username availability | Sign in; Not now |
| 16 | `ReminderPromptView` | Ask for the daily notification. | chosen time | Turn on → iOS permission; Later |
| 17 | `DesignSystem/States` | Offline, error, streak lost, skeleton. | – | Try again |
| 18 | `GeoSportsWidgets` | Home and lock-screen widgets (v1.1). | streak, today's result, friends top 3 | Opens app |

## Round state machine

```
loading ─► aiming ─(tap map)─► placed ─(Confirm)─► submitting ─► revealed ─► story ─┐
              ▲                    │                    │ fail                      │
              └──(tap elsewhere)───┘                    ▼                           │
                                               placed + "Try again"                 │
   next question ◄─────────────────────────────────────────────────────────────────┘
   after question 5 ─► finished ─► SummaryView
```

Rules:
- The Confirm button is the only thing that sends a guess. Once the server accepts it, that question is locked.
- In `revealed`, the camera animates to fit both points with 60 pt padding. If the two points are less than 20 km apart, zoom stops at city level.
- `story` always follows `revealed`. There is no skip on the first play of a question.
- If the app is killed mid-round, the next launch resumes at the first unanswered question.

## Per-screen details

**02 Today.** Streak chip shows only from a 2-day streak. If yesterday was not played, the card says "Yesterday · not played" and, for free players, offers "Play yesterday" (free allowance).

**03–05 Round map.** Starts at whole-world zoom, centred on 20°N 0°E. No labels, borders only past continent zoom. Double-tap zooms, two-finger rotate is disabled. The clue card collapses to one line while the map is being dragged and expands on release. VoiceOver: the clue is read first; a "Choose location by search" accessibility action lets the player pick a country or city by name and places the pin at its centre.

**05 Reveal copy.** One line under the score, picked by tier and context from a list of about 12 per tier (for example Close: "Right river, wrong bank." when both points are within 300 km across water or a border). Never negative.

**07 Summary.** Percentile appears once at least 100 players have finished the day; before that, the line is hidden. Countdown is to local midnight.

**09 Ranks, free.** Friends are added by invite link or username. Other players' scores for today stay hidden until you have finished today, so the board cannot leak difficulty.

**10 Ranks, World.** Free players see the segment with a PRO tag; tapping it shows the top three rows blurred and the paywall button.

**11 Archive.** A free player can open yesterday only. Any other day, featured pack beyond the sample, or Random opens the paywall with `source` set.

**12 Paywall.** Yearly is pre-selected. Button text is "Try 7 days free" when the trial is available, otherwise "Subscribe". Price lines come from StoreKit, never hard-coded. Restore, Terms and Privacy links are required.

**14 Settings.** Delete account removes the server profile, scores and friendships, then signs out. It needs a confirm dialog that types out what is deleted.

## Accessibility and motion

- All text uses Dynamic Type. Layouts are checked at the largest accessibility size; the summary list scrolls.
- Tier colour is never the only signal: every tier square carries a number or emoji and a spoken label.
- Reduce Motion: pin, line and count-up appear without animation.
- Minimum tap target 44 pt. The pin has a 44 pt drag handle even though it draws at 34 pt.
- Haptics: light on pin drop, medium on Confirm, success on Bullseye. All off when Haptics is off in Settings.

## Strings

All user-facing text lives in `Localizable.xcstrings`. No text is hard-coded in views. Keys are grouped by screen: `today.*`, `round.*`, `story.*`, `summary.*`, `share.*`, `ranks.*`, `archive.*`, `paywall.*`, `me.*`, `settings.*`, `tier.*`, `state.*`.
