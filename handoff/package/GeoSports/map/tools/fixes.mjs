// Border fixes applied on top of Natural Earth (world-atlas), which draws some borders "de facto":
//  1. Crimea is part of Ukraine (UN General Assembly resolution 68/262). NE puts it inside Russia.
//  3. Somaliland and Northern Cyprus are drawn inside Somalia and Cyprus.
//  2. Western Sahara is shown as one territory (UN: non-self-governing territory). NE gives Morocco
//     everything west of the berm and leaves only the eastern strip as "W. Sahara".
import * as topo from 'topojson-client';
import { geoContains } from 'd3-geo';
import pc from 'polygon-clipping';
const asMulti = (g) => g.type === 'Polygon' ? [g.coordinates] : g.coordinates;
// polygon-clipping returns GeoJSON (RFC 7946) winding; d3-geo wants the opposite on the sphere, so flip rings.
const d3w = (mp) => mp.map(pl => pl.map(r => r.slice().reverse()));
const toGeom = (mp) => mp.length === 1 ? { type: 'Polygon', coordinates: mp[0] } : { type: 'MultiPolygon', coordinates: mp };
export function fixedFeatures(C) {
  const feats = topo.feature(C, C.objects.countries).features;
  const by = (n) => feats.find(f => f.properties.name === n);
  const ru = by('Russia'), ua = by('Ukraine'), ma = by('Morocco'), ws = by('W. Sahara');
  // 1. Crimea
  const ruPolys = asMulti(ru.geometry);
  const ci = ruPolys.findIndex(pl => geoContains({ type: 'Polygon', coordinates: pl }, [34.1, 44.95]));
  if (ci >= 0) {
    const crimea = ruPolys.splice(ci, 1)[0];
    ru.geometry = toGeom(ruPolys);
    ua.geometry = toGeom(d3w(pc.union(d3w(asMulti(ua.geometry)), d3w([crimea]))));
  }
  // 2. Western Sahara: everything of "Morocco" south of the 27°40′ N border line
  if (ma && ws) {
    const box = [[[-20, 19], [-8.66, 19], [-8.66, 27.6667], [-20, 27.6667], [-20, 19]]];
    const maP = d3w(asMulti(ma.geometry));
    const south = pc.intersection(maP, [box]);
    ma.geometry = toGeom(d3w(pc.difference(maP, [box])));
    ws.geometry = toGeom(d3w(pc.union(d3w(asMulti(ws.geometry)), south)));
  }
  // 3. Somaliland → Somalia, Northern Cyprus → Cyprus (internationally recognised borders)
  for (const [from, into] of [['Somaliland', 'Somalia'], ['N. Cyprus', 'Cyprus']]) {
    const a = by(from), b = by(into); if (!a || !b) continue;
    b.geometry = toGeom(d3w(pc.union(d3w(asMulti(b.geometry)), d3w(asMulti(a.geometry)))));
    feats.splice(feats.indexOf(a), 1);
  }
  return feats;
}

// Colour index per country name: greedy 6-colouring on the topology, then neighbours that only touch
// after the fixes (Western Sahara) are made different too.
export function colours(C) {
  const g = C.objects.countries.geometries, nb = topo.neighbors(g);
  const ord = g.map((x, i) => i).sort((a, b) => nb[b].length - nb[a].length), col = new Array(g.length).fill(-1);
  for (const i of ord) { const u = new Set(nb[i].map(j => col[j])); let c = 0; while (u.has(c)) c++; col[i] = c % 6; }
  const map = new Map(g.map((x, i) => [x.properties.name, col[i]]));
  const extra = { 'W. Sahara': ['Morocco', 'Mauritania', 'Algeria'], 'Somalia': ['Ethiopia', 'Djibouti', 'Kenya'] };
  for (const [n, ns] of Object.entries(extra)) {
    const used = new Set(ns.map(m => map.get(m))); let c = 0; while (used.has(c)) c++; map.set(n, c);
  }
  return map;
}
