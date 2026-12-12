# GeoSports: art for the Specials

Hi! The app now has **7 Specials**. Only World Cup 2026 has real art (yours from package 2). The other six show a big number on a flat colour (see `reference/current-app/`), which looks unfinished. Please make a **main image for every Special**, so each one feels like an event poster.

## What a Special is

A themed bundle of 6–8 clues about one big story in sport, such as Ali's biggest fights or the Marathon Majors. You play it once and earn a stamp. Specials sit on the Today screen as a horizontal shelf of cards and open into a detail sheet.

## The 7 Specials

Full details are in `specials.json`: blurb, teaser lines, and every place with venue and year.

| id (= file name) | Title | Sport | Card colour (`style`) | What the picture should feel like |
|---|---|---|---|---|
| `world-cup-2026` | World Cup 2026 | Football | ink (near-black) | Already done. A refresh is welcome if you want the set to match. |
| `ali-big-nights` | Ali's big nights | Boxing | gold | The ring under hot lights, 1960s–70s fight-night atmosphere: ropes, canvas, smoke, a sweat-shine glove. |
| `legendary-climbs` | Legendary climbs | Cycling | paper (white) | Hairpin switchbacks up a bare mountain pass, road painted with names, a lone rider far up the road. |
| `cricket-great-grounds` | Cricket's great grounds | Cricket | turf (green) | A great ground on a sunny Test day: the mown wicket, the pavilion, a red ball, long shadows. |
| `marathon-majors` | The Marathon Majors | Athletics | gold | Thousands of runners pouring through big-city streets at sunrise, finish-line tape, 42.2 km. |
| `f1-title-deciders` | Formula 1 title deciders | Formula 1 | ink (near-black) | The last race of a season at dusk: floodlit asphalt, kerbs, a chequered flag, a car blurring past. |
| `olympic-winter-games` | Olympic Winter Games | Winter sports | paper (white) | A ski jump at night or a mountain village in snow, with the torch and an ice rink glow. |

## What to deliver: two images per Special

| File | Shown where | Size (points) | Please send @3x | Also @2x |
|---|---|---|---|---|
| `<id>.png` | The card on Today (and a small thumbnail in "See all") | 240 × 170 | **720 × 510 px** | 480 × 340 px |
| `<id>-hero.png` | Top of the detail sheet | 390 × 330 | **1170 × 990 px** | 780 × 660 px |

Use exactly the ids from the table as file names, e.g. `ali-big-nights.png` and `ali-big-nights-hero.png`. The app picks the files up automatically, with no code change. PNG or JPG, sRGB, no transparency.

**Safe zones.** See `templates/`:
- **Card:** the app rounds the corners (18 pt). A "NEW" chip sits top-left and a stamp tick top-right, so keep those corners calm. The small list thumbnail is a **centre crop** (the red box), so the subject must read inside it.
- **Hero:** the top ~80 pt has the close button and a "SPECIAL · FREE" chip on the left, and a 74 pt rotating stamp ring on the right. The bottom ~20 pt is cut off. It opens with a circular wipe from the centre, so the centre should be the strongest part.
- **No text in the images.** The title, dates and meta line are live text under the art and must stay readable for accessibility and other languages. A big number like "1974" or "42.2" drawn as part of the art is OK if it's part of the picture.

## Rules (please read)

1. **No spoilers.** The clues ask players to find these places on a map. Don't label or pin-point the answers, and avoid instantly recognisable landmarks (no Big Ben, no Sydney Opera House). Atmosphere, not geography. (World Cup 2026 shows its host cities because that Special is about the hosts, so that one is the exception.)
2. **No trademarks or real people.** No Olympic rings, FIFA or F1 logos, team badges, sponsor names, or recognisable athletes (that includes Ali's face). Silhouettes, gloves, crowds and blurred motion are fine.
3. **Rights.** Use your own work, properly licensed stock (keep the licence for us), or AI-generated images you have the right to use commercially. Please list the source of each image in a short `CREDITS.txt`.
4. **One family.** The seven should look like a set: same treatment (e.g. a duotone or halftone grain in the card colour, or a consistent photo grade), same horizon height, same amount of empty space. The card colour (`style`) frames each image, so it should sit well on near-black, gold, white or turf green.
5. **Brand:** palette below; Big Shoulders Display (in `fonts/`, OFL) if you use any type.

| Name | Hex | Use |
|---|---|---|
| ink | `#0A1A10` | text, dark cards |
| turf | `#0C6B37` | brand green |
| pitch | `#1E9A52` | fills |
| floodlight | `#D7FF3F` | the player's colour (flags, new bests); use sparingly |
| gold | `#F5B400` | gold cards |
| chalk | `#F3F5EE` | app background |
| mint | `#E4EFE2` | chips |

## What's in this zip

- `README.md`: this brief
- `specials.json`: every Special with its blurb, teasers and places
- `templates/`: safe-zone guides at @3x for both sizes
- `reference/current-app/`: how Specials look in the app today (Today shelf, See all, detail sheet, round, stamps on Me)
- `reference/existing-art/`: your World Cup 2026 card and hero, as the reference for size and finish
- `fonts/`: Big Shoulders Display + licence

## Send back

A zip with 14 files (or 12 if World Cup stays as is), named exactly as above, plus `CREDITS.txt`. We drop them into the app and send you real screenshots.
