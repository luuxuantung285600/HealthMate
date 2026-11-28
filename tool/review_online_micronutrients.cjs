'use strict';
// Read-only, food_catalog only. No cloud write/deploy/apply operation.
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {plan}=require('./plan_micronutrient_release.cjs');
const root=path.resolve(__dirname,'..'),project='healthmate-app-20261013';
const hash=value=>crypto.createHash('sha256').update(value).digest('hex');
async function main(){
 const destination=path.resolve(process.argv[2]||'');
 if(!destination.startsWith(path.join(root,'build')+path.sep)||fs.existsSync(destination))throw Error('Choose a new review directory inside build/.');
 if(JSON.parse(fs.readFileSync(path.join(root,'.firebaserc'),'utf8')).projects.default!==project)throw Error('Project mismatch.');
 const auth=require(path.join(process.env.APPDATA,'npm/node_modules/firebase-tools/lib/auth.js'));
 const account=auth.getGlobalDefaultAccount();
 if(!account?.tokens?.refresh_token)throw Error('Firebase CLI login required for read-only review.');
 const token=await auth.getAccessToken(account.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform']);
 const base='https://firestore.googleapis.com/v1/projects/'+project+'/databases/(default)/documents/food_catalog';
 const documents=[];let cursor='';
 do{
  const response=await fetch(base+'?pageSize=300'+(cursor?'&pageToken='+encodeURIComponent(cursor):''),{
   method:'GET',headers:{Authorization:'Bearer '+token.access_token},signal:AbortSignal.timeout(30000)});
  if(!response.ok)throw Error('Read-only catalog request failed: HTTP '+response.status);
  const data=await response.json();
  if(!Array.isArray(data.documents))throw Error('Missing catalog snapshot.');
  documents.push(...data.documents);cursor=data.nextPageToken||'';
  if(documents.length>5000)throw Error('Catalog exceeds reviewed 5000-row limit.');
 }while(cursor);
 const overlayBytes=fs.readFileSync(path.join(root,'assets/nutrition/micronutrients-2026-11-29.json'));
 const overlay=JSON.parse(overlayBytes),result=plan(documents,overlay);
 const snapshot=JSON.stringify(documents,null,2)+'\n';
 const manifest={reviewedAtUtc:new Date().toISOString(),project,sourceSha256:hash(overlayBytes),
  rulesSha256:hash(fs.readFileSync(path.join(root,'firestore.rules'))),snapshotSha256:hash(snapshot),
  ...result};
 fs.mkdirSync(destination);
 fs.writeFileSync(path.join(destination,'before.json'),snapshot,{flag:'wx'});
 fs.writeFileSync(path.join(destination,'plan.json'),JSON.stringify(manifest,null,2)+'\n',{flag:'wx'});
 console.log(JSON.stringify({project,documents:documents.length,updates:result.updates.length,skipped:result.skipped,
   cloudWrites:0,scope:'food_catalog GET only',directory:destination}));
}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
