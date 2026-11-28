'use strict';
// Create-only, audited publication of reviewed public foods. No user paths.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {isDeepStrictEqual:equal}=require('node:util');
const {wire}=require('./publish_verified_nutrients.cjs');
const {decode}=require('./import_food_catalog.cjs');
const {version,normalize}=require('./build_api_foods.cjs');
const root=path.resolve(__dirname,'..'),project='healthmate-app-20261013';
const prefix=`projects/${project}/databases/(default)/documents`;
const canonical=v=>Array.isArray(v)?v.map(canonical):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v;
const hash=v=>crypto.createHash('sha256').update(JSON.stringify(canonical(v))).digest('hex');
function makeWrites(foods,actor){return foods.flatMap(food=>{
  const {id,...data}=food,operation=`${version}-${id}`;
  const fields={...data,updatedBy:actor,lastAdminOperationId:operation};
  return [{update:{name:`${prefix}/food_catalog/${id}`,fields:wire(fields).mapValue.fields},currentDocument:{exists:false},updateTransforms:[{fieldPath:'updatedAt',setToServerValue:'REQUEST_TIME'}]},
    {update:{name:`${prefix}/admin_audit/${operation}`,fields:wire({actorUid:actor,entityType:'food_catalog',entityId:id,changedFields:[...Object.keys(fields),'updatedAt'],reason:`Nhập API Việt Nam · ảnh thật nền trắng đã duyệt · ${version}`}).mapValue.fields},currentDocument:{exists:false},updateTransforms:[{fieldPath:'at',setToServerValue:'REQUEST_TIME'}]}];
});}
function verify(foods,before,after,actor){
  const map=new Map(after.map(d=>[d.name,d]));
  if(after.length!==before.length+foods.length)throw Error('unexpected-catalog-count');
  for(const old of before)if(!equal(old,map.get(old.name)))throw Error('existing-food-changed');
  for(const expected of makeWrites(foods,actor).filter(w=>w.update.name.includes('/food_catalog/'))){
    const actual=map.get(expected.update.name);if(!actual?.fields.updatedAt?.timestampValue)throw Error('missing-created-food');
    const fields={...actual.fields};delete fields.updatedAt;
    if(!equal(decode(fields),decode(expected.update.fields)))throw Error('readback-mismatch');
  }
  const active=after.filter(d=>decode(d.fields).isActive!==false).length;
  return {created:foods.length,unchanged:before.length,total:after.length,active,hidden:after.length-active,remainingTo2000:Math.max(0,2000-active)};
}
async function main(){
  const [mode,destArg]=process.argv.slice(2),dest=path.resolve(destArg||'');
  if(!['review','apply','verify'].includes(mode)||!dest.startsWith(path.join(root,'build')+path.sep))throw Error('Use review|apply|verify <build directory>');
  if(JSON.parse(fs.readFileSync(path.join(root,'.firebaserc'))).projects.default!==project)throw Error('project-mismatch');
  const source=JSON.parse(fs.readFileSync(path.join(root,'data/food_catalog/api-vietnam-2026-11-28.json'))),foods=source.foods;
  if(source.version!==version||!foods.length||new Set(foods.map(f=>f.id)).size!==foods.length||new Set(foods.map(f=>normalize(f.name))).size!==foods.length||source.evidence.length!==foods.length)throw Error('invalid-reviewed-release');
  const auth=require(path.join(process.env.APPDATA,'npm/node_modules/firebase-tools/lib/auth.js')),account=auth.getGlobalDefaultAccount();
  if(!account?.tokens?.refresh_token||!account.user?.email)throw Error('firebase-cli-login-required');
  const actor='firebase-cli:'+crypto.createHash('sha256').update(account.user.email.toLowerCase()).digest('hex').slice(0,24);
  const token=await auth.getAccessToken(account.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform']);
  const api=`https://firestore.googleapis.com/v1/${prefix}`;
  async function request(url,body){const r=await fetch(url,{method:body?'POST':'GET',headers:{Authorization:`Bearer ${token.access_token}`,'Content-Type':'application/json'},...(body?{body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(30000)});if(!r.ok)throw Error(`firebase-http-${r.status}`);return r.json();}
  async function readFoods(){const docs=[];let page;do{const q=new URLSearchParams({pageSize:'500'});if(page)q.set('pageToken',page);const d=await request(api+'/food_catalog?'+q);docs.push(...d.documents||[]);page=d.nextPageToken;}while(page);return docs.sort((a,b)=>a.name.localeCompare(b.name));}
  const save=(p,d)=>fs.writeFileSync(path.join(dest,p),JSON.stringify(d,null,2));
  if(mode==='review'){
    if(fs.existsSync(dest))throw Error('review-directory-must-be-new');fs.mkdirSync(dest,{recursive:true});
    const before=await readFoods(),existing=before.map(d=>({id:d.name.split('/').pop(),...decode(d.fields)}));
    const names=new Set(existing.flatMap(f=>[f.name,...(f.alternateNames||[])]).map(normalize));
    const collisions=foods.filter(f=>names.has(normalize(f.name))||existing.some(old=>old.id===f.id||old.barcode===f.barcode));
    if(collisions.length)throw Error('existing-identity-conflict');
    const active=existing.filter(f=>f.isActive!==false).length;if(active+foods.length>2000)throw Error('active-target-exceeded');
    save('before.json',before);save('writes.json',makeWrites(foods,actor));save('manifest.json',{project,version,actor,sourceHash:hash(source),beforeHash:hash(before),createdAt:new Date().toISOString(),creates:foods.length,activeBefore:active,activeAfter:active+foods.length});
    console.log(JSON.stringify({mode,creates:foods.length,activeBefore:active,activeAfter:active+foods.length,remainingTo2000:2000-active-foods.length}));return;
  }
  const manifest=JSON.parse(fs.readFileSync(path.join(dest,'manifest.json'))),before=JSON.parse(fs.readFileSync(path.join(dest,'before.json')));
  if(manifest.project!==project||manifest.version!==version||manifest.actor!==actor||manifest.sourceHash!==hash(source)||manifest.beforeHash!==hash(before)||!equal(makeWrites(foods,actor),JSON.parse(fs.readFileSync(path.join(dest,'writes.json')))))throw Error('review-changed');
  if(mode==='apply'){
    if(fs.existsSync(path.join(dest,'apply-started.json'))||!equal(before,await readFoods()))throw Error('already-started-or-baseline-changed');
    save('apply-started.json',{at:new Date().toISOString()});
    for(let i=0;i<foods.length;i+=150)save(`receipt-${i}.json`,await request(api+':commit',{writes:makeWrites(foods.slice(i,i+150),actor)}));
  }
  const result=verify(foods,before,await readFoods(),actor);
  for(let i=0;i<foods.length;i+=100){const audits=makeWrites(foods.slice(i,i+100),actor).filter(w=>w.update.name.includes('/admin_audit/'));const records=await request(api+':batchGet',{documents:audits.map(w=>w.update.name)});for(const audit of audits){const actual=records.find(r=>r.found?.name===audit.update.name)?.found;const fields={...actual?.fields};delete fields.at;if(!actual?.fields.at?.timestampValue||!equal(decode(fields),decode(audit.update.fields)))throw Error('audit-readback-mismatch');}}
  save('verified.json',{...result,audits:foods.length,at:new Date().toISOString()});console.log(JSON.stringify({mode,...result,audits:foods.length}));
}
module.exports={makeWrites,verify,canonical,hash};
if(require.main===module)main().catch(error=>{console.error(/^[a-z0-9-]+$/.test(error.message)?error.message:'publication-failed; inspect local review files; no credentials printed');process.exitCode=1;});
