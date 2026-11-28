'use strict';
// Isolated real-Chrome food UI regression. Synthetic adapter, no Firebase access.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),{spawn}=require('node:child_process');
const root=path.resolve(__dirname,'../..'),dist=path.join(root,'admin-web/dist'),out=path.join(root,'build/catalog-api-20261128/food-browser');
fs.mkdirSync(out,{recursive:true});
const fixture=`let auth,receive;
const foods=Array.from({length:2000},(_,i)=>({id:'qa-'+i,name:'QA Món '+String(i).padStart(4,'0'),alternateNames:[],category:'Thực phẩm đóng gói',isActive:true,kcalPer100g:100,proteinGPer100g:5,carbsGPer100g:15,fatGPer100g:2,sourceLabel:'Fixture QA, không phải dữ liệu sản phẩm',sourceUrl:'https://example.com',isEstimated:true}));
globalThis.qaShrink=()=>receive(foods.slice(0,26));
export async function connect(){return {emulator:true,projectId:'demo-food-pagination',authChanges(fn){auth=fn;fn({uid:'qa',emailVerified:true});},role(_id,fn){fn(true);return()=>{};},async logout(){auth(null);},async counts(){return[2000,0,0,0];},async registeredAccounts(){return null;},async config(){return{};},watchFoodCatalog(_range,next){receive=next;setTimeout(()=>next(foods),0);return()=>{};},async listPage(){return{rows:[],hasMore:false};},async exportRange(){return[];},async save(){throw Error('QA does not write data');}};}`;
const types={'.html':'text/html','.mjs':'text/javascript','.js':'text/javascript','.css':'text/css','.ttf':'font/ttf','.webp':'image/webp'};
const server=http.createServer(async(req,res)=>{try{
  const name=decodeURIComponent(new URL(req.url,'http://localhost').pathname),file=path.resolve(dist,'.'+(name==='/'?'/index.html':name));
  if(!file.startsWith(dist+path.sep))throw Error('path');
  const body=name==='/firebase.mjs'?fixture:await fs.promises.readFile(file);
  res.writeHead(200,{'Content-Type':types[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});res.end(body);
}catch{res.writeHead(404).end();}});
let chrome,socket;
(async()=>{
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const url='http://127.0.0.1:'+server.address().port+'/#/food_catalog';
  const profile=fs.mkdtempSync(path.join(out,'chrome-'));
  chrome=spawn(process.env.CHROME_PATH||'C:/Program Files/Google/Chrome/Application/chrome.exe',['--headless=new','--disable-gpu','--no-first-run','--no-default-browser-check','--disable-extensions','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore',windowsHide:true});
  const active=path.join(profile,'DevToolsActivePort');
  for(let i=0;!fs.existsSync(active)&&i<100;i++)await new Promise(r=>setTimeout(r,100));
  const port=fs.readFileSync(active,'utf8').split('\n')[0];
  const targets=await fetch('http://127.0.0.1:'+port+'/json/list').then(r=>r.json());
  socket=new WebSocket(targets[0].webSocketDebuggerUrl);await new Promise(r=>socket.addEventListener('open',r,{once:true}));
  let serial=0;const pending=new Map(),errors=[];
  socket.addEventListener('message',event=>{const m=JSON.parse(event.data);if(m.id){const wait=pending.get(m.id);pending.delete(m.id);if(wait)m.error?wait.reject(Error(m.error.message)):wait.resolve(m.result);}if(m.method==='Runtime.exceptionThrown')errors.push(m.params.exceptionDetails.text);});
  const cdp=(method,params={})=>new Promise((resolve,reject)=>{const id=++serial;pending.set(id,{resolve,reject});socket.send(JSON.stringify({id,method,params}));});
  const evaluate=async expression=>{const r=await cdp('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});if(r.exceptionDetails)throw Error(r.exceptionDetails.text);return r.result.value;};
  const until=async expression=>{for(let i=0;i<150;i++){if(await evaluate(expression))return;await new Promise(r=>setTimeout(r,50));}throw Error('timeout: '+expression);};
  const check=async(expression,label)=>{if(!await evaluate(expression))throw Error(label);};
  await cdp('Page.enable');await cdp('Runtime.enable');const results=[];
  for(const theme of ['light','dark'])for(const width of [1440,1024,390,320]){
    await cdp('Emulation.setDeviceMetricsOverride',{width,height:1000,deviceScaleFactor:1,mobile:width<760});
    await cdp('Page.navigate',{url:url.replace('/#/','/?qa='+theme+'-'+width+'#/')});await until("document.querySelector('#food-page-number')&&document.querySelectorAll('tbody tr').length===25");
    await evaluate(`(()=>{const s=document.querySelector('[data-admin-theme]');s.value='${theme}';s.dispatchEvent(new Event('change',{bubbles:true}));})()`);
    await evaluate("(()=>{document.querySelector('#food-page-number').value='40';[...document.querySelectorAll('button')].find(b=>b.textContent==='Đi đến trang').click();})()");
    await check("document.querySelector('tbody td').textContent==='976'&&document.querySelector('.food-pagination [aria-current=page]').textContent==='40'",'jump to page40');
    await evaluate("document.querySelector('#food-page-number').value='81';[...document.querySelectorAll('button')].find(b=>b.textContent==='Đi đến trang').click()");
    await check("document.querySelector('#food-page-number').getAttribute('aria-invalid')==='true'&&document.querySelector('tbody td').textContent==='976'",'invalid page changes data');
    await evaluate("document.querySelector('#food-page-number').value='80';document.querySelector('#food-page-number').dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',bubbles:true,cancelable:true}))");
    await check("document.querySelector('tbody td').textContent==='1976'&&[...document.querySelectorAll('button')].find(b=>b.textContent==='Sau').disabled",'keyboard last page');
    await evaluate("document.querySelector('.table-foot').scrollIntoView({block:'end'})");
    await check('document.documentElement.scrollWidth<=innerWidth','horizontal overflow');
    const shot=await cdp('Page.captureScreenshot',{format:'png'});fs.writeFileSync(path.join(out,`pages-${theme}-${width}.png`),Buffer.from(shot.data,'base64'));
    await evaluate('qaShrink()');await check("document.querySelector('tbody td').textContent==='26'&&document.querySelectorAll('tbody tr').length===1",'live clamp');
    await evaluate("(()=>{const s=document.querySelector('#list-search');s.value='QA Món 0005';s.dispatchEvent(new Event('input',{bubbles:true}));})()");
    await check("document.querySelectorAll('tbody tr').length===1&&document.querySelector('.food-pagination [aria-current=page]').textContent==='1'",'full-list search and reset');
    results.push({theme,width,jump:true,keyboard:true,validation:true,liveClamp:true,search:true,overflow:false});
  }
  if(errors.length)throw Error('runtime exceptions: '+errors.join(','));
  fs.writeFileSync(path.join(out,'results.json'),JSON.stringify({cases:results,productionReads:0,productionWrites:0},null,2));
  console.log(JSON.stringify({cases:results.length,passed:true,productionReads:0,productionWrites:0}));
})().catch(e=>{console.error(e.message);process.exitCode=1;}).finally(()=>{socket?.close();chrome?.kill();server.close();});
