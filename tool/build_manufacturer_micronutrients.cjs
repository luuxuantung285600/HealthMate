'use strict';
// Read cached manufacturer pages only. Exact variant/core values + package image
// must match before adding facts; never extrapolate undeclared vitamins.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {parseHTML}=require('../admin-web/node_modules/linkedom');
const root=path.resolve(__dirname,'..');
const identityKeys=['name','sourceLabel','servingBasis','unit','kcalPer100g','proteinGPer100g','carbsGPer100g','fatGPer100g'];
const norm=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/đ/g,'d').toLowerCase();
const pages={
  'mi-hao-hao':'hao-hao', 'pho-de-nhat':'pho-de-nhat','mien-phu-huong':'mien-phu-huong',
  'hu-tieu-nhip-song':'hu-tieu-nhip-song','pho-tron-de-nhat':'pho-tron-de-nhat'
};
function number(raw,key,unit){
 const m=raw.match(/^\s*([\d.,]+)\s*(kcal|mg|g)\s*$/i);if(!m||m[2].toLowerCase()!==unit)return null;
 const grouped=key==='sodium'&&/^\d{1,3}([.,]\d{3})+$/.test(m[1]);
 const v=Number(grouped?m[1].replace(/[.,]/g,''):m[1].replace(',','.'));
 return Number.isFinite(v)&&v>=0?v:null;
}
function rowsFrom(block){
 const out={};
 for(const row of block.querySelectorAll('.left .dl')){
  const label=row.querySelector('.dt')?.textContent.trim()||'',raw=row.querySelector('.dd')?.textContent.trim()||'';
  const n=norm(label);
  const key=n.includes('nang luong')?'kcal':n.includes('dam')?'proteinG':n.includes('carbohydrat')?'carbsG':
   n.includes('bao hoa')?'saturatedFat':n.includes('beo')?'fatG':n.includes('duong tong')?'sugar':n.includes('natri')?'sodium':null;
  if(!key)continue;const value=number(raw,key,key==='kcal'?'kcal':key==='sodium'?'mg':'g');
  if(value!==null)out[key]={value,raw,label};
 }
 return out;
}
function build(sourceDir){
 const catalog=JSON.parse(fs.readFileSync(path.join(root,'data/food_catalog/packaged.json'),'utf8')).foods;
 const foods={},skipped=[],sources={};
 for(const food of catalog){
  const d=food.sourceDetails;
  const product=new URL(food.sourceUrl).pathname.split('/').filter(Boolean).at(-1);
  let name=pages[product],values={},basis,weight;
  if(new URL(food.sourceUrl).hostname.endsWith('thmilk.vn')){
   name=food.id.includes('natural')?'th-yogurt-natural':food.id.includes('durian')?'th-yogurt-durian':'th-yogurt';
  }
  if(!name){skipped.push({id:food.id,reason:'no-reviewed-manufacturer-page'});continue;}
  const file=path.join(sourceDir,name+'.html');if(!fs.existsSync(file)){skipped.push({id:food.id,reason:'missing-snapshot'});continue;}
  const bytes=fs.readFileSync(file),html=bytes.toString('utf8'),{document}=parseHTML(html);
  if(new URL(food.sourceUrl).hostname.endsWith('thmilk.vn')){
   document.querySelectorAll('style,script').forEach(n=>n.remove());
   const text=document.body.textContent.replace(/\s+/g,' ');
   const start=text.indexOf('Thành phần dinh dưỡng trung bình trong 100 g');
   if(start<0){skipped.push({id:food.id,reason:'unclear-100g-basis'});continue;}
   const section=text.slice(start,start+650);
   for(const [key,label,unit] of [['kcal','Năng lượng','kcal'],['proteinG','Chất đạm','g'],['carbsG','Carbohydrat','g'],['fatG','Chất béo','g'],['sugar','Đường tổng số','g'],['sodium','Natri','mg'],['calcium','Calci','mg']]){
    const m=section.match(new RegExp(label+'\\s+([\\d.,]+)\\s*'+unit+'\\b','i'));
    if(m){const raw=m[1]+' '+unit;values[key]={value:number(raw,key,unit),label,raw};}
   }
   basis='per_100g';weight=100;
  }else{
   if(d.basis!=='per_package'||!html.includes(d.packageImageUrl)){skipped.push({id:food.id,reason:'package-image-or-basis-changed'});continue;}
   const block=document.querySelector('.block03 [data-tab="tab'+d.variantIndex+'"]');
   if(!block){skipped.push({id:food.id,reason:'variant-missing'});continue;}
   values=rowsFrom(block);basis='per_package';weight=d.netWeightGrams;
  }
  const expected=Object.fromEntries(['kcal','proteinG','carbsG','fatG'].map(k=>[k,basis==='per_package'?d.nutrientsPerPackage[k]:food[k+'Per100g']]));
  if(Object.entries(expected).some(([k,v])=>values[k]?.value==null||Math.abs(values[k].value-v)>.00001)){
   skipped.push({id:food.id,reason:'source-macros-changed'});continue;
  }
  const extras={},evidenceRows={};
  for(const key of ['sugar','sodium','calcium','saturatedFat']){
   if(values[key]?.value==null||Object.hasOwn(food.extraNutrientsPer100g||{},key))continue;
   extras[key]=values[key].value*100/weight;evidenceRows[key]=values[key];
  }
  if(!Object.keys(extras).length)continue;
  const source='manufacturer-'+name;
  sources[source]={url:food.sourceUrl,sha256:crypto.createHash('sha256').update(bytes).digest('hex')};
  foods[food.id]={identity:Object.fromEntries(identityKeys.map(k=>[k,food[k]])),extraNutrientsPer100g:extras,
    evidence:{source,basis,netWeightGrams:weight,variantIndex:d.variantIndex??null,packageImageUrl:d.packageImageUrl??null,rows:evidenceRows}};
 }
 // Independently cross-check other manufacturers against existing packaged
 // rows. A matching value already present is evidence, not a new nutrient.
 const crossChecks=[];
 const additions=JSON.parse(fs.readFileSync(path.join(root,'assets/nutrition/catalog-additions-2026-11-19.json'),'utf8')).foods;
 for(const [id,name,url] of [
  ['off-8934673605823','vinamilk-yogurt-natural','https://www.vinamilk.com.vn/products/sua-chua-an-vinamilk-khong-duong'],
  ['off-8934673900928','vinamilk-cheese','https://www.vinamilk.com.vn/products/pho-mai-vinamilk'],
  ['off-8935217413508','th-yogurt-less-sugar','https://thmilk.vn/products/sua-chua-an-th-true-yogurt-it-duong/']]){
  const file=path.join(sourceDir,name+'.html'),food=additions.find(f=>f.id===id);
  if(!fs.existsSync(file)||!food)continue;
  const bytes=fs.readFileSync(file),{document}=parseHTML(bytes.toString('utf8'));
  document.querySelectorAll('script,style').forEach(n=>n.remove());
  const body=document.body.textContent.replace(/\s+/g,' ');
  const match=body.match(/(?:Giá trị|Thành phần) dinh dưỡng trung bình trong 100 g[^:]*:/);
  if(!match)continue;
  const section=body.slice(match.index,match.index+400),facts={};
  for(const [key,label,unit] of [['kcal','Năng lượng','kcal'],['proteinG','Chất đạm','g'],['carbsG','Carbo[n]?hydrat','g'],['fatG','Chất béo','g'],['calcium','Calci','mg'],['sodium','Natri','mg'],['sugar','Đường tổng số','g']]){
   const m=section.match(new RegExp(label+'[:\\s]+([\\d.,]+)\\s*'+unit+'\\b','i'));
   if(m)facts[key]=number(m[1]+' '+unit,key,unit);
  }
  const same=['kcal','proteinG','carbsG','fatG'].every(k=>facts[k]!=null&&Math.abs(facts[k]-food[k+'Per100g'])<.00001);
  crossChecks.push({id,url,sha256:crypto.createHash('sha256').update(bytes).digest('hex'),basis:'per_100g',
   status:same?'core-values-match-existing-record':'rejected-core-values-changed',facts,
   note:'Product-variant cross-check only. No undeclared vitamins inferred; no existing value overwritten.'});
 }
 return {reviewedOn:'2026-11-29',sources,foods,skipped,crossChecks};
}
if(require.main===module){
 const sourceDir=process.argv[2]||path.join(root,'build/micronutrients/sources');
 const result=build(sourceDir);
 if(process.argv.includes('--write'))fs.writeFileSync(path.join(root,'data/food_catalog/manufacturer-micronutrients-2026-11-29.json'),JSON.stringify(result,null,2)+'\n');
 console.log(JSON.stringify({enriched:Object.keys(result.foods).length,sources:Object.keys(result.sources),skipped:result.skipped},null,2));
}
module.exports={number,rowsFrom,build};
