// Lon/lat (degrees) 110m countries + lakes for the Today globe (orthographic, rotated to the flag).
import fs from 'fs'; import { fixedFeatures, colours } from './fixes.mjs';
const OUT=process.env.OUT||'../';
const C=JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-110m.json'));
const LK=JSON.parse(fs.readFileSync('ne/ne_110m_lakes.geojson'));
const cm=colours(C); const r=(v)=>+v.toFixed(2);
const polys=(g)=>(g.type==='Polygon'?[g.coordinates]:g.coordinates).map(pl=>pl.map(ring=>ring.map(([x,y])=>[r(x),r(y)])));
const out={countries:fixedFeatures(C).filter(f=>f.geometry).map(f=>({n:f.properties.name,c:cm.get(f.properties.name)%6,p:polys(f.geometry)})),lakes:LK.features.map(f=>polys(f.geometry))};
const s=JSON.stringify(out); fs.writeFileSync(OUT+'globe-110m.json',s); console.log((s.length/1024|0)+'KB');
