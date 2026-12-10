# GeoSports — tech plan

Native SwiftUI app, Supabase backend, StoreKit 2. Same build and release pipeline as the other apps (GitHub Actions macOS runner → fastlane → TestFlight, ASC API for release steps).

## 1. Stack

| Area | Choice | Why |
|---|---|---|
| UI | SwiftUI, iOS 17+, `@Observable` | Small app, modern APIs, no UIKit needed except the map overlay |
| Map | MapKit `MKMapView` wrapped in `UIViewRepresentable` | SwiftUI `Map` cannot hide all labels and draw a custom base map; `MKMapView` with a custom tile-less overlay can |
| Backend | Supabase: Postgres, Auth, Edge Functions | Already used for Uzmini Cenu; row-level security and RPCs fit the anti-cheat rule |
| Auth | Anonymous account on first launch, upgrade with Sign in with Apple | No sign-in wall; streak survives a new phone once linked |
| Payments | StoreKit 2 + App Store Server Notifications v2 | No third-party SDK needed for two products |
| Push | APNs via an Edge Function, plus a local notification fallback | The reminder still works offline |
| Analytics | Own `events` table through one RPC | No third-party tracking, simpler privacy label |

## 2. Project layout

```
ios/
  GeoSports/
    App/                GeoSportsApp.swift, RootView.swift, AppState.swift
    DesignSystem/       Theme.swift (done), ArchivoFont.swift, States/
    Features/
      Welcome/          WelcomeView
      Today/            TodayView, SummaryView, ShareSheet, ShareCardRenderer
      Round/            RoundView, RoundModel (state machine), PitchMapView, StoryView
      Ranks/            RanksView, RanksModel
      Archive/          ArchiveView, CalendarGrid
      Pro/              PaywallView, Store.swift
      Me/               ProfileView, SettingsView, AccountPromptView, ReminderPromptView
    Core/
      API/              SupabaseClient.swift, RPC.swift (one typed function per RPC), Models.swift
      Game/             Scoring.swift (display only), Tier.swift, Streak.swift, DayClock.swift
      Storage/          LocalStore.swift (SwiftData: cached day, pending guesses, settings)
      Notifications/    Reminders.swift
    Resources/          Localizable.xcstrings, Assets.xcassets, Archivo font, land.geojson
  GeoSportsWidgets/     (v1.1)
  GeoSportsTests/       Scoring, tier, streak, day-clock, round state machine
supabase/
  migrations/           numbered SQL
  functions/            schedule-day, send-reminders, appstore-notifications
tools/
  content/              question import + validation scripts
```

**The pitch map (`PitchMapView`).** `MKMapView` with `mapType = .mutedStandard`, all points of interest off, then a full-world `MKTileOverlay`-style renderer with `canReplaceMapContent = true` that draws: mint sea, mint-2 stripes every 15° of longitude, white land polygons from a bundled Natural Earth 1:50m `land.geojson` (public domain, about 1 MB simplified), hairline coasts, and country borders from zoom level 4. Pin, answer dot and the great-circle line are standard annotations and an `MKGeodesicPolyline`. This gives native gestures with a fully branded, label-free map and no tile server.

**Archivo width.** The headline width (118) is a variable-font axis. `ArchivoFont.swift` builds the `UIFont` with `kCTFontVariationAttribute` for the `wdth` axis and exposes it as `Font`. If that slips, ship static "Archivo Expanded ExtraBold" instead; the look is the same.

## 3. Data model (Postgres)

| Table | Key columns | Notes |
|---|---|---|
| `profiles` | `id` (auth uid), `username` unique, `created_at`, `tz_offset_min`, `is_pro`, `pro_expires_at` | `is_pro` is written only by the App Store notification function |
| `places` | `id`, `clue`, `category`, `answer_name`, `country`, `lat`, `lon`, `radius_km`, `story_title`, `story`, `source_url`, `difficulty`, `status`, `lang` | `status`: draft, approved, retired. **Not readable by clients.** |
| `days` | `day` (date, pk), `number`, `place_ids` (5) | One row per calendar day |
| `packs` | `id`, `title`, `kind` (featured), `place_ids`, `publish_at`, `is_sample` | Featured rounds |
| `guesses` | `user_id`, `place_id`, `context` (daily, archive, pack, random), `context_key`, `lat`, `lon`, `distance_km`, `score`, `created_at` | Unique on (`user_id`, `context`, `context_key`, `place_id`) |
| `day_results` | `user_id`, `day`, `total`, `finished_at`, `on_time` | `on_time` = played on its own calendar day; only these count for boards and streak |
| `streaks` | `user_id`, `current`, `best`, `last_day`, `freezes` | Updated in `submit_guess` when the fifth daily guess lands |
| `friendships` | `user_id`, `friend_id`, `status` | Invite link or username |
| `events` | `user_id`, `name`, `props`, `at` | Analytics |

## 4. RPCs (the contract)

