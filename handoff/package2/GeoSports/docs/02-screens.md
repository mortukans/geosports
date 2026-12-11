# GeoSports: screens

Board numbers match the canvas and the PNGs in `design/`. All screens are 390 × 844 pt artboards (iPhone 15/16); layouts are fluid, nothing is fixed to that size. Copy is in `05-strings.md`. Motion is in `03-motion-and-haptics.md`.

## Global rules

- **Background** Chalk `#F3F5EE`. Cards are Paper (white), radius 24, no shadows except floating elements (tab bar, round card, bottom sheet: 0 10 30 rgba(10,26,16,.12)).
- **Type:** headlines Big Shoulders Display Black, all caps, tight (line height 0.9). Body SF Pro. Numbers, labels and metadata SF Mono, labels uppercase with 1.3 pt tracking.
- **Buttons:** primary = Turf capsule 58 pt, white Big Shoulders 24 uppercase. Secondary = Ink capsule. Lime (Floodlight) is never a text colour on white; it's for the flag, new bests and the Season Ticket.
- **Tab bar:** floating glass capsule, 4 tabs: Today · Table · Archive · Me. Hidden during a round, on the paywall and on full-screen sheets.
- **Hit targets** ≥ 44 pt. Dynamic Type: body scales; display headlines scale with `relativeTo:` up to XXL, then wrap.
- **VoiceOver:** every board lists its labels below. The map is one element with a custom action "Plant flag at centre" and a rotor to move by 100 km steps.
- **Reduce Motion:** camera moves become cross-fades, flaps become a single fade, no ripples or floodlight sweeps.
- **No spinners.** Loading = dots rippling (board 17).

---

## B. Brand boards

| Board | Use it for |
|---|---|
| B1 Idea and logo | The concept, logo construction, lock-ups, clear space, don'ts |
| B2 Colour and score tiers | Palette with roles and contrast, the five tiers |
| B3 Type, numbers and voice | Type scale, the scoreboard number, the vocabulary, tone of voice |
| B4 Map, markers and motion | Atlas map with labels, flag, answer spot, chalk line, motion timeline (press Replay motion) |
| Map style | The three styles side by side; all three are offered in Settings › Map style (14f), Atlas is the default |

---

## 01 · Onboarding (interactive on the canvas: tap GET STARTED, NEXT, chips)

One flow, five pages. Boards 01a–01d are the same component opened on each page.

| Board | Page | What's on screen and how it moves |
|---|---|---|
| 01 | Kick-off splash | Turf with mowed stripes, two floodlights at the top corners whose beams sway (3.2/3.6 s, alternate). The dotted globe mark spins in from −140° and 25% scale with a spring overshoot; two lime rings pulse out of it forever. GEOSPORTS wipes in left→right (0.55 s at 1.0 s), tagline rises. The **crowd**: 6 rows × 28 dots doing a Mexican wave (2.8 s loop). GET STARTED (lime, with a shine sweep) and "Already playing? Sign in". |
| 01a | Read the clue | Sea-dot background. A split-flap board cycles FOOTBALL → TENNIS → FORMULA 1 → BOXING → CRICKET → ATHLETICS (1.5 s each). Four sport icons float and bob in the corners. The clue card writes itself word by word (90 ms per word, blur → sharp). "Points to exactly one place" chip pops. |
| 01b | Plant your flag | Atlas map of England and France with labels (Paris, Brussels, Amsterdam, Dublin…). 6 s loop: finger tap at Paris → flag drops with squash and lime ripple → answer spot pops at Wimbledon → chalk line draws → "328 KM" → score card slides up, ON TARGET wipes, 8-4-9 flips in tile by tile → everything fades, repeat. |
| 01c | Get the story | Full time ticket slides in tilted −7° with five tier tiles flipping; story card rises tilted 3° with the ON TARGET · 849 lower-third wiping in, text reveals line by line; "14-day run" chip pops. |
| 01d | What do you follow? | "OPTIONAL · 3 PICKED", title, note. 14 sport chips pop in one by one (45 ms stagger), tap to toggle (Ink + lime icon when on). CONTINUE. |

