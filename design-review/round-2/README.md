# GeoSports: design update, round 2

Hi. This is what the app looks like **now**: real screenshots from the running app (iPhone 17 Pro simulator, 11 Dec 2026), saved by the automated UI tests. File names start with your board numbers. `contact-sheet.png` shows them all.

Two parts:
1. **Your package 2 is built** (map styles, yesterday's best flag on Today), with the few places where the app differs from your boards.
2. **Changes made after your first package** that you haven't seen yet. They came from the owner's first test on a real iPhone. Please design on top of these, not on the old boards.

The app still runs on an on-device database (no server yet), so there are no other players. Screens that would show friends or the world table say "on the way" instead.

---

## 1. Package 2, as built

### Map style (14f) and the Settings row (14)
Files: `14f_map_style_atlas`, `14f_map_style_paper`, `14f_map_style_pitch`, `14_settings_map_style_row`, `03a_round_paper`, `05_reveal_paper`, `03a_round_pitch`, `05_reveal_pitch`.

- Built as specified: a live preview (Paris flag, London answer, chalk line) that cross-fades, three cards with your thumbnails, saves at once, selection haptic. Atlas is the default.
- **Every map uses the chosen style:** the round, the reveal, the Me flag map and the small Today globe. Paper has a soft blurred lift; Pitch has 14 pt mowed stripes at −35° and white labels with a dark halo.
- Back button: "‹ Settings" as on the board. The cards rise in one by one; the canvas had no motion for this screen, so please send timing if you want something else.
- The Specials art (World Cup card and hero) is your pre-rendered Atlas PNG, so it stays Atlas in every style. Say if you want Paper and Pitch versions.

### Yesterday's best flag (02, option E)
Files: `02_today` (demo: yesterday played), `02_today_finished` (today played: shows today's best), `02_today_first_day` (new player), `02_today_pitch_globe`.

- Built as specified: a floating globe turned to the best flag (±6 pt, 5 s), breathing shadow, dashed orbit ring turning in 40 s with a lime dot, flag drops at 0.8 s with a ripple every 2.4 s, text rises at 0.35 s, tier chip wipes in at 1.1 s.
- Best = highest score; ties go to fewer km. After today's game it becomes TODAY'S BEST FLAG.
- **Different from the board:** tapping it opens that Matchday's **Full time** (all five results, each opens its story), not a single-clue reveal. A read-only single-clue reveal screen doesn't exist yet.
- **New player:** the globe turns to the player's region, worked out from the phone's time zone because there's no location permission. No flag, "YOUR FIRST FLAG GOES HERE".
- **Missed yesterday:** the kicker and title both read "No flag yesterday", with "Today's five are waiting." underneath. Your spec had "How it works ›"; it isn't there yet.
- The Matchday number now sits in the ticket ("TODAY'S FIVE · MATCHDAY 15", with "About a minute · no timer" on the right).

---

## 2. Changes since your first package

### The map: whole world, endless sideways scroll (important)
On the phone, the old start view (Atlantic in the middle, world 1,000 pt wide) hid Asia and Oceania. For Tokyo, Singapore and Sydney players dropped their flags on the wrong continent.
- **Now every clue starts with the whole world**, edge to edge (`03a_clue_aiming`). It's small, so players pinch or double-tap to zoom in for a precise flag.
- **The map wraps at the date line** and scrolls sideways without end. Pinching out stops at the whole world.
- The reveal goes the short way across the date line, and leaves room for the flag's pole under the clue card (`05_reveal_next_and_story`).
- **We tried a 3D globe as the game map (build 4) and the owner rejected it:** harder to use than the flat map. We also prototyped tap-to-zoom, a magnifier and globe-to-flat in the browser; the owner chose to keep your flat Atlas. A magnifier (press and hold for a ×4 loupe with quarter-speed fine aim) is still an option if aiming on the small world feels too coarse. Your view would be welcome.

### Round: Next beside Read the story (05)
- The reveal sheet has **two buttons: READ THE STORY (Ink) and NEXT (Turf)**. On the last clue NEXT reads **FULL TIME**. It's for players who don't want to read every story.
- Buttons are 21 pt Big Shoulders to fit side by side.

### Full time and sharing (07, 08)
- **SHARE SCORE** is pinned at the bottom of Full time, so it's never below the fold (`07_full_time`). It opens the **native iOS share sheet** (`08_share_sheet_native`). We dropped the in-app share sheet from board 08 for that.
- The shared picture is a **9:16 story card (1080 × 1920)**: logo, Matchday and date, the score, five tier tiles, run chip, a FULL TIME stamp and the line "Think you know sports geography better than me? Beat my GeoSports score." (`08_share_card_image`). No name, no place names, and no link until the app is on the App Store.
- The total lands digit by digit as split-flaps; floodlights sweep; rows slide in; the run chip's tally stroke draws, then the number flips; NEW BEST stamp.

### Welcome (01)
- The tagline is just **"Plant your flag on the world of sport."** "Five places a day, about a minute." is gone (owner's request).

### Onboarding (01a–01c)
- Rebuilt on your canvas layout and timings: a 9 s ticker strip clipped to its board, four bobbing sport icons, the "Points to exactly one place" chip, word-by-word clue. Each page's art sits on a fixed design-size stage that scales to the screen, so it can't overlap the title and text below.

### Motion
- After the first build we audited every screen against your canvas keyframes and added what was missing (about 40 items). The full list is in `docs/animation-audit.md` in the repo; ask if you want it.

### Archive (11)
- One line under EXTRA TIME explains the packs: "Bonus rounds outside the daily game. Featured packs come with the Season Ticket; the free sample is open to everyone." (`11_archive_extra_time`). The owner found the featured / free sample cards unclear at first. A clearer design is welcome.

### Not built yet
01f/01g email sign-in, friends' and world tables, friends' pennants on the reveal, board 17 offline as a full screen, 18 widgets, and the Season Ticket purchase (the paywall shows "Price loading" until the products exist in App Store Connect).

---

## Questions for you
1. **Map precision:** the whole-world start is small on a phone. Would you design a press-and-hold magnifier (or another aiming aid) to go with the flat map?
2. **Yesterday's best flag, tap:** OK to open that Matchday's Full time, or do you want a dedicated read-only reveal screen?
3. **Specials art:** Paper and Pitch versions of the World Cup art, or keep it Atlas in all styles?
4. **Share card:** does the 9:16 story card fit the brand? It's built in code, so any layout you draw can replace it.