Every call the app makes is one function in `Core/API/RPC.swift` and one SQL function with the same name and `p_*` arguments.

| RPC | Returns | Rule |
|---|---|---|
| `get_day(p_day)` | number, 5 × {place_id, clue, category}, own progress | Never returns coordinates, names or stories for unanswered questions. Past days need Pro, except yesterday. |
| `submit_guess(p_place_id, p_context, p_context_key, p_lat, p_lon)` | distance, score, answer point, name, country, story, source | Computes distance and score on the server. Rejects a second guess for the same question. |
| `get_summary(p_day)` | five results, total, percentile, streak | Percentile only when ≥ 100 finished |
| `get_leaderboard(p_scope, p_period)` | rows + own rank | `world` scope needs Pro; friends' rows for today are hidden until the caller has finished today |
| `get_archive(p_month)` | per-day totals | |
| `get_pack(p_pack_id)`, `get_random_round()` | same shape as `get_day` | Pro, except sample pack |
| `set_username(p_username)`, `add_friend(p_code)`, `delete_me()` | | |
| `log_event(p_name, p_props)` | | |

## 5. Fair play

- **Answers never reach the phone before the guess.** `places` has no client read policy; `get_day` strips everything but the clue. The answer arrives only in the `submit_guess` response for that one question.
- **The server scores.** The app's `Scoring.swift` is used only to animate the count-up to the number the server returned.
- **One guess per question**, enforced by the unique key.
- **Local midnight.** The app sends its day as a date; the server accepts it only if it is within the range of dates that are "today" somewhere on Earth (UTC−12 to UTC+14) and not ahead of the device's stored `tz_offset_min` by more than a day. This stops playing tomorrow early by changing the clock by more than the real time-zone span.
- **Leaderboards** count only `on_time` results. World board entries above 4,900 on five or more consecutive days are flagged for review, not auto-banned.
- **Offline.** A round needs a connection, because the answer and story only come back from `submit_guess`. Offline, the Today tab shows the Offline state ("Connect to play today's five") and retries automatically. A guess that fails to send stays on screen as a placed pin with "Try again"; it is never lost and never scored locally.

## 6. Subscriptions

- Products: `pro.monthly` ($4.99), `pro.yearly` ($29.99, 7-day free trial), one subscription group.
- `Store.swift` loads products, listens to `Transaction.updates`, and exposes `isPro`.
- The server learns about Pro from App Store Server Notifications v2 (`appstore-notifications` function, signature verified) keyed by `appAccountToken` = profile id. Pro RPCs check the server flag, not the app's claim.
- Required for review: Restore button, Terms and Privacy links on the paywall, price and renewal terms next to the button, a subscription-management link in Settings.

## 7. Notifications

One reminder a day at the player's chosen local time, default 09:00. Scheduled as a repeating local notification, so it needs no server. The server push (v1.1) only replaces the text with streak-aware copy. No other notification types.

## 8. Privacy

Collected: username, scores, guesses, device time-zone offset, purchase status, app events. Linked to the account, used for app functionality and analytics, not used for tracking, no third-party SDKs. Privacy policy and terms pages are needed before submission. Account deletion is in Settings.

## 9. Build order

| Step | What | Done when |
|---|---|---|
| 1 | Project, design system, fonts, tab shell | `Theme.swift` preview matches the brand book |
| 2 | `PitchMapView` with pin drop and drag | Map shows branded world, no labels, 60 fps on iPhone 12 |
| 3 | Round state machine with fake data + tests | All transitions in `02-screens-spec.md` covered by unit tests |
| 4 | Backend: tables, `get_day`, `submit_guess`, 30 seed questions | A full day can be played against staging |
| 5 | Summary, share text and image, streak | Share output matches the spec exactly |
| 6 | Welcome, account, username, Sign in with Apple | New install to finished day without a sign-in wall |
| 7 | Ranks (friends), Me, Settings, reminder | |
| 8 | Pro: StoreKit, paywall, server notifications, archive, packs, random, world board | Sandbox purchase unlocks all four, expiry locks them |
| 9 | States, accessibility pass, localisation file | VoiceOver can complete a round |
| 10 | Content: 300 approved questions, 6 packs; TestFlight beta | 30 days scheduled ahead |
| 11 | App Store listing, privacy pages, submission | |

Rough size: steps 1–9 are about 5–7 weeks for one developer; content runs in parallel.

## 10. Risks

| Risk | Mitigation |
|---|---|
| Custom map renderer is slower than expected | Fall back to a single pre-rendered world image for zoom ≤ 3 and vector land above it |
| Content runs dry or has errors | 30-day buffer, two-person approval, an in-app "Report this question" link on the story screen |
| A clue has two defensible answers | Editor checklist; after launch, auto-flag questions whose guesses cluster around a second point |
| Subscription value feels thin | Featured packs weekly; world board gives daily players a reason to stay subscribed |
| Name conflict ("GeoSports") | Trademark and App Store search before any public use |
