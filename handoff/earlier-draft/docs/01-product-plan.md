# GeoSports — product plan

**One line:** a daily geography game. Five clues, five pins, five true stories, about a minute.
**Platform:** iPhone, native SwiftUI, iOS 17+. Light theme at launch.
**Model:** free daily game, optional GeoSports Pro subscription.

## 1. Who it is for

| Player | Why they open it |
|---|---|
| Sports fan | Clues about stadiums, finals, records, host cities |
| History and trivia fan | The story after each answer |
| Map lover | The pin drop itself, and getting closer over time |
| Daily-puzzle player | A one-minute ritual with a score to share |

What it is not: no feed, no comments, no chat, no ads, no endless mode in the free game.

## 2. The daily loop

1. **Open.** Today tab shows "Today's five" and one Play button.
2. **Clue.** A sentence that points to exactly one place. No timer.
3. **Pin.** Tap the map to drop a pin, drag to adjust, press Confirm.
4. **Reveal.** The answer appears, a line joins it to the pin, the distance and score count up.
5. **Story.** 40–70 words of true, surprising story about the place. Always shown.
6. Repeat for five clues, then the **summary**: total out of 5,000, percentile, streak, Share.
7. Tomorrow's five unlock at **local midnight**.

A finished day cannot be replayed. Quitting mid-round saves progress; confirmed guesses stay confirmed.

## 3. Scoring

Distance `d` is the great-circle distance in km between the pin and the answer point. The distance shown to the player is `max(0, d - radius)`, so a pin inside the exact radius reads "0 km".

```
score = 1000                         if d <= radius      (the answer's own "exact" radius)
score = round(1000 * e^(-(d - radius) / 2000))   otherwise
```

- `radius` is stored per place: 10 km for a stadium or city, up to 150 km for a large region, lake or mountain range. It stops a correct answer on a big target from losing points.
- Daily total = sum of five, maximum **5,000**.
- No time bonus and no hints in v1. Calm is part of the product.

| Tier | Score | Roughly | Share emoji |
|---|---|---|---|
| Bullseye | 950–1000 | within 100 km | 🎯 |
| Close | 700–949 | 100–700 km | 🟩 |
| Right region | 400–699 | 700–1,800 km | 🟨 |
| Wrong region | 150–399 | 1,800–3,800 km | 🟧 |
| Miles off | 0–149 | beyond 3,800 km | 🟥 |

Worked example (used in the mockups): Montevideo guessed as Buenos Aires, shown distance 204 km → 1000 × e^(−204/2000) = 903.

**Streak:** counts consecutive local days with a finished daily game. One automatic "rain delay" (streak freeze) is earned per 7-day streak, maximum one held. Archive and extra rounds never affect the streak.

**Share text** (spoiler-free, no place names):

```
GeoSports No. 214 — 4,215/5,000
🟩🎯🟩🟨🟩 🔥13
geosports.app
```

## 4. Free and Pro

| | Free | GeoSports Pro |
|---|---|---|
| Daily five + stories | ✓ | ✓ |
| Streak, stats, share | ✓ | ✓ |
| Friends leaderboard | ✓ | ✓ |
| Today's percentile ("better than 81%") | ✓ | ✓ |
| Play previous days (archive) | Yesterday only | Every day |
| Featured rounds (weekly themed pack) | 1 sample | All |
| Random rounds | – | Unlimited |
| World leaderboard (today, week, all time) | Top 3 blurred | Full, with your rank |

**Price:** $4.99 a month, $29.99 a year (50% saving), 7-day free trial on the yearly plan. One subscription group, two products: `pro.monthly`, `pro.yearly`.

**Paywall rules:** the daily game is never locked and never interrupted. The paywall opens only when the player taps a Pro feature, or from the Pro row on Me. No paywall at first launch.

## 5. Content

Each question is one row:

| Field | Rule |
|---|---|
| `clue` | ≤ 110 characters, points to exactly one place, never names it or its country |
| `category` | sport, history, culture, nature, wildcard |
| `answer_name`, `country` | shown only after the reveal |
| `lat`, `lon`, `radius_km` | the answer point and its exact radius |
| `story_title` | ≤ 40 characters |
| `story` | 40–70 words, one surprising true fact with a name, year or number |
| `source_url` | one reliable source, opened from the story screen |
| `difficulty` | 1–5, set by the editor, later corrected from real average scores |

**A day's five:** two sport, one history, one culture or nature, one wildcard. Order: easy, medium, medium, hard, crowd-pleaser.

**Pipeline:** drafts can be generated in bulk, but every question is checked by a person before it is scheduled: the fact, the coordinates, the source, and that the clue has only one valid answer. Keep at least 30 days scheduled ahead. Launch needs **300 approved questions** (60 days) plus 6 featured packs.

**Sample day (No. 214, used in the mockups)**

| # | Clue | Answer |
|---|---|---|
| 1 | The first World Cup final was played in this city in 1930. | Montevideo, Uruguay |
| 2 | A messenger's legendary run from this battlefield gave the longest Olympic race its name. | Marathon, Greece |
| 3 | Ali beat Foreman here in 1974 in the "Rumble in the Jungle". | Kinshasa, DR Congo |
| 4 | The highest city ever to host the Summer Olympics, in 1968. | Mexico City, Mexico |
| 5 | The oldest tennis tournament in the world has been played in this London district since 1877. | Wimbledon, UK |

## 6. Success numbers (first 90 days)

| Metric | Target |
|---|---|
| Day-1 retention | 45% |
| Day-7 retention | 25% |
| Day-30 retention | 12% |
| Rounds finished of rounds started | 90% |
| Players who share at least once in week 1 | 20% |
| Free-to-trial conversion | 4% |
| Trial-to-paid conversion | 45% |

Events to log: `round_started`, `guess_confirmed` (question, distance, score), `round_finished`, `story_source_opened`, `share_tapped` (text or image), `paywall_shown` (source), `trial_started`, `subscribed`, `reminder_enabled`.

## 7. Release plan

| Version | Scope |
|---|---|
| **1.0** | Daily five, stories, summary, share, streak, stats, friends board, Pro (archive, featured, random, world board), reminder, settings, account |
| **1.1** | Widgets, lock-screen widget, dark theme, share image variants |
| **1.2** | More languages, iPad layout, Game Center achievements |
| Later | Live event packs (World Cup, Olympics), head-to-head duels, Android |

## 8. Open questions for the owner

1. **Pro name.** The brief says both "GeoGames Pro" and "GeoSports Pro". This plan uses **GeoSports Pro**.
2. **Currency and trial.** Assumed $4.99 / $29.99 with a 7-day trial on yearly. Confirm, or drop the trial.
3. **Languages at launch.** Assumed English only. Latvian or others multiply the content work, because every clue and story must be rewritten, not just translated.
4. **How much sport.** Assumed two of five questions are sport and the rest history, culture and nature. A fully sports-only game is possible but narrows the audience.
5. **Who approves content.** Someone must check 5 questions a day. Is that you, or should the plan include an editor tool with a second reviewer?
6. **Domain and name check.** `geosports.app` is used as a placeholder. The name and domain need a trademark and App Store search before anything is published.
