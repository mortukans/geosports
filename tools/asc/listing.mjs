// App Store listing for GeoSports 1.0.0 (idempotent: PATCHes whatever exists).
//   node tools/asc/listing.mjs            → text, categories, age rating, review details
// URLs (support / privacy / marketing) are set only when SITE is reachable, so a dead link never goes to review.
import { asc } from './client.mjs';

const VERSION = '1.0.0';
const SITE = 'https://mortukans.github.io/geosports-site';
const LOCALE = 'en-GB';

const SUBTITLE = 'Daily sport geography game';
const PROMO = 'Five sport clues a day. Plant your flag where it happened, see how close you got, and read the true story behind every place.';
const KEYWORDS = 'sports,geography,quiz,trivia,map,daily,football,olympics,stadium,world cup,tennis,cricket,f1,pin';
const DESCRIPTION = `Plant your flag on the world of sport.

Every day GeoSports gives you five clues about famous places in sport: the city that hosted the first World Cup final, the town where the oldest tennis tournament began, the circuit that crosses over itself. Read the clue, tap the map where you think it happened, and lock it in. The closer your flag, the more points, up to 1,000 a clue.

Then get the story. Every answer comes with a short, true story about the place, written from public sources and linked so you can read more.

HOW IT WORKS
• Five clues a day, about a minute, no timer
• Tap the map to plant your flag, pinch to zoom, lock it in
• Score up to 5,000 points a Matchday
• Keep your daily run going

PLAY WITH FRIENDS
• Share your score card after every Matchday
• Add friends with a code and see who knows the world of sport best on the daily, weekly and season tables

SPECIALS
Themed bundles for the biggest moments in sport: the World Cup 2026 host cities, Ali's big nights, legendary cycling climbs, cricket's great grounds, the Marathon Majors, Formula 1 title deciders and the Olympic Winter Games. Play them free and collect a stamp for each.

SEASON TICKET (OPTIONAL)
The daily game is free, every day, with a small banner ad on the clue screen. The Season Ticket removes all ads and unlocks every past Matchday in the archive, featured packs, random rounds and the world table. Yearly (with a free trial) or monthly, auto-renewing, cancel any time in your Apple Account settings.

Play as a guest, or sign in with Apple to keep your run on every phone.

Terms of Use: ${SITE}/terms.html
Privacy Policy: ${SITE}/privacy.html`;

const WHATS_NEW = undefined; // not allowed on a first version
const REVIEW_NOTES = `GeoSports is a daily sport-geography game. No account is needed: on the welcome screen tap "Get started", go through the short intro, then "Play as a guest".

Main flow: Today → KICK OFF → tap the map to plant a flag → LOCK IT IN → Next (or Read the story). After five clues you see Full time and can share the score.

Sign in with Apple is optional (Me → Keep your run safe). Account deletion: Me → Settings (gear) → Delete account.

Season Ticket (auto-renewable subscriptions lv.geosports.app.pro.yearly and lv.geosports.app.pro.monthly): Me → Get a Season Ticket, or tap an older day in Archive. It unlocks past Matchdays, packs, random rounds and the world table. The daily game is always free.

Facts in clues and stories come from Wikipedia; each story links to its source.`;

const app = (await asc('GET', '/apps?filter[bundleId]=lv.geosports.app')).data[0];
const siteUp = await fetch(`${SITE}/privacy.html`).then(r => r.ok).catch(() => false);
console.log('site reachable:', siteUp);

// version: string must match the builds (1.0.0)
let ver = (await asc('GET', `/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=5`)).data.find(v => v.attributes.appStoreState === 'PREPARE_FOR_SUBMISSION');
if (ver.attributes.versionString !== VERSION) {
  ver = (await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id, attributes: { versionString: VERSION } } })).data;
  console.log('version renamed to', VERSION);
}
await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id,
  attributes: { copyright: '2026 Mārtiņš Mortukāns', releaseType: 'MANUAL' } } });

