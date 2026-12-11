# GeoSports content notes (90-day schedule)

Generated content lives in `app/GeoSports/Resources/content.json`; it is built from the files in `tools/content/` and checked by `tools/validate-content.mjs` (result: `OK: 510 places, 90 days, 7 specials, 2 packs - all checks passed`).

## Totals

| | Before | Now |
|---|---|---|
| Places | 111 | 510 |
| Daily schedule | 16 days (80 clues) | 90 days (450 clues) |
| New daily clues (days 17–90) | – | 370 |
| Specials | 3 | 7 (4 new, 29 new special clues) |
| Packs | 2 | 2 (unchanged) |

Days 1–16, all 111 launch places, the three launch specials (only `isNew` changed to `false`) and both packs are unchanged (`node tools/content/report.mjs` checks this).

## New specials

| id | Title | Sport | Style | Poster | Clues | isNew |
|---|---|---|---|---|---|---|
| cricket-great-grounds | Cricket's great grounds | Cricket | turf | 22yd | 7 | false |
| marathon-majors | The Marathon Majors | Athletics | gold | 42.2 | 7 | false |
| f1-title-deciders | Formula 1 title deciders | Formula 1 | ink | 1976 | 7 | false |
| olympic-winter-games | Olympic Winter Games | Winter sports | paper | 1924 | 8 | **true** (newest, last in the list) |

`world-cup-2026` and the other launch specials are now `isNew: false`.

## Distribution

Continents, all 90 days (450 clues): Europe 143 (32%), North America 95 (21%), Asia 70 (16%), Africa 50 (11%), South America 46 (10%), Oceania 46 (10%).
Continents, new days 17–90 (370 clues): Europe 109 (29%), North America 79 (21%), Asia 60 (16%), Africa 43 (12%), South America 41 (11%), Oceania 38 (10%).
Every day has 5 different sports and at least 3 continents (average 3.6); no day has more than 2 answers from one continent or 2 from one country.

Sports, all 90 days: Other 67, Football 65, Athletics 37, Cricket 32, Winter sports 28, Motorsport 27, Formula 1 24, Olympics 20, Tennis 20, Golf 20, Baseball 20, Rugby 19, Basketball 17, Cycling 16, Boxing 15, Swimming 14, Ice hockey 9.
("Other" covers horse racing, sailing, surfing, rowing, mountaineering, sumo, Muay Thai, snooker, chess, Gaelic games, badminton, Commonwealth/Asian/Pan American Games etc.)

Difficulty per slot follows `[1-2],[3],[3],[4-5],[2]` on every day.

## Validator changes (`tools/validate-content.mjs`)

- `DAY_COUNT` 16 → 90; `LEGACY_DAYS = 16`.
- New location-reuse rule (replaces the old "same venue / 250 m" rule): two daily answers closer than `REUSE_KM = 25` km are the same location. A location may be used at most `MAX_REUSE = 3` times, and never within `MIN_REUSE_GAP = 21` days of another use. Pairs where both clues are in the frozen launch days 1–16 are grandfathered (the launch schedule already had London four times in eight days, Tokyo twice, etc.).
- No clue text may repeat anywhere (days, specials, packs).
- Only the newest special (last in the list) may have `isNew: true`.
- CONTINENT table extended with the new countries (Ecuador, Venezuela, Guyana, Hong Kong, Macau, Pakistan, Bangladesh, Nepal, Bhutan, Thailand, Malaysia, Indonesia, UAE, Bahrain, Saudi Arabia, Kazakhstan, Mongolia, Ethiopia, Eritrea, Tunisia, Algeria, Ghana, Nigeria, Cameroon, Mozambique, Zimbabwe, Botswana, Uganda, Lesotho, Ivory Coast, Namibia, Tanzania, Tonga, Samoa, Papua New Guinea, Nauru, Netherlands, Denmark, Iceland, Poland, Czech Republic, Slovakia, Hungary, Serbia, Bosnia and Herzegovina, Trinidad and Tobago, Puerto Rico, Panama, Barbados and a few spares).

## How the content was made and checked (`tools/content/`)

