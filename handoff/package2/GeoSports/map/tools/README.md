# Map data tools

    npm i d3-geo topojson-client world-atlas us-atlas all-the-cities polygon-clipping
    node atlas.mjs        # canvas SVGs (atlas-w/r/d) + labels.json (world px) + seas
    node export-ios.mjs   # app data: atlas-110m.json, atlas-50m.json, labels.json (Equal Earth units, y up)

Edit the tier-1 city list, name fixes and label nudges in atlas.mjs. Sea and ocean labels are in seas.mjs.
Data: Natural Earth (public domain) via world-atlas and us-atlas; cities from GeoNames (CC BY 4.0, credit "GeoNames" in the app's About/legal page).

Border fixes (fixes.mjs) on top of Natural Earth's "de facto" borders: Crimea is drawn as part of Ukraine,
Western Sahara as one territory, Somaliland inside Somalia, Northern Cyprus inside Cyprus.
Lakes: ne/ne_110m_lakes.geojson and ne/ne_50m_lakes.geojson (Natural Earth, public domain); lakes over 2,000 km² are drawn at closer zooms.
    node styles.mjs 4     # the three map styles as SVG (Settings › Map style previews)
