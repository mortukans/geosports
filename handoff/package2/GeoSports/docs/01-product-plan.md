# GeoSports: product plan

**One line:** a daily geography game about sport. Five clues, five flags, five true stories, about a minute.
**Platform:** iPhone, SwiftUI, iOS 17+. Light theme. English at launch.
**Model:** the daily game is free forever. The Season Ticket subscription adds the archive, extra rounds and the world table.

## 1. The idea

The whole app is a stadium. The map is a calm, easy-to-read atlas: every country in its own soft green or sand tint, white borders, and the names of countries, big cities, seas and US states, so anyone knows where they are. Your guess is a corner flag you plant on it. The answer is a penalty spot. A chalk line joins them. Scores flip in like a split-flap scoreboard, results arrive as TV lower-thirds, and the day ends at **Full time**.

Words the app uses everywhere:

| Thing | Name in the app |
|---|---|
| A day's game | Matchday (Matchday 214) |
| Start playing | Kick off |
| Place your guess | Plant your flag |
| Confirm the guess | Lock it in |
| Day summary | Full time |
| Streak | Run (13-day run) |
| Streak freeze | Rain delay |
| Leaderboard | Table |
| Subscription | Season Ticket (yearly) · Matchday pass (monthly) |
| Extra rounds | Extra time |

## 2. Who it is for

| Player | Why they open it |
|---|---|
| Sports fan | Clues about stadiums, finals, records, host cities, circuits, courses |
| Trivia fan | The story after each answer |
| Map lover | Planting the flag, getting closer over time |
| Daily-puzzle player | A one-minute ritual and a score to share with friends |

Not in the app: no feed, no chat, no ads, no timers, no endless free mode.

## 3. First launch: onboarding and sign in

Five short pages, each one animated, then the sign-in screen (boards 01–01g):

1. **Kick-off splash.** Floodlights sweep, the dotted globe spins in and lands, GEOSPORTS wipes across, the crowd does a Mexican wave. GET STARTED, or "Already playing? Sign in".
2. **Read the clue.** A split-flap board cycles sports (FOOTBALL → TENNIS → FORMULA 1…), and a sample clue writes itself word by word.
3. **Plant your flag.** A 6-second loop: finger tap, flag lands with ripples, answer spot pops, chalk line, 328 KM, ON TARGET, 849 flips in.
4. **Get the story.** The Full time ticket slides in, tiles flip, the story card rises, the run chip pops.
5. **What do you follow?** Optional sports picker (14 sports). It only orders the Specials shelf; the daily five stays all sport.
6. **Sign in.** Sign in with Apple, Continue with Google, Continue with email (6-digit code, no passwords), or **Play as a guest**.

Rules: every page has Skip (goes to sign in) and swipe. Guests play everything; the run lives on that phone until they sign in. Signing in later (Me › Save your run, or Settings) links the guest account, so nothing is lost. A player who signs in on a second phone gets their run, stats, stamps and Season Ticket there.

## 4. The daily loop

1. **Today** shows Matchday number, the run, and one KICK OFF button.
2. **Clue.** One sentence that points to exactly one place. Sport label on top (FOOTBALL, TENNIS…). No timer.
3. **Plant your flag.** Tap the map. The flag lands with a thud. Tap elsewhere to move it. Pinch and pan to aim. Friends' pennants show only after you lock in.
4. **Lock it in.** The camera flies to show both flag and answer, the chalk line draws, the distance tag appears, the score flips in, and the tier banner wipes across.
5. **Story.** 40–70 words, a true and surprising story about that place, with its source. Always shown.
6. After five: **Full time.** Total out of 5,000, tiles, percentile, run, place in friends' table, Share.
7. Next Matchday unlocks at **local midnight**.

A finished day cannot be replayed. Leaving mid-round keeps progress; locked flags stay locked.

### The map

- Style **C · Atlas** (chosen on the canvas board "Map style"): sea `#E1EDEF`, six soft tints so neighbouring countries never share a colour, white borders, dashed US state lines, thin coastline, a slight paper shadow under the land.
- **Labels** are quiet and few: one style for every place name (light grey-green, all caps, letter-spaced, no dark text, no markers apart from a tiny dot for cities).
  - World view: oceans, the largest countries and 16 core cities only (London, Paris, New York, Los Angeles, Rio, Buenos Aires, Mexico City, Cairo, Lagos, Moscow, Dubai, Mumbai, Beijing, Tokyo, Sydney, Johannesburg).
  - Zooming in adds, step by step: more countries and other world cities → capitals, US states and seas → cities over 1 million → everything else.
  - Labels keep wide gaps between them and never sit on the flag, the answer, the clue card or the sheet.