// version text
const vl = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const vAttrs = { description: DESCRIPTION, keywords: KEYWORDS, promotionalText: PROMO };
if (siteUp) { vAttrs.supportUrl = `${SITE}/`; vAttrs.marketingUrl = `${SITE}/`; }
await asc('PATCH', `/appStoreVersionLocalizations/${vl.id}`, { data: { type: 'appStoreVersionLocalizations', id: vl.id, attributes: vAttrs } });
console.log('version text set', KEYWORDS.length, 'keyword chars,', DESCRIPTION.length, 'description chars');

// app info: subtitle, privacy URL, categories
const info = (await asc('GET', `/apps/${app.id}/appInfos`)).data.find(i => (i.attributes.appStoreState ?? i.attributes.state) !== 'READY_FOR_DISTRIBUTION');
const il = (await asc('GET', `/appInfos/${info.id}/appInfoLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const iAttrs = { subtitle: SUBTITLE };
if (siteUp) iAttrs.privacyPolicyUrl = `${SITE}/privacy.html`;
await asc('PATCH', `/appInfoLocalizations/${il.id}`, { data: { type: 'appInfoLocalizations', id: il.id, attributes: iAttrs } });
await asc('PATCH', `/appInfos/${info.id}`, { data: { type: 'appInfos', id: info.id, relationships: {
  primaryCategory: { data: { type: 'appCategories', id: 'GAMES' } },
  primarySubcategoryOne: { data: { type: 'appCategories', id: 'GAMES_TRIVIA' } },
  primarySubcategoryTwo: { data: { type: 'appCategories', id: 'GAMES_SPORTS' } },
  secondaryCategory: { data: { type: 'appCategories', id: 'SPORTS' } } } } });
console.log('subtitle + categories set (Games › Trivia, Sports; secondary Sports)');

// age rating: a quiz with no objectionable content → 4+. Apple mixes string levels and booleans; the field set
// changes over time, so answer every field the declaration has ("NONE" / false by type).
{
  const decl = (await asc('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data;
  const skip = ['kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride', 'developerAgeRatingInfoUrl', 'gracRatingClassificationNumber'];
  const attrs = Object.fromEntries(Object.keys(decl.attributes).filter(k => !skip.includes(k)).map(k => [k, 'NONE']));
  for (let t = 0; t < 40; t++) {
    try { await asc('PATCH', `/ageRatingDeclarations/${decl.id}`, { data: { type: 'ageRatingDeclarations', id: decl.id, attributes: attrs } }); console.log('age rating answered (4+)'); break; }
    catch (e) {
      const bools = [...e.message.matchAll(/attribute '(\w+)'\. Expected a BOOLEAN/g)].map(m => m[1]);
      if (!bools.length) { console.log('age rating:', e.message.slice(0, 300)); break; }
      for (const k of bools) attrs[k] = k === 'advertising';   // AdMob banner for free players
    }
  }
}

// content rights: no third-party content needing rights (facts written from Wikipedia, own art)
try { await asc('PATCH', `/apps/${app.id}`, { data: { type: 'apps', id: app.id, attributes: { contentRightsDeclaration: 'DOES_NOT_USE_THIRD_PARTY_CONTENT' } } }); console.log('content rights set'); }
catch (e) { console.log('content rights:', e.message.slice(0, 200)); }

// review details: contact copied from the owner's other app, notes, no demo account (guests play)
const uz = (await asc('GET', '/apps/6816056345/appStoreVersions?limit=1')).data[0];
const contact = (await asc('GET', `/appStoreVersions/${uz.id}/appStoreReviewDetail`)).data.attributes;
const rAttrs = { contactFirstName: contact.contactFirstName, contactLastName: contact.contactLastName, contactPhone: contact.contactPhone,
  contactEmail: contact.contactEmail, demoAccountRequired: false, notes: REVIEW_NOTES };
let rd = null;
try { rd = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data; } catch { /* none yet */ }
if (rd) await asc('PATCH', `/appStoreReviewDetails/${rd.id}`, { data: { type: 'appStoreReviewDetails', id: rd.id, attributes: rAttrs } });
else await asc('POST', '/appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: rAttrs, relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
console.log('review details + notes set');
