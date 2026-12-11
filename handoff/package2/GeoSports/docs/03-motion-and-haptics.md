# GeoSports: motion and haptics

Motion is the stadium coming alive: a thud when the flag lands, a scoreboard that flips, a TV graphic wiping in, floodlights at full time. Everything is short, physical and skippable. See board **B4** (press Replay motion) and the **03 Round** prototype.

## Principles

1. **Physical, not decorative.** Things drop, flip, wipe and settle. No floating blobs, no confetti, no glow.
2. **Fast.** Nothing blocks input longer than 1.2 s. A tap during any reveal animation skips to its end state.
3. **One hero per moment.** Planting = the flag. Reveal = camera, then score. Full time = floodlights.
4. **Reduce Motion** replaces moves with 200 ms cross-fades and turns off ripples, flutter, sweeps and flap rotation (numbers still count up as a fade).
5. **Haptics** follow the Haptics switch in Settings; all use `.sensoryFeedback`.

## Curves

| Name | SwiftUI |
|---|---|
| snap | `.spring(response: 0.25, dampingFraction: 0.7)` |
| settle | `.spring(response: 0.45, dampingFraction: 0.78)` |
| camera | `.timingCurve(0.65, 0, 0.35, 1, duration: 1.1)` (ease in-out, strong) |
| wipe | `.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.42)` |

## Onboarding and sign in

| Moment | Motion | Time | Haptic |
|---|---|---|---|
| Splash: globe | Scale 0.25 → 1 and rotate −140° → 0 with spring overshoot (response 0.8, damping 0.62) | 0.8 s from 0.15 s | `.impact(.medium)` when it lands |
| Splash: rings | Two lime rings scale 0.6 → 2.3 and fade, 0.8 s apart, loop | 2.4 s | – |
| Splash: wordmark | GEOSPORTS revealed by a left→right mask | 0.55 s from 1.0 s | – |
| Splash: floodlights | Beams sway −24° ↔ −6° (and mirrored), ease in-out, autoreverse | 3.2 / 3.6 s | – |
| Splash: crowd wave | 168 dots; each column rises 9 pt and brightens 0.32 → 1, 70 ms after the previous column | 2.8 s loop | – |
| Splash: GET STARTED | Rises at 1.6 s; a white shine sweeps across every 2.6 s | – | – |
| Page change | New page slides in from the trailing edge + fade; progress segment fills with a spring | settle | `.selection` |
| Clue: sport ticker | Board flips to the next sport (move up, 0.35 s, strong ease) every 1.5 s | loop | `.selection` per flip |
| Clue: words | Each word fades up 8 pt from blur 3 → 0, 90 ms apart | ~1.3 s | – |
| Clue: icons | Pop in (spring), then bob ±10 pt with a small tilt, 3.4 s, desynchronised | loop | – |
| Flag demo | 6 s loop: tap ring (0–13%), flag drop + squash (13–30%), lime ripple (20–36%), answer spot pop (38–48%), chalk line (46–58%), km tag (58–63%), score card up (60–68%), banner wipe (68–74%), digits flap 8 → 4 → 9 (70–80%), fade out (92–100%) | 6 s | none (no haptics in demos) |
| Story page | Ticket slides from the left (spring 0.7 s), tiles flap with 120 ms stagger, story card rises with overshoot at 0.55 s, banner wipes at 1.3 s, text reveals at 1.5 s, run chip pops at 1.4 s | ~2.2 s | `.success` once |
| Sports chips | Pop in with 45 ms stagger; tap toggles fill (snap) | – | `.selection` |
| Sign in: world | Circular wipe reveal 1.4 s; 10 flags plant in turn with ripples, 7 s loop | loop | – |
| Sign in: sheet | Springs up from the bottom at 0.35 s; title wipes in; buttons rise one by one (70 ms) | ~1.4 s | – |
| Code tiles | Each typed digit flaps in; the next tile has a lime outline | snap | `.selection` per digit |
| Code success | Lime flag drops on the last tile with ripple, "YOU'RE IN" pill pops | 0.6 s | `.success` |
| Code wrong | Tiles shake ±6 pt ×3 and clear | 0.3 s | `.error` |

## Today

| Moment | Motion |
|---|---|
| Globe enters | Scale 0.6 → 1 and rotate −25° → 0 with a spring (0.8 s, from 0.1 s) |
| Globe idle | Floats ±6 pt (5 s loop); shadow below scales 1 ↔ 0.86 with it; dashed orbit ring turns once per 40 s |
| Flag | Drops onto the globe at 0.8 s (squash, light haptic), lime ripple every 2.4 s |
| Text | Rises at 0.35 s; tier chip wipes in at 1.1 s |
| Ticket | Rises at 0.15 s; KICK OFF shine every 2.8 s |

## Specials

