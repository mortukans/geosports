# GeoSports: animation audit (device feedback round 1, 11 Dec 2026)

## Sources compared
1. **The design canvas** (`handoff/canvas/*.dc.html`, saved from the canvas artifact on 11 Dec). Every animation is written there as CSS `@keyframes` with exact timing and easing. I read all 19 animated boards. **The first build did not use these files**: they were only reachable through the canvas link in the README, and I did not open it.
2. `handoff/package/GeoSports/docs/03-motion-and-haptics.md`: the written motion spec. The first build used this, plus the starter Swift code.

**Why animations were missing in build 2:** they were missed, not technically blocked. The starter code had some motion, and I kept it. Most of the rest of the motion spec I left out to get a first build out, and I did not say so. That was a mistake.

## How it was checked
- Every item below is in code on `main` (build 3).
- **Simulator screenshots only.** Automated UI tests photograph each screen. A still photo shows the final layout and confirms nothing overlaps, but it cannot show timing, smoothness or frame rate.
- **No real-device check yet.** Motion feel, frame rate and haptics are unverified until you test on your phone.
- **Reduce Motion:** every new piece shows its end state at once and stops looping (`MotionEnv.loops`, `accessibilityReduceMotion`). This is in the code; it has not been checked by hand on a device.

Status key: ✅ implemented (in code, matches the canvas values) · 🔧 was broken, fixed · ➕ was missing, added · ≈ implemented but different from the design (reason given) · ⛔ not built (reason given)

## Onboarding (canvas `Onboarding.dc.html`)
| Moment | Canvas | Status |
|---|---|---|
| Splash: globe spins in | globeIn 1 s from 0.15 s, overshoot | ✅ (spring) |
| Splash: lime rings | ring 2.4 s, 0.8 s apart | ✅ |
| Splash: GEOSPORTS wipe | wipe 0.55 s at 1.0 s | ✅ |
| Splash: floodlights | swayL 3.2 s / swayR 3.6 s, −24° ↔ −6° | 🔧 both used 3.4 s; now 3.2/3.6 s |
| Splash: crowd wave | 2.8 s, 70 ms per column | ✅ |
| Splash: GET STARTED shine | every 2.6 s from 2 s | ➕ |
| Splash: tagline | — | Changed as you asked: "Plant your flag on the world of sport." only |
| Clue page: sports ticker | one strip, 9 s loop from 1 s, steps of 84 pt on cubic-bezier(.7,0,.3,1) | 🔧 rebuilt. It used to swap a single word with a move transition, which jerked and could draw outside the board. Now one clipped strip with the canvas easing. Unit test `testTickerSteps` checks the positions. |
| Clue page: 4 floating sport icons | pop then bob ±10 pt with tilt, 3.4 s | ➕ placed in the canvas corners |
| Clue page: label and board rise; clue card rises | rise 0.5 s at 0.1 s / 0.4 s | ➕ |
| Clue page: words fade up from blur | word 0.35 s, from 0.8 s, 90 ms apart | ✅ |
| Clue page: "Points to exactly one place" chip | pop 0.4 s at 2.2 s | ➕ |
| Clue page layout on small screens | — | 🔧 each page's art now sits on a fixed design-size stage that scales to the space left above the copy, so nothing can drift over the heading or text |
| Plant your flag: 6 s loop | tap ring, flag drop and squash, ripple, answer pop, chalk line, km tag, card up, banner wipe, digit flaps | ✅ ➕ tap ring added |
| Get the story | ticket slides 0.7 s, tiles flap 120 ms apart, card rises with overshoot, banner wipe at 1.3 s, text reveal at 1.5 s, run chip pop at 1.4 s | ➕ tile flaps, banner wipe and text reveal added (the rest was there) |
| Page copy | kicker and title rise 0.45 s at 0.05/0.12 s | ➕ |
| Sports chips | pop, 45 ms stagger | ✅ |
| Page change and progress fill | slide + spring | ✅ |

## Sign in (canvas `Login.dc.html`)
| Moment | Status |
|---|---|
| World circular wipe, flags planting in a 7 s loop | ✅ |
| Floodlights sway 3.4/3.8 s | 🔧 |
| Sheet springs up | ✅ |
| Title wipes in (0.5 s at 0.8 s) | ➕ |
| Body and buttons rise one by one (0.95–1.35 s) | ➕ |
| Live "flags planted today" counter (count) | ⛔ needs the server |
| Email and code screens (01f/01g) | ⛔ need the server |

