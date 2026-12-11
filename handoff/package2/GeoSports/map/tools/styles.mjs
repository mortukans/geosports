// The three map styles (Settings › Map style). Same geometry, borders, lakes and labels; only colours differ.
import fs from 'fs';
import { geoEqualEarth, geoPath, geoGraticule10, geoArea } from 'd3-geo';
import * as topo from 'topojson-client';
import { fixedFeatures, colours } from './fixes.mjs';
const OUT=process.env.OUT||'./out/styles/'; fs.mkdirSync(OUT,{recursive:true});
const C50=JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-50m.json'));
const C110=JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-110m.json'));
const US=JSON.parse(fs.readFileSync('node_modules/us-atlas/states-10m.json'));
const LK={'110m':JSON.parse(fs.readFileSync('ne/ne_110m_lakes.geojson')),'50m':JSON.parse(fs.readFileSync('ne/ne_50m_lakes.geojson'))};
const proj=geoEqualEarth().fitExtent([[4,4],[996,483]],{type:'Sphere'});
export const STYLES={
  atlas:{sea:'#E1EDEF',grat:'#FFFFFF',gratOp:.75,shadow:'#B3C9B3',fills:['#CFE5C3','#E6EDC9','#BFDDC0','#DCE8D2','#EAE3C8','#C6E0CF'],border:'#FFFFFF',borderOp:1,states:'#FFFFFF',coast:'#7FA383'},
  paper:{sea:'#DDEBDD',grat:'#FFFFFF',gratOp:.55,shadow:'#9DB79A',fills:['#FFFFFF'],border:'#C9D6C4',borderOp:1,states:'#D5DFD1',coast:'#9DB79A',blurShadow:true},
  pitch:{sea:'#EEF3EA',grat:'#0C6B37',gratOp:.08,shadow:'#8DB89B',fills:['url(#mow)'],border:'#FFFFFF',borderOp:.75,states:'#FFFFFF',coast:'#0C6B37',mow:['#1E8A4C','#23955A']},
};
export function svg(style, C, S, withStates){
  const st=STYLES[style], path=geoPath(proj).digits(1), w=(px)=>(px/S).toFixed(3);
  const feats=fixedFeatures(C), cmap=colours(C);
  const land=path(topo.merge(C,C.objects.countries.geometries));
  const lakes=LK[C===C110?'110m':'50m'].features.filter(f=>C===C110||geoArea(f)*40589641>2000);
  const states=withStates?path(topo.mesh(US,US.objects.states,(a,b)=>a!==b)):'';
  const defs=`<path id="land" d="${land}"/>`+(st.mow?`<pattern id="mow" width="${w(28)}" height="${w(28)}" patternUnits="userSpaceOnUse" patternTransform="rotate(-35)"><rect width="${w(28)}" height="${w(28)}" fill="${st.mow[0]}"/><rect width="${w(14)}" height="${w(28)}" fill="${st.mow[1]}"/></pattern>`:'')+(st.blurShadow?`<filter id="sh" x="-5%" y="-5%" width="110%" height="115%"><feGaussianBlur stdDeviation="${w(2.4)}"/></filter>`:'');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 487" width="1000" height="487"><defs>${defs}</defs>
<path d="${path({type:'Sphere'})}" fill="${st.sea}"/>
<path d="${path(geoGraticule10())}" fill="none" stroke="${st.grat}" stroke-opacity="${st.gratOp}" stroke-width="${w(1)}"/>
<use href="#land" fill="${st.shadow}" opacity="${st.blurShadow?.45:1}" transform="translate(0 ${w(2.5)})"${st.blurShadow?' filter="url(#sh)"':''}/>
<g stroke="${st.border}" stroke-opacity="${st.borderOp}" stroke-width="${w(1.2)}" stroke-linejoin="round">${feats.map(f=>{const d=path(f);return d?`<path d="${d}" fill="${st.fills[cmap.get(f.properties.name)%st.fills.length]}"/>`:''}).join('')}</g>
${lakes.map(f=>`<path d="${path(f)}" fill="${st.sea}" stroke="${st.coast}" stroke-width="${w(0.7)}"/>`).join('')}
${withStates?`<path d="${states}" fill="none" stroke="${st.states}" stroke-opacity=".85" stroke-width="${w(0.8)}" stroke-dasharray="${w(3)} ${w(2)}"/>`:''}
<use href="#land" fill="none" stroke="${st.coast}" stroke-width="${w(0.9)}" stroke-linejoin="round"/></svg>`;
}
if (process.argv[2]) { const S=+process.argv[2]; for (const s of Object.keys(STYLES)) { const out=svg(s, S<1.6?C110:C50, S, S>=1.6); fs.writeFileSync(OUT+`${s}-${process.argv[2]}.svg`, out); console.log(s, (out.length/1024|0)+'KB'); } }
