import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {nutrientDefinitions,extraNutrientFields,catalogExtras} from '../dist/nutrition-values.mjs';
import {foodPayload} from '../dist/validation.mjs';
const fields={name:'Test',category:'Test',kcalPer100g:100,proteinGPer100g:5,carbsGPer100g:10,fatGPer100g:4,
 sourceLabel:'Test source',sourceUrl:'https://example.com/food',isEstimated:true,isActive:false};
test('browser definitions and bounded units match shared append-only schema',()=>{
 const defs=JSON.parse(fs.readFileSync(new URL('../../data/food_catalog/micronutrient-schema.json',import.meta.url))).nutrients;
 assert.deepEqual(nutrientDefinitions,defs.map(({key,label,unit,maximum})=>({key,label,unit,maximum})));
 assert.deepEqual(extraNutrientFields.slice(0,8),['sugar','saturatedFat','sodium','potassium','calcium','iron','vitaminC','cholesterol']);
 assert.deepEqual(catalogExtras({extraNutrientsPer100g:'[0,null,1,null,null,null,null,null]'}),{sugar:0,sodium:1});
 assert.deepEqual(catalogExtras({extraNutrientsPer100g:'[1,2,3,4,5,6,7,8,9]'}),{});
});
test('editing preserves other micronutrients, zero, and explicit clearing',()=>{
 const existing={extraNutrientsPer100g:{vitaminB12:.00001,vitaminD:0,iodine:2}};
 assert.deepEqual(foodPayload({...fields,'extra-iodine':'3,5'},existing).extraNutrientsPer100g,{vitaminB12:.00001,vitaminD:0,iodine:3.5});
 assert.deepEqual(foodPayload({...fields,'extra-vitaminD':''},existing).extraNutrientsPer100g,{vitaminB12:.00001,iodine:2});
 for(const value of [-1,1000001,Infinity,'not a number'])assert.throws(()=>foodPayload({...fields,'extra-vitaminD':value}));
});
test('source overlay is bounded, complete in provenance, and never overwrites existing data',()=>{
 const overlay=JSON.parse(fs.readFileSync(new URL('../../assets/nutrition/micronutrients-2026-11-29.json',import.meta.url)));
 const catalog=new Map();
 for(const name of ['vietnamese-foods','usda-sr-legacy','usda-current','catalog-additions-2026-11-19']){
  for(const food of JSON.parse(fs.readFileSync(new URL('../../assets/nutrition/'+name+'.json',import.meta.url))).foods)catalog.set(food.id,food);
 }
 for(const [id,row] of Object.entries(overlay.foods)){
  const food=catalog.get(id);assert.ok(food);
  assert.ok(overlay.sources[row.evidence.source]?.url.startsWith('https://'));
  for(const [key,value] of Object.entries(row.identity))assert.equal(value,food[key]);
  for(const [key,value] of Object.entries(row.extraNutrientsPer100g)){
   const definition=nutrientDefinitions.find(n=>n.key===key);assert.ok(definition);
   assert.ok(Number.isFinite(value)&&value>=0&&value<=definition.maximum);
   assert.equal(Object.hasOwn(food.extraNutrientsPer100g||{},key),false);
   if(key==='sugar')assert.ok(value<=food.carbsGPer100g+.05);
   if(key==='saturatedFat')assert.ok(value<=food.fatGPer100g+.05);
  }
 }
 assert.equal(overlay.foods['vn-pho-bo'],undefined);
 assert.equal(overlay.foods['vn2007-5010'].extraNutrientsPer100g.sugar,undefined);
});