Shared chrome on 01a–01d: back button, 4-segment progress bar (fills with a spring), Skip (→ 01e). Swipe left/right also moves pages. Copy at the bottom: kicker, 52 pt title, body; NEXT button.

## 01e · Sign in

- Same stadium background as the splash. White world silhouette revealed with a circular wipe; flags keep planting on cities around the world (7 s loop) with ripples. Live line "31,408 FLAGS PLANTED TODAY" (real count from the server, refreshed on open).
- Bottom sheet springs up: **YOUR RUN, ON EVERY PHONE.** "Sign in to keep your run, your stats and your friends' table, wherever you play."
- Buttons: **Sign in with Apple** (system button, black) · **Continue with Google** (white, Google's official mark) · **Continue with email** (white, envelope).
- **Play as a guest** (text button) · "Guests keep their run on this phone only. By continuing you accept the Terms and Privacy policy."
- Shown after onboarding, from "Already playing? Sign in", and from Me/Settings for guests.

## 01f · Email (interactive: tap SEND CODE)

- Back, SIGN IN · STEP 1 OF 2, **WHAT'S YOUR EMAIL?**, "We'll send a 6-digit code. No passwords to remember."
- Email field focused with keyboard (email layout, Send key). SEND CODE enabled when the address is valid.

## 01g · Code

- SIGN IN · STEP 2 OF 2, **ENTER THE CODE.**, "Sent to … It works for 10 minutes."
- Six scoreboard tiles; each digit flaps in as typed (auto-fills from the Mail suggestion via `.oneTimeCode`). The next empty tile has a lime outline.
- On success a lime flag plants on the last tile, "YOU'RE IN. RUN SAVED." pops, then LET'S PLAY / auto-continue after 0.9 s.
- Wrong code: tiles shake, clear, "That code didn't work. Try again." Resend countdown 0:30, "Use a different email".

## 02 · Today

- **Top bar:** date (THU 10 DEC) and run chip ("13-day run").
- **Yesterday's best flag** (chosen option E; see the "Today options" board for A–D):
  - Left: a small globe (atlas colours, follows Settings › Map style) turned so the flag faces you, floating ±6 pt with a breathing shadow, a dashed orbit ring turning every 40 s with a small lime dot, the lime flag planted on yesterday's best guess with a ripple every 2.4 s.
  - Right: YESTERDAY'S BEST FLAG · **MONACO** · tier chip "TOP BINS · 991" (lower-third, wipes in) · "9 km off. Can you beat it today?" · "Matchday 213 ›".
  - Tap → that clue's reveal in the archive (read-only). Best = highest score yesterday; ties → fewer km.
  - No flag yesterday / new player: globe turned to the player's region with no flag, "YOUR FIRST FLAG GOES HERE" (new) or "NO FLAG YESTERDAY" + "Today's five are waiting."
  - After today's game it becomes TODAY'S BEST FLAG.
- **Today's five ticket:** TODAY'S FIVE · **MATCHDAY 214** (the matchday number lives here now) · "About a minute, no timer" · five sport icons · perforation · KICK OFF (shine sweep).
  - After playing, the ticket turns into a Full time card: score, five tier tiles, NEXT MATCHDAY countdown, SHARE.
- **SPECIALS · FREE** shelf: "The biggest moments in sport, as bundles of clues. A new one every month." Horizontal, paging cards 256 × 340 that slide in from the right with a stagger and tilt slightly as you scroll (`scrollTransition`).
  - Card: colourway (ink, gold, paper), event art (atlas map of the region in a rounded window, or a poster graphic), sport label, NEW chip, title, "16 host cities · 8 clues · 1 stamp", PLAY FREE (not started) or a progress bar "4/6".
  - The World Cup 2026 card's host-city dots pop in, then pulse.
  - Tap → 02b. "See all ›" → full list of Specials, newest first, with earned stamps.
- Yesterday row: MD 213 score (tap → archive day).
- Friends today: avatars of friends who played; "Scores show after you finish."
- States: not started · in progress ("Clue 3 of 5", button CARRY ON) · finished · offline (17).

## 02b · Special detail (World Cup 2026)

- Hero, 350 pt: atlas map of North America with country, state and sea names, revealed with a circular wipe; a flag drops on each of the 16 host cities in turn (90 ms stagger, ripples), the opener and final cities get bigger lime flags. A dashed stamp with the event name on a text ring rotates slowly in the corner (22 s).
- Back, SPECIAL · FREE chip.
- Sheet: FOOTBALL · JUNE–JULY 2026, **WORLD CUP 2026** (wipes in), blurb, "8 CLUES · 8,000 POINTS · 1 STAMP".
- Teaser list: Opening night · Canada kicks off at home · Five more host cities (3–7) · Final night. Never shows answers.
- PLAY THE SPECIAL (shine sweep) → the normal round (03) with the Special's clues; Full time shows "Special complete" and the stamp being stamped onto the ticket.
- "Free for everyone. Never changes your run or today's table."

## 03 · Round (interactive prototype on the canvas)

Layout from top:
1. Close (×), progress bar of five segments, "1/5".
2. **Clue card** (Paper, radius 24): label `CLUE 1 OF 5 · FOOTBALL`, clue in 20 pt semibold.
3. **Atlas map**, full screen behind everything. Labels (countries, cities, US states, seas) by zoom; see `04-tech-plan.md` §3.
4. Bottom: hint "Tap the map to plant your flag" → after planting, LOCK IT IN button.

Stages (the canvas shows each as its own board):

| Stage | Board | What's on screen |
|---|---|---|
| Aiming | 03a | World fitted to the screen. Pinch, pan, double-tap to zoom. |
| Planted | 04 | Flag at the tap point. Tap elsewhere to move it. LOCK IT IN enabled. |
| Submitting | – | Button shows the dot loader. Map frozen. |
| Revealed | 05 | Camera flies to fit flag + answer. Answer spot appears, chalk line draws, km tag at the middle of the line, friends' pennants (initials) appear. Bottom sheet: tier lower-third + km off, scoreboard score, THE ANSWER name and country, a one-line quip, READ THE STORY. |
| Story | 06 | Sheet rises to full: sport label, story title, 40–70 word story, source link, "Report this question", NEXT CLUE (or SEE FULL TIME after clue 5). |

Rules: one guess per clue; × asks "Leave Matchday 214? Your locked flags stay locked." Errors keep the flag planted and change the button to TRY AGAIN (17).

VoiceOver: clue is the first element; the map announces "Map. Double-tap to plant your flag at the centre. Flag planted near Buenos Aires" (reverse-geocoded country names only, no city).

## 07 · Full time

- Floodlight beams sweep once. Label FULL TIME · MATCHDAY 214.
- Total in scoreboard numbers **4,215** /5,000.
- Five ticket stubs, one per clue: sport, answer, km, score, tier colour edge.
- "Better than 81% of players today." Run chip 13 → 14 (flips).
- SHARE THE SCORE (primary). Friends' place: "2nd of 6 in your friends' table · Table →".
- NEXT MATCHDAY IN 11:24:06 (live countdown).
- First finish ever → 15 Save your run sheet. Third finish → 16 Reminder sheet.

## 08 · Share

- Share card preview: a ticket with logo, MATCHDAY 214, score, five tier tiles, run. No place names.
- Buttons: Copy text · Share image (system share sheet, 1080 × 1350 PNG).
- Text format in `01-product-plan.md` §4.

## 09 · Table: friends / 10 · Table: world

- Title TABLE, + Invite (share link with code).
- Segments: Friends | World (PRO chip). Period chips: Today · Week · Season.
- Rows: POS, avatar + name, run, PTS. Your row highlighted in Mint with a lime left edge.
- Friends' scores for today are hidden until you finish ("Finish today's five to see scores").
- World without Season Ticket: top rows blurred, card "THE WORLD TABLE · See the top 100 and exactly where you rank" + GET A SEASON TICKET.
- How scoring works lives at the bottom of the table (link).

## 11 · Archive and extra rounds

- Month calendar (DECEMBER 2026). Each day is a dot coloured by total: 4,000+, 2,500+, below, missed (outlined).
- Free: yesterday playable, other past days show a lock and open the paywall.
- EXTRA TIME section: Featured pack card (e.g. "World Cup hosts · 5 places · a new pack every Friday", PRO), free sample pack (FREE SAMPLE), Random round (PRO · UNLIMITED).
- Footnote: "Archive and extra rounds never change your run or today's table."

## 12 · Season Ticket (paywall)

- Turf hero with floodlight beams and a white world silhouette.
- Title SEASON TICKET · EVERY MATCHDAY. ANY TIME.
- Three benefits with icons: missed Matchdays, Friday packs and random rounds, the world table.
- Two plan cards: SEASON · YEARLY €29.99 a year · €2.50 a month · SAVE 50% (selected by default); MATCHDAY PASS · MONTHLY €4.99 a month.
- Button TRY 7 DAYS FREE (yearly) / CONTINUE (monthly).
- Terms line: "Free for 7 days, then €29.99 a year. Renews automatically. Cancel any time in Settings." Prices come from StoreKit `displayPrice`, never hard-coded.
- Restore · Terms · Privacy. Close (×) top-right always visible.

## 13 · Me

- Name, "Playing since March · Matchday 58", settings gear.
- STAMPS row (spec only, not drawn on the canvas): earned Special stamps (lime) and locked ones (dashed grey), "4 of 9".
- YOUR 290 FLAGS: mini atlas world with every flag you planted as lime dots.
- Stats grid: average, best day, current/best run, rain delays held, closest flag ("0 km · Wimbledon").
- HOW YOUR FLAGS LANDED: tier distribution bars.
- Best sport ("Tennis · avg 871"), per-sport list.
- Season Ticket banner for free players: GET A SEASON TICKET · 7 days free →.

## 14 · Settings

Grouped list on Chalk, back arrow to Me.

| Group | Rows |
|---|---|
| GAME | Daily reminder (time + switch) · Haptics (switch) · Map style (shows current, e.g. "Atlas ›" → 14f) |
| ACCOUNT | Username › · Signed in with Apple / Google / email (or "Guest · Sign in ›" → 01e) · Season Ticket (Active until… / Not active ›) |
| HELP AND FEEDBACK | 🐞 Report a bug › (→ 14b) · 💡 Request a feature › (→ 14c) · 📳 Shake to report (switch, default ON) · How scoring works › |
| LEGAL | Terms of use › · Privacy policy › · Delete account (red, confirms with an alert, then calls `delete_me`) |

Footnote under the list: "With Shake to report on, shake your phone anywhere in the app to report what's on screen."
Season Ticket row opens the paywall when not active, the system subscription management sheet (`manageSubscriptionsSheet`) when active.

## 14b · Report a bug

Opened from Settings (no screenshot attached) or from the shake prompt (screenshot of the screen attached). Full-screen cover with back/close.

- Title REPORT A BUG. Intro: "Tell us what went wrong. Your screen and device details help us fix it fast."
- WHERE DID IT HAPPEN? chips: Round and map · Reveal and story · Full time · Table · Archive · Season Ticket · Other. Preselected from the screen the player was on when shaking.
- WHAT HAPPENED? text field, 1,000 characters, counter. Placeholder: "The km tag covered the answer marker when my flag was very close to it."
- Screenshots: thumbnail(s) with remove (×), "+ Add screenshot" (PhotosPicker, screenshots album), max 3.
- Switches: Include device info (shows "v1.0 (42) · iOS 18.2 · iPhone") · Reply to me by email ("We use your Sign in with Apple email"; disabled with a hint if no Apple ID is linked) · **Shake to report** ("Shake anywhere to open this page") bound to the same setting as in Settings.
- SEND REPORT enabled at 10+ characters. On success → 14d.

## 14c · Request a feature

- Title REQUEST A FEATURE. Intro: "What would make your daily five better? Every idea is read by a person."
- WHAT'S IT ABOUT? chips: Gameplay · New sports · Stories · Table and friends · Season Ticket · Other.
- YOUR IDEA text field (placeholder: "A weekly Formula 1 pack: circuits, first races, famous corners.").
- Importance segmented control: Nice to have · I'd play more · Must have.
- Switches: Tell me when it ships ("One email, only if we build it") · **Shake to report** ("Shake anywhere to report or suggest").
- SEND IDEA → 14d.

## 14d · Sent

- The flag plants itself with a tick in the pennant, ripples.
- Headline **THANKS. IT'S ON THE TEAM SHEET.** Body: "We read every report. If you asked for a reply, we'll email you."
- Ticket chip `TICKET GS-0417`.
- DONE (Ink) returns to where the player came from (Settings, or the screen they shook on).

## 14e · Shake to report (prompt)

Appears when Shake to report is ON and the phone is shaken anywhere (except during the camera fly on the reveal; queued until it ends).

- Bottom sheet, medium detent, over the dimmed current screen.
- Shaking-phone icon (bounces twice), title **SPOTTED SOMETHING?**, line "Report what's on screen".
- Thumbnail of the screenshot just taken.
- Buttons: REPORT A BUG (primary) → 14b with screenshot · Request a feature (secondary) → 14c · Cancel.
- Small link: "Turn off in Settings" → turns the switch off immediately and shows a toast "Shake to report is off. Turn it back on in Settings."
- Not shown while a feedback form is already open, or within 3 s of the last prompt.

## 14f · Map style (interactive on the canvas: tap a style)

- Back to Settings. Title **MAP STYLE**, "How the map looks in every round. Change it any time."
- Preview card 270 pt: Europe at zoom 4 with a flag planted in Paris, the answer spot at London and the chalk line. Uses the real `AtlasMap` (not interactive), so it always matches the game. Cross-fades (350 ms) when the style changes. Chip bottom-left shows the style name.
- Three cards: thumbnail · name · one line · radio (lime with a tick when chosen; chosen card gets a 2 pt Ink border).
  - **ATLAS** `DEFAULT` · "Every country its own soft tint. The easiest to read."
  - **PAPER** · "White land on a soft green sea. Calm and minimal."
  - **PITCH** · "Mowed-grass land with chalk borders. The most sport."
- Tapping saves at once (`@AppStorage("mapStyle")`), `.selection` haptic. Every map in the app (round, reveal, Specials, Me, onboarding demo if rendered live) uses it from the next frame.
- Footnote: "Place names, flags and scores work the same in every style."

## 15 · Save your run (guests, after first finish)

Shown only to guests. Sign in with Apple is the main button; "More ways to sign in" opens 01e.


- Big score at top, KEEP YOUR RUN SAFE.
- USERNAME field with live availability ("Available" / "Taken"), 3–16 chars, letters, digits, underscore.
- Sign in with Apple button. "Not now". "You can keep playing without an account."

## 16 · Daily reminder (after third finish)

- Preview of the notification on a lock screen. Title WANT A DAILY NUDGE?
- "One notification a day, at the time you pick. Nothing else, ever."
- Time chips 07:30 · 09:00 · 12:30 · Other (wheel). TURN ON REMINDER triggers the system permission. Later.

## 17 · States

| State | Copy | Action |
|---|---|---|
| Offline | THE FLOODLIGHTS ARE OUT. Connect to play today's five. | Try again; retries in background |
| Run ended | Run ended at 14 days. No rain delay left. Your best stays 31. | Kick off |
| Flag didn't send | Your flag didn't reach us. It's still planted. | LOCK IT IN again |
| Loading | Dots ripple. No spinners. | – |

## 18 · Widgets (v1.1)

Small: run + today's state, tap → today. Medium: score and tiles after playing, KICK OFF before. Lock screen: circular run counter and one-line status. Never shows place names. Refresh at local midnight and when a round finishes.