- With labels on, finding a place on the map is easy, so the challenge is knowing the answer to the clue. Clues should point to places by fact, not by name.
- **Three styles** in Settings › Map style: **Atlas** (default; every country its own soft tint), **Paper** (white land on a soft green sea) and **Pitch** (mowed-grass land with chalk borders). Same geometry, borders, lakes and label rules in all three; only colours change.
- Idea for later (not in v1): a "No labels" switch for experts, with its own world table.

## 5. Scoring

`d` = great-circle distance in km from flag to answer. Each answer has a `radius` (10 km for a stadium or city, up to 150 km for a region or a long course).

```
score = 1000                                    if d ≤ radius
score = round(1000 × e^(−(d − radius) / 2000))  otherwise
shown km = max(0, d − radius)
```

Daily total = sum of five, max 5,000. No time bonus. The server computes everything; the app only animates the number it gets back.

| Tier | Score | Banner colour | Share tile |
|---|---|---|---|
| TOP BINS | 950–1000 | Gold | 🎯 |
| ON TARGET | 700–949 | Pitch green | 🟩 |
| OFF THE POST | 400–699 | Floodlight lime | 🟨 |
| WIDE | 150–399 | Orange | 🟧 |
| ROW Z | 0–149 | Red | 🟥 |

A perfect 1000 gets its own moment (spec in `03-motion-and-haptics.md`, not drawn on the canvas): gold TOP BINS banner, a floodlight sweep over the scoreboard, and a strong haptic.

**Run:** consecutive local days with a finished Matchday. One **rain delay** earned per 7-day run, max one held; it is used automatically on a missed day. Archive and extra rounds never touch the run.

