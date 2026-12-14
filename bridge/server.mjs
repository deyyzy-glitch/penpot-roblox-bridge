import {compactSlice,encodePixels} from './packing.mjs';
import {windowsKey} from './windows-key.mjs';
import http from 'node:http';
import crypto from 'node:crypto';
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import {decodePNG,normalizeRaster,encodePNG} from './png.mjs';
import {processImage} from './image-tools.mjs';
import {cloudUploader} from './cloud.mjs';
import {execFile} from 'node:child_process';
const project=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..'),root=path.join(project,'penpot');
const helperVersion=JSON.parse(await readFile(path.join(project,'package.json'),'utf8')).version;
export function createBridge({token=crypto.randomBytes(24).toString('hex'),storageDir=null,cloudFetch=fetch,keyStore=null,openSetup=url=>new Promise((resolve,reject)=>{
 const command=process.platform==='win32'?'rundll32.exe':process.platform==='darwin'?'open':'xdg-open';const args=process.platform==='win32'?['url.dll,FileProtocolHandler',url]:[url];execFile(command,args,{windowsHide:true},error=>error?reject(error):resolve());
})}={}){
 const inbox=new Map(),session=crypto.randomUUID();let revision=0,total=0;
 function enqueue(d){
  const key=JSON.stringify([d.source.fileId,d.source.rootId]),size=Buffer.byteLength(JSON.stringify(d));
  if(size>64000000)throw Error('Board exceeds 64 MB');
  const previous=inbox.get(key);
  if(previous){total-=previous.size;inbox.delete(key)}
  while(inbox.size>=20||total+size>96000000){const [id,old]=inbox.entries().next().value;total-=old.size;inbox.delete(id)}
  const meta={session,revision:++revision,name:String(d.design.name||'Board').slice(0,120),fileId:d.source.fileId,pageId:d.source.pageId,rootId:d.source.rootId};
  inbox.set(key,{meta,size,d});total+=size;document=d;return meta;
 }
 let document=null;const assets=new Map();
 const cloud=cloudUploader({storageDir:storageDir&&path.join(storageDir,'cloud'),fetchImpl:cloudFetch});
 let remembered=false;
 const restored=(async()=>{
  if(!keyStore||process.env.ROBLOX_OPEN_CLOUD_API_KEY)return;
  try{
   const key=await keyStore.read();
   if(key){remembered=true;await cloud.configure(key)}
  }catch{ /* Setup stays usable for replacing an expired or inaccessible key. */ }
 })();
 const uploadStatus=()=>({...cloud.status(),canRemember:!!keyStore,remembered});
 const saveAsset=async image=>{const hash=crypto.createHash('sha256').update(JSON.stringify([image.width,image.height])).update(image.pixels).digest('hex');const asset={...image,hash};assets.set(hash,asset);if(storageDir){await mkdir(storageDir,{recursive:true});await writeFile(path.join(storageDir,hash+'.json'),JSON.stringify({...asset,pixels:asset.pixels.toString('base64')}))}return asset};
 function validateEnvelope(d){if(d.version===7){
   if(!d.options?.behaviors||!Array.isArray(d.tabs)||d.tabs.length<2||d.tabs.length>100||d.tabs.filter(t=>t.first===true).length!==1)throw Error('Invalid tab group');
   const pages=new Set(d.design.children.filter(c=>c.type==='board').map(c=>c.id)),used=new Set();
   for(const t of d.tabs){
    if(!pages.has(t.page)||typeof t.button!=='string'||t.button===t.page||typeof t.first!=='boolean'||used.has(t.page)||used.has(t.button))throw Error('Missing or duplicate tab target');
    used.add(t.page);used.add(t.button);
   }
  }
  if(d.format!=='penpot-roblox'||![1,2,3,4,5,6,7].includes(d.version)||!d.source?.rootId||d.source.rootId!==d.design?.id)throw Error('Invalid document envelope. Update both the helper and Studio plugin for newer exports.');}
 const server=http.createServer(async(req,res)=>{
  const reply=(status,value,type='application/json')=>{res.writeHead(status,{'Content-Type':type});res.end(type==='application/json'&&!Buffer.isBuffer(value)?JSON.stringify(value):value)};
  const host=req.headers.host||'',origin=req.headers.origin;
  if(!/^(127\.0\.0\.1|localhost):\d+$/.test(host))return reply(403,{error:'Loopback hosts only'});
  const sameOrigin=!origin||origin==='http://'+host||origin==='http://127.0.0.1:'+server.address().port;
  res.setHeader('Vary','Origin');res.setHeader('X-Content-Type-Options','nosniff');res.setHeader('Cache-Control','no-store');
  if(sameOrigin&&origin)res.setHeader('Access-Control-Allow-Origin',origin);
  res.setHeader('Access-Control-Allow-Methods','GET,POST,OPTIONS');res.setHeader('Access-Control-Allow-Headers','Authorization,Content-Type');res.setHeader('Access-Control-Allow-Private-Network','true');
  if(req.method==='OPTIONS')return reply(sameOrigin?204:403,'','text/plain');
  const url=new URL(req.url,'http://localhost');
  const body=async(limit=12000000)=>{let size=0,chunks=[];for await(const c of req){size+=c.length;if(size>limit)throw Error('Request too large');chunks.push(c)}return JSON.parse(Buffer.concat(chunks).toString())};
  const getAsset=async hash=>{if(assets.has(hash))return assets.get(hash);if(storageDir){try{const a=JSON.parse(await readFile(path.join(storageDir,hash+'.json'),'utf8'));a.pixels=Buffer.from(a.pixels,'base64');assets.set(hash,a);return a}catch(e){if(e.code!=='ENOENT')throw e}}return null};
  async function buildBundle(input,packed=false){
    let decoded=0;
    const bundle=structuredClone(input);bundle.assetPayloads={};let bytes=0;
    for(const {contentHash:hash} of input.assets||[]){
     if(!hash){if(packed)throw Error('Missing packed image hash. Prepare images again.');continue;}
     if(typeof hash!=='string'||!/^[a-f0-9]{64}$/.test(hash))throw Error('Invalid asset hash');
     if(bundle.assetPayloads[hash])continue;
     const data=await getAsset(hash);
     if(!data)throw Error('Missing asset pixels');
     const payload=packed?encodePixels(data):{width:data.width,height:data.height,pixels:data.pixels.toString('base64')};
     if(packed&&(decoded+=data.pixels.length)>44000000)throw Error('Decoded image limit exceeded. Send directly.');
     bytes+=payload.pixels.length;
     if(bytes>60000000)throw Error('Bundle exceeds 60 MB; use the direct bridge for this design');
     bundle.assetPayloads[hash]=payload;
    }
    return packed?{format:'penpot-bridge-packed',version:1,document:bundle}:bundle;
  }
  try{
   // Same-origin browser isolation + loopback Host validation; no credentials are sent to Penpot's parent frame.
   if(url.pathname==='/health'){if(!sameOrigin)return reply(403,{error:'Origin rejected'});return reply(200,{app:'penpot-roblox-bridge',version:helperVersion})}
   if(url.pathname==='/session'){if(!sameOrigin)return reply(403,{error:'Origin rejected'});return reply(200,{token,version:2})}
   if(url.pathname==='/setup'&&req.method==='GET'){res.setHeader('Content-Security-Policy',"frame-ancestors 'none'");return reply(200,await readFile(path.join(project,'bridge','setup.html')),'text/html')}
   if(['/tools','/tools.js'].includes(url.pathname)&&req.method==='GET'){
    const js=url.pathname.endsWith('.js');res.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'self'; connect-src 'self'; img-src blob:; style-src 'unsafe-inline'; frame-ancestors 'none'");
    return reply(200,await readFile(path.join(project,'bridge',js?'tools.js':'tools.html')),js?'text/javascript':'text/html');
   }
   const staticFiles={'/exporter.js':['exporter.js','text/javascript'],'/manifest.json':['manifest.json','application/json'],'/plugin.js':['plugin.js','text/javascript'],'/ui.html':['ui.html','text/html'],'/ui.js':['ui.js','text/javascript'],'/ui.css':['ui.css','text/css'],'/image-layout.css':['image-layout.css','text/css'],'/logo.png':['logo.png','image/png'],'/shell.js':['shell.js','text/javascript'],'/corners.js':['corners.js','text/javascript'],'/image-editor.js':['image-editor.js','text/javascript'],'/layer-editor.js':['layer-editor.js','text/javascript']};
   if(staticFiles[url.pathname]&&req.method==='GET'){
    const [file,type]=staticFiles[url.pathname];res.setHeader('Access-Control-Allow-Origin','*');
    return reply(200,await readFile(path.join(root,file)),type);
   }
   if(!sameOrigin)return reply(403,{error:'Origin rejected'});
   const provided=Buffer.from(req.headers.authorization||''),expected=Buffer.from('Bearer '+token);
   if(provided.length!==expected.length||!crypto.timingSafeEqual(provided,expected))return reply(401,{error:'Connect to the local companion first'});
   if(url.pathname==='/open-tools'&&req.method==='POST'){await openSetup('http://127.0.0.1:'+server.address().port+'/tools');return reply(200,{ok:true})}
   if(url.pathname==='/open-setup'&&req.method==='POST'){await openSetup('http://127.0.0.1:'+server.address().port+'/setup');return reply(200,{ok:true})}
   if(url.pathname==='/open-github'&&req.method==='POST'){await openSetup('https://github.com/deyyzy-glitch/penpot-roblox-bridge');return reply(200,{ok:true})}
   if(url.pathname==='/open-download'&&req.method==='POST'){await openSetup('https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/latest');return reply(200,{ok:true})}
   if(['/configure','/upload-status','/uploads','/forget-key'].includes(url.pathname))await restored;
   if(url.pathname==='/configure'&&req.method==='POST'){
    const value=await body(20000);
    await cloud.configure(value.key);
    if(keyStore&&value.remember===true){await keyStore.write(value.key);remembered=true}
    else if(remembered){await keyStore.forget();remembered=false}
    return reply(200,uploadStatus())
   }
   if(url.pathname==='/forget-key'&&req.method==='POST'){
    await keyStore?.forget();cloud.clear();remembered=false;
    return reply(200,uploadStatus())
   }
   if(url.pathname==='/upload-status'&&req.method==='GET')return reply(200,uploadStatus());
   if(url.pathname==='/uploads'&&req.method==='POST'){
    const value=await body();if(!/^[a-f0-9]{64}$/.test(value.hash||''))throw Error('Invalid upload hash');
    let image=await getAsset(value.hash);
    if(!image&&value.payload){const p=value.payload;if(!Number.isInteger(p.width)||!Number.isInteger(p.height)||p.width<1||p.height<1||p.width>1024||p.height>1024||typeof p.pixels!=='string'||p.pixels.length>5600000)throw Error('Invalid embedded upload pixels');image={width:p.width,height:p.height,pixels:Buffer.from(p.pixels,'base64')};if(image.pixels.length!==p.width*p.height*4)throw Error('Pixel length mismatch');const computed=crypto.createHash('sha256').update(JSON.stringify([p.width,p.height])).update(image.pixels).digest('hex');if(computed!==value.hash)throw Error('Pixel hash mismatch');assets.set(value.hash,image)}
    if(!image)throw Error('Send the design again to restore its image pixels.');
    const result=await cloud.upload(value,image);return reply(200,{state:result.state,assetId:result.assetId||null});
   }
   if(url.pathname==='/packed-bundle'&&req.method==='POST'){
    const d=await body(64000000);validateEnvelope(d);return reply(200,await buildBundle(d,true));
   }
   if(url.pathname==='/compact-slice'&&req.method==='POST'){
    const {hash,rect,commit}=await body(2000);
    if(!/^[a-f0-9]{64}$/.test(hash))throw Error('Invalid image');
    const original=await getAsset(hash);if(!original)throw Error('Prepare the original image again');
    const {image,x,y,rect:next}=compactSlice(original,rect);
    return reply(200,{x,y,width:image.width,height:image.height,rect:next,hash:commit===true&&(x||y)?(await saveAsset(image)).hash:null});
   }
   if(url.pathname==='/atlas'&&req.method==='POST'){
    const {entries,commit}=await body(64000);
    if(!Array.isArray(entries)||entries.length<2||entries.length>64)throw Error('Choose 2–64 static icons');
    const slots=[],keys=new Set();let w=0,h=0,area=0;
    for(const {key,hash}of entries.sort((a,b)=>a.key<b.key?-1:a.key>b.key?1:0)){
     if(typeof key!=='string'||keys.has(key)||typeof hash!=='string'||!/^[a-f0-9]{64}$/.test(hash))throw Error('Invalid icon');
     keys.add(key);const img=await getAsset(hash);
     if(!img||img.width>256||img.height>256)throw Error('Use prepared icons up to 256 px');
     w=Math.max(w,img.width+4);h=Math.max(h,img.height+4);area+=img.width*img.height;
     slots.push({key,img});
    }
    // Prefer fewer empty cells, then the most square sheet. Stable key order breaks ties.
    slots.sort((a,b)=>b.img.height-a.img.height||b.img.width-a.img.width);
    const layouts=Array.from({length:slots.length},(_,i)=>({cols:i+1,width:(i+1)*w,height:Math.ceil(slots.length/(i+1))*h}))
     .filter(v=>v.width<=1024&&v.height<=1024)
     .sort((a,b)=>a.width*a.height-b.width*b.height||Math.abs(a.width-a.height)-Math.abs(b.width-b.height)||b.width-a.width);
    if(!layouts.length)throw Error('Sheet exceeds 1024 px');
    const {cols,width,height}=layouts[0];
    const pixels=commit===true?Buffer.alloc(width*height*4):null,rects={};
    for(const [i,{key,img}]of slots.entries()){
     const x=i%cols*w+2,y=Math.floor(i/cols)*h+2;
     Object.defineProperty(rects,key,{value:[x,y,img.width,img.height,width,height],enumerable:true});
     if(!pixels)continue;
     for(let j=-2;j<img.height+2;j++)for(let k=-2;k<img.width+2;k++){
      const src=(Math.max(0,Math.min(j,img.height-1))*img.width+Math.max(0,Math.min(k,img.width-1)))*4;
      img.pixels.copy(pixels,((y+j)*width+x+k)*4,src,src+4);
     }
    }
    const hash=pixels?(await saveAsset({pixels,width,height})).hash:null;
    return reply(200,{hash,width,height,area,rects});
   }
   if(url.pathname==='/inbox'&&req.method==='GET')return reply(200,{session,items:[...inbox.values()].reverse().map(v=>v.meta)});
   const route=url.pathname.match(/^\/inbox\/([a-f0-9-]+)\/(\d+)(?:\/(bundle|report|remove))?$/);
   if(route){
    const pair=[...inbox].find(([,v])=>route[1]===session&&v.meta.revision===Number(route[2]));
    if(!pair)return reply(410,{error:'This revision expired. Refresh the inbox.'});
    const [key,v]=pair;
    if(route[3]==='remove'&&req.method==='POST'){
     total-=v.size;inbox.delete(key);document=[...inbox.values()].at(-1)?.d||null;return reply(200,{ok:true});
    }
    if(route[3]==='report'){
     if(req.method==='POST'){
      const {issues}=await body(64000);
      if(!Array.isArray(issues)||issues.length>100)throw Error('Invalid findings');
      const ids=new Set();const walk=n=>{ids.add(n.id);for(const c of n.children||[])walk(c)};walk(v.d.design);
      v.report=issues.map(({id,code})=>{if(!ids.has(id)||typeof code!=='string'||!/^[a-z0-9-]{1,60}$/.test(code))throw Error('Invalid finding');return {id,code}});
     }
     return reply(200,{...v.meta,issues:v.report||[]});
    }
    if(req.method==='GET')return reply(200,route[3]==='bundle'?await buildBundle(v.d):v.d);
   }
   if(url.pathname==='/document'){
    if(req.method==='GET')return reply(document?200:404,document||{error:'Send a design from Penpot first'});
    if(req.method==='POST'){const d=await body(64000000);validateEnvelope(d);return reply(200,{ok:true,...enqueue(d)})}
   }
   if(url.pathname==='/assets'&&req.method==='POST'){
    const a=await body(),png=Buffer.from(a.png||'','base64');
    const original=normalizeRaster(decodePNG(png),a.viewBox,a.shapeWidth,a.shapeHeight,a.rotation||0);
    if(a.options?.trim&&a.rotation)throw Error('Trimming requires unrotated artwork.');
    const processed=processImage(original,a.options||{}),asset=await saveAsset(processed.image),glow=processed.glow&&await saveAsset(processed.glow);
    const metadata=v=>({hash:v.hash,width:v.width,height:v.height,bounds:v.bounds});
    return reply(200,{...metadata(asset),trim:processed.trim,tintColor:processed.tintColor,glow:glow?metadata(glow):null});
   }
   const match=url.pathname.match(/^\/assets\/([a-f0-9]{64})(\/(?:pixels|png))?$/);
   if(match&&req.method==='GET'){
    const asset=await getAsset(match[1]);if(!asset)return reply(404,{error:'Asset pixels are unavailable; send the design again'});
    return match[2]==='/png'?reply(200,encodePNG(asset),'image/png'):match[2]?reply(200,asset.pixels,'application/octet-stream'):reply(200,{hash:asset.hash,width:asset.width,height:asset.height,bounds:asset.bounds});
   }
   if(url.pathname==='/bundle'&&(req.method==='POST'||req.method==='GET')){
    const input=req.method==='POST'?await body(64000000):document;
    if(!input)return reply(404,{error:'Send a design first'});
    validateEnvelope(input);
    return reply(200,await buildBundle(input));
   }
   return reply(404,{error:'Unknown route'});
  }catch(e){return reply(400,{error:e.message})}
 });
 return {server,token};
}
export async function startBridge({port=43129,storageDir=null,log=console.log,openPage=()=>{}}={}){
 const {server}=createBridge({storageDir,keyStore:storageDir?windowsKey():null});
 const base=()=>`http://127.0.0.1:${server.address()?.port||port}`;
 try{
  await new Promise((resolve,reject)=>{
   const fail=e=>{server.off('listening',ready);reject(e)};
   const ready=()=>{server.off('error',fail);resolve()};
   server.once('error',fail);server.once('listening',ready);server.listen(port,'127.0.0.1');
  });
 }catch(error){
  if(error.code!=='EADDRINUSE'){
   log('Penpot Bridge could not start: '+error.message);return {server,exitCode:1};
  }
  let existing;
  try{
   const r=await fetch(base()+'/health',{signal:AbortSignal.timeout(2500)});
   if(r.ok){const state=await r.json();if(state.app==='penpot-roblox-bridge'&&typeof state.version==='string')existing=state.version}
  }catch{}
  // Older releases have no health route. Identify their public manifest without requesting a session or key.
  if(!existing)try{
   const r=await fetch(base()+'/manifest.json',{signal:AbortSignal.timeout(2500)});
   if(r.ok){const m=await r.json();if(m.name==='Penpot to Roblox'&&m.code==='plugin.js'&&m.description==='Export native editable Roblox UI with persistent source IDs')existing='older version'}
  }catch{}
  if(existing){
   log(`Penpot Bridge is already running (${existing}). No second helper was started.\nOpening the running helper: ${base()}/setup\nYou can close this duplicate window; the original helper keeps running.\nTo switch to this download (${helperVersion}), close the original helper first, then run this launcher again.`);
   openPage(base()+'/setup');return {server,exitCode:10,existingVersion:existing};
  }
  log(`Cannot start Penpot Bridge: another application is using 127.0.0.1:${port}.\nIt was not identified as Penpot Bridge. Close that application or free this port, then retry. No process was stopped.`);
  return {server,exitCode:1};
 }
 log(`Penpot Bridge ${helperVersion} is running on this PC.\nStatus and image setup: ${base()}/setup\nPenpot companion: ${base()}/manifest.json\nKeep this window open for transfers. No Roblox upload key is required to connect.\nIn Studio: Receive from Penpot. Allow 127.0.0.1 if asked; it means this PC.\nCtrl+C stops this helper.`);
 openPage(base()+'/setup');return {server,exitCode:0};
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 const result=await startBridge({storageDir:path.join(project,'.asset-cache'),openPage:url=>{
  if(process.argv.includes('--open')&&process.platform==='win32')execFile('rundll32.exe',['url.dll,FileProtocolHandler',url],{windowsHide:true},()=>{});
 }});
 process.exitCode=result.exitCode;
}