| Moment | Motion |
|---|---|
| Shelf enters | Cards slide in from the right with 100 ms stagger (spring) |
| Scrolling | Paging cards; off-centre cards scale 0.94 and turn up to 8° around Y (`scrollTransition`) |
| World Cup card | Host-city dots pop in one by one, then pulse (2.4 s, staggered) |
| Detail hero | Circular wipe reveals the atlas map of North America (states and countries labelled); a flag drops on each host city (90 ms stagger) with a white ripple; the stamp ring rotates (22 s) |
| Detail sheet | Rises; title wipes in; teaser rows rise one by one |
| Special complete *(spec only)* | On Full time the stamp slams onto the ticket: scale 1.6 → 1 with a −8° turn, a dust ring, `.impact(.heavy)` |

## The round

| Moment | Motion | Time | Haptic | Code |
|---|---|---|---|---|
| Clue card enters | Slides down 24 pt + fade, settle | 450 ms | – | – |
| Map idle (aiming) | Static. Pan and pinch freely; labels re-place every frame while you move (no animation on labels) | – | – | `AtlasMap` |
| Labels during the fly | Fade out as the camera starts (150 ms), fade back in at the new zoom when it lands (300 ms) | 1.1 s | – | `AtlasMap` |
| Plant | Flag drops from −110 pt, lands with 12% squash then settles; 2 lime ripples from the foot (0 → 46 pt, fade) | 380 ms + 600 ms ripples | `.impact(weight: .light)` on landing | `FlagPin` keyframes |
| Move flag | Old flag fades 120 ms, new one plants | 380 ms | light | `plantID += 1` |
| Flutter | Pennant skews ±4° on a 2.4 s sine while planted | loop | – | `TimelineView` |
| LOCK IT IN pressed | Button scale 0.97, label → dot loader | snap | `.impact(weight: .medium)` | `GSButtonStyle` |
| Camera fly | From current view to fit flag + answer (padding 80 pt, sheet height excluded) | 1.1 s camera | – | `MapModel.fly` |
| Answer spot | Pops in at end of fly: scale 0 → 1.15 → 1 | 300 ms | – | `AnswerSpot` |
| Chalk line | Trim 0 → 1 from flag to spot | 500 ms ease-out | – | `ChalkLine` |
| km tag | Fades + rises 6 pt at line midpoint, after the line | 200 ms | – | – |
| Friends' pennants | Drop in one by one, 60 ms stagger | 300 ms each | – | `FriendPennant` |
| Sheet rises | Bottom sheet up, settle | 450 ms | – | – |
| Tier banner | Lower-third wipes from left (mask), km-off tab follows 80 ms later | wipe 420 ms | – | `TierBanner` |
| Score | Count-up 0 → score over 900 ms (ease-out), each tile flaps (rotation3D X) as its digit settles, 80 ms stagger | 900 ms | `.impact(weight: .medium)` when final digit lands | `Scoreboard` |
| TOP BINS (950+) | Gold banner, plus a single floodlight sweep across the scoreboard | +500 ms | `.success` | – |
| Perfect 1000 *(spec only, not drawn on the canvas)* | Four tiles flip together to 1000, the flag turns gold, two floodlight beams cross behind the score, lime ripples ×3 from the flag | 1.2 s | `.success` then `.impact(weight: .heavy)` | – |
| Story | Sheet expands to large detent; text fades in 120 ms later | settle | – | – |
| Next clue | Sheet down, camera flies back to world, new clue card enters | 1.1 s | `.selection` | – |
| Error on lock in | Button shakes ±6 pt ×3 | 300 ms | `.error` | – |

## Full time

| Moment | Motion | Haptic |
|---|---|---|
| Enter | Two floodlight beams sweep from the top corners, cross and fade (1.4 s) | – |
| Total | Scoreboard counts to 4,215 (1.2 s) | medium on land |
| Stubs | Five ticket stubs slide up, 70 ms stagger, each with its tier colour edge | – |
| Run | Run chip flips 13 → 14 (flap) | `.success` |
| New best | Lime "NEW BEST" stamp rotates in −8° | `.success` |

## Elsewhere

| Where | Motion |
|---|---|
| Tab switch | Content cross-fade 150 ms; tab pill slides (matchedGeometryEffect), snap; `.selection` |
| Today countdown | Monospaced digits; seconds flip with `.contentTransition(.numericText())` |
| Paywall | Beams pulse slowly (6 s loop), plan cards scale 1.02 on select, snap; `.selection` |
| Table | Rows enter with 30 ms stagger; your row pulses lime once |
| Archive calendar | Days pop in by week; locked days shake ±4 pt on tap, then paywall |
| Loading | Dots ripple outward from the centre (opacity 0.12 → 0.6 → 0.12), 1.2 s loop |

## Feedback

| Moment | Motion | Haptic |
|---|---|---|
| Shake detected | Screenshot taken first (before any UI changes); sheet rises (medium detent); phone icon `symbolEffect(.bounce)` ×2 | `.impact(weight: .medium)` |
| Chip select | Fill Ink, snap | `.selection` |
| Send | Button → dot loader | – |
| Sent (14d) | Flag plants with ripples, tick draws in the pennant (trim 300 ms), headline rises | `.success` |
| Turn off from prompt | Sheet down, toast slides up from bottom for 2.5 s | `.selection` |