- `batches/b*.txt` (daily pool) and `batches/s*.txt` (special clues) hold each place plus `V:` check strings.
- `verify.mjs` fetches every source article (and coordinate article) from the English Wikipedia API, requires every check string (key years, numbers, names) to appear in the article text, takes lat/lon from the article's Wikipedia coordinates and writes `*.resolved.json`. `audit.mjs` lists any number in a clue/story that does not appear in the article.
- Coordinates come from the venue article's primary coordinates; where the venue article had none, from its infobox `{{coord}}` (lahore-1996, rajadamnern-1945, phillip-island-1989, quito-atahualpa, wilt-100-hershey, san-mames, targa-florio, nurburgring-green-hell, fifa-zurich, kilimanjaro-1889, mestalla-valencia, f1d-adelaide-1986) or, for people and events without a venue article, from the town/city article.
- `build.mjs` schedules days 17–90 (deterministic seed 17) and writes content.json in the house format; `report.mjs` prints the figures in this file; `stats.mjs` shows the pool; `regrade.py` records the difficulty review.
- Fetched pages are cached outside the repo (system temp folder) and were only used as data.

## Reused locations (daily answers within 25 km, with day numbers)

Pairs that are both in days 1–16 are grandfathered launch content.

- Montevideo (montevideo-1930, day 1); Montevideo (parque-central-1930, day 44)
- Marathon (marathon-490bc, day 1); Athens (athens-2004, day 49)
- Mexico City (mexico-city-1968, day 1); Mexico City (mexico-city-f1, day 22); Mexico City (azteca-1986, day 71)
- Wimbledon (wimbledon-1877, day 1); Wembley (wembley-1966, day 2); London (lords-1814, day 7); Twickenham (twickenham-1907, day 8)
- St Andrews (st-andrews-1764, day 2); Carnoustie (carnoustie-1999, day 43); St Andrews (swilcan-bridge, day 90)
- Suzuka (suzuka-1962, day 2); Suzuka (suzuka-8-hours, day 26)
- Johannesburg (ellis-park-1995, day 2); Johannesburg (wanderers-438, day 37); Johannesburg (gary-player-joburg, day 76)
- Hoboken (hoboken-1846, day 2); New York City (flushing-meadows-1968, day 8); Harlem (rucker-park-1950, day 10)
- Melbourne (mcg-1877, day 3); Melbourne (melbourne-park-1988, day 11); Melbourne (melbourne-cup-1861, day 73)
- Springfield (springfield-1891, day 3); Springfield (naismith-hof, day 27)
- Monaco (monaco-1929, day 3); Roquebrune-Cap-Martin (roquebrune-1928, day 16); Monaco (monte-carlo-rally, day 40)
- Indianapolis (indianapolis-1909, day 4); Indianapolis (hinkle-fieldhouse, day 82)
- Oslo (holmenkollen-1892, day 4); Oslo (bislett-games, day 26)
- Kolkata (eden-gardens-2001, day 5); Kolkata (mohun-bagan-1911, day 48)
- Lake Placid (lake-placid-1980, day 5); Lake Placid (lake-placid-1932, day 77)
- Monza (monza-1922, day 6); Milan (milan-2026, day 45); Milan (san-siro, day 68)
- Auckland (eden-park-1987, day 6); Auckland (americas-cup-auckland, day 67)
- Tokyo (tokyo-dome-1990, day 6); Tokyo (ryogoku-1985, day 12); Tokyo (tokyo-2021, day 83)
- Badalona (badalona-1992, day 6); Barcelona (camp-nou-1957, day 9)
- Paris (roland-garros-1928, day 6); Paris (champs-elysees-1975, day 9); Saint-Denis (stade-de-france-1998, day 39)
- Seoul (seoul-2002, day 7); Seoul (seoul-1988, day 30); Seoul (kukkiwon-seoul, day 74)
- Buenos Aires (bombonera-1940, day 8); Buenos Aires (river-plate-1978, day 31); Buenos Aires (palermo-polo, day 60)
- Stockholm (stockholm-1956, day 8); Stockholm (stockholm-1912, day 77)
- Berlin (berlin-1936, day 9); Berlin (berlin-2006, day 79)
- São Paulo (interlagos-1991, day 9); São Paulo (pacaembu-museum, day 34); São Paulo (sao-silvestre-1925, day 76)
- La Paz (la-paz-2009, day 10); Chacaltaya (chacaltaya, day 64)
- Chamonix (chamonix-1924, day 12); Chamonix (mont-blanc-1786, day 72)
- Beijing (beijing-2008, day 13); Beijing (shougang-2022, day 35); Beijing (beijing-bolt-2008, day 82)
- Glasgow (hampden-1937, day 13); Glasgow (celtic-park-paradise, day 81)
- Vienna (vienna-2019, day 14); Vienna (vienna-euro-2008, day 35)
- Montreal (montreal-1875, day 14); Montreal (nadia-montreal-1976, day 38); Montreal (villeneuve-circuit, day 80)
- Prestwick (prestwick-1860, day 14); Troon (troon-postage-stamp, day 37)
- Pasadena (rose-bowl-1999, day 14); Los Angeles (kobe-81, day 40); Los Angeles (dodger-stadium, day 89)
- St. Moritz (st-moritz-1928, day 15); St. Moritz (cresta-run, day 41)
- Cape Town (newlands-2024, day 15); Cape Town (cape-town-cycle-tour, day 87)
- Lisbon (lisbon-1967, day 15); Estoril (estoril-1985, day 40); Lisbon (benfica-luz, day 64)
- Singapore (singapore-2008, day 15); Singapore (singapore-yog-2010, day 39)
- Bondi Beach (bondi-icebergs-1929, day 16); Sydney (dawn-fraser-balmain, day 57); Sydney (wilkinson-2003, day 88)
- Santiago (santiago-1962, day 17); Santiago (santiago-2023, day 79)
- Delhi (kumble-delhi-1999, day 18); New Delhi (delhi-1951, day 49)
- Toronto (hockey-hall-of-fame, day 18); Toronto (maple-leaf-gardens, day 43); Toronto (blue-jays-1992, day 75)
- Rio de Janeiro (pele-1000-maracana, day 20); Rio de Janeiro (rio-2016, day 41)
- Sheffield (crucible-snooker, day 21); Sheffield (sheffield-fc-1857, day 42)
- Perth (waca-perth, day 22); Perth (hopman-cup-perth, day 86)
- Hong Kong (hong-kong-sevens, day 23); Hong Kong (happy-valley-1845, day 69)
- Chicago (wrigley-1914, day 24); Chicago (united-center-jordan, day 47)
- Dubai (dubai-tennis-1993, day 25); Dubai (meydan-dubai-world-cup, day 76)
- Bray (katie-taylor-bray, day 25); Dublin (croke-park, day 46); Dublin (aviva-lansdowne, day 82)
- Shanghai (yao-ming-shanghai, day 25); Shanghai (shanghai-masters, day 62)
- Wellington (basin-reserve, day 26); Wellington (cake-tin-wellington, day 84)
- Adelaide (tour-down-under-1999, day 29); Adelaide (adelaide-oval, day 55)
- Las Vegas (hagler-hearns-1985, day 32); Las Vegas (las-vegas-2023, day 57)
- Mogyoród (hungaroring-1986, day 32); Budapest (hajos-budapest, day 63)
- Southport (birkdale-southport, day 32); Liverpool (anfield-ynwa, day 54); Aintree (aintree-grand-national, day 75)
- Bangkok (bangkok-1966, day 32); Bangkok (rajadamnern-1945, day 65)
- Brisbane (brisbane-2032, day 33); Brisbane (lang-park-origin, day 89)
- Birmingham (edgbaston-birmingham, day 35); Wishaw (belfry-ryder-cup, day 59); Birmingham (birmingham-2022, day 88)
- Fort Lauderdale (swimming-hall-of-fame, day 38); Miami Gardens (miami-gp-2022, day 87)
- Yaoundé (roger-milla, day 41); Yaoundé (etoo-nkon, day 62)
- Manchester (manchester-velodrome, day 41); Manchester (old-trafford-theatre, day 66)
- San Francisco (oracle-park-splash, day 42); San Francisco (alcatraz-triathlon, day 83)
- Durban (timeless-test-1939, day 46); Durban (le-clos-durban, day 70)
- Gullane (muirfield-1744, day 47); Edinburgh (commonwealth-pool, day 86)
- Turin (juventus-stadium, day 47); Turin (turin-2006, day 85)
- Pietermaritzburg (comrades-1921, day 48); Howick (midmar-mile, day 85)
- Edinburgh (murrayfield, day 49); Edinburgh (commonwealth-pool, day 86)
- Madrid (madrid-open-caja, day 50); Madrid (metropolitano-madrid, day 74)
- Puerto Caimito (rivera-puerto-caimito, day 51); Panama City (duran-panama, day 74)
- Zandvoort (zandvoort-dunes, day 51); Amsterdam (amsterdam-1928, day 85)
- Munich (allianz-arena, day 52); Munich (munich-1974, day 86)
- Alice Springs (henley-on-todd, day 53); Alice Springs (finke-desert-race, day 78)
- Rome (olimpico-rome, day 55); Rome (bikila-rome-1960, day 77)
- Medellín (nacional-medellin, day 56); Medellín (pajon-medellin, day 84)
- Maputo (eusebio-maputo, day 57); Maputo (mutola-maputo, day 81)
- Georgetown (bourda-georgetown, day 60); Providence (providence-2007, day 81)
- Amsterdam (cruyff-arena, day 61); Amsterdam (amsterdam-1928, day 85)
- Detroit (kronk-detroit, day 63); Detroit (joe-louis-arena, day 88)
- Aconcagua (aconcagua-1897, day 63); Portillo (portillo-1966, day 89)
- Hobart (bellerive-hobart, day 65); Hobart (sydney-hobart-1945, day 90)
- Kigali (kigali-2025, day 66); Kigali (bal-kigali-2021, day 89)
- Casablanca (ain-diab-1958, day 66); Casablanca (moutawakel-1984, day 89)
- Harare (harare-1992, day 69); Harare (coventry-harare, day 90)

