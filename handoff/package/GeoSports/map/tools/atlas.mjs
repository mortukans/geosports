import fs from 'fs';
import { geoEqualEarth, geoPath, geoGraticule10, geoArea, geoBounds } from 'd3-geo';
import * as topo from 'topojson-client';
import { createRequire } from 'module';
import { fixedFeatures, colours } from './fixes.mjs';
const require = createRequire(import.meta.url);
const A='./out/'; fs.mkdirSync(A,{recursive:true});
const C50 = JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-50m.json'));
const C110 = JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-110m.json'));
const US = JSON.parse(fs.readFileSync('node_modules/us-atlas/states-10m.json'));
const proj = geoEqualEarth().fitExtent([[4,4],[996,483]],{type:'Sphere'});
const P = (d)=>geoPath(proj).digits(d);
const tints=['#CFE5C3','#E6EDC9','#BFDDC0','#DCE8D2','#EAE3C8','#C6E0CF'];
function colour(C){ const g=C.objects.countries.geometries; const nb=topo.neighbors(g); const ord=g.map((x,i)=>i).sort((a,b)=>nb[b].length-nb[a].length); const col=new Array(g.length).fill(-1);
  for(const i of ord){const u=new Set(nb[i].map(j=>col[j])); let c=0; while(u.has(c)) c++; col[i]=c;} return col; }
