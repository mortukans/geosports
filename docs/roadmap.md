# GeoSports roadmap

Ideas and possible future work, not committed to a release yet. Newest first.

## Later / maybe

### RevenueCat for the Season Ticket
Today the Season Ticket (yearly + monthly, group 22693817) runs on StoreKit 2 directly (`app/GeoSports/Core/Shop.swift`);
there is no server-side record of who is Pro.

Moving to RevenueCat would give:
- a revenue dashboard: active subscribers, trials, conversions, renewals, churn;
- Pro status on the backend via webhook -> Supabase (e.g. `profiles.is_pro`), so tables could show a Pro badge
  and the weekly report could count subscribers;
- paywall offerings and price experiments changed remotely, without a new build.

Work: add the `purchases-ios` SPM package, a RevenueCat project with the App Store Connect API / in-app purchase key,
products and an entitlement (`season_ticket`), replace `Shop.swift` with `Purchases`
(entitlement check, purchase, restore), keep `AppState.isPro` as the single switch for ads and content,
and optionally a webhook Edge Function that writes Pro status to Supabase.

### Content: next batch of Matchdays
The current 90 Matchdays run out in mid-March 2027; the next batch has to be prepared and checked before then.

### AdMob numbers in the weekly report
Ad impressions and earnings in the Tuesday email (needs AdMob API access via Google OAuth).
