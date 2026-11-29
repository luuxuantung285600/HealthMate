const {test}=require('node:test'),assert=require('node:assert/strict');
const {plan}=require('./plan_micronutrient_release.cjs');
const {writesFor,version}=require('./publish_micronutrients.cjs');
const {wire}=require('./publish_verified_nutrients.cjs');
const identity={name:'Fixture',sourceLabel:'Source',servingBasis:'per_100g',unit:'g',kcalPer100g:100,proteinGPer100g:5,carbsGPer100g:10,fatGPer100g:4};
const supplement={identity,extraNutrientsPer100g:{vitaminD:3,calcium:100},evidence:{source:'fixture',fdcId:123}};
const overlay={foods:{food:supplement},sources:{fixture:{url:'https://example.com/food',sha256:'a'.repeat(64)}}};
const doc=(patch={})=>({name:'projects/healthmate-app-20261013/databases/(default)/documents/food_catalog/food',updateTime:'2026-11-29T00:00:00Z',fields:wire({...identity,...patch}).mapValue.fields});
test('release plan is per-field, source guarded, version guarded and non-mutating',()=>{
 const before=doc({extraNutrientsPer100g:{vitaminD:0,sodium:15}}),copy=structuredClone(before),p=plan([before],overlay);
 assert.deepEqual(before,copy);assert.equal(p.cloudWrites,0);
 assert.equal(p.updates.length,1);
 assert.equal(p.updates[0].patch['extraNutrientsPer100g.calcium'],100);
 assert.equal(Object.hasOwn(p.updates[0].patch,'extraNutrientsPer100g.vitaminD'),false);
 assert.equal(p.updates[0].updateTime,before.updateTime);
 for(const patch of [{extraNutrientsPer100g:{}},{extraNutrientsPer100g:null},{name:'Different'},{unit:'ml'},{kcalPer100g:101}]){
  assert.equal(plan([doc(patch)],overlay).updates.length,0);
 }
 assert.throws(()=>plan([{...before,name:before.name.replace('food_catalog','users')}],overlay));
 assert.throws(()=>plan([before,before],overlay));
});

test('publication is preconditioned, narrowly masked and paired with create-only audits',()=>{
 const actor='firebase-cli:'+'a'.repeat(24),p=plan([doc({extraNutrientsPer100g:{vitaminD:0}})],overlay);
 const writes=writesFor(p.updates,actor);
 assert.equal(writes.length,2);
 assert.deepEqual(writes[0].currentDocument,{updateTime:p.updates[0].updateTime});
 assert.equal(writes[0].update.name.endsWith('/food_catalog/food'),true);
 assert.equal(writes[0].updateMask.fieldPaths.includes('extraNutrientsPer100g.calcium'),true);
 assert.equal(writes[0].updateMask.fieldPaths.includes('extraNutrientsPer100g.vitaminD'),false);
 assert.equal(writes[0].updateMask.fieldPaths.some(k=>['isActive','name','kcalPer100g'].includes(k)),false);
 assert.deepEqual(writes[1].currentDocument,{exists:false});
 assert.equal(writes[1].update.name.endsWith('/admin_audit/'+version+'-food'),true);
 assert.equal(writes[0].updateTransforms[0].fieldPath,'updatedAt');
 assert.equal(writes[1].updateTransforms[0].fieldPath,'at');
 assert.throws(()=>writesFor([{id:'food',updateTime:'t',patch:{name:'overwrite'}}],actor));
 assert.throws(()=>writesFor(p.updates,'not-iam'));
});
