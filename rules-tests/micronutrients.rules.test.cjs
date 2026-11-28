const {test,before,after,beforeEach}=require('node:test');
const fs=require('node:fs');
const {initializeTestEnvironment,assertSucceeds,assertFails}=require('@firebase/rules-unit-testing');
const {doc,setDoc,getDoc,serverTimestamp,Timestamp}=require('firebase/firestore');
const schema=require('../data/food_catalog/micronutrient-schema.json').nutrients;
let env;
const wire=(values,length=32)=>'['+schema.slice(0,length).map(n=>values[n.key]??'null').join(',')+']';
const extras=Object.fromEntries(schema.map(n=>[n.key,n.key==='vitaminD'?0:1.25]));
const baseItem={foodId:'fixture',name:'Fixture',grams:100,kcal:120,proteinG:6,carbsG:15,fatG:4,sourceLabel:'Synthetic',isEstimated:true};
const meal=vector=>({mealType:'breakfast',consumedAt:Timestamp.now(),dateKey:new Date().toISOString().slice(0,10),
 timezoneOffsetMinutes:0,items:Array(5).fill({...baseItem,nutrientVectorV1:vector}).map(({grams,...i})=>({...i,quantity:grams,quantityUnit:'g'})),
 totalKcal:600,totalProteinG:30,totalCarbsG:75,totalFatG:20,source:'manual',schemaVersion:5,
 createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
before(async()=>{const [host,port]=(process.env.FIRESTORE_EMULATOR_HOST||'127.0.0.1:8080').split(':');env=await initializeTestEnvironment({projectId:'demo-healthmate-micronutrients',
 firestore:{host,port:Number(port),rules:fs.readFileSync('../firestore.rules','utf8')}});});
beforeEach(()=>env.clearFirestore());after(()=>env?.cleanup());
const db=uid=>env.authenticatedContext(uid,{email_verified:true}).firestore();
test('all 32 nutrients survive five rows; legacy eight slots still accepted; cross UID denied',async()=>{
 const a=db('alice'),r=doc(a,'users/alice/meal_logs/extended');
 await assertSucceeds(setDoc(r,meal(wire(extras))));
 await assertSucceeds(getDoc(r));
 await assertFails(getDoc(doc(db('bob'),r.path)));
 await assertSucceeds(setDoc(doc(a,'users/alice/meal_logs/legacy'),meal(wire(extras,8))));
 for(const vector of [wire({...extras,vitaminD:-1}),wire({...extras,vitaminD:1000001}),
   wire({...extras,vitaminB12:'"fake"'}),'[1,2,3,4,5,6,7,8,9]']){
  await assertFails(setDoc(doc(a,'users/alice/meal_logs/bad'),meal(vector)));
 }
});
test('six ingredient recipe vectors can mix legacy and extended rows within evaluation budget',async()=>{
 const a=db('alice'),data={name:'Recipe fixture',ingredients:Array(6).fill(baseItem),
  nutrientVectorsV1:Array.from({length:6},(_,i)=>wire(extras,i===0?8:32)).join('|'),yieldGrams:600,servingsCount:2,
  sourceLabel:'Synthetic',isEstimated:true,schemaVersion:3,createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
 await assertSucceeds(setDoc(doc(a,'users/alice/recipes/extended'),data));
 await assertFails(setDoc(doc(a,'users/alice/recipes/bad'),{...data,nutrientVectorsV1:wire(extras)}));
});
test('custom food map permits declared micronutrients and rejects unknown keys and unsafe values',async()=>{
 const a=db('alice'),data={name:'Custom',alternateNames:[],servingBasis:'per_100g',
 kcalPer100g:100,proteinGPer100g:4,carbsGPer100g:10,fatGPer100g:5,extraNutrientsPer100g:extras,
 defaultServingGrams:100,servingLabel:null,servingGrams:null,sourceLabel:'Label',isEstimated:true,
 schemaVersion:3,createdAt:serverTimestamp(),updatedAt:serverTimestamp()};
 await assertSucceeds(setDoc(doc(a,'users/alice/custom_foods/extended'),data));
 for(const patch of [{...extras,vitaminD:-1},{...extras,iodine:1000001},{...extras,unknown:1},{...extras,vitaminA:'1'}]){
  await assertFails(setDoc(doc(a,'users/alice/custom_foods/bad'),{...data,extraNutrientsPer100g:patch}));
 }
});
