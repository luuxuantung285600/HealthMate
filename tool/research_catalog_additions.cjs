'use strict';
// Research only. Cache public source records; never write Firebase or accept
// a picture without the separate selection and visual review.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const out = path.join(root, 'build/catalog-additions-20261119');
const ua = 'HealthMate/1.0 (food catalog source and photo attribution review)';
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
async function get(url) {
  for (let attempt = 0; attempt < 3; attempt++) {
    const response = await fetch(url, {headers: {'User-Agent': ua}, signal: AbortSignal.timeout(60000)});
    if (response.status === 503 && attempt < 2) {await pause(20000); continue;}
    if (!response.ok) throw Error(`Source HTTP ${response.status}; stop rather than bypass rate limits.`);
    return response.json();
  }
}
async function main() {
  fs.mkdirSync(out, {recursive: true});
  if (process.argv.includes('--terms')) {
    const terms = ['rice','oats','nuts','pasta','biscuits','chocolate','yogurt','cheese','bread','lentils','chickpeas','noodles','granola','peanut butter','crackers','cereal','couscous','jam','tofu','tuna'];
    for (const term of terms) {
      const dest = path.join(out, 'off-' + term.replace(/ /g, '-') + '.json');
      if (!fs.existsSync(dest)) {
        const q = new URLSearchParams({search_terms: term, search_simple: '1', action: 'process', json: '1', page_size: '100'});
        try {
          const data = await get('https://world.openfoodfacts.org/cgi/search.pl?' + q);
          if (!Array.isArray(data.products)) throw Error('Invalid OFF products');
          fs.writeFileSync(dest, JSON.stringify(data));
          console.log(JSON.stringify({term, products: data.products.length, count: data.count}));
        } catch (error) { console.log(JSON.stringify({term, error: error.message})); }
        await pause(6500);
      }
    }
    const union = new Map(JSON.parse(fs.readFileSync(path.join(out, 'off-discovery-union.json'))).map(p => [p.code, p]));
    for (const term of terms) {
      const file = path.join(out, 'off-' + term.replace(/ /g, '-') + '.json');
      if (fs.existsSync(file)) for (const p of JSON.parse(fs.readFileSync(file)).products) if (!union.has(p.code)) union.set(p.code,{...p,_healthmateOfficialSearch:true});
    }
    fs.writeFileSync(path.join(out, 'off-discovery-union.json'), JSON.stringify([...union.values()]));
    console.log(JSON.stringify({union: union.size}));
    return;
  }
  const start = Number(process.argv.find(arg => arg.startsWith('--start='))?.split('=')[1] || 1);
  for (let page = start; page <= 18; page++) {
    const dest = path.join(out, `off-vietnam-${page}.json`);
    if (fs.existsSync(dest)) continue;
    const query = new URLSearchParams({action: 'process', json: '1',
      tagtype_0: 'countries', tag_contains_0: 'contains', tag_0: 'vietnam',
      page_size: '100', page: String(page), sort_by: 'unique_scans_n'});
    let data;
    try { data = page === 1 && fs.existsSync(path.join(out, 'vietnam.json'))
      ? JSON.parse(fs.readFileSync(path.join(out, 'vietnam.json'), 'utf8'))
      : await get('https://world.openfoodfacts.org/cgi/search.pl?' + query);
    } catch (error) {
      if (!error.message.includes('503')) throw error;
      console.log(JSON.stringify({page, unavailable: 'HTTP 503 after bounded retries; page skipped'}));
      await pause(6500);
      continue;
    }
    if (!Array.isArray(data.products)) throw Error('Invalid OFF response.');
    fs.writeFileSync(dest, JSON.stringify(data));
    console.log(JSON.stringify({page, total: data.count, products: data.products.length}));
    if (page * 100 >= data.count) break;
    await pause(6500); // OFF search API: at most 10 requests/minute.
  }
}
if (require.main === module) main().catch(error => {console.error(error.message); process.exitCode = 1;});
module.exports = {get, out};
