// Distribution of the verified pool: node tools/content/stats.mjs
import fs from 'node:fs';
import path from 'node:path';
import { here } from './lib.mjs';
const vsrc = fs.readFileSync(path.join(here, '..', 'validate-content.mjs'), 'utf8');
const CONTINENT = eval('(' + vsrc.match(/const CONTINENT = (\{[\s\S]*?\n\});/)[1] + ')');
const bdir = path.join(here, 'batches');
const pool = fs.readdirSync(bdir).filter(f => /^b.*\.resolved\.json$/.test(f)).flatMap(f => JSON.parse(fs.readFileSync(path.join(bdir, f), 'utf8')));
const count = (f) => Object.entries(pool.reduce((m, p) => (m[f(p)] = (m[f(p)] || 0) + 1, m), {})).sort((a, b) => b[1] - a[1]).map(([k, v]) => `${k} ${v}`).join(', ');
console.log('pool', pool.length, 'not ok:', pool.filter(p => !p._ok).map(p => p.id).join(' '));
console.log('continent:', count(p => CONTINENT[p.place.split(',').pop().trim()] || '??' + p.place));
console.log('sport:', count(p => p.sport));
console.log('difficulty:', count(p => p.difficulty));
