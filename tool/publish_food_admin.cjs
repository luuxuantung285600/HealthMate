'use strict';
// Patch a reviewed Hosting manifest while retaining every other deployed asset.
const fs=require('node:fs'),path=require('node:path'),zlib=require('node:zlib'),crypto=require('node:crypto');
const {isDeepStrictEqual:equal}=require('node:util');
const root=path.resolve(__dirname,'..'),out=path.join(root,'build/catalog-api-20261128/hosting-review');
const site='healthmate-admin-vn',api='https://firebasehosting.googleapis.com/v1beta1';
const paths=['/app.mjs','/list-model.mjs','/appearance.css','/data/api-vietnam-2026-11-28.json'];
const digest=b=>crypto.createHash('sha256').update(b).digest('hex');
async function main(){
  const mode=process.argv[2];if(!['review','apply','verify'].includes(mode))throw Error('Use review|apply|verify');
  const before=JSON.parse(fs.readFileSync(path.join(out,'before.json')));
  if(!before.release.version.startsWith(`sites/${site}/versions/`)||!before.files.length)throw Error('invalid-hosting-baseline');
  const changed=paths.map(p=>{const raw=fs.readFileSync(path.join(root,'admin-web/dist',p.slice(1))),gzip=zlib.gzipSync(raw,{level:9});return{path:p,hash:digest(gzip),rawHash:digest(raw),gzip};});
  const files=Object.fromEntries(before.files.map(f=>[f.path,f.hash]));for(const f of changed)files[f.path]=f.hash;
  const plan={baseRelease:before.release.name,baseVersion:before.release.version,site,config:before.config,files,changes:changed.map(({gzip,...f})=>f)};
  if(mode==='review'){fs.writeFileSync(path.join(out,'plan.json'),JSON.stringify(plan,null,2));console.log(JSON.stringify({site,previousFiles:before.files.length,files:Object.keys(files).length,changes:plan.changes.map(f=>f.path),configurationChanged:false}));return;}
  if(!equal(plan,JSON.parse(fs.readFileSync(path.join(out,'plan.json')))))throw Error('reviewed-hosting-content-changed');
  const auth=require(path.join(process.env.APPDATA,'npm/node_modules/firebase-tools/lib/auth.js')),a=auth.getGlobalDefaultAccount();if(!a?.tokens?.refresh_token)throw Error('firebase-login-required');const token=await auth.getAccessToken(a.tokens.refresh_token,['https://www.googleapis.com/auth/cloud-platform']);
  async function request(url,{method='GET',body,binary=false}={}){const r=await fetch(url,{method,headers:{Authorization:`Bearer ${token.access_token}`,...(body?{'Content-Type':binary?'application/octet-stream':'application/json'}:{})},...(body?{body:binary?body:JSON.stringify(body)}:{}),signal:AbortSignal.timeout(30000)});if(!r.ok)throw Error('hosting-http-'+r.status);const text=await r.text();return binary?{status:r.status}:text?JSON.parse(text):{};}
  const current=async()=>((await request(`${api}/sites/${site}/releases?pageSize=1`)).releases||[])[0];
  if(mode==='apply'){
    if(fs.existsSync(path.join(out,'apply-started.json'))||(await current())?.name!==plan.baseRelease)throw Error('already-started-or-hosting-changed');
    fs.writeFileSync(path.join(out,'apply-started.json'),JSON.stringify({at:new Date().toISOString()}));
    const version=await request(`${api}/sites/${site}/versions`,{method:'POST',body:{config:plan.config}});
    fs.writeFileSync(path.join(out,'new-version.json'),JSON.stringify({name:version.name}));
    const entries=Object.entries(files),byHash=new Map(changed.map(f=>[f.hash,f.gzip]));
    for(let i=0;i<entries.length;i+=1000){const result=await request(`${api}/${version.name}:populateFiles`,{method:'POST',body:{files:Object.fromEntries(entries.slice(i,i+1000))}});
      const target=new URL(result.uploadUrl);if(target.hostname!=='upload-firebasehosting.googleapis.com'||!target.pathname.includes(`/sites/${site}/`))throw Error('unexpected-upload-host');
      for(const hash of result.uploadRequiredHashes||[]){if(!byHash.has(hash))throw Error('old-hosting-file-unavailable');await request(result.uploadUrl+'/'+hash,{method:'POST',body:byHash.get(hash),binary:true});}
    }
    await request(`${api}/${version.name}?update_mask=status`,{method:'PATCH',body:{status:'FINALIZED'}});
    if((await current())?.name!==plan.baseRelease)throw Error('hosting-changed-during-upload');
    const release=await request(`${api}/sites/${site}/releases?versionName=${encodeURIComponent(version.name)}`,{method:'POST',body:{message:'Food pagination and reviewed Vietnam API catalog'}});
    fs.writeFileSync(path.join(out,'released.json'),JSON.stringify({name:release.name,version:release.version?.name,releaseTime:release.releaseTime}));
  }
  const released=JSON.parse(fs.readFileSync(path.join(out,'released.json'))),live=await current();if(live?.version?.name!==released.version)throw Error('live-version-differs');
  const actual={};let page;do{const d=await request(`${api}/${released.version}/files?pageSize=1000`+(page?'&pageToken='+encodeURIComponent(page):''));for(const f of d.files||[])actual[f.path]=f.hash;page=d.nextPageToken;}while(page);
  if(!equal(files,actual))throw Error('hosting-files-readback-mismatch');
  const config=(await request(`${api}/${released.version}`)).config;if(!equal(config,plan.config))throw Error('hosting-config-changed');
  for(const f of changed){const r=await fetch(`https://${site}.web.app${f.path}`,{signal:AbortSignal.timeout(15000)});if(!r.ok||digest(Buffer.from(await r.arrayBuffer()))!==f.rawHash)throw Error('public-content-readback-mismatch');}
  const report={site,version:released.version,changedPaths:paths,preservedFiles:before.files.length-3,configurationChanged:false,publicReadback:true,at:new Date().toISOString()};fs.writeFileSync(path.join(out,'verified.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));
}
if(require.main===module)main().catch(e=>{console.error(/^[a-z0-9-]+$/.test(e.message)?e.message:'hosting-publication-failed; no credentials printed');process.exitCode=1;});
