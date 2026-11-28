'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const {convertProduct}=require('./build_api_foods.cjs');
const {makeWrites,verify}=require('./publish_api_foods.cjs');
const now='2026-11-28T12:00:00Z';
const p={code:'8936221041763',countries_tags:['en:vietnam'],nutrition_data_per:'100g',quantity:'80 g',last_modified_t:Date.parse('2026-11-01')/1000,image_front_url:'https://images.openfoodfacts.org/images/products/893/622/104/1763/front_vi.3.400.jpg',nutriments:{'energy-kcal_100g':100,proteins_100g:5,carbohydrates_100g:15,fat_100g:2,sodium_100g:.2}};
const selection={code:p.code,name:'Món kiểm thử',visualReview:{whiteBackground:true,noPeople:true,noObstruction:true,noWatermark:true,realProductPhoto:true,sourceUrl:p.image_front_url,sha256:'a'.repeat(64)}};
test('API import preserves units, real zero and unknown nutrients without inventing values',()=>{
  const f=convertProduct(p,selection,now);assert.equal(f.extraNutrientsPer100g.sodium,200);assert.equal(f.fiberGPer100g,undefined);assert.equal(f.isEstimated,true);assert.equal(f.photo.mode,'custom');assert.equal(f.nutritionEvidence.method,'barcode');
  assert.equal(convertProduct({...p,nutriments:{...p.nutriments,proteins_100g:0}},selection,now).proteinGPer100g,0);
  assert.throws(()=>convertProduct({...p,nutriments:{...p.nutriments,proteins_100g:undefined}},selection,now),/proteins/);
});
test('liquid basis, missing market, old or invalid dates and source quality errors are rejected',()=>{
  for(const change of [{quantity:'320ml'},{serving_size:'200 ml'},{nutrition_data_per:'serving'},{countries_tags:[]},{last_modified_t:0},{last_modified_t:undefined},{data_quality_errors_tags:['bad']}])assert.throws(()=>convertProduct({...p,...change},selection,now));
});
test('unreviewed photos, changed source URLs, people and watermarks are rejected',()=>{
  for(const flag of ['whiteBackground','noPeople','noObstruction','noWatermark','realProductPhoto'])assert.throws(()=>convertProduct(p,{...selection,visualReview:{...selection.visualReview,[flag]:false}},now),/photo not reviewed/);
  assert.throws(()=>convertProduct({...p,image_front_url:'https://example.com/photo.jpg'},selection,now),/official front image/);
});
test('publication only creates paired food/audit documents; existing data changes fail readback',()=>{
  const food=convertProduct(p,selection,now),writes=makeWrites([food],'firebase-cli:fixture');
  assert.equal(writes.length,2);for(const w of writes){assert.deepEqual(w.currentDocument,{exists:false});assert.ok(!w.delete);assert.match(w.update.name,/\/(food_catalog|admin_audit)\//);}
  const old={name:'old',fields:{name:{stringValue:'Giữ nguyên'}}};const actual={name:writes[0].update.name,fields:{...writes[0].update.fields,updatedAt:{timestampValue:now}}};
  assert.equal(verify([food],[old],[old,actual],'firebase-cli:fixture').created,1);
  assert.throws(()=>verify([food],[old],[{...old,fields:{}},actual],'firebase-cli:fixture'),/existing-food-changed/);
});
