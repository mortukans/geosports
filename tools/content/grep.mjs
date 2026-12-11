// Show context for a regex inside a cached/fetched Wikipedia article: node tools/content/grep.mjs "Title" "regex" [width]
import { article, norm } from './lib.mjs';
const [title, re, w = 160, max = 6] = process.argv.slice(2); const width = Number(w);
const a = await article(title);
if (a.missing) { console.log('MISSING', title); process.exit(1); }
console.log(a.title, a.url, a.lat, a.lon);
const t = a.text.replace(/\s+/g, ' ');
const rx = new RegExp(re, 'gi');
let m, n = 0;
while ((m = rx.exec(t)) && n < Number(max)) { n++; console.log('…' + t.slice(Math.max(0, m.index - width), m.index + width) + '…\n'); }
if (!n) console.log('(no match)');
