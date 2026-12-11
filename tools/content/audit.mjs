// Audit: numbers in clue/story that do not occur in the source or coordinate article text.
import fs from 'node:fs';
import { parseBatch, article, normNum } from './lib.mjs';
const words = { one: 1, two: 2, three: 3 };
for (const file of process.argv.slice(2)) {
  for (const p of parseBatch(fs.readFileSync(file, 'utf8'), file)) {
    const src = await article(p.src), co = p.coord === p.src ? src : await article(p.coord);
    const hay = normNum((src.text || '') + ' ' + (co.text || '')).replace(/[^0-9]+/g, ' ');
    const nums = `${p.clue} ${p.story}`.match(/\d[\d,.]*\d|\d/g) || [];
    const miss = [...new Set(nums.map(n => n.replace(/,(?=\d{3})/g, '').replace(/\.$/, '')))].filter(n => !(' ' + hay + ' ').includes(' ' + n.replace(/\./g, ' ') + ' ') && !hay.includes(n.replace(/\./g, ' ')));
    if (miss.length) console.log(`${p.id}: ${miss.join(', ')}`);
  }
}
