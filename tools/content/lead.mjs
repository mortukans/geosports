// node tools/content/lead.mjs N "Title" "Title2" ...  -> first N characters of each article's plain-text extract
import { article } from './lib.mjs';
const [n, ...titles] = process.argv.slice(2);
for (const t of titles) {
  const a = await article(t);
  if (a.missing) { console.log('## MISSING', t); continue; }
  console.log(`## ${a.title}: ` + a.text.replace(/\s+/g, ' ').replace(/==[^=]+==/g, '|').slice(0, Number(n)));
}
