'use strict';
// Public-source research only. No Firebase writes or credential handling.
const fs = require('node:fs');
const path = require('node:path');
const out = path.resolve(__dirname, '../build/catalog-api-20261128');
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
async function main() {
  const fresh = JSON.parse(fs.readFileSync(path.join(out, 'fresh-candidates.json')));
  const photographed = ['8886467100086','8936036021783','7610700004128','8936036021318','8934563185152','3073781110685','8936221041763','8936036020403'];
  const names = p => p.product_name_vi || p.product_name_en || '';
  const codes = [...new Set([...photographed, ...fresh.filter(p => names(p) && !/milk|sữa|coffee|cà phê|kombucha|nước|juice|yogurt|yoghurt|tea|trà|beer|bia|drink|beverage/i.test(names(p))).map(p => p.code)])];
  fs.mkdirSync(path.join(out, 'live-products'), {recursive:true});
  const status = [];
  for (const code of codes) {
    const dest = path.join(out, 'live-products', code + '.json');
    if (fs.existsSync(dest)) continue;
    const started = Date.now();
    try {
      const response = await fetch(`https://world.openfoodfacts.org/api/v2/product/${code}.json`, {
        headers:{'User-Agent':'HealthMate/1.0 (github.com/luuxuantung285600/HealthMate; Vietnam catalog review)'},
        signal:AbortSignal.timeout(20000),
      });
      if (!response.ok) throw Error(`source-http-${response.status}`);
      const data = await response.json();
      fs.writeFileSync(dest, JSON.stringify({retrievedAt:new Date().toISOString(),...data}));
      status.push({code,status:data.status});
    } catch (error) {
      fs.writeFileSync(path.join(out, 'source-read-failure.json'), JSON.stringify({code,error:error.message,at:new Date().toISOString()}));
      throw error; // Respect provider limits/unavailability; resume explicitly later.
    }
    fs.writeFileSync(path.join(out, 'source-read-progress.json'), JSON.stringify({total:codes.length,cached:fs.readdirSync(path.join(out,'live-products')).length,at:new Date().toISOString()}));
    if (status.length % 10 === 0) console.log(JSON.stringify({downloaded:status.length,total:codes.length}));
    await pause(Math.max(0, 4300 - (Date.now() - started))); // <15 product reads/minute.
  }
  console.log(JSON.stringify({complete:true,total:codes.length}));
}
if (require.main === module) main().catch(error=>{console.error(error.message);process.exitCode=1;});
