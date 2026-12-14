let queue=null;
function nextBoard(error){
 if(!queue)return;
 if(error)queue.errors.push(queue.names[queue.index]+' — '+error);
 if(++queue.index>=queue.names.length){
  const {names,errors}=queue;queue=null;preparationActive=false;doc=undefined;imageEditor?.destroy();imageEditor=null;preparing(false);status((names.length-errors.length)+(names.length-errors.length===1?' board sent. ':' boards sent. ')+errors.join(' · '));return;
 }
 preparationId++;doc=undefined;imageEditor?.destroy();imageEditor=null;preparationActive=true;preparing(true);
 el('send').disabled=el('save').disabled=true;waiting('Preparing '+queue.names[queue.index],15000);post('export',{...queue.options,queueIndex:queue.index});
}
function decisions(d){
 const box=el('coverage');if(!box?.replaceChildren)return;
 box.replaceChildren();let quiet=0;
 const assets=new Map(d.assets.map(a=>[a.key,a]));
 function walk(n,owner){
  const item=assets.get(n.assetKey);
  if(item||owner){
   if(owner&&!n.text&&!n.button&&!n.ref)quiet++;
   else{
    const p=document.createElement('p');p.className='caption';
    p.textContent=n.name+' · '+(owner?'Appearance baked into '+owner.name+' ('+assets.get(owner.assetKey).reason+'). Move live content above the artwork in a shared layout container. Prepare again.':(item.fallback?'Compatibility only':n.importMode==='image'?'Intentional image':'Automatic image')+' · '+item.reason);
    if(owner){const b=document.createElement('button');b.textContent='Show parent';b.onclick=()=>post('locate',{...d.source,id:owner.id});p.append(b)}
    box.append(p);
   }
  }
  n.children.forEach(c=>walk(c,item&&n.rasterSubtree?n:owner));
 }
 walk(d.design);if(quiet)box.append(quiet+' decorative layers included in images.');
 el('image-report').hidden=!box.childNodes.length;
}
let doc,token,imageEditor,imageBusy=false,preparationId=0,preparationActive=false,preparationTimer;const el=id=>document.getElementById(id),status=s=>{el('status').textContent=s;globalThis.P2RShell?.status(s);syncActions()};
function syncActions(){globalThis.P2RShell?.transfer?.({ready:!!doc&&!preparationActive,busy:preparationActive||imageBusy})}
const parentOrigin=document.referrer?new URL(document.referrer).origin:'https://design.penpot.app';
const post=(type,options,requestId=preparationId)=>parent.postMessage({type,options,requestId},parentOrigin);
const layerEditor=globalThis.P2RLayerEditor?.create({post,status,invalidate:()=>{doc=undefined;imageEditor?.destroy();imageEditor=null;el('send').disabled=true;el('save').disabled=true;status('Layer choices changed. Prepare the selection again.')}});
const optionElements=['keep-angle','text-mode','native-groups','behaviors','smoothing','tokens','runtime-themes','auto-tint'];
const exportOptions=()=>({keepAngle:el('keep-angle')?.checked===true,textMode:el('text-mode').value,nativeGroups:el('native-groups').checked,behaviors:el('behaviors').checked,smoothing:Number(el('smoothing').value),tokens:el('tokens').checked,runtimeThemes:el('runtime-themes').checked,autoTint:el('auto-tint').checked,...layerEditor?.options()});
try{const saved=JSON.parse(localStorage.getItem('penpot-bridge-export-options')||'null');if(saved){if(['auto','live','exact'].includes(saved.textMode))el('text-mode').value=saved.textMode;el('native-groups').checked=saved.nativeGroups!==false;el('behaviors').checked=saved.behaviors===true;el('tokens').checked=saved.tokens!==false;el('runtime-themes').checked=saved.runtimeThemes===true;el('auto-tint').checked=saved.autoTint!==false;if([0,.6,1].includes(saved.smoothing))el('smoothing').value=String(saved.smoothing)}}catch{}
for(const id of optionElements)el(id).onchange=()=>{doc=undefined;imageEditor?.destroy();imageEditor=null;el('send').disabled=true;el('save').disabled=true;try{localStorage.setItem('penpot-bridge-export-options',JSON.stringify(exportOptions()))}catch{}status('Options changed. Prepare the selection again.')};
function preparing(value){el('export').disabled=value;for(const id of optionElements)el(id).disabled=value;layerEditor?.setBusy(value);syncActions()}
function failPreparation(message){post('cancel');if(queue){clearTimeout(preparationTimer);preparationActive=false;nextBoard(message);return}clearTimeout(preparationTimer);preparationActive=false;preparationId++;doc=undefined;preparing(false);el('send').disabled=true;el('save').disabled=true;status('Preparation failed: '+message)}
function waiting(message,timeout=45000){status(message);clearTimeout(preparationTimer);preparationTimer=setTimeout(()=>failPreparation('No response while '+message+' Close and reopen Penpot Bridge, then try again. If it stops on the same layer, check whether that layer exports from Penpot itself.'),timeout)}
const base64=bytes=>{let s='';for(let i=0;i<bytes.length;i+=8192)s+=String.fromCharCode(...bytes.subarray(i,i+8192));return btoa(s)};
async function request(path,method='GET',value,timeout=30000){const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),timeout);let received=false;try{const r=await fetch(path,{method,signal:controller.signal,headers:{Authorization:'Bearer '+token,...(value?{'Content-Type':'application/json'}:{})},body:value?JSON.stringify(value):undefined});received=true;const data=await r.json();if(!r.ok)throw Error(data.error||'Companion request failed');return data}catch(error){if(!received){globalThis.P2RShell?.connection(false);el('connection').textContent='Cannot reach the helper. Start it on this computer, then check the connection again.'}if(controller.signal.aborted){const failure=Error('The helper did not respond within '+Math.ceil(timeout/1000)+' seconds ('+path+'). Check that it is running.');failure.connectionUnavailable=true;throw failure}if(!received)error.connectionUnavailable=true;throw error}finally{clearTimeout(timer)}}
let connectionFlight,helperOnline=false;
function connect({announce=false}={}){
 if(connectionFlight)return connectionFlight;
 const wasOnline=helperOnline;if(announce)globalThis.P2RShell?.connection('checking');el('connection-check').disabled=true;
 connectionFlight=(async()=>{
  try{
   const session=await request('/session','GET',undefined,3000);if(typeof session.token!=='string'||!session.token)throw Error('Invalid helper session');token=session.token;
   let state;try{state=await request('/upload-status','GET',undefined,3000)}catch(error){if(error.connectionUnavailable)throw error}
   helperOnline=true;globalThis.P2RShell?.connection(true);el('connection').textContent=!state?'Helper connected. Upload status is unavailable; native design transfer is ready.':state.configured?'Helper running · image uploads ready.':'Helper connected · design transfer ready, no key required. Set up uploads only if your import needs new image assets.';
   if(announce||!wasOnline)status(doc?'Helper connected. Your current design is still available.':'Select a layer, group, or board, then prepare and send it to Studio.');
  }catch(error){helperOnline=false;globalThis.P2RShell?.connection(false);el('connection').textContent='Cannot reach the helper. Run Start-Penpot-Bridge.cmd, keep its window open, then check the connection again.';if(announce||wasOnline)status('Local connection unavailable. Start the helper, then check the connection again.')}
  finally{el('connection-check').disabled=false;connectionFlight=undefined}
 })();return connectionFlight;
}
el('connection-check').onclick=()=>connect({announce:true});connect({announce:true});
if(typeof setInterval==='function'){const healthTimer=setInterval(()=>{if(!document.hidden)connect()},10000);window.addEventListener('pagehide',()=>clearInterval(healthTimer))}
async function smoothPNG(spec){
 const geometry=P2RCorners.surface(spec),url=URL.createObjectURL(new Blob([geometry.svg],{type:'image/svg+xml'}));
 try{const img=new Image();await new Promise((resolve,reject)=>{img.onload=resolve;img.onerror=()=>reject(Error('Cannot render smooth corners'));img.src=url});const canvas=document.createElement('canvas');canvas.width=geometry.width*2;canvas.height=geometry.height*2;canvas.getContext('2d').drawImage(img,0,0);const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/png'));if(!blob)throw Error('Smooth corner image failed');return {bytes:new Uint8Array(await blob.arrayBuffer()),viewBox:[0,0,geometry.width,geometry.height],shapeWidth:geometry.width,shapeHeight:geometry.height,rotation:0}}finally{URL.revokeObjectURL(url)}
}
function download(name,data){const url=URL.createObjectURL(new Blob([data],{type:'application/json'}));const a=document.createElement('a');a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)}
function refresh(){if(queue){clearTimeout(preparationTimer);preparationActive=false;request("/document","POST",doc).then(()=>nextBoard(),e=>nextBoard(e.message));return}clearTimeout(preparationTimer);preparationActive=false;preparing(false);el('json').value=JSON.stringify(doc,null,2);el('send').disabled=false;el('save').disabled=false;el('summary').textContent=`${doc.design.width} × ${doc.design.height} pixels · ${doc.assets.length} prepared image surfaces`;syncActions()}
el('export').onclick=()=>{if(el('hidden-cost'))el('hidden-cost').hidden=true;preparationId++;preparationActive=true;doc=undefined;imageEditor?.destroy();imageEditor=null;preparing(true);el('send').disabled=true;el('save').disabled=true;waiting('Reading your selection…',15000);post('export',exportOptions())};
el('send').onclick=async()=>{try{await request('/document','POST',doc);status('Sent to Studio. Click Receive from Penpot, then review and import.')}catch(e){status(e.message)}};
el('save').onclick=async()=>{try{const bundle=await request(el('packed')?.checked&&el('packed')?.type==='checkbox'?'/packed-bundle':'/bundle','POST',doc);download('penpot-design.json',JSON.stringify(bundle));status('Portable bundle downloaded. It includes image pixels for automatic Roblox upload.')}catch(e){status(e.message)}};
window.addEventListener('message',async e=>{
 if(e.source!==parent||e.origin!==parentOrigin)return;const m=e.data;
 if(m.type==='error'&&queue&&queue.index<0){queue=null;preparing(false);return status(m.message)}
 if(m.type==='notice')return status(m.message);
 if(m.type==='roots'&&queue){queue.names=m.roots;if(!m.roots.length){queue=null;preparing(false);return status('Select at least one board.')}return nextBoard()}
 if(layerEditor?.onMessage(m))return;
 if(!preparationActive||m.requestId!==undefined&&m.requestId!==preparationId)return;
 const runId=preparationId;
 try{
  if(m.type==='progress'){waiting(m.message);return}
  if(m.type==='error')throw Error(m.message);
  if(m.type==='document'){
   doc=m.document;decisions(doc);el('name').textContent=doc.design.name;let count=0;const walk=n=>{count++;n.children.forEach(walk)};walk(doc.design);
   el('summary').textContent=`${count} elements · ${doc.design.width} × ${doc.design.height} pixels · ${doc.assets.length} image surfaces`;
   el('details').textContent=doc.warnings.join('\n');
   if(m.hidden?.length){
    const box=el('hidden-cost');
    if(box){
     box.hidden=false;box.replaceChildren();
     const heading=document.createElement('h2');heading.textContent=m.hidden.reduce((n,g)=>n+g.count,0)+' image candidates in hidden artwork';box.append(heading);
     for(const g of m.hidden.slice(0,8)){
      const button=document.createElement('button');button.className='secondary';
      button.textContent=g.name+' · '+g.count+(g.optional?' ('+g.optional+' fallback)':'')+(g.interactive?' · linked':'');
      const source=doc.source;
      button.onclick=()=>post('locate',{...source,id:g.id});box.append(button);
     }
     const hint=document.createElement('p');hint.textContent='Click to locate. Use Layers → Skip and prepare again to omit a draft. Skipped objects are hidden on reimport.';box.append(hint);
    }
   }
   if(doc.assets.length){waiting(`Rendering ${doc.assets.length} image surfaces…`);post('assets')}else{refresh();status('Design prepared. Send it directly or download a bundle.')}
  }
  if(m.type==='assets'){
   for(const asset of m.assets)if(asset.renderWarning)doc.warnings.push(asset.renderWarning);
   el('details').textContent=doc.warnings.join('\n');
   const current=()=>runId===preparationId;
   imageEditor=await P2RImageEditor.create(doc,m.assets,{metrics:m.metrics||{},request:async(...args)=>{if(!current())throw Error('Preparation cancelled');const result=await request(...args);if(!current())throw Error('Preparation cancelled');return result},token,base64,smoothPNG,status:s=>{if(current()){if(preparationActive)waiting(s);else status(s)}},ready:()=>{if(current())refresh()},dirty:s=>{if(!current())return;el('send').disabled=true;el('save').disabled=true;status(s)},busy:()=>imageBusy,processing:value=>{if(!current())return;imageBusy=value;preparing(value);for(const e of el('image-controls').querySelectorAll('input,select,button')){if(value)e.dataset.wasDisabled=String(e.disabled);e.disabled=value||e.dataset.wasDisabled==='true'}if(value){el('send').disabled=true;el('save').disabled=true}}});
   if(!current())return;
   const perf=m.metrics;
   if(perf)el('details').textContent+='\nMarkup '+perf.markupMs+' ms · export '+perf.exportMs+' ms · rendering '+Math.round(perf.renderMs)+' ms · processing '+Math.round(perf.processMs)+' ms · '+perf.hits+' reused · '+perf.retries+' retries';
   refresh();status('Design and images prepared. Studio will upload new images and reuse existing ones automatically.');
  }
 }catch(error){if(runId===preparationId)failPreparation(error.message)}
});
if(el('queue'))el('queue').onclick=()=>{if(!queue&&!preparationActive&&!imageBusy){el('export').disabled=true;queue={options:exportOptions(),index:-1,errors:[]};const job=queue;
setTimeout(()=>{if(queue===job&&job.index<0){queue=null;preparing(false);status('No response. Reopen the updated Penpot plugin.')}},15000);post('queue')}};
if(el('refresh-inbox'))el('refresh-inbox').onclick=async()=>{
 try{
 const box=el('board-inbox');box.replaceChildren();
 const button=(title,fn)=>{const b=document.createElement('button');b.textContent=title;b.onclick=async()=>{try{await fn()}catch(e){status(e.message)}};box.append(b)};
 for(const v of (await request('/inbox')).items){
  const path='/inbox/'+v.session+'/'+v.revision,p=document.createElement('p');p.textContent=v.name+' · revision '+v.revision;box.append(p);
  button('Download',async()=>download('board.json',JSON.stringify(await request(path+'/bundle'))));
  button('Remove',async()=>{await request(path+'/remove','POST',{});el('refresh-inbox').click()});
  const report=await request(path+'/report');
  if(report.issues.length)button('Save report',()=>download('verify.json',JSON.stringify(report)));
  for(const issue of report.issues)button(issue.code+' · Show in Penpot',async()=>{await request(path+'/report');post('locate',{...v,id:issue.id})});
 }
 }catch(e){status(e.message)}
};
