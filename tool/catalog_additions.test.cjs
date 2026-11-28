'use strict';
const test = require('node:test'), assert = require('node:assert/strict'), fs = require('node:fs');
const {wire} = require('./publish_verified_nutrients.cjs');
const {decode} = require('./import_food_catalog.cjs');
const {planRelease, makeWrites, verifyRelease, catalog} = require('./publish_food_additions.cjs');
const read = p => JSON.parse(fs.readFileSync(p,'utf8'));
const foods = read('assets/nutrition/catalog-additions-2026-11-19.json').foods;
const actor = 'firebase-cli:'+'a'.repeat(24);
const doc = (id,data) => ({name:'projects/healthmate-app-20261013/databases/(default)/documents/food_catalog/'+id,fields:wire(data).mapValue.fields,createTime:'2026-01-01T00:00:00Z',updateTime:'2026-11-19T00:00:00Z'});
test('release is exactly 500 distinct photo-backed additions and excludes all historical identities',()=>{
 assert.equal(catalog().length,500);
 const before=read('data/food_catalog/photo-coverage-500.json').foods.map(f=>doc(f.id,f));
 const plan=planRelease(foods,before);
 assert.equal(plan.creates.length,500); assert.deepEqual(plan.skipped,[]); assert.deepEqual(plan.conflicts,[]);
});
test('source nutrition is copied exactly; recipes remain reproducible estimates; OFF units remain mass-based',()=>{
 const usda=new Map(['usda-sr-legacy','usda-current'].flatMap(n=>read('assets/nutrition/'+n+'.json').foods).map(f=>[f.id,f]));
 const base=new Map(read('assets/nutrition/vietnamese-foods.json').foods.map(f=>[f.id,f]));
 const evidence=new Map(read('data/food_catalog/additions-off-evidence.json').products.map(p=>[p.code,p]));
 const off=read('assets/nutrition/catalog-additions-off-2026-11-19.json');
 assert.equal(off.license,'ODbL-1.0 / DbCL-1.0');
 assert.deepEqual(off.foods,foods.filter(f=>f.sourceDetails.method==='open_food_facts'));
 for(const f of foods){
  assert.equal(f.isEstimated,true);assert.equal(f.unit,'g');assert.equal(f.servingBasis,'per_100g');
  for(const key of ['kcalPer100g','proteinGPer100g','carbsGPer100g','fatGPer100g']){
   if(usda.has(f.id))assert.equal(f[key],usda.get(f.id)[key],f.id+' '+key);
   if(f.sourceDetails.method==='recipe_estimate'){
    const d=f.sourceDetails,expected=d.ingredients.reduce((a,i)=>a+base.get('vn2007-'+i.reference)[key]*i.grams/100,0)*100/d.yieldGrams;
    assert.equal(f[key],Math.round((expected+Number.EPSILON)*100)/100);
    assert.match(d.note,/giả định/);assert.match(f.sourceLabel,/Ước tính/);
   }
  }
  if(f.sourceDetails.method==='open_food_facts'){
   const p=evidence.get(f.barcode);assert.equal(p.nutrition_data_per,'100g');assert.doesNotMatch(p.quantity||'',/\b(?:ml|cl|litre|liter)\b|\d\s*l\b/i);
   for(const [key,n] of [['kcalPer100g','energy-kcal'],['proteinGPer100g','proteins'],['carbsGPer100g','carbohydrates'],['fatGPer100g','fat']])assert.equal(f[key],p.nutriments[n+'_100g']);
   if(f.extraNutrientsPer100g?.sodium!=null)assert.equal(f.extraNutrientsPer100g.sodium,Math.round((p.nutriments.sodium_100g*1000+Number.EPSILON)*100)/100);
   assert.equal(f.sourceDetails.databaseLicense,'ODbL-1.0');assert.match(f.sourceLabel,/cộng đồng/);
  }
 }
});
test('plan detects existing IDs, normalized names and barcodes without updating existing documents',()=>{
 const a=foods[0],b=foods.find(f=>f.barcode);
 assert.deepEqual(planRelease([a],[doc(a.id,{name:'Renamed by admin'})]).skipped,[a.id]);
 assert.equal(planRelease([a],[doc('other',{name:a.name.toUpperCase()})]).conflicts.length,1);
 assert.equal(planRelease([b],[doc('other',{name:'Other',barcode:b.barcode})]).conflicts.length,1);
});
test('each food and audit has create-only preconditions; readback rejects unrelated writes and changed nutrition',()=>{
 const f=foods[0],before=[doc('old',{name:'Keep',isActive:false})],writes=makeWrites([f],actor);
 assert.equal(writes.length,2);assert.ok(writes.every(w=>w.currentDocument.exists===false&&!w.delete&&!w.updateMask&&!w.update.name.includes('/users/')));
 assert.equal(writes[1].updateTransforms[0].fieldPath,'at');assert.equal(writes[0].updateTransforms[0].fieldPath,'updatedAt');
 assert.throws(()=>makeWrites([f],'bad'));
 const added={...writes[0].update,fields:{...writes[0].update.fields,updatedAt:{timestampValue:'2026-11-19T00:00:00Z'}}};
 const after=[...before,added];assert.deepEqual(verifyRelease([f],before,after,actor),{created:1,unchanged:1,total:2});
 const damaged=structuredClone(after);damaged[0].fields.isActive={booleanValue:true};assert.throws(()=>verifyRelease([f],before,damaged,actor));
 const wrong=structuredClone(after);wrong[1].fields.kcalPer100g={doubleValue:999};assert.throws(()=>verifyRelease([f],before,wrong,actor));
 const extra=structuredClone(after);extra[1].fields.unreviewed={booleanValue:true};assert.throws(()=>verifyRelease([f],before,extra,actor));
 assert.throws(()=>verifyRelease([f],before,before,actor));
 assert.equal(decode(added.fields).isActive,true);
});
