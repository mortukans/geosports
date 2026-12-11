// node tools/content/probe.mjs "Title" "regex1" "regex2" ...  -> first match context for each regex (width 110)
import { article } from './lib.mjs';
const [title, ...res] = process.argv.slice(2);
const a = await article(title);
if (a.missing) console.log('MISSING', title);
else {
console.log(`## ${a.title} (${a.lat}, ${a.lon})`);
const t = a.text.replace(/\s+/g, ' ');
for (const re of res) {
  const m = new RegExp(re, 'i').exec(t);
  console.log(`  [${re}] ` + (m ? '…' + t.slice(Math.max(0, m.index - 90), m.index + 160) + '…' : '(none)'));
}
}
