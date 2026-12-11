# GeoSports: tech plan

Native SwiftUI app, Supabase backend, StoreKit 2. Same pipeline as the other apps (GitHub Actions macOS runner → fastlane → TestFlight).

## 1. Stack

| Area | Choice | Why |
|---|---|---|
| UI | SwiftUI, iOS 17+, `@Observable` | Modern APIs, keyframe animations, `sensoryFeedback` |
| Map | **Own vector atlas renderer** (`AtlasMap`, SwiftUI `Canvas`) from bundled Natural Earth data, not MapKit | Full control of colours and which labels show (MapKit would show street-level detail, its own labels, and can't use Equal Earth); works offline, no tile costs |
| Backend | Supabase: Postgres, Auth, Edge Functions, Storage | RLS and RPCs fit the anti-cheat rules |
| Auth | Anonymous on first launch; link Sign in with Apple, Google or email code (OTP) | Guests can play everything; signing in never loses the run |
| Payments | StoreKit 2 + App Store Server Notifications v2 | Two products, no SDK |
| Push | Local daily notification; server push (v1.1) only for streak-aware copy | Works offline |
| Analytics | Own `events` table via one RPC | No third-party tracking |

## 2. Project layout

```
GeoSports/
  App/              GeoSportsApp.swift, RootView.swift (tabs), AppState.swift
  DesignSystem/     Theme.swift ✓, Scoreboard.swift ✓, Components/ (Chip, Card, Ticket, DotLoader, Toast)
  Map/              AtlasMap.swift ✓, Markers.swift ✓
  Game/             Geo.swift ✓, RoundModel.swift ✓, Streak.swift, DayClock.swift
  Onboarding/       OnboardingView.swift ✓ (splash, 4 pages, sports picker)
  Auth/             LoginView.swift ✓ (Apple, Google, email code, guest), AuthModel
  Specials/         Specials.swift ✓ (model, shelf, card, detail, stamp)
  Features/
    Today/ Round/ FullTime/ Share/ Table/ Archive/ Paywall/ Me/ Settings/
  Feedback/         ShakeToReport.swift ✓, FeedbackForm.swift ✓
  Core/
    API/            SupabaseClient.swift, RPC.swift (one typed func per RPC), Models.swift
    Storage/        LocalStore.swift (SwiftData: cached day, pending flag, settings)
    Store/          Store.swift (StoreKit 2)
    Notifications/  Reminders.swift
  Resources/        Localizable.xcstrings, Assets.xcassets (icon, map art), atlas-110m.json, atlas-50m.json, labels.json, Fonts/
GeoSportsWidgets/   (v1.1)
GeoSportsTests/     Scoring, tiers, run/rain delay, day clock, RoundModel transitions, projection round-trip
supabase/           migrations/, functions/ (schedule-day, appstore-notifications, feedback-notify)
```
✓ = starter file included in this package.

## 3. The map (atlas with labels)

- **Projection:** Equal Earth (`Geo.swift`). The camera is `MapCamera(center: unit point, scale: points per unit)`; `worldZoom = scale / 181.8` matches the zoom numbers used on the canvas.
- **Data:** `atlas-110m.json` (world zoom, ~200 KB) and `atlas-50m.json` (zoom ≥ 1.6, ~1.9 MB, includes US state lines), both pre-projected to unit coordinates, each country with a colour index 0–5 chosen so neighbours differ, plus lakes (all at world zoom, those over 2,000 km² closer in). Source: Natural Earth via `world-atlas` and `us-atlas`, lakes from Natural Earth directly (public domain).
- **Borders:** Natural Earth draws some borders as they are controlled on the ground. `map/tools/fixes.mjs` changes four to the internationally recognised ones: Crimea is part of Ukraine, Western Sahara is one territory (separate from Morocco), Somaliland is inside Somalia, Northern Cyprus is inside Cyprus. Kosovo, Taiwan and Palestine are shown as Natural Earth has them. Rebuild with `map/tools/` (`node atlas.mjs && node export-ios.mjs`).
- **Drawing:** paths are built once in unit space; each frame applies one affine transform, so borders and coasts keep the same on-screen width at every zoom: sea `#E1EDEF` · land shadow 2.5 pt `#B3C9B3` · six country tints · white borders 1.2 pt · dashed white US state lines 0.8 pt (zoom ≥ 1.6) · coastline `#7FA383`.
- **Labels** (`labels.json`): 238 countries (label point + width), 50 US states, 412 cities in 5 tiers (0 = 16 core cities, 1 = 28 more world cities, 2 = capitals and very large cities, 3 = 1M+, 4 = other capitals), 38 seas with a minimum zoom. City names come from GeoNames (`all-the-cities`); check a few spellings before launch.
- **Style:** one quiet style for all names: ALL CAPS, letter-spaced, light grey-green with a soft white halo. Countries `#8C9C91` 10.5 pt semibold (11.5 when zoomed in), cities `#6F8176` 9.5 pt with a 4 pt dot `#8C9C91` (core cities 10 pt bold `#627469`), US states `#A6B4AA` 8.5 pt, seas `#8DADB3` 10 pt. No dark text, no ring markers.
- **Density by zoom** (`AtlasLabels.place`, identical to the canvas prototype; z = world zoom, 1 = whole world 1000 px wide):

  | Zoom | Shows |
  |---|---|
  | < 1.4 (world) | oceans, 16 core cities, countries wider than 130 pt on screen |
  | 1.4–2.4 | + tier-1 cities, countries wider than 90 pt |
  | 2.4–4 | + capitals (tier 2), every country whose name fits, US states, seas |
  | 4–8 | + cities over 1M (tier 3); cities are placed before countries |
  | ≥ 8 | + all remaining cities |

  Every label keeps a gap from other labels (14 pt at world view, 10 mid, 7 close) and 2 pt from reserved rects. City names try right, left, above, below their dot.
- **Reserved rects** passed by the round screen: clue card, bottom sheet, flag (and its pennant), answer spot, km tag, friends' pennants. So the answer's city name sits next to the answer, never under it.
- **Map styles** (Settings › Map style, `@AppStorage("mapStyle")`): `MapStyle.atlas` (default), `.paper`, `.pitch`. Each is an `AtlasStyle` palette in `AtlasMap.swift`: sea, land shadow (Paper uses a soft blur instead of the 2.5 pt offset), country fills (Atlas: six tints; Paper: white; Pitch: green with 14 pt mowed stripes at −35° clipped to the land), borders, state lines, coast and label colours (Pitch uses white labels with a dark green halo). Geometry, borders, lakes and label placement are identical. `map/tools/styles.mjs` renders the same styles as SVG for the canvas and the picker thumbnails.
- **During the fly** labels are hidden and come back at the new zoom (cheaper and calmer than moving 50 labels).
- **Markers** (flag, answer spot, friends' pennants, chalk line) are SwiftUI views placed with `camera.point(for:)`.
- **Accessibility:** the map is one element; announce "Flag planted in Argentina, near Buenos Aires" using the nearest label city and the country polygon under the flag.
- **Fair play note:** labels make it easy to find a named place, so clues must never contain the answer's name, and difficulty comes from the clue, not the map.

## 4. Data model (Postgres)

| Table | Key columns | Notes |
|---|---|---|
| `profiles` | `id` (auth uid), `username` unique, `created_at`, `tz_offset_min`, `is_pro`, `pro_expires_at`, `email` (from Apple, optional) | `is_pro` written only by the App Store function |
| `places` | `id`, `clue`, `sport`, `answer_name`, `place`, `lat`, `lon`, `radius_km`, `quip`, `story_title`, `story`, `source_name`, `source_url`, `difficulty`, `status` | **No client read policy** |
| `days` | `day` date pk, `number`, `place_ids` (5) | One per date |
| `packs` | `id`, `title`, `place_ids`, `publish_at`, `is_sample` | Friday packs |
| `specials` | `id`, `slug`, `title`, `sport`, `blurb`, `meta`, `style`, `art`, `pins` jsonb, `teasers` text[], `place_ids`, `publish_at`, `is_new_until` | Free event bundles, 5–10 places each |
| `stamps` | `user_id`, `special_id`, `total`, `earned_at` | Written when the last clue of a Special is locked |
| `profiles.sports` | text[] | From the onboarding picker; orders the Specials shelf |
| `guesses` | `user_id`, `place_id`, `context`, `context_key`, `lat`, `lon`, `distance_km`, `score`, `created_at` | Unique (`user_id`, `context`, `context_key`, `place_id`) |
| `day_results` | `user_id`, `day`, `total`, `finished_at`, `on_time` | Only `on_time` counts for tables and the run |
| `runs` | `user_id`, `current`, `best`, `last_day`, `rain_delays` | Updated when the fifth daily flag is locked |
| `friendships` | `user_id`, `friend_id`, `status` | Invite code |
| `feedback` | see §8 | |
| `events` | `user_id`, `name`, `props`, `at` | |

## 5. RPCs

| RPC | Returns | Rule |
|---|---|---|
| `get_day(p_day)` | number, 5 × {place_id, sport, clue}, own results so far | Never returns coordinates/answers for unlocked clues. Past days need Pro (yesterday free). |
| `submit_guess(p_place_id, p_context, p_context_key, p_lat, p_lon)` | shown km, score, answer lat/lon, name, place, quip, story, source, friends' flags for this clue | Server computes distance and score; rejects a second guess |
| `get_full_time(p_day)` | five results, total, percentile, run, friends' rank | Percentile only when ≥ 100 finished |
| `get_table(p_scope, p_period)` | rows + own row | `world` needs Pro; friends' today hidden until caller finished |
| `get_archive(p_month)` | per-day totals | |
| `get_pack(p_id)`, `get_random_round()` | same shape as `get_day` | Pro, except the sample pack |
| `get_specials()` | list for the shelf with own progress and stamp | Free. Ordered: new first, then the player's sports, then newest |
| `get_special(p_id)` | clues (no answers), own results | Free; guesses use `context = 'special'` |
| `set_sports(p_sports)` | | From onboarding and Settings |
| `merge_guest(p_guest_id)` | | Called after a sign-in that created a new user instead of linking: moves guesses, runs, stamps, feedback to the signed-in account |
| `live_count()` | flags planted today | For the sign-in screen; cached 60 s |
| `set_username`, `add_friend(p_code)`, `delete_me()` | | |
| `submit_feedback(...)` | ticket code | §8 |
| `log_event(p_name, p_props)` | | |

## 5b. Sign in

- **Guest first.** On first launch the app calls `signInAnonymously()`. Everything works as a guest.
- **Apple:** `SignInWithAppleButton`, request `.email`, pass the identity token and nonce to Supabase (`signInWithIdToken(.apple)`), linking it to the anonymous user (`linkIdentity`).
- **Google:** GoogleSignIn SDK for the ID token, then `signInWithIdToken(.google)` / `linkIdentity`. Use Google's official button artwork; the canvas draws a placeholder.
- **Email:** `signInWithOTP(email:)` with a custom email template that shows a 6-digit code (not a magic link), 10-minute expiry; `verifyOTP(type: .email)`. Code field uses `.textContentType(.oneTimeCode)`; resend after 30 s; 5 tries per code.
- **Same email on two methods:** Supabase links identities by verified email, so Apple (real email), Google and email code reach the same account. Apple "Hide my email" cannot match; the player can link more methods from Settings later.
- **New account on sign-in** (the address already belonged to an account on another phone): show "Welcome back. Keep this phone's run or your saved one?" and call `merge_guest` with the choice (keep the longer run, keep all guesses and stamps).
- **Sign out** in Settings returns to a fresh guest session.
- App Store rule: because Google sign-in is offered, Sign in with Apple must be offered too, with equal prominence (it's first).

## 6. Fair play

- Answers reach the phone only in the `submit_guess` response for that one clue.
- The server scores; `Scoring.result` in the app is used only for tests and animation.
- One guess per clue (unique key). Locked flags are final.
- Local midnight: the app sends its date; server accepts only dates that are "today" somewhere on Earth (UTC−12…+14) and within a day of the stored `tz_offset_min`.
- Tables count `on_time` results only. 4,900+ on five consecutive days is flagged for review.
- Offline: a round needs a connection. A failed lock-in keeps the flag on screen with TRY AGAIN, never scored locally.

## 7. Season Ticket (StoreKit 2)

| Product id | Display name | Price (EUR) | Offer |
|---|---|---|---|
| `pro.yearly` | Season Ticket | €29.99 / year | 7-day free trial (introductory offer, new subscribers) |
| `pro.monthly` | Matchday pass | €4.99 / month | – |

- One subscription group "Season Ticket". Yearly ranked higher.
- `Store.swift`: load products, listen to `Transaction.updates`, expose `isPro`, set `appAccountToken` = profile id on purchase.
- Server truth from App Store Server Notifications v2 (`appstore-notifications`, signature verified). Pro RPCs check the server flag.
- Show prices with `product.displayPrice`; show the trial line only if `isEligibleForIntroOffer`.
- Review requirements: Restore, Terms and Privacy on the paywall, renewal terms next to the button, manage subscription in Settings (`.manageSubscriptionsSheet`).

## 8. Feedback and shake to report

### Client

- **Setting:** `@AppStorage("shakeToReport")`, default `true`. Bound in three places: Settings › Help and feedback, the bug form, the feature form. They are the same key, so they always agree.
- **Shake detection:** `UIWindow.motionEnded(.motionShake)` override posts `.deviceDidShake` (`ShakeToReport.swift`). Apply `.shakeToReport(center)` once at the root view.
- On shake, if enabled and no form/prompt is open and ≥ 3 s since the last prompt: take a window snapshot **before** showing anything, then show the prompt sheet (14e). The current screen name comes from `FeedbackCenter.currentScreen`, set in each screen's `.onAppear`, and preselects the area chip.
- If a reveal camera fly is running, queue the prompt until it ends.
- "Turn off in Settings" in the prompt sets the key to `false` and shows a toast.
- Forms: `FeedbackForm(draft:)` covers bug (14b), feature (14c) and sent (14d). Minimum 10 characters, max 1,000. Up to 3 screenshots, JPEG quality 0.7, longest side 1,600 px.
- Drafts survive app backgrounding (keep in `FeedbackCenter`); a failed send shows "Couldn't send. Check your connection and try again." and keeps everything.

### Server

```sql
create table feedback (
  id           bigint generated always as identity primary key,
  ticket       text unique not null,            -- 'GS-' || lpad(id::text, 4, '0')
  user_id      uuid references auth.users,
  kind         text check (kind in ('bug','feature')),
  area         text,
  body         text check (char_length(body) between 10 and 1000),
  importance   smallint,                        -- feature only: 0 nice, 1 more, 2 must
  screen       text,                            -- where the shake happened
  via          text check (via in ('settings','shake')),
  image_paths  text[] default '{}',             -- storage bucket 'feedback' (private)
  device       jsonb,                           -- only if "Include device info" was on
  wants_reply  boolean default false,
  status       text default 'new',              -- new, triaged, planned, shipped, closed
  created_at   timestamptz default now()
);
```

- `submit_feedback(p_kind, p_area, p_body, p_importance, p_screen, p_via, p_image_paths, p_device, p_wants_reply)` returns the ticket. Rate limit: 10 per user per day.
- Storage bucket `feedback`, private, insert-only for the owner's folder `feedback/<uid>/…`, max 3 MB per file.
- `feedback-notify` Edge Function (database webhook on insert) emails the team with the ticket, body and signed image links. When `status` becomes `shipped` on a feature with `wants_reply`, it emails the player once.
- No client read policy on `feedback`.

## 9. Notifications

One local repeating notification at the chosen time (default 09:00). Permission asked only from board 16. Text: "Matchday 215 has kicked off. Five new places, about a minute. Keep the 14-day run going." Updated each evening from the last known run.

## 10. Privacy

Collected: username, email (if signed in with Apple, Google or email), sports picked in onboarding, scores, guesses, time-zone offset, purchase status, app events, and feedback the player sends (text, screenshots, device info if allowed). Linked to the account, not used for tracking, no third-party SDKs. Delete account removes everything including feedback images.

## 11. Build order

| Step | What | Done when |
|---|---|---|
| 1 | Project, fonts, Theme, tab shell | Theme previews match boards B2/B3 |
| 2 | Atlas map: data loading, drawing, labels, gestures, markers | Smooth pan/zoom on iPhone 13, labels never overlap, flag plants with haptic |
| 3 | RoundModel with fake API + tests | All stage transitions covered |
| 4 | Backend tables, `get_day`, `submit_guess`, 30 seed clues | Full Matchday playable on staging |
| 5 | Reveal motion, Scoreboard, TierBanner, story | Matches the 03 prototype side by side |
| 6 | Full time, share text and image, run | Share output matches spec |
| 7 | Onboarding (all animations), anonymous auth, sign in with Apple, Google, email code, guest merge | Install → onboarding → finished day; sign in on a 2nd phone shows the same run |
| 7b | Specials: tables, `get_specials`, `get_special`, shelf, detail, stamps | World Cup 2026 Special playable on staging; stamp shows on Me |
| 8 | Table (friends), Me, Settings, reminder | |
| 9 | Feedback forms, shake to report, `feedback` table, notify function | Shake on any screen → ticket email in the team inbox |
| 10 | Season Ticket: StoreKit, paywall, server notifications, archive, packs, random, world table | Sandbox purchase unlocks all, expiry locks |
| 11 | States, accessibility, Reduce Motion pass | VoiceOver can finish a Matchday |
| 12 | Content: 300 clues, 6 packs; TestFlight | 30 days scheduled |
| 13 | Store listing, privacy pages, submission | |

Rough size: 6–8 weeks for one developer for steps 1–11; content runs in parallel.

## 12. Risks

| Risk | Mitigation |
|---|---|
| 50m map too slow while flying on old phones | Use 110m during the fly and 50m when still; or cache a rendered image per zoom step |
| Labels give answers away | Clue rules (no names), editor checklist; optional no-labels expert mode later |
| Wrong or ambiguous clues | Two-person approval, "Report this question" on the story, auto-flag clues whose flags cluster around a second point |
| Shake triggers by accident (e.g. on a bus) | 3 s cooldown, easy "Turn off" in the prompt, default can flip to OFF if `feedback.via = 'shake'` cancels exceed 60% |
| Subscription value feels thin | Friday packs every week; world table gives daily players a reason to stay |
| Name conflict | Trademark and App Store search before launch |