function svg(C, S, withStates, digits){
  const path=P(digits); const w=(px)=>(px/S).toFixed(3);
  const feats=fixedFeatures(C), cmap=colours(C);
  const land=path(topo.merge(C,C.objects.countries.geometries));
  const sphere=P(1)({type:'Sphere'}), grat=P(1)(geoGraticule10());
  const states = withStates ? path(topo.mesh(US, US.objects.states, (a,b)=>a!==b)) : '';
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 487" width="1000" height="487">
<path d="${sphere}" fill="#E1EDEF"/>
<path d="${grat}" fill="none" stroke="#FFFFFF" stroke-opacity=".75" stroke-width="${w(1)}"/>
<defs><path id="land" d="${land}"/></defs>
<use href="#land" fill="#B3C9B3" transform="translate(0 ${w(2.5)})"/>
<g stroke="#FFFFFF" stroke-width="${w(1.2)}" stroke-linejoin="round">${feats.map((f)=>{const d=path(f); return d?`<path d="${d}" fill="${tints[cmap.get(f.properties.name)%6]}"/>`:''}).join('')}</g>
${lakesFor(C).map(f=>`<path d="${path(f)}" fill="#E1EDEF" stroke="#7FA383" stroke-width="${w(0.7)}"/>`).join('')}
${withStates?`<path d="${states}" fill="none" stroke="#FFFFFF" stroke-opacity=".85" stroke-width="${w(0.8)}" stroke-dasharray="${w(3)} ${w(2)}"/>`:''}
<use href="#land" fill="none" stroke="#7FA383" stroke-width="${w(0.9)}" stroke-linejoin="round"/>
</svg>`;
}
const LK={ '110m': JSON.parse(fs.readFileSync('ne/ne_110m_lakes.geojson')), '50m': JSON.parse(fs.readFileSync('ne/ne_50m_lakes.geojson')) };
const lakesFor=(C)=>{ const r=C===C110?'110m':'50m'; return LK[r].features.filter(f=>geoArea(f)*40589641 > (r==='50m'?2000:0)); };
const out=(n,s)=>{fs.writeFileSync(A+n,s); console.log(n,(s.length/1024|0)+'KB');};
out('atlas-w.svg', svg(C110, 1, false, 1));
out('atlas-r.svg', svg(C50, 2.4, true, 1));
out('atlas-d.svg', svg(C50, 12, true, 1));

// ---------- labels
const fix={'United States of America':'United States','Dem. Rep. Congo':'DR Congo','Central African Rep.':'Central African Rep.','S. Sudan':'South Sudan','Bosnia and Herz.':'Bosnia & Herz.','Dominican Rep.':'Dominican Rep.','Eq. Guinea':'Equatorial Guinea','W. Sahara':'Western Sahara','Solomon Is.':'Solomon Islands','Falkland Is.':'Falkland Islands','Fr. S. Antarctic Lands':'','Siachen Glacier':'','Central African Rep.':'Central African Republic','Bosnia and Herz.':'Bosnia and Herzegovina','Dominican Rep.':'Dominican Republic','Antigua and Barb.':'Antigua and Barbuda','St. Vin. and Gren.':'Saint Vincent and the Grenadines','S. Geo. and the Is.':'South Georgia','Br. Indian Ocean Ter.':'','Indian Ocean Ter.':'','Heard I. and McDonald Is.':'','Ashmore and Cartier Is.':'','Fr. Polynesia':'French Polynesia','St. Kitts and Nevis':'Saint Kitts and Nevis','St. Pierre and Miquelon':'Saint Pierre and Miquelon','N. Mariana Is.':'Northern Mariana Islands','São Tomé and Principe':'São Tomé and Príncipe','N. Cyprus':'','Somaliland':'','Antarctica':'Antarctica',"Côte d'Ivoire":"Côte d'Ivoire",'eSwatini':'Eswatini','Macedonia':'North Macedonia','Czechia':'Czechia'};
function labelPoint(f){
  let g=f.geometry; let polys = g.type==='MultiPolygon'? g.coordinates.map(c=>({type:'Polygon',coordinates:c})) : [g];
  polys.sort((a,b)=>geoArea(b)-geoArea(a)); const big=polys[0];
  const pp=geoPath(proj); const [cx,cy]=pp.centroid(big); const b=pp.bounds(big);
  return {x:+cx.toFixed(1), y:+cy.toFixed(1), w:+(b[1][0]-b[0][0]).toFixed(1), h:+(b[1][1]-b[0][1]).toFixed(1), a:geoArea(f.geometry)};
}
const countries=fixedFeatures(C50).map(f=>{ let n=f.properties.name; if(n in fix) n=fix[n]; else n=n.replace(/ Is\.$/,' Islands'); if(!n) return null; const l=labelPoint(f); return {n, ...l}; }).filter(Boolean).sort((a,b)=>b.a-a.a).map(({a,...r})=>r);
// manual nudges where the centroid reads badly
const nud={'United States':[0,6],'Canada':[0,8],'Russia':[-40,8],'Norway':[-2,6],'Chile':[0,0],'Vietnam':[-2,-6],'Croatia':[-1,-1],'Indonesia':[0,0],'Japan':[-6,4],'Italy':[-1,-2]};
for(const c of countries) if(nud[c.n]){c.x=+(c.x+nud[c.n][0]).toFixed(1); c.y=+(c.y+nud[c.n][1]).toFixed(1);}
const states=topo.feature(US,US.objects.states).features.map(f=>{const l=labelPoint(f); return {n:f.properties.name, x:l.x,y:l.y,w:l.w,h:l.h};}).filter(s=>!['District of Columbia','Puerto Rico','United States Virgin Islands','Guam','Commonwealth of the Northern Mariana Islands','American Samoa'].includes(s.n));
const cities=require('all-the-cities');
const T0=new Set(['London','Paris','New York City','Los Angeles','Rio de Janeiro','Buenos Aires','Mexico City','Cairo','Lagos','Moscow','Dubai','Mumbai','Beijing','Tokyo','Sydney','Johannesburg']);
const T1=new Set(['London','Paris','New York City','Los Angeles','Mexico City','São Paulo','Rio de Janeiro','Buenos Aires','Lima','Bogotá','Santiago','Toronto','Chicago','Moscow','Istanbul','Cairo','Lagos','Kinshasa','Johannesburg','Nairobi','Dubai','Mumbai','Delhi','Beijing','Shanghai','Tokyo','Seoul','Hong Kong','Singapore','Bangkok','Jakarta','Sydney','Madrid','Rome','Berlin','Tehran','Riyadh','Karachi','Dhaka','Manila','Melbourne','Miami','Casablanca','Addis Ababa']);
const DROP=new Set(['Nanchong','Tai’an','Puyang','Tianshui','Shiyan','Yunfu','Bayan Nur','Xinyang','Guankou','Zhu Cheng','Tongshan','Budta','Teni','Nowrangapur','Najafgarh','Dadonghai','The Bronx','Soweto','Kota Bharu','Tirunelveli','Ecatepec de Morelos','Kalyān','Al Başrah al Qadīmah','Ordos','Jieyang','Changshu','Kunshan','Xuchang','Huainan','Lijiang','Yueyang','Xianyang']);
let pick=cities.filter(c=>(c.featureCode==='PPLC'&&c.population>=100000)||c.population>=1000000||((T1.has(c.name)||T0.has(c.name))&&c.population>=300000)).map(c=>{
  const cap=c.featureCode==='PPLC'; const p=c.population;
  const t = T0.has(c.name)?0 : T1.has(c.name)?1 : (cap&&p>=300000)||p>=5e6?2 : p>=1e6?3:4;
  const [x,y]=proj(c.loc.coordinates); return {n:c.name.replace(/ City$/,(m)=>c.name==='Mexico City'||c.name==='Ho Chi Minh City'||c.name==='Kuwait City'||c.name==='Panama City'||c.name==='Guatemala City'?m:''), x:+x.toFixed(2), y:+y.toFixed(2), t, p, cap};
}).sort((a,b)=>a.t-b.t||b.p-a.p);
const keep=[]; for(const c of pick){ if(DROP.has(c.n)) continue; if(c.t<=1){ if(keep.some(k=>k.n===c.n&&k.t<=1)) continue; } if(keep.some(k=>Math.hypot(k.x-c.x,k.y-c.y)<0.5)) continue; keep.push(c); }
const fixc={'New York City':'New York','Nur-Sultan':'Astana','Ulan Bator':'Ulaanbaatar','Al Mawşil al Jadīdah':'Mosul','Odessa':'Odesa','Rostov-na-Donu':'Rostov-on-Don','Nizhniy Novgorod':'Nizhny Novgorod','Benin':'Benin City','Panamá':'Panama City','Montréal':'Montreal','León de los Aldama':'León','Goyang-si':'Goyang','Delhi':'Delhi','Ciudad de México':'Mexico City'};
const L={countries, states, cities: keep.map(({p,cap,...r})=>({...r, n: fixc[r.n]||r.n}))};
fs.writeFileSync(A+'labels.json', JSON.stringify(L)); await import('./seas.mjs');
console.log('countries',countries.length,'states',states.length,'cities',keep.length, 't1',keep.filter(c=>c.t===1).map(c=>c.n).join(', '));
