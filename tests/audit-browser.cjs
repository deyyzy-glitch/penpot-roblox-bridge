// Optional browser regression. Run from the repository root with Playwright available.
const {chromium}=require('playwright');
const fs=require('fs'),assert=require('assert/strict');
(async()=>{
 const {createBridge}=await import('../bridge/server.mjs'),{server,token}=createBridge();
 await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 let browser;
 try{
 browser=await chromium.launch({executablePath:process.env.BROWSER_PATH||undefined,headless:true});
 const p=await browser.newPage();p.on('pageerror',e=>console.log(e.message));p.setDefaultTimeout(5000);
 const base='http://127.0.0.1:'+server.address().port;
 await p.route(base+'/audit',route=>route.fulfill({contentType:'text/html',path:'tests/audit-transfer.html'}));
 await p.route(base+'/surface',route=>route.fulfill({contentType:'text/html',path:'tests/surface-render.html'}));
 await p.goto(base+'/surface');
 {
 const {shape,engine}=await import('./regression-kit.mjs');
 const card=shape('card',{width:110,height:40,clipContent:true,fills:[{fillColor:'#ffffff'}],children:[shape('caption')],strokes:[{strokeColor:'#ff0000',strokeWidthType:'multiple',strokeWidthTop:0,strokeWidthLeft:1,strokeWidthRight:1,strokeWidthBottom:6,strokeWidth:0,strokeAlignment:'inner'}]});
 const bundle=engine.exportSelection({currentFile:{id:'f'},currentPage:{id:'p'}},[card]);
 assert.equal(bundle.document.design.children[0].visualSuppressed,false);
 const [border]=await engine.exportAssets(bundle);
 await p.evaluate(async ([border,mask,star])=>{
  async function sample(a){
   const {bytes}=await P2RImageEditor.rasterizeSVG(a);
   const img=await createImageBitmap(new Blob([new Uint8Array(bytes)]));
   const ctx=new OffscreenCanvas(img.width,img.height).getContext('2d');ctx.drawImage(img,0,0);
   return (x,y)=>Array.from(ctx.getImageData(x,y,1,1).data).join(',');
  }
  const edge=await sample(border);
  for(let y=0;y<80;y++)if(edge(110,y)!==(y>=68?'255,0,0,255':'255,255,255,255'))throw Error('Incorrect edge row '+y);
  const art=await sample({svgBytes:new TextEncoder().encode(mask),viewBox:[0,0,80,80]});
  if(art(80,80)!=='68,170,85,255'||art(24,24)!=='0,0,0,0')throw Error('Incorrect mask '+art(80,80)+' '+art(24,24));
  const shape=await sample({svgBytes:new TextEncoder().encode(star),viewBox:[0,0,100,100]});
  if(shape(100,100)!=='68,170,85,255'||shape(100,177)!=='0,0,0,0'||shape(54,164)!=='68,170,85,255')throw Error('Incorrect star '+[shape(100,100),shape(100,177),shape(54,164)]);
 },[border,fs.readFileSync('tests/volume-two-mask.svg','utf8'),fs.readFileSync('tests/volume-two-star.svg','utf8')]);
 console.log('PASS live Penpot mask and per-edge border pixels');
 }
 await p.click('#run');
 await p.waitForFunction(()=>document.querySelector('#result').textContent!=='Ready');
 const report=JSON.parse(await p.innerText('#result'));
 assert.equal(report.passed,report.total,JSON.stringify(report.results));
 console.log('PASS '+report.total+' surface checks');
 await p.evaluate(async token=>{
  const container=document.createElement('div');container.id='image-controls';document.body.append(container);
  const design={id:'root',children:[]},doc={design,assets:[],options:{autoTint:false}},assets=[];
  for(const key of ['white','silver']){
   const canvas=document.createElement('canvas');canvas.width=canvas.height=32;
   const ctx=canvas.getContext('2d');ctx.fillStyle=key;ctx.fillRect(0,0,32,32);
   design.children.push({id:key,type:'path',assetKey:key,children:[],width:32,height:32});
   const asset={key,shapeId:key,name:key};doc.assets.push(asset);
   assets.push({...asset,bytes:await (await new Promise(r=>canvas.toBlob(r))).arrayBuffer(),viewBox:[0,0,32,32],shapeWidth:32,shapeHeight:32,rotation:0});
  }
  let message;
  const api={token,base64:b=>btoa(String.fromCharCode(...b)),busy:()=>false,ready(){},processing(){},dirty:m=>message=m,status:m=>message=m,
   request:async(url,method,body)=>{const response=await fetch(url,{method,headers:{Authorization:'Bearer '+token},body:JSON.stringify(body)});return response.json()}};
  const editor=await P2RImageEditor.create(doc,assets,api);
  const select=container.querySelector('section select');select.value='silver';select.dispatchEvent(new Event('change',{bubbles:true}));
  const apply=container.querySelector('.apply-image');await apply.onclick();
  if(design.children[0].alternate!=='silver'||!message.includes('applied'))throw Error(message);
  const tint=editor.states[0].tint;tint.checked=true;tint.dispatchEvent(new Event('change',{bubbles:true}));await apply.onclick();
  if(!message.includes('no longer match'))throw Error('Missing artwork mismatch: '+message);
  select.value='';select.dispatchEvent(new Event('change',{bubbles:true}));await apply.onclick();
  if(design.children[0].alternate||!message.includes('applied'))throw Error(message);
  const state=editor.states[0],sourceHash=doc.assets[0].contentHash;
  state.slice.checked=true;
  for(const field of state.edges)field.value=5;
  await apply.onclick();
  const compact=[...container.querySelectorAll('button')].find(v=>v.textContent==='Check compact slice');
  await compact.onclick();
  if(!compact.textContent.includes('Use compact')||doc.assets[0].contentHash!==sourceHash)throw Error('Missing preview or premature commit: '+state.note.textContent);
  await compact.onclick();
  if(doc.assets[0].width!==14||doc.assets[0].contentHash===sourceHash||state.node.slice.rect[2]!==9)throw Error('Compact slice failed: '+state.note.textContent);
  await apply.onclick();
  if(doc.assets[0].contentHash!==sourceHash||doc.assets[0].width!==32||state.node.slice.rect[2]!==27)throw Error('Restore failed');
  console.log('PASS compact slice preview, commit and restore');
  editor.destroy();
  const hashes=[];
  for(const [color,hits,x=0,fileId='cache'] of [['red',0],['red',1],['blue',0],['blue',0,1],['blue',0,0,'other']]){
   const svgBytes=new TextEncoder().encode('<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><rect x="4" y="6" width="12" height="15" fill="'+color+'"/></svg>');
   const a={key:'a',shapeId:'a',name:'a'};
   const d={design:{id:'a',type:'path',assetKey:'a',width:32,height:32,children:[]},assets:[a],options:{autoTint:false},source:{fileId}};
   const metrics={};
   const e=await P2RImageEditor.create(d,[{...a,svgBytes,skipChildren:true,viewBox:[x,0,32,32],shapeWidth:32,shapeHeight:32,rotation:0}],{...api,metrics});
   if(metrics.hits!==hits||!a.contentHash)throw Error('Unexpected cache result '+JSON.stringify(metrics));
   hashes.push(a.contentHash);
   if(hashes.length===1){
    const state=e.states[0],change=container.querySelector('.apply-image');
    state.trim.click();await change.onclick();
    if(a.width!==26||a.height!==32||d.design.trim.join(',')!=='7,11,26,32,64,64'||d.design.rasterBounds.x!==3.5)throw Error('Incorrect trim '+JSON.stringify(d.design.trim));
    state.glow.checked=true;await change.onclick();
    if(!state.dirty||!message.includes('Turn off'))throw Error('Expected trim conflict');
    state.glow.checked=false;state.trim.click();await change.onclick();
    if(d.design.trim||a.contentHash!==hashes[0]||a.width!==64)throw Error('Could not restore untrimmed art');
   }
   e.destroy();
  }
  if(hashes[0]!==hashes[1]||hashes[0]===hashes[2])throw Error('Stale render');
  container.remove();
 },token);
 console.log('PASS alternate artwork, incompatible edit, restore and SVG cache invalidation');
 await p.goto(base+'/audit');const f=p.frames()[1];
 await f.waitForFunction(()=>typeof token==='string');
 const click=id=>f.evaluate(id=>document.getElementById(id).click(),id);
 const prepare=async()=>{await click('export');await f.waitForFunction(()=>!document.querySelector('#export').disabled);const status=await f.textContent('#status');console.log(status);return status};
 const get=path=>fetch(base+path,{headers:{Authorization:'Bearer '+token}});
 const center=({width,height},pixels)=>{const i=(width*Math.floor(height/2)+Math.floor(width/2))*4;assert.deepEqual([...pixels.slice(i,i+4)],[17,85,80,255])};
 await prepare();await Promise.all([p.waitForResponse(r=>r.url()===base+'/document'),click('send')]);
 const doc=await (await get('/document')).json();assert.deepEqual(doc.excludedIds,['star']);const path='/assets/'+doc.assets[0].contentHash;
 center(await (await get(path)).json(),Buffer.from(await (await get(path+'/pixels')).arrayBuffer()));
 await p.evaluate(()=>{board.name='Shop'});await prepare();
 const [download]=await Promise.all([p.waitForEvent('download'),click('save')]);
 const bundle=JSON.parse(fs.readFileSync(await download.path()));assert.equal(bundle.design.name,'Shop');
 const payload=bundle.assetPayloads[bundle.assets[0].contentHash];center(payload,Buffer.from(payload.pixels,'base64'));
 assert.equal((await (await get('/document')).json()).design.name,'Inventory');
 await p.evaluate(()=>{omitWrapper=true});assert.match(await prepare(),/unique SVG/);
 assert(await f.evaluate(()=>document.querySelector('#send').disabled&&document.querySelector('#save').disabled));
 await p.evaluate(()=>{omitWrapper=false;penpot.selection=[board,shape('Shop','board'),shape('Settings','board')]});
 await click('queue');await f.waitForFunction(()=>document.querySelector('#status').textContent.includes('boards sent'));console.log(await f.innerText('#status'));
 assert.deepEqual((await (await get('/inbox')).json()).items.map(v=>v.rootId),['Settings','Shop','Inventory']);
 await click('refresh-inbox');await f.waitForFunction(()=>document.querySelectorAll('#board-inbox p').length===3);
 await p.goto(base+'/tools');
 assert.equal(await p.isVisible('#controls'),false);
 assert.equal(await p.isVisible('#canvas'),false);
 if(process.env.PENPOT_ARCHIVE){
  await p.setInputFiles('#archive',process.env.PENPOT_ARCHIVE);
  await p.waitForFunction(()=>[...document.querySelector('#boards').options].some(o=>o.text==='Store flow'));
  await p.selectOption('#boards',{label:'Store flow'});
  await p.click('#send');await p.waitForFunction(()=>document.querySelector('#status').textContent.startsWith('Sent.'));
  const saved=await (await get('/document')).json();assert.equal(saved.design.name,'Store flow');
  if(process.env.PENPOT_REFERENCE)assert.deepEqual(saved.design,JSON.parse(fs.readFileSync(process.env.PENPOT_REFERENCE)).design);
  await p.check('#flow');await p.selectOption('#start',{label:'Start · Shop'});
  const [file]=await Promise.all([p.waitForEvent('download'),p.click('#save')]);
  const flow=JSON.parse(fs.readFileSync(await file.path()));
  assert(flow.design.children[0].start);assert(flow.design.children[1].children.some(c=>c.route==='@back'));
  assert.deepEqual((await (await get('/document')).json()).design,saved.design);
  console.log('PASS saved Penpot board, exact native tree, flow download and preserved Send');
 }
 const png=await p.evaluate(()=>{
  const c=document.createElement('canvas');c.width=64;c.height=64;const ctx=c.getContext('2d');
  return [10,11].map(x=>{ctx.clearRect(0,0,64,64);ctx.fillRect(x,10,5,5);return c.toDataURL().split(',')[1]})
 });
 for(const [i,id]of ['ref','studio'].entries())await p.setInputFiles('#'+id,{name:id+'.png',mimeType:'image/png',buffer:Buffer.from(png[i],'base64')});
 await p.waitForSelector('#controls');
 await p.fill('#opacity','34');assert.equal(await p.innerText('#percent'),'34%');
 await p.setViewportSize({width:320,height:640});
 assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true);
 await p.selectOption('#mode',{label:'Changed regions'});await p.waitForFunction(()=>document.querySelector('#result').textContent.includes('10 changed pixels'));
 await p.fill('#dx','-1');assert.match(await p.innerText('#result'),/· 0 changed pixels/);
 console.log('PASS multi-board send, inbox and aligned PNG difference');
 console.log('PASS direct transfer, bundle pixels, pending document, failed Prepare');
 }finally{await browser?.close();server.closeAllConnections();server.close()}
})()