**Share text** (no place names, so nobody's game is spoiled):

```
GeoSports Matchday 214 · 4,215/5,000
🟩🎯🟩🟨🟩  14-day run
geosports.app
```

## 6. Specials (free)

The Today screen has a **Specials** shelf under the daily card: the biggest moments in sport, each one a bundle of clues about that event. They are **free for everyone**, forever.

| Example Special | Sport | Clues | Idea |
|---|---|---|---|
| World Cup 2026 | Football | 8 | The first 48-team World Cup: 16 host cities in Canada, Mexico and the USA (shown on the canvas) |
| Ali's big nights | Boxing | 6 | The fights and the cities that made him |
| Legendary climbs | Cycling | 7 | The mountains of the grand tours |
| Olympic firsts, Miracle matches, Grand slam venues, Monaco and other street circuits… | | 5–10 | |

- One new Special a month, timed to the sports calendar (a big final, an anniversary, the start of a season). Old ones stay on the shelf under See all.
- Played like a normal round (plant, lock in, reveal, story) but with 5–10 clues and its own total (max = clues × 1,000).
- **Never changes the run or the daily tables.** Each Special has its own small leaderboard among friends.
- Finishing it earns that Special's **stamp**, a collectible shown on Me ("Stamps: 4 of 9").
- The sports picked in onboarding move matching Specials to the front of the shelf.
- Needs a connection, like the daily game (answers come from the server one clue at a time).

## 7. Free and Season Ticket

| | Free | Season Ticket |
|---|---|---|
| Today's five, stories, Full time, share | ✓ | ✓ |
| Run, rain delays, stats on Me | ✓ | ✓ |
| Friends' table | ✓ | ✓ |
| Percentile ("better than 81%") | ✓ | ✓ |
| Specials (event bundles) and their stamps | ✓ | ✓ |
| Archive: missed Matchdays | Yesterday only | Every day |
| Featured packs (new every Friday) | 1 free sample | All |
| Random rounds | – | Unlimited |
| World table (today, week, season) | Locked preview | Full, with your rank |

**Prices:** Matchday pass €4.99 a month. Season Ticket €29.99 a year (€2.50 a month, save 50%), **7 days free**. One subscription group, products `pro.monthly` and `pro.yearly`. Prices in other storefronts follow App Store tiers.

**Paywall rules:** the daily game is never locked or interrupted. The paywall opens only from a locked feature or the Season Ticket row/banner. Never at first launch.

## 8. Settings, help and feedback

- **Game:** daily reminder (time), haptics, **map style** (Atlas, Paper or Pitch; Atlas is the default).
- **Account:** username, Sign in with Apple, Season Ticket (manage subscription).
- **Help and feedback:**
  - **Report a bug** opens the bug form (where it happened, what happened, screenshot, device info, reply by email).
  - **Request a feature** opens the idea form (what it's about, your idea, how much you want it, tell me when it ships).
  - **Shake to report** switch, on by default. When on, shaking the phone anywhere opens a small prompt with a screenshot of the screen and two choices: Report a bug or Request a feature. The same switch also sits at the bottom of both forms, so players can turn it off right where they meet it.
  - How scoring works.
- **Legal:** terms, privacy, delete account.

Every report gets a ticket number (GS-0417) on the Sent screen. If the player asked for a reply, the team answers by email.

## 9. Content

| Field | Rule |
|---|---|
| `clue` | ≤ 110 characters, one valid place, never names it or its country |
| `sport` | Football, Tennis, Athletics, Olympics, Boxing, F1, Cycling, Cricket, Rugby, Basketball, Golf, Winter sports, Other |
| `answer_name`, `place` | Shown after the reveal (e.g. "Montevideo", "Uruguay") |
| `lat`, `lon`, `radius_km` | The answer point and its exact radius |
| `story_title` | ≤ 40 characters |
| `story` | 40–70 words, one surprising true fact with a name, year or number |
| `source_name`, `source_url` | One reliable source |
| `difficulty` | 1–5, later corrected from real average scores |

**A Matchday's five:** five different sports, at least three continents. Order: easy, medium, medium, hard, crowd-pleaser.

**Sample Matchday 214** (used in all mockups):

| # | Sport | Clue | Answer | Sample flag | Score |
|---|---|---|---|---|---|
| 1 | Football | The first World Cup final was played in this city in 1930. | Montevideo | Buenos Aires, 204 km | 903 |
| 2 | Athletics | The run that named the longest Olympic race started here. | Marathon, Greece | 31 km | 985 |
| 3 | Boxing | Ali beat Foreman here in 1974, the Rumble in the Jungle. | Kinshasa | 417 km | 812 |
| 4 | Olympics | The highest city ever to host the Summer Games, in 1968. | Mexico City | 988 km | 610 |
| 5 | Tennis | The oldest tennis tournament has been played here since 1877. | Wimbledon | 199 km | 905 |

Total 4,215 · better than 81% · run 13 → 14.

**Pipeline:** drafts can be generated in bulk, but a person checks every question before scheduling: the fact, the coordinates, the source, and that only one answer fits. Keep 30 days scheduled ahead. Launch needs **300 approved questions** plus 6 Friday packs. A "Report this question" link sits on the story screen.

## 10. Success numbers (first 90 days)

| Metric | Target |
|---|---|
| Day-1 / Day-7 / Day-30 retention | 45% / 25% / 12% |
| Rounds finished of rounds started | 90% |
| Onboarding completed (reach Today) | 85% |
| Signed in (not guest) by day 7 | 40% |
| Players who finish a Special in week 1 | 30% |
| Players who share in week 1 | 20% |
| Free → trial | 4% |
| Trial → paid | 45% |

Events: `onboarding_step` (page), `onboarding_skipped`, `sports_picked` (list), `sign_in` (apple/google/email/guest), `special_opened`, `special_finished`, `round_started`, `flag_locked` (clue, km, score), `round_finished`, `story_source_opened`, `share_tapped` (text/image), `paywall_shown` (source), `trial_started`, `subscribed`, `reminder_enabled`, `feedback_sent` (kind, via: settings/shake), `shake_toggled`.

## 11. Releases

| Version | Scope |
|---|---|
| 1.0 | Everything above: onboarding, sign in (Apple, Google, email), Specials, daily game, stories, Full time, share, run, Me, friends' table, Season Ticket (archive, packs, random, world table), reminder, settings, feedback and shake to report, account |
| 1.1 | Widgets (board 18), lock-screen widget, share image variants |
| 1.2 | Dark theme, iPad, Game Center |
| Later | Live event packs (World Cup, Olympics), head-to-head duels, more languages, Android |

## 12. Still open

1. Trademark and App Store search for "GeoSports", and the domain (`geosports.app` is a placeholder).
2. Who approves content daily, and whether to build a small editor tool with a second reviewer.
3. Where feedback lands for the team (email digest, Slack, or a dashboard). The tech plan assumes a Supabase table plus an email notification.
