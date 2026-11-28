'use strict';
const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),out=path.join(root,'build/catalog-api-20261128');
async function main(){
  const existing=JSON.parse(fs.readFileSync(path.join(out,'existing-foods.json')));
  const codes=new Set(existing.map(f=>f.barcode || (f.id.startsWith('off-')?f.id.slice(4):null)).filter(Boolean));
  const previous=new Map(JSON.parse(fs.readFileSync(path.join(root,'build/catalog-additions-20261119/off-discovery-union.json'))).map(p=>[p.code,p]));
  const files=fs.readdirSync(path.join(out,'live-products')).sort(),rows=[];
  fs.mkdirSync(path.join(out,'live-images'),{recursive:true});
  for(const file of files){const raw=JSON.parse(fs.readFileSync(path.join(out,'live-products',file))),p=raw.product;
    if(!p || codes.has(p.code) || !p.countries_tags?.includes('en:vietnam') || p.nutrition_data_per!=='100g' || p.data_quality_errors_tags?.length || p.last_modified_t<Date.parse('2023-01-01')/1000 || p.obsolete || !p.image_front_url || !/^https:\/\/images\.openfoodfacts\.org\//.test(p.image_front_url))continue;
    if(/\d\s*(ml|cl|l)\b/i.test(`${p.quantity||''} ${p.serving_size||''}`))continue;
    if(!['energy-kcal','proteins','carbohydrates','fat'].every(k=>typeof p.nutriments?.[k+'_100g']==='number'&&Number.isFinite(p.nutriments[k+'_100g'])))continue;
    const dest=path.join(out,'live-images',p.code+'.jpg');
    if(!fs.existsSync(dest)){
      const cached=path.join(root,'build/catalog-additions-20261119/off-images',p.code+'.jpg');
      if(previous.get(p.code)?.image_front_url===p.image_front_url && fs.existsSync(cached))fs.copyFileSync(cached,dest);
      else try{const r=await fetch(p.image_front_url,{signal:AbortSignal.timeout(15000)});if(r.ok&&r.headers.get('content-type')?.startsWith('image/'))fs.writeFileSync(dest,Buffer.from(await r.arrayBuffer()));}catch{}
    }
    if(fs.existsSync(dest))rows.push({code:p.code,name:p.product_name_vi||p.product_name||p.product_name_en,url:p.image_front_url,retrievedAt:raw.retrievedAt});
  }
  fs.writeFileSync(path.join(out,'live-photo-review.json'),JSON.stringify(rows,null,2));
  console.log(JSON.stringify({sourceRecords:files.length,photosToReview:rows.length}));
}
if(require.main===module)main().catch(e=>{console.error(e.message);process.exitCode=1;});