(Each group has at most 3 clues, at least 21 days apart, except launch-only pairs. Some groups are nearby but different places, e.g. Zandvoort/Amsterdam or Gullane/Edinburgh; the rule counts them as one location because they are within 25 km.)

## Verified but not scheduled

These passed verification but were left out by the scheduler (all 450 slots were filled without them): dubai-helipad, fangio-balcarce, bernabeu-madrid, gabba-woolloongabba, quintana-combita, yuna-kim-2010, td-garden-boston. They stay in `tools/content/batches/` and can be used later.

## Dropped, changed, or unsure

Dropped because Wikipedia did not support them or they were unsuitable:
- Field of Dreams (Dyersville) and Louisville Slugger: no article coordinates for the venue.
- James Naismith / Almonte: birthplace detail not confirmed in the article. Sidney Crosby's "dryer" story: Wikipedia calls it a misconception, so the clue uses Halifax and says so.
- Stanley Cup / Ottawa: the article does not place the donation in Ottawa.
- Hiroshima Carp "fan-owned club", X Games Aspen, Regata Storica (Venice), Pau "Scottish soldiers": not verifiable (no article or wording not supported).
- Avoided on purpose (politics, tragedy or controversy): Munich 1972, Heysel, Hillsborough, Azadi Stadium, Moses Mabhida Stadium, Defensores del Chaco, Cairo (Nasser) Stadium, Foro Italico, Ping-pong diplomacy, Dražen Petrović, Matterhorn 1865, K2 death rates, Margaret Court, Russia-hosted events.

