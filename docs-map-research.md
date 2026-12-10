# Map research: a more immersive map (experiment)

Branch `experiment/globe`. Nothing here is merged into `main`.

## The current map
`Map/AtlasMap.swift`: our own vector renderer in a SwiftUI `Canvas`. It draws Natural Earth country polygons (pre-projected to Equal Earth), six soft tints, white borders, US state lines, lakes, and the quiet zoom-dependent labels from the design. Pan, pinch, double-tap zoom, tap to plant, a 1.1 s camera fly on reveal. Offline, no SDK, fully on-brand. Its limit: when zoomed out it is a flat sheet of paper, which feels static.

## Options

| Option | What you get | Costs and risks | Verdict |
|---|---|---|---|
| **A. MapKit (SwiftUI `Map`, iOS 17)** | Apple's map with smooth camera, built-in gestures, `MapReader` for tap → coordinate, `Annotation` markers. With `.imagery(elevation: .realistic)` / `.hybrid` the world turns into a 3D globe when zoomed out. | Loses the design: no six-tint atlas, no control over which labels show (standard style shows Apple's own names; `pointsOfInterest: .excludingAll` hides POIs but not cities/roads; imagery style shows no names at all). Needs a network for tiles. Not Equal Earth. Chalk line, fly and label rules would all be re-done on Apple's terms. | Not recommended for the game map. Fine for a "where is it" link-out later. |
| **B. Our own globe (this branch)** | The same Natural Earth data and colours drawn as an orthographic globe in `Canvas`; spin it with a finger, slow idle spin, tap to plant; pinch in and it hands over to the flat atlas centred on the same spot; a button goes back to the globe. Offline, no dependency, on-brand. | We own the gestures and clipping. Back-side polygons are pinned to the rim (cheap, a little imprecise at the limb). Planting on a globe at full-world size is coarse (a 1 pt tap ≈ 40 km), so precise aiming still happens on the flat atlas. | **Prototype built.** Recommend after device testing on an older iPhone. |
| C. SceneKit / RealityKit textured sphere | Real 3D lighting, inertia. | A big texture for crisp borders; labels and our tints become a texture pipeline; heavier memory; more code to keep in sync with the flat atlas. | Overkill for the gain. |
| D. Mapbox Maps SDK | Custom styles and a globe projection that morphs to flat. | Third-party SDK, account and token, usage billing, a privacy-label change, and the tech plan says "no third-party SDKs". | Not recommended. |

## The prototype (option B)
- `app/GeoSports/Map/GlobeMap.swift` (new) and a small change in `RoundScreen.swift`.
- Each clue starts on the globe (idle spin until the first touch). Drag to spin, pinch to zoom; past a radius of 520 pt it cross-fades to the flat atlas. A globe button brings it back. The reveal always uses the flat atlas and its existing camera fly, so scoring and accuracy are unchanged.

## What to check before merging
1. Frame rate while spinning on an older phone (iPhone 12/13).
2. Whether planting on the globe feels good or whether players should be nudged to zoom in first.
3. The hand-over moment: centre and zoom should feel continuous.
If those are good, merge behind a setting first, then make it the default.
