// node run.mjs <build out dir> <probe.gd> <png prefix> [WxH=1920x1080] [query, e.g. ?touch=1] : runs a probe in headless Chrome
import http from 'http';import fs from 'fs';import os from 'os';import path from 'path';import {spawn,spawnSync} from 'child_process';
spawnSync(new URL('clean_orphans.sh',import.meta.url).pathname,{stdio:'ignore'}); // Chromes of earlier runs that died
const [,,O,probe,pre,wh='1920x1080',q='']=process.argv;const T={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm'};
const srv=http.createServer((r,s)=>{fs.readFile(path.join(O,'web',r.url.split('?')[0]),(e,d)=>{if(e){s.writeHead(404);s.end();return}s.writeHead(200,{'content-type':T[path.extname(r.url.split('?')[0])]||'application/octet-stream'});s.end(d)})});
await new Promise(r=>srv.listen(0,'127.0.0.1',r));const prof=fs.mkdtempSync(os.tmpdir()+'/wl-');const port=9400+process.pid%500;
const ch=spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',['--headless=new','--remote-debugging-port='+port,'--user-data-dir='+prof,'--window-size='+wh.replace('x',','),'--hide-scrollbars','--no-first-run','--mute-audio','about:blank'],{stdio:'ignore'});
// Also when interrupted or on an error: never leave Chrome running (a force-killed run is cleared by clean_orphans.sh).
process.on('exit',()=>{ch.kill();try{fs.rmSync(prof,{recursive:true,force:true})}catch{}});for(const s of ['SIGINT','SIGTERM','SIGHUP'])process.on(s,()=>end(130));
const sl=ms=>new Promise(r=>setTimeout(r,ms));const end=async c=>{ch.kill();srv.close();await sl(300);fs.rmSync(prof,{recursive:true,force:true});process.exit(c)};
let t;for(let i=0;i<60&&!t;i++){await sl(250);try{t=(await(await fetch(`http://127.0.0.1:${port}/json`)).json()).find(x=>x.type==='page')}catch{}}
const ws=new WebSocket(t.webSocketDebuggerUrl);await new Promise(r=>ws.onopen=r);let id=0;const P={};
ws.onmessage=m=>{const d=JSON.parse(m.data);if(d.id)P[d.id]?.(d.result);else if(d.method==='Runtime.consoleAPICalled'){const x=d.params.args.map(a=>a.value).join(' ');if(x.trim())console.log('|',x.slice(0,400))}};
const c=(method,params={})=>new Promise(r=>{P[++id]=r;ws.send(JSON.stringify({id,method,params}))});
const ev=async e=>(await c('Runtime.evaluate',{expression:e,returnByValue:true})).result?.value;
const [w,h]=wh.split('x').map(Number);await c('Runtime.enable');await c('Page.enable');await c('Emulation.setDeviceMetricsOverride',{width:w,height:h,deviceScaleFactor:1,mobile:false});
await c('Page.addScriptToEvaluateOnNewDocument',{source:`window.__out=[];window.__probe=${JSON.stringify(fs.readFileSync(probe,'utf8'))}`});
await c('Page.navigate',{url:`http://127.0.0.1:${srv.address().port}/index.html${q}`});
const t0=Date.now();for(;;){await sl(400);const n=await ev('window.__out.length');for(let i=0;i<n;i++){const [k,b]=await ev('window.__out.shift()');fs.writeFileSync(pre+k+'.png',Buffer.from(b,'base64'));console.log('saved',pre+k+'.png')}
const d=await ev('window.__done');if(d&&!(await ev('window.__out.length'))){console.log('DONE',d);await end(d==='ok'?0:1)}if(Date.now()-t0>100000){console.log('TIMEOUT');await end(3)}}
