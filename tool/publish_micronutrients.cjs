'use strict';
// Narrow release: public catalog additions, its Rules, and three admin modules.
// User explicitly authorized Firebase publication after reviewing the 538-row plan.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto'),zlib=require('node:zlib');
const {execFileSync}=require('node:child_process');
const {isDeepStrictEqual:equal}=require('node:util');
const {wire,verifyRelease}=require('./publish_verified_nutrients.cjs');
const {plan}=require('./plan_micronutrient_release.cjs');
const {decode}=require('./import_food_catalog.cjs');
const root=path.resolve(__dirname,'..'),project='healthmate-app-20261013',site='healthmate-admin-vn';
const version='micro-20261129-v2',prefix='projects/'+project+'/databases/(default)/documents';
const hostingApi='https://firebasehosting.googleapis.com/v1beta1';
const rulesApi='https://firebaserules.googleapis.com/v1/projects/'+project;
const changedPaths=['/app.mjs','/nutrition-values.mjs','/validation.mjs'];
const hash=v=>crypto.createHash('sha256').update(v).digest('hex');
const normal=s=>s.replace(/\r\n/g,'\n').trim();
function writesFor(updates,actor){
 if(!/^firebase-cli:[a-f0-9]{24}$/.test(actor))throw Error('invalid-actor');
 return updates.flatMap(item=>{
  const op=version+'-'+item.id;
  if(!/^[a-z0-9-]+$/.test(item.id)||op.length>100||!item.updateTime)throw Error('invalid-release-item');
  const fields={updatedBy:actor,lastAdminOperationId:op};
  for(const [field,value]of Object.entries(item.patch)){
   if(!field.startsWith('extraNutrientsPer100g.')&&field!=='sourceDetails.micronutrientEvidence')throw Error('unexpected-field');
   const parts=field.split('.');let at=fields;
   for(const key of parts.slice(0,-1))at=at[key]??={};
   at[parts.at(-1)]=value;
  }
  const changed=[...new Set(Object.keys(item.patch).map(k=>k.split('.')[0])),'updatedBy','lastAdminOperationId','updatedAt'];
  return [{update:{name:prefix+'/food_catalog/'+item.id,fields:wire(fields).mapValue.fields},
   updateMask:{fieldPaths:[...Object.keys(item.patch),'updatedBy','lastAdminOperationId']},
   currentDocument:{updateTime:item.updateTime},updateTransforms:[{fieldPath:'updatedAt',setToServerValue:'REQUEST_TIME'}]},
   {update:{name:prefix+'/admin_audit/'+op,fields:wire({actorUid:actor,entityType:'food_catalog',entityId:item.id,
    changedFields:changed,reason:'Bổ sung vi chất có nguồn, giữ giá trị cũ và trạng thái hiển thị · '+version}).mapValue.fields},
    currentDocument:{exists:false},updateTransforms:[{fieldPath:'at',setToServerValue:'REQUEST_TIME'}]}];
 });
}
async function main(){
 const [mode,dirArg]=process.argv.slice(2),dir=path.resolve(dirArg||'');
 if(!['review','check-rules','apply-data','verify-data','apply-hosting','verify-hosting'].includes(mode)||!dir.startsWith(path.join(root,'build')+path.sep))throw Error('invalid-release-arguments');
 if(JSON.parse(fs.readFileSync(path.join(root,'.firebaserc'))).projects.default!==project)throw Error('project-mismatch');
 const auth=require(path.join(process.env.APPDATA,'npm/node_modules/firebase-tools/lib/auth.js')),account=auth.getGlobalDefaultAccount();
 if(!account?.tokens?.refresh_token||!account.user?.email)throw Error('firebase-login-required');
 const actor='firebase-cli:'+hash(account.user.email.toLowerCase()).slice(0,24);
 const token=await auth.getAccessToken(account.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform']);
 async function request(url,{method='GET',body,binary=false}={}){
  const r=await fetch(url,{method,headers:{Authorization:'Bearer '+token.access_token,...(body?{'Content-Type':binary?'application/octet-stream':'application/json'}:{})},
   ...(body?{body:binary?body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(30000)});
  if(!r.ok)throw Error('release-http-'+r.status);
  if(binary)return{status:r.status};
  const text=await r.text();return text?JSON.parse(text):{};
 }
 const save=(name,data)=>fs.writeFileSync(path.join(dir,name),JSON.stringify(data,null,2)+'\n',{flag:'wx'});
 const read=name=>JSON.parse(fs.readFileSync(path.join(dir,name)));
 const sourceBytes=fs.readFileSync(path.join(root,'assets/nutrition/micronutrients-2026-11-29.json')),overlay=JSON.parse(sourceBytes);
 const rulesText=fs.readFileSync(path.join(root,'firestore.rules'),'utf8');
 const readFoods=async()=>{const docs=[];let cursor;do{const d=await request('https://firestore.googleapis.com/v1/'+prefix+'/food_catalog?pageSize=300'+(cursor?'&pageToken='+encodeURIComponent(cursor):''));docs.push(...d.documents||[]);cursor=d.nextPageToken;if(docs.length>5000)throw Error('catalog-limit');}while(cursor);return docs.sort((a,b)=>a.name.localeCompare(b.name));};
 const currentRelease=async()=>((await request(hostingApi+'/sites/'+site+'/releases?pageSize=1')).releases||[])[0];
 const hostingFiles=async name=>{const files=[];let cursor;do{const data=await request(hostingApi+'/'+name+'/files?pageSize=1000'+(cursor?'&pageToken='+encodeURIComponent(cursor):''));files.push(...data.files||[]);cursor=data.nextPageToken;}while(cursor);return files;};
 async function currentRules(){
  const release=await request(rulesApi+'/releases/cloud.firestore');
  const ruleset=await request('https://firebaserules.googleapis.com/v1/'+release.rulesetName);
  const file=ruleset.source?.files?.find(f=>f.name==='firestore.rules')??ruleset.source?.files?.[0];
  if(!file?.content)throw Error('rules-source-missing');
  return {release,ruleset,content:file.content};
 }
 const changed=changedPaths.map(p=>{const raw=fs.readFileSync(path.join(root,'admin-web/dist',p.slice(1))),gzip=zlib.gzipSync(raw,{level:9});return{path:p,hash:hash(gzip),rawHash:hash(raw),gzip};});
 if(mode==='review'){
  if(fs.existsSync(dir))throw Error('new-review-directory-required');
  const beforeFoods=await readFoods(),dataPlan=plan(beforeFoods,overlay);
  const release=await currentRelease();if(!release?.version?.name?.startsWith('sites/'+site+'/versions/'))throw Error('hosting-version-missing');
  const files=await hostingFiles(release.version.name),config=(await request(hostingApi+'/'+release.version.name)).config;
  const beforeRules=await currentRules();
  const expectedRules=execFileSync('git',['show','HEAD:firestore.rules'],{cwd:root,encoding:'utf8'});
  if(normal(beforeRules.content)!==normal(expectedRules))throw Error('production-rules-differ-from-git-base');
  for(const p of changedPaths){
   const r=await fetch('https://'+site+'.web.app'+p+'?review='+Date.now(),{signal:AbortSignal.timeout(20000)});
   if(!r.ok)throw Error('hosting-base-read-failed');
   const actual=await r.text(),base=execFileSync('git',['show','HEAD:admin-web/dist'+p],{cwd:root,encoding:'utf8'});
   if(normal(actual)!==normal(base))throw Error('production-admin-differs-from-git-base-'+p);
  }
  const merged=Object.fromEntries(files.map(f=>[f.path,f.hash]));for(const f of changed)merged[f.path]=f.hash;
  fs.mkdirSync(dir);
  save('before-foods.json',beforeFoods);save('before-rules.json',beforeRules);save('before-hosting.json',{release,files,config});
  const manifest={project,site,version,actor,reviewedAt:new Date().toISOString(),sourceSha256:hash(sourceBytes),
   rulesSha256:hash(Buffer.from(rulesText)),...dataPlan,hosting:{baseRelease:release.name,baseVersion:release.version.name,
    config,files:merged,changes:changed.map(({gzip,...f})=>f)}};
  save('manifest.json',manifest);save('writes.json',writesFor(dataPlan.updates,actor));
  console.log(JSON.stringify({mode,project,updates:dataPlan.updates.length,skipped:dataPlan.skipped.length,
   hostingPaths:changedPaths,preservedFiles:files.length-changedPaths.length,rulesBaseMatches:true,cloudWrites:0}));
  return;
 }
 const m=read('manifest.json'),before=read('before-foods.json');
 if(m.project!==project||m.site!==site||m.version!==version||m.actor!==actor||m.sourceSha256!==hash(sourceBytes)||m.rulesSha256!==hash(Buffer.from(rulesText)))throw Error('reviewed-source-changed');
 const calculated=plan(before,overlay);
 if(!equal(m.updates,calculated.updates)||!equal(m.skipped,calculated.skipped)||!equal(writesFor(m.updates,actor),read('writes.json')))throw Error('reviewed-plan-changed');
 if(mode==='check-rules'||mode==='apply-data'){
  const actual=await currentRules();
  if(normal(actual.content)!==normal(rulesText))throw Error('deployed-rules-readback-differs');
  if(mode==='check-rules'){save('verified-rules.json',{at:new Date().toISOString(),release:actual.release.name,ruleset:actual.release.rulesetName,sourceMatches:true});console.log('Rules readback matches reviewed source.');return;}
 }
 if(mode==='apply-data'){
  if(fs.existsSync(path.join(dir,'data-started.json')))throw Error('data-already-started-inspect-receipts');
  if(!equal(await readFoods(),before))throw Error('catalog-changed-since-review');
  const names=m.updates.map(r=>prefix+'/admin_audit/'+version+'-'+r.id);
  const existing=await request('https://firestore.googleapis.com/v1/'+prefix+':batchGet',{method:'POST',body:{documents:names}});
  if(!Array.isArray(existing)||existing.some(r=>r.found))throw Error('audit-operation-already-exists');
  save('data-started.json',{at:new Date().toISOString(),updates:m.updates.length});
  for(let i=0;i<m.updates.length;i+=200){
   const writes=writesFor(m.updates.slice(i,i+200),actor);
   const receipt=await request('https://firestore.googleapis.com/v1/'+prefix+':commit',{method:'POST',body:{writes}});
   save('data-receipt-'+Math.floor(i/200)+'.json',receipt);
   console.log('Published catalog batch '+(Math.floor(i/200)+1));
  }
 }
 if(mode==='apply-data'||mode==='verify-data'){
  const after=await readFoods(),result=verifyRelease(m,before,after);
  for(const row of m.updates){
   const actual=after.find(d=>d.name.endsWith('/'+row.id));
   if(actual.fields.updatedBy?.stringValue!==actor||actual.fields.lastAdminOperationId?.stringValue!==version+'-'+row.id||!actual.fields.updatedAt?.timestampValue)throw Error('catalog-publication-metadata-missing');
  }
  const audits=await request('https://firestore.googleapis.com/v1/'+prefix+':batchGet',{method:'POST',body:{documents:m.updates.map(r=>prefix+'/admin_audit/'+version+'-'+r.id)}});
  for(const expected of writesFor(m.updates,actor).filter(w=>w.update.name.includes('/admin_audit/'))){
   const actual=audits.find(r=>r.found?.name===expected.update.name)?.found;
   if(!actual?.fields.at?.timestampValue)throw Error('audit-readback-missing');
   const fields={...actual.fields};delete fields.at;
   if(!equal(decode(fields),decode(expected.update.fields)))throw Error('audit-readback-differs');
  }
  const summary={...result,project,version,audits:audits.length,at:new Date().toISOString(),
   active:after.filter(d=>decode(d.fields).isActive!==false).length,total:after.length};
  save('after-foods-'+Date.now()+'.json',after);save('verified-data-'+Date.now()+'.json',summary);
  console.log(JSON.stringify(summary));return;
 }
 if(!equal(m.hosting.changes,changed.map(({gzip,...f})=>f)))throw Error('reviewed-admin-source-changed');
 if(mode==='apply-hosting'){
  if(fs.existsSync(path.join(dir,'hosting-started.json'))||(await currentRelease())?.name!==m.hosting.baseRelease)throw Error('hosting-already-started-or-changed');
  save('hosting-started.json',{at:new Date().toISOString()});
  const created=await request(hostingApi+'/sites/'+site+'/versions',{method:'POST',body:{config:m.hosting.config}});
  save('new-hosting-version.json',{name:created.name});
  const entries=Object.entries(m.hosting.files),byHash=new Map(changed.map(f=>[f.hash,f.gzip]));
  for(let i=0;i<entries.length;i+=1000){
   const data=await request(hostingApi+'/'+created.name+':populateFiles',{method:'POST',body:{files:Object.fromEntries(entries.slice(i,i+1000))}});
   const target=new URL(data.uploadUrl);if(target.hostname!=='upload-firebasehosting.googleapis.com'||!target.pathname.includes('/sites/'+site+'/'))throw Error('unexpected-upload-host');
   for(const h of data.uploadRequiredHashes||[]){if(!byHash.has(h))throw Error('unavailable-unrelated-hosting-file');await request(data.uploadUrl+'/'+h,{method:'POST',body:byHash.get(h),binary:true});}
  }
  await request(hostingApi+'/'+created.name+'?update_mask=status',{method:'PATCH',body:{status:'FINALIZED'}});
  if((await currentRelease())?.name!==m.hosting.baseRelease)throw Error('hosting-changed-during-upload');
  const released=await request(hostingApi+'/sites/'+site+'/releases?versionName='+encodeURIComponent(created.name),{method:'POST',body:{message:'Sourced micronutrient fields and admin detail/editor'}});
  save('hosting-released.json',{name:released.name,version:released.version?.name,at:released.releaseTime});
 }
 const live=await currentRelease(),released=read('hosting-released.json');
 if(live?.version?.name!==released.version)throw Error('hosting-current-version-differs');
 const actualFiles=Object.fromEntries((await hostingFiles(released.version)).map(f=>[f.path,f.hash]));
 if(!equal(actualFiles,m.hosting.files))throw Error('hosting-file-manifest-differs');
 if(!equal((await request(hostingApi+'/'+released.version)).config,m.hosting.config))throw Error('hosting-configuration-changed');
 for(const f of changed){const r=await fetch('https://'+site+'.web.app'+f.path+'?verified='+Date.now(),{signal:AbortSignal.timeout(20000)});if(!r.ok||hash(Buffer.from(await r.arrayBuffer()))!==f.rawHash)throw Error('hosting-public-content-differs');}
 const result={site,version:released.version,changedPaths,preservedFiles:read('before-hosting.json').files.length-3,
  configurationChanged:false,publicReadback:true,at:new Date().toISOString()};
 save('verified-hosting-'+Date.now()+'.json',result);console.log(JSON.stringify(result));
}
module.exports={writesFor,version};
if(require.main===module)main().catch(error=>{console.error(/^[a-z0-9-/]+$/.test(error.message)?error.message:'release-operation-failed; inspect backup/receipts before any retry.');process.exitCode=1;});
