import fs from 'fs';
import { geoOrthographic, geoPath, geoGraticule10 } from 'd3-geo';
import * as topo from 'topojson-client';
import { fixedFeatures, colours } from './fixes.mjs';
const C=JSON.parse(fs.readFileSync('node_modules/world-atlas/countries-110m.json'));
const LK=JSON.parse(fs.readFileSync('ne/ne_110m_lakes.geojson'));
const tints=['#CFE5C3','#E6EDC9','#BFDDC0','#DCE8D2','#EAE3C8','#C6E0CF'];
const proj=geoOrthographic().rotate([-8,-38]).fitExtent([[6,6],[394,394]],{type:'Sphere'}).clipAngle(90);
const p=geoPath(proj).digits(1), F=fixedFeatures(C), cm=colours(C);
const svg=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" width="400" height="400">
<defs><radialGradient id="sh" cx="38%" cy="32%" r="75%"><stop offset="0" stop-color="#FFFFFF" stop-opacity=".0"/><stop offset=".75" stop-color="#0A1A10" stop-opacity=".06"/><stop offset="1" stop-color="#0A1A10" stop-opacity=".22"/></radialGradient></defs>
<path d="${p({type:'Sphere'})}" fill="#E1EDEF"/>
<path d="${p(geoGraticule10())}" fill="none" stroke="#FFFFFF" stroke-opacity=".8" stroke-width=".8"/>
<g stroke="#FFFFFF" stroke-width="1" stroke-linejoin="round">${F.map(f=>{const d=p(f);return d?`<path d="${d}" fill="${tints[cm.get(f.properties.name)%6]}"/>`:''}).join('')}</g>
${LK.features.map(f=>{const d=p(f);return d?`<path d="${d}" fill="#E1EDEF" stroke="#7FA383" stroke-width=".6"/>`:''}).join('')}
<path d="${p({type:'Sphere'})}" fill="url(#sh)" stroke="#B3C9B3" stroke-width="1.5"/>
</svg>`;
fs.writeFileSync('./out/globe-today.svg',svg);
console.log((svg.length/1024|0)+'KB', 'Wimbledon', proj([-0.2064,51.4214]).map(v=>v.toFixed(1)));
