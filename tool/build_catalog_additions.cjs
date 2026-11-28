'use strict';
// Offline, deterministic nutrition builder. No network or Firebase writes.
const fs = require('node:fs');
const path = require('node:path');
const {decode} = require('./import_food_catalog.cjs');
const root = path.resolve(__dirname, '..');
const read = p => JSON.parse(fs.readFileSync(path.join(root,p),'utf8'));
const save = (p,v) => fs.writeFileSync(path.join(root,p),JSON.stringify(v,null,2)+'\n');
const version = 'food-additions-20261119-v1';
const normalize = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/đ/g,'d').toLowerCase().trim().replace(/\s+/g,' ');
const tsv = p => {const [header,...lines]=fs.readFileSync(path.join(root,p),'utf8').trim().split(/\r?\n/);const keys=header.split('\t');return lines.map(l=>Object.fromEntries(l.split('\t').map((v,i)=>[keys[i],v])));};
const round = n => Math.round((n+Number.EPSILON)*100)/100;
function offFood(s,p) {
  const n=p.nutriments;
  if (p.code!==s.barcode || p.nutrition_data_per!=='100g' || p.data_quality_errors_tags?.length) throw Error('OFF identity/basis/quality mismatch '+s.key);
  if (/\b(ml|cl|litre|liter|liters|litres)\b|\d\s*l\b/i.test(p.quantity||'')) throw Error('Volume product needs separate verified mass basis '+s.key);
  const sourceUrl='https://world.openfoodfacts.org/product/'+p.code;
  const food={id:s.key,name:s.name,alternateNames:[p.product_name_vi,p.product_name,p.product_name_en,p.brands].filter(Boolean).filter((v,i,a)=>a.indexOf(v)===i),category:s.category,
    servingBasis:'per_100g',unit:'g',kcalPer100g:n['energy-kcal_100g'],proteinGPer100g:n.proteins_100g,carbsGPer100g:n.carbohydrates_100g,fatGPer100g:n.fat_100g,
    isEstimated:true,sourceLabel:'Open Food Facts · đóng góp cộng đồng · ODbL · tham khảo',sourceUrl,catalogVersion:version,
    dataSource:'local',barcode:p.code,brand:s.brand||p.brands||'',dietaryClass:'unknown',ingredientsKnown:false,
    sourceDetails:{method:'open_food_facts',barcode:p.code,basis:'per_100g',nutritionDataPer:p.nutrition_data_per,originalName:p.product_name_vi||p.product_name||p.product_name_en,
      quantity:p.quantity||'',lastModifiedUnix:p.last_modified_t,reviewedOn:'2026-11-19',databaseLicense:'ODbL-1.0',contentsLicense:'DbCL-1.0',licenseUrl:'https://world.openfoodfacts.org/terms-of-use',
      note:'Dữ liệu cộng đồng chép từ Open Food Facts, chưa được HealthMate xác nhận độc lập từ phân tích mẫu. Đối chiếu nhãn trên bao bì thực tế; công thức và nhãn có thể thay đổi. Nhập khối lượng g của sản phẩm ở trạng thái bán, không nhập ml hoặc suy ra khối lượng từ thể tích.'}};
  if (Number.isFinite(n.fiber_100g)) food.fiberGPer100g=n.fiber_100g;
  const extras={};
  for(const [source,target,factor] of [['sugars','sugar',1],['saturated-fat','saturatedFat',1],['sodium','sodium',1000],['potassium','potassium',1000],['calcium','calcium',1000],['iron','iron',1000],['vitamin-c','vitaminC',1000],['cholesterol','cholesterol',1000]]) {
    const value=n[source+'_100g'];
    if (Number.isFinite(value)&&value>=0) extras[target]=round(value*factor);
  }
  if(Object.keys(extras).length) food.extraNutrientsPer100g=extras;
  const serving=p.serving_size?.match(/^([\d.]+)\s*g$/i);
  if(serving&&Number(serving[1])>0&&Number(serving[1])<=2000) {
    food.servingLabel='khẩu phần ghi trên nhãn';food.servingGrams=Number(serving[1]);food.defaultServingGrams=Number(serving[1]);
    food.portionSource='Open Food Facts · serving_size: '+p.serving_size+'; cân lại khẩu phần thực tế.';
  }
  return food;
}
function recipeFood(s,spec,base) {
  if(['vn-banh-bot-loc','vn-banh-da-lon','vn-goi-xoai-tom','vn-banh-trang-tron'].includes(spec.id)) throw Error('Unverified ingredient identity excluded '+spec.id);
  const ingredients=spec.ingredients.split(',').map(v=>{const [reference,grams]=v.split(':');if(!base.has('vn2007-'+reference))throw Error('Missing recipe reference '+reference);return {reference,grams:Number(grams)};});
  const yieldGrams=Number(spec.yieldGrams);
  const f={id:s.key,name:s.name,alternateNames:[s.name.replace(/\s*\(.*$/,'')],category:s.category||'Món ăn Việt',servingBasis:'per_100g',unit:'g',isEstimated:true,
    sourceLabel:'HealthMate · Công thức tham khảo từ VDD 2007 · Ước tính',sourceUrl:'https://www.fao.org/fileadmin/templates/food_composition/documents/pdf/VTN_FCT_2007.pdf',catalogVersion:version,
    servingLabel:'phần thành phẩm tham khảo',servingGrams:yieldGrams,defaultServingGrams:yieldGrams,portionSource:'Khối lượng thành phẩm do HealthMate giả định; không phải khẩu phần tiêu chuẩn.',
    sourceDetails:{method:'recipe_estimate',yieldGrams,ingredients,note:base.get('vn-pho-bo').sourceDetails.note + ' Nước bổ sung/bay hơi được phản ánh qua khối lượng thành phẩm giả định. Dừa già (nếu có) được giả định xay cả thịt với nước, không lọc bã; không thay dừa già bằng cùng khối lượng nước cốt dừa.'}};
  for(const k of ['kcalPer100g','proteinGPer100g','carbsGPer100g','fatGPer100g'])f[k]=round(ingredients.reduce((a,i)=>a+base.get('vn2007-'+i.reference)[k]*i.grams/100,0)*100/yieldGrams);
  return f;
}
function build() {
  const selections=read('data/food_catalog/additions-photo-selection.json').selections;
  const natural=new Map([...tsv('data/food_catalog/additions-natural-selection.tsv'),...tsv('data/food_catalog/additions-extra-selection.tsv')].map(r=>[Number(r.fdcId),r]));
  const recipes=new Map(tsv('data/food_catalog/additions-recipe-selection.tsv').map(r=>[r.id,r]));
  const references=new Map(['usda-sr-legacy.json','usda-current.json'].flatMap(p=>read('assets/nutrition/'+p).foods).map(f=>[f.id,f]));
  const base=new Map(read('assets/nutrition/vietnamese-foods.json').foods.map(f=>[f.id,f]));
  // Cached official evidence is retained separately so subsequent builds are offline.
  const evidencePath='data/food_catalog/additions-off-evidence.json';
  let evidence=fs.existsSync(path.join(root,evidencePath))?read(evidencePath).products:[];
  const evidenceMap=new Map(evidence.map(p=>[p.code,p]));
  for(const s of selections.filter(s=>s.kind==='off')) if(!evidenceMap.has(s.barcode)) {
    const p=read('build/catalog-additions-20261119/off-products/'+s.barcode+'.json').product;
    evidenceMap.set(s.barcode,Object.fromEntries(['code','product_name','product_name_vi','product_name_en','brands','quantity','nutrition_data_per','nutriments','data_quality_errors_tags','last_modified_t','serving_size','image_front_url','images'].filter(k=>p[k]!==undefined).map(k=>[k,p[k]])));
  }
  const foods=selections.map(s=>{
    if(s.kind==='off')return offFood(s,evidenceMap.get(s.barcode));
    if(recipes.has(s.key))return recipeFood(s,recipes.get(s.key),base);
    const f=references.get(s.key),spec=natural.get(f?.fdcId);
    if(!f||!spec)throw Error('Missing USDA reference '+s.key);
    return {...f,dataSource:'usda',name:s.name,category:spec.category,alternateNames:[...new Set([f.originalName,...f.alternateNames,f.name].filter(Boolean))],catalogVersion:version};
  });
  for(const food of foods) {
    if(food.category==='Cá và hải sản')food.category='Hải sản';
    if(food.category==='Nấm')food.category='Rau củ';
  }
  const baseline=read('data/food_catalog/photo-coverage-500.json').foods;
  const ids=new Set(baseline.map(f=>f.id)),names=new Set(baseline.map(f=>normalize(f.name)));
  for(const f of foods) {
    if(ids.has(f.id)||names.has(normalize(f.name)))throw Error('Duplicate existing/addition identity '+f.id+' '+f.name);
    ids.add(f.id);names.add(normalize(f.name));
    for(const k of ['kcalPer100g','proteinGPer100g','carbsGPer100g','fatGPer100g'])if(!Number.isFinite(f[k])||f[k]<0||f[k]>(k==='kcalPer100g'?1000:100))throw Error('Invalid macro '+f.id);
    if(f.proteinGPer100g+f.carbsGPer100g+f.fatGPer100g>101)throw Error('Mass balance '+f.id);
  }
  const selectedEvidence=selections.filter(s=>s.kind==='off').map(s=>evidenceMap.get(s.barcode));
  save(evidencePath,{version,retrievedOn:'2026-11-19',source:'https://world.openfoodfacts.org',databaseLicense:'ODbL-1.0',contentsLicense:'DbCL-1.0',products:selectedEvidence});
  const off=foods.filter(f=>f.sourceDetails.method==='open_food_facts');
  save('assets/nutrition/catalog-additions-off-2026-11-19.json',{version,license:'ODbL-1.0 / DbCL-1.0',attribution:'© Open Food Facts contributors',licenseUrl:'https://world.openfoodfacts.org/terms-of-use',note:'Isolated derived OFF database. Nutrition is source-reported, not independently verified by HealthMate.',foods:off});
  save('assets/nutrition/catalog-additions-2026-11-19.json',{version,reviewedOn:'2026-11-19',note:'Collective release: USDA public-domain reference records, HealthMate explicit recipe estimates, and separately available OFF ODbL derived database. Every addition has a reviewed local image; photos do not determine nutrition.',offDatabaseAsset:'assets/nutrition/catalog-additions-off-2026-11-19.json',foods});
  console.log(JSON.stringify({foods:foods.length,off:off.length,usda:foods.filter(f=>Number.isInteger(f.fdcId)).length,recipes:foods.filter(f=>f.sourceDetails.method==='recipe_estimate').length}));
  return foods;
}
module.exports={build,offFood,recipeFood,normalize};
if(require.main===module) build();