Facts corrected after checking against Wikipedia (examples): Santos FC "never relegated" removed (not supported); Melco hairpin (Macau) removed – Melco is only a sponsor; Hakone "800 m climb" replaced; Kobe's 81 is no longer called the second-highest game (Wikipedia now lists an 83-point game in 2026); Zandvoort's F1 deal is described as ended in 2026; Aconcagua height uses the article's 6,967 m; the Dubai helipad match year (2005) is not in the article, so that place has no year and was not scheduled.

Unsure / please spot-check:
- A few general phrases are paraphrased from the article rather than matched word for word: "one of the most watched sporting events of the Japanese New Year" (Hakone Ekiden), "No Test since has been played without a time limit" (Timeless Test, from the Kingsmead and Timeless Test articles).
- Difficulty values are editorial judgements; 79 + 15 places were regraded after reviewing the whole pool so that each day can have the required difficulty mix.
- Multi-sport Games (Commonwealth, Asian, Pan American, All-Africa) are filed under sport "Other", and Commonwealth/Asian Games answers are host cities.
- Some answers are regions or mountains with large radii: Mount Everest (50 km), K2 (50), Kilimanjaro (50), Nullarbor Plain (150), Papua New Guinea (100, pinned on Port Moresby), Bonneville Salt Flats (30), Aconcagua (30), Targa Florio / Cerda (30).
- The 2026 events (Milano Cortina 2026, Dakar 2026 Youth Olympics, Ironman returning fully to Kona in 2026) are taken from the current Wikipedia articles.
