'use strict';
// Offline review only. No credentials, API calls or cloud-write mode.
const fs=require('node:fs'),path=require('node:path');
const {isDeepStrictEqual:equal}=require('node:util');
const {decode}=require('./import_food_catalog.cjs');
const project='healthmate-app-20261013';
function plan(documents,overlay){
 const updates=[],skipped=[];
 const base='projects/'+project+'/databases/(default)/documents/food_catalog/';
 const seen=new Set();
 for(const doc of documents){
  if(!doc.name?.startsWith(base)||doc.name.slice(base.length).includes('/')||!doc.updateTime)throw Error('Invalid catalog snapshot path/version.');
  const id=doc.name.slice(base.length);if(seen.has(id))throw Error('Duplicate catalog ID.');seen.add(id);
  const row=overlay.foods[id];if(!row)continue;
  const before=decode(doc.fields);
  if(Object.entries(row.identity).some(([k,v])=>!equal(before[k],v))){skipped.push({id,reason:'identity-source-or-core-values-changed'});continue;}
  const existing=before.extraNutrientsPer100g;
  if(Object.hasOwn(before,'extraNutrientsPer100g')&&(!existing||typeof existing!=='object'||Array.isArray(existing)||Object.keys(existing).length===0)){
   skipped.push({id,reason:'explicitly-cleared-or-invalid-extras'});continue;
  }
  const patch={};
  for(const [k,v] of Object.entries(row.extraNutrientsPer100g)){
   if(!Object.hasOwn(existing||{},k))patch['extraNutrientsPer100g.'+k]=v;
  }
  if(!Object.keys(patch).length)continue;
  if(before.sourceDetails?.micronutrientEvidence&&!equal(before.sourceDetails.micronutrientEvidence,row.evidence)){
   skipped.push({id,reason:'existing-evidence-conflict'});continue;
  }
  patch['sourceDetails.micronutrientEvidence']={...row.evidence,releaseVersion:'micronutrients-2026-11-29-v2',
   sourceUrl:overlay.sources[row.evidence.source].url,sourceSha256:overlay.sources[row.evidence.source].sha256};
  updates.push({id,updateTime:doc.updateTime,patch});
 }
 return {project,mode:'offline-review-only',cloudWrites:0,documents:documents.length,updates,skipped};
}
if(require.main===module){
 const [snapshot,destination]=process.argv.slice(2);
 if(!snapshot||!destination)throw Error('Usage: node tool/plan_micronutrient_release.cjs <food_catalog-wire-snapshot.json> <build/new-plan.json>');
 const target=path.resolve(destination),build=path.resolve(__dirname,'../build')+path.sep;
 if(!target.startsWith(build))throw Error('Plan must stay inside build/.');
 const raw=JSON.parse(fs.readFileSync(snapshot,'utf8'));
 const documents=Array.isArray(raw)?raw:raw.documents;
 const overlay=JSON.parse(fs.readFileSync(path.resolve(__dirname,'../assets/nutrition/micronutrients-2026-11-29.json'),'utf8'));
 const result=plan(documents,overlay);
 fs.writeFileSync(target,JSON.stringify(result,null,2)+'\n',{flag:'wx'});
 console.log(JSON.stringify({documents:result.documents,updates:result.updates.length,skipped:result.skipped.length,cloudWrites:0}));
}
module.exports={plan};
