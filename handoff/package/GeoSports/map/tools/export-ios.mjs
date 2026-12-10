import fs from 'fs';
import { geoEqualEarth, geoArea } from 'd3-geo';
import * as topo from 'topojson-client';
import { fixedFeatures, colours } from './fixes.mjs';
const OUT='../';
fs.mkdirSync(OUT,{recursive:true});
const raw = geoEqualEarth().scale(1).translate([0,0]);
const P=(lon,lat)=>{const [x,y]=raw([lon,lat]); return [+x.toFixed(5), +(-y).toFixed(5)];};
const US = JSON.parse(fs.readFileSync('node_modules/us-atlas/states-10m.json'));
function colour(C){ const g=C.objects.countries.geometries; const nb=topo.neighbors(g); const ord=g.map((x,i)=>i).sort((a,b)=>nb[b].length-nb[a].length); const col=new Array(g.length).fill(-1);
  for(const i of ord){const u=new Set(nb[i].map(j=>col[j])); let c=0; while(u.has(c)) c++; col[i]=c;} return col; }
const ring=(r)=>r.map(([lon,lat])=>P(lon,lat));
for (const res of ['110m','50m']) {
  const C=JSON.parse(fs.readFileSync(`node_modules/world-atlas/countries-${res}.json`));
  const cmap=colours(C);
  const countries=fixedFeatures(C).map((f,i)=>{
    const g=f.geometry; if(!g) return null; const polys=g.type==='Polygon'?[g.coordinates]:g.coordinates;
    return {n:f.properties.name, c:cmap.get(f.properties.name)%6, p:polys.map(pl=>pl.map(ring))};
  }).filter(Boolean);
  const out={countries};
  const LK=JSON.parse(fs.readFileSync(`ne/ne_${res}_lakes.geojson`)); const {geoArea}=await import('d3-geo');
  out.lakes=LK.features.filter(f=>geoArea(f)*40589641>(res==='50m'?2000:0)).map(f=>{const g=f.geometry; const polys=g.type==='Polygon'?[g.coordinates]:g.coordinates; return polys.map(pl=>pl.map(ring));});
  if(res==='50m'){ const m=topo.mesh(US,US.objects.states,(a,b)=>a!==b); out.states=m.coordinates.map(ring); }
  const s=JSON.stringify(out); fs.writeFileSync(OUT+`atlas-${res}.json`, s); console.log(res,(s.length/1024|0)+'KB');
}
// labels in unit coords (y up)
const L=JSON.parse(fs.readFileSync('./out/labels.json'));
const S=181.80261916101563;
const u=(o)=>({...o, x:+((o.x-500)/S).toFixed(5), y:+((243.5-o.y)/S).toFixed(5), ...(o.w!=null?{w:+(o.w/S).toFixed(5)}:{}), ...(o.h!=null?{h:+(o.h/S).toFixed(5)}:{})});
const LU={countries:L.countries.map(u), states:L.states.map(u), cities:L.cities.map(u), seas:L.seas.map(u)};
fs.writeFileSync(OUT+'labels.json', JSON.stringify(LU)); console.log('labels', JSON.stringify(LU).length/1024|0,'KB');