## Today (canvas `Today.dc.html`)
| Moment | Status |
|---|---|
| Flag drops onto the Matchday number and flutters | ➕ |
| Header, hero card, bottom cards rise (0.15 / 0.3 / 0.5 s) | ➕ |
| KICK OFF shine (2.8 s from 1.2 s) | ➕ |
| Specials cards slide in from the right, staggered | ✅ |
| Cards scale 0.94 and turn up to 8° while scrolling | 🔧 rotation was missing |
| World Cup card: 16 host dots pop in, then pulse | ➕ at the canvas positions |
| Countdown seconds roll | ✅ |

## Special detail (canvas `Special.dc.html`)
| Moment | Status |
|---|---|
| Hero circular wipe | ✅ |
| A flag drops on each of the 16 host cities, 90 ms apart, with a ripple; opener and final bigger and lime | ➕ |
| Stamp with the event name on a ring, rotating 22 s | ➕ (was a plain dashed ring) |
| Label rises, title wipes in, teaser rows rise one by one | ➕ |
| PLAY THE SPECIAL rises and shines | ➕ |

## Round (canvas `Round.dc.html`)
| Moment | Status |
|---|---|
| Clue card enters | ✅ |
| Flag drop, squash, ripples, light haptic | ✅ |
| Pennant flutter | ✅ |
| LOCK IT IN press, dot loader, medium haptic | ✅ |
| Lock-in error: button shakes ±6 pt ×3, error haptic | ➕ |
| Camera fly 1.1 s | ✅ |
| Labels fade out for the fly, fade back in at the new zoom | ➕ (they used to vanish and pop back) |
| Answer spot pop, chalk line draw | ✅ |
| km tag wipes in after the line (0.35 s at 0.5 s) | ➕ |
| Sheet up, tier banner wipe, scoreboard flaps with haptic | ✅ |
| TOP BINS: one light sweep across the scoreboard, success haptic | ➕ |
| Perfect 1,000: three lime ripples, gold beams behind the score, success then heavy haptic | ➕ |
| **Next beside Read the story** | ➕ your request. On the last clue it reads FULL TIME. A double tap moves on only one clue (unit test and UI test check this). |
| Story text fades in 120 ms after the sheet | ➕ |
| Next clue: selection haptic | ➕ |
| Friends' pennants drop in | ⛔ no friends until the server |

## Full time (canvas `FullTime.dc.html`)
| Moment | Status |
|---|---|
| Two floodlight beams sweep, cross and fade (2.2 s) | ➕ |
| Total lands digit by digit as split-flap tiles, medium haptic | ≈ was a count-up; now the canvas flap |
| Result rows slide in from the left, 70 ms apart | 🔧 (rose from below) |
| Run chip: tally stroke draws, number flips to the new run, success haptic | ➕ |
| NEW BEST stamp rotates in (only when it is a new best) | ➕ |
| Special complete: stamp slams on with a dust ring and heavy haptic | ➕ dust ring and haptic added |
| **Share score** | ➕ your request: pinned at the bottom so it is always visible; opens the native share sheet with a 9:16 score card (1080 × 1920) and challenge text; works for guests; no username or place names; no link until the app is public |

## Share (canvas `Share.dc.html`)
| Moment | Status |
|---|---|
| In-app share sheet with a ticket that tilts in and a stub that tears | ≈ replaced by the native iOS share sheet at your request. The ticket now lives in the shared image. |

## Table, Archive, Me, Season Ticket
| Moment | Status |
|---|---|
| Table rows rise, staggered | ➕ |
| Your row pulses lime once | ➕ |
| Archive days pop in week by week | ➕ |
| Locked day shakes, then opens the paywall | ✅ |
| Extra time explained in one line | ➕ |
| Me: tier bars grow (0.7 s, staggered) | ➕ |
| Me: your flags blink slowly, out of step | ➕ |
| Season Ticket: floodlight beams sweep once (2.4 s) | ➕ |
| Season Ticket: benefits rise 0.3 / 0.5 / 0.7 s | ➕ |
| Season Ticket: plan cards scale on select | ✅ |
| Tab switch: content cross-fades (150 ms), pill slides | 🔧 cross-fade was missing |

## Feedback, reminder, save your run (canvas `Feedback`, `Reminder`, `SaveProgress`)
| Moment | Status |
|---|---|
| Shake prompt: phone icon rocks (−14°…12°, twice) | 🔧 was a generic bounce |
| Sent: flag drops with a ring, tick draws in the pennant, headline pops | ➕ |
| Reminder: the notification preview drops in | ➕ |
| Save your run: tally marks pop in | ➕ |

## Not built yet
- **Board 17 (offline):** flickering floodlights and the wave of dots. Offline is a simple card for now, because the game can't be offline until it has a server.
- **Board 18 (widgets):** planned for v1.1.
- **Sign-in counter and email/code screens:** these need the server.
- **Friends' pennants on the reveal:** these need the server.
