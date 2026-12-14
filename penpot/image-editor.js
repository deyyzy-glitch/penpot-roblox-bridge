/* Explicit image controls. All previews use the processed pixels sent to Studio. */
globalThis.P2RImageEditor=(()=>{
 function isolateSurface(parsed,a,reject){
  const root=parsed.documentElement;
  // generateMarkup can repeat both mask and artwork as unmasked siblings
  // after the complete group. Only drop exact source IDs already inside it.
  if(root.querySelector('mask')){
   const nested=new Set();
   for(const group of root.children){
    if(!group.querySelector('[mask]'))continue;
    for(const shape of group.querySelectorAll('[id^="shape-"]'))nested.add(shape.id);
   }
   for(const item of Array.from(root.children))if(nested.has(item.id)&&item.localName==='g')item.remove();
  }
  if(!a.omitShapeIds?.length)return root;
  const elements=Array.from(parsed.querySelectorAll('[id]'));
  if(!elements.some(n=>n.id==='shape-'+a.surfaceShapeId))reject('Penpot did not identify the background shape in its SVG. Refusing to include editable child layers in the background.');
  const excluded=new Set(a.omitShapeIds.map(id=>'shape-'+id));
  if(a.strictIsolation){
   const wrappers=new Map();
   for(const node of elements)wrappers.set(node.id,wrappers.has(node.id)?null:node);
   const parent=wrappers.get('shape-'+a.surfaceShapeId);
   if(!parent||parsed.querySelector('mask,[mask],[style*="mix-blend-mode:"]'))reject('Cannot safely isolate Skip inside a masked, blended or ambiguous image.');
   for(const id of excluded){
    const node=wrappers.get(id);
    if(!node||node===parent||!parent.contains(node)||node.closest('defs,clipPath,symbol'))reject('Skip requires a unique SVG wrapper inside this image for '+id+'. Separate the layers or remove Skip.');
   }
  }
  for(const node of elements)if(excluded.has(node.id))node.remove();
  // Font declarations belong to the removed text, not the background. Keep
  // declarations when any text remains so normal dependency checks still apply.
  if(!parsed.querySelector('text,tspan,textPath'))for(const style of parsed.querySelectorAll('style')){
   style.textContent=style.textContent.replace(/@font-face\s*\{[^{}]*\}/gi,'');
  }
  return root;
 }
 async function rasterizeSVG(a){
  const text=new TextDecoder().decode(new Uint8Array(a.svgBytes));
  const reject=reason=>{throw Error('Cannot render "'+a.name+'" locally: '+reason+(a.pngError?' Original PNG error: '+a.pngError:''))};
  if(/<!DOCTYPE|<\?xml-stylesheet/i.test(text))reject('SVG depends on an external document.');
  const parsed=new DOMParser().parseFromString(text,'image/svg+xml'),root=parsed.documentElement;
  if(parsed.querySelector('parsererror')||root.localName!=='svg')reject('invalid SVG.');
  isolateSurface(parsed,a,reject);
  const internal=value=>value.startsWith('#')||/^data:image\/(?:png|jpeg|webp|gif);base64,/i.test(value);
  for(const node of parsed.querySelectorAll('*')){
   if(['script','foreignobject','text','tspan','textpath','animate','animatetransform','animatemotion','set'].includes(node.localName.toLowerCase()))reject('this SVG needs text, animation, or embedded HTML support from Penpot.');
   for(const attribute of node.attributes){
    if(/^on/i.test(attribute.localName))reject('unsupported SVG event attributes.');
    if(['href','src'].includes(attribute.localName)&&!internal(attribute.value.trim()))reject('an image or reference is not embedded.');
   }
   const css=node.localName==='style'?node.textContent:node.getAttribute('style')||'';
   if(/@import/i.test(css))reject('an external stylesheet is required.');
   for(const value of [css,...Array.from(node.attributes,a=>a.value)])for(const match of value.matchAll(/url\(\s*(['"]?)(.*?)\1\s*\)/gi))if(!internal(match[2].trim())){
    if(/@font-face/i.test(css)){
     const family=css.match(/font-family\s*:\s*['"]?([^;'"}]+)/i)?.[1]?.trim();
     reject('Penpot’s SVG fallback requires an external font'+(family?' ('+family+')':'')+'. This does not mean the font is missing from your design. Retry Prepare; a successful manual PNG export indicates the automatic export path needs investigation.');
    }
    reject('Penpot’s SVG fallback contains a non-embedded image or filter reference. Retry Prepare; the layer may still export normally as PNG from Penpot.');
   }
  }
  const box=a.viewBox;if(!Array.isArray(box)||box.length!==4||!box.every(Number.isFinite)||box[2]<=0||box[3]<=0)reject('invalid image bounds.');
  const scale=Math.min(2,1024/box[2],1024/box[3]),width=Math.max(1,Math.ceil(box[2]*scale)),height=Math.max(1,Math.ceil(box[3]*scale));
  root.setAttribute('width',String(width));root.setAttribute('height',String(height));
  const url=URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(root)],{type:'image/svg+xml'}));let timer;
  try{
   const image=new Image();await new Promise((resolve,reject)=>{timer=setTimeout(()=>reject(Error('Local SVG rendering timed out: '+a.name)),10000);image.onload=resolve;image.onerror=()=>reject(Error('Local SVG rendering failed: '+a.name));image.src=url});clearTimeout(timer);
   const canvas=document.createElement('canvas');canvas.width=width;canvas.height=height;canvas.getContext('2d').drawImage(image,0,0,width,height);
   const blob=await new Promise((resolve,reject)=>{timer=setTimeout(()=>reject(Error('Local PNG encoding timed out: '+a.name)),10000);canvas.toBlob(value=>value?resolve(value):reject(Error('Local PNG encoding failed: '+a.name)),'image/png')});
   const rgba=canvas.getContext('2d').getImageData(0,0,width,height).data;let empty=true;for(let i=3;i<rgba.length;i+=4)if(rgba[i]){empty=false;break}
   return {...a,bytes:new Uint8Array(await blob.arrayBuffer()),empty};
  }finally{clearTimeout(timer);URL.revokeObjectURL(url)}
 }
 const element=(tag,parent,text)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=text;parent.append(e);return e};
 function drawSlice(ctx,img,rect,scale,w,h){
  const [l,t,x2,y2]=rect,r=img.width-x2,b=img.height-y2,fit=Math.min(1,w/Math.max(1,(l+r)*scale),h/Math.max(1,(t+b)*scale));
  const dx=[0,l*scale*fit,w-r*scale*fit,w],dy=[0,t*scale*fit,h-b*scale*fit,h],sx=[0,l,x2,img.width],sy=[0,t,y2,img.height];
  for(let y=0;y<3;y++)for(let x=0;x<3;x++)if(sx[x+1]>sx[x]&&sy[y+1]>sy[y]&&dx[x+1]>dx[x]&&dy[y+1]>dy[y])ctx.drawImage(img,sx[x],sy[y],sx[x+1]-sx[x],sy[y+1]-sy[y],dx[x],dy[y],dx[x+1]-dx[x],dy[y+1]-dy[y]);
 }
 function sliceRect(values,width,height){
  const [l,t,r,b]=values.map(v=>String(v).trim()===''?NaN:Number(v));
  if(![l,t,r,b].every(v=>Number.isFinite(v)&&v>=0)||l+r>=width||t+b>=height)throw Error('Slice insets overlap or are outside the image');
  return [l,t,width-r,height-b];
 }
 function createSliceEditor(parent,s,changed){
  const panel=element('div',parent);panel.className='slice-editor';
  const help=element('p',panel,'Drag the green guides to keep corners and borders fixed. Arrow keys move a focused guide; Shift moves 10 pixels.');help.className='caption';
  const actions=element('div',panel);actions.className='slice-actions';
  const links=['Link Left / Right','Link Top / Bottom'].map((name,axis)=>{const label=element('label',actions);label.className='image-option';const input=element('input',label);input.type='checkbox';input.title=axis?'When enabled, match Bottom to Top.':'When enabled, match Right to Left.';label.append(document.createTextNode(' '+name));return input});
  const reset=element('button',actions,'Reset slice guides');reset.type='button';reset.title='Return all four slice insets to zero. Tint, glow and other image settings stay unchanged.';
  const stage=element('div',panel);stage.className='slice-stage';
  const source=element('canvas',stage);source.setAttribute('role','img');source.setAttribute('aria-label',s.asset.name+' source image');
  const center=element('div',stage);center.className='slice-center';
  const names=['Left','Top','Right','Bottom'],opposite=[2,3,0,1],guides=[];
  const note=element('p',panel);note.className='slice-note';note.setAttribute('aria-live','polite');
  let pointer=null,renderedPreview;
  const limit=i=>links[i%2].checked?Math.max(0,Math.floor(((i%2?s.result.height:s.result.width)-1)/2)):Math.max(0,(i%2?s.result.height:s.result.width)-Math.max(0,Number(s.edges[opposite[i]].value)||0)-1);
  const set=(i,value)=>{if(!s.slice.checked||s.slice.disabled)return;s.edges[i].value=String(Math.max(0,Math.min(Math.floor(limit(i)),Math.round(value))));if(links[i%2].checked)s.edges[opposite[i]].value=s.edges[i].value;changed();refresh()};
  links.forEach((input,axis)=>input.addEventListener('change',()=>{if(input.checked)set(axis,Number(s.edges[axis].value)||0);else refresh()}));
  reset.addEventListener('click',()=>{if(!s.slice.checked||s.slice.disabled)return;s.edges.forEach(e=>e.value='0');changed();refresh()});
  for(let i=0;i<4;i++){
   const guide=element('button',stage);guides.push(guide);guide.type='button';guide.className='slice-guide '+(i%2?'horizontal':'vertical');
   guide.setAttribute('role','slider');guide.setAttribute('aria-label',names[i]+' slice inset');guide.setAttribute('aria-orientation',i%2?'vertical':'horizontal');
   const badge=element('span',guide);badge.className='slice-guide-label';
   guide.addEventListener('pointerdown',e=>{if(!s.slice.checked||s.slice.disabled||e.button!==0)return;e.preventDefault();guide.focus();pointer={id:e.pointerId,index:i};guide.setPointerCapture(e.pointerId);guide.classList.add('dragging')});
   guide.addEventListener('pointermove',e=>{if(pointer?.id!==e.pointerId||pointer.index!==i)return;const box=stage.getBoundingClientRect();if(!box.width||!box.height)return;const dimension=i%2?s.result.height:s.result.width,position=i%2?(e.clientY-box.top)/box.height:(e.clientX-box.left)/box.width;set(i,(i>=2?1-position:position)*dimension)});
   const stop=e=>{if(pointer?.id===e.pointerId&&pointer.index===i)pointer=null;guide.classList.remove('dragging')};
   guide.addEventListener('pointerup',stop);guide.addEventListener('pointercancel',stop);guide.addEventListener('lostpointercapture',stop);
   guide.addEventListener('keydown',e=>{if(!s.slice.checked||s.slice.disabled)return;const direction=({ArrowLeft:-1,ArrowUp:-1,ArrowRight:1,ArrowDown:1})[e.key];if(!direction&&!['Home','End'].includes(e.key))return;e.preventDefault();const current=Number(s.edges[i].value)||0;set(i,e.key==='Home'?0:e.key==='End'?limit(i):current+direction*(i>=2?-1:1)*(e.shiftKey?10:1))});
  }
  function refresh(){
   const {width,height}=s.result,enabled=s.slice.checked&&!s.slice.disabled;
   if(renderedPreview!==s.preview){source.width=width;source.height=height;source.getContext('2d').drawImage(s.preview,0,0,width,height);renderedPreview=s.preview}
   stage.style.setProperty('--slice-ratio',String(width/height));
   panel.hidden=false;panel.classList.toggle('inactive',!enabled);help.hidden=!s.slice.checked;actions.hidden=!s.slice.checked;
   let rect;try{rect=sliceRect(s.edges.map(e=>e.value),width,height);note.textContent=s.slice.checked?`${width} × ${height} source pixels · Guides update the previews. Apply image settings to save.`:'Enable nine-slice scaling to adjust the guides.'}catch(e){note.textContent=e.message}
   note.classList.toggle('invalid',!rect&&s.slice.checked);center.hidden=!enabled||!rect;
   if(rect){center.style.left=100*rect[0]/width+'%';center.style.top=100*rect[1]/height+'%';center.style.width=100*(rect[2]-rect[0])/width+'%';center.style.height=100*(rect[3]-rect[1])/height+'%'}
   guides.forEach((guide,i)=>{const dimension=i%2?height:width,value=Number(s.edges[i].value)||0;guide.disabled=!enabled;guide.style[i%2?'top':'left']=Math.max(0,Math.min(100,100*(i>=2?dimension-value:value)/dimension))+'%';guide.setAttribute('aria-valuemin','0');guide.setAttribute('aria-valuemax',String(limit(i)));guide.setAttribute('aria-valuenow',String(value));guide.setAttribute('aria-valuetext',value+' source pixels');guide.firstChild.textContent=names[i][0]+' '+value;guide.firstChild.style[i%2?'left':'top']=rect?100*(i%2?(rect[0]+rect[2])/2/width:(rect[1]+rect[3])/2/height)+'%':'50%';guide.style.zIndex=String(i+1)});
   s.edges.forEach((input,i)=>{input.disabled=!enabled;input.max=String(limit(i))});
   links.forEach(input=>input.disabled=!enabled);reset.disabled=!enabled;
  }
  s.slice.addEventListener('change',()=>{refresh();changed()});
  s.edges.forEach((input,i)=>input.addEventListener('input',()=>{if(links[i%2].checked){if(input.value.trim()!==''&&Number.isFinite(Number(input.value)))input.value=String(Math.max(0,Math.min(limit(i),Number(input.value))));s.edges[opposite[i]].value=input.value}refresh();changed()}));
  refresh();return {refresh,panel};
 }
 const renders=new Map();let file,used=0;
 async function renderLeaf(a,metrics,fileId){
  const started=performance.now();
  if(file!==fileId){renders.clear();used=0;file=fileId}
  const source=a.svgBytes.length<=250000&&a.skipChildren&&!a.omitShapeIds&&!a.pngError&&fileId?new TextDecoder().decode(new Uint8Array(a.svgBytes)):'';
  const safe=source&&!/<(?:[\w-]+:)?(?:image|use|text|style|filter|animate|foreignObject)\b|@|\b(?:href|src)\s*=|url\(|currentColor|var\(/i.test(source);
  const key=safe&&JSON.stringify(['rgba-2x-v1',source,a.viewBox,a.shapeWidth,a.shapeHeight,a.rotation]);
  const cached=key&&renders.get(key);
  if(cached){metrics.hits++;metrics.renderMs+=performance.now()-started;return {...a,...cached}}
  const result=await rasterizeSVG(a);metrics.renderMs+=performance.now()-started;
  if(key&&file===fileId&&!renders.has(key)){
   const size=key.length*2+result.bytes.byteLength;
   if(size<8000000){
    while(used+size>8000000||renders.size>=64){const first=renders.keys().next().value;used-=renders.get(first).size;renders.delete(first)}
    renders.set(key,{bytes:result.bytes,empty:result.empty,size});used+=size;
   }
  }
  return result;
 }
 async function create(doc,assets,api){
  const metrics=Object.assign(api.metrics||{},{hits:0,renderMs:0,processMs:0});
  const container=document.getElementById('image-controls');container.replaceChildren();const nodes=new Map();const walk=n=>{nodes.set(n.id,n);n.children.forEach(walk)};walk(doc.design);const states=[],urls=[];
  const chooser=element('label',container,'PREPARED SURFACE');chooser.className='image-choice';chooser.hidden=true;const select=element('select',chooser);select.setAttribute('aria-label','Prepared image surface');const cards=[];
  select.onchange=()=>{if(api.busy())return;cards.forEach((card,index)=>card.hidden=index!==Number(select.value))};
  const image=async hash=>{const r=await fetch('/assets/'+hash+'/png',{headers:{Authorization:'Bearer '+api.token}});if(!r.ok)throw Error('Cannot load image preview');const url=URL.createObjectURL(await r.blob());const img=new Image();try{await new Promise((ok,no)=>{img.onload=ok;img.onerror=()=>no(Error('Image preview failed'));img.src=url});return img}finally{URL.revokeObjectURL(url)}};
  const dirty=()=>api.dirty('Image settings changed. Apply the settings before sending.');
  const checkbox=(parent,label,value=false)=>{const line=element('label',parent);line.className='image-option';const input=element('input',line);input.type='checkbox';input.checked=value;line.append(document.createTextNode(' '+label));input.onchange=dirty;return input};
  const number=(parent,label,value,min,max)=>{const line=element('label',parent,label+' '),input=element('input',line);input.type='number';input.min=min;input.max=max;input.value=value;input.oninput=dirty;return input};
  function checkAlternates(){
   for(const s of states)if(s.node.alternate){
    const other=states.find(v=>v.node.id===s.node.alternate);
    if(!other||!s.compatible?.(other))throw Error(s.asset.name+': artwork settings no longer match. Choose No alternate or restore matching bounds and slices.');
   }
  }
  async function process(s){
   const a=s.asset,n=s.node,options={tint:s.tint?.checked??s.autoTint,dilate:s.dilate?.checked||false};
   if(s.trim?.checked){
    if(s.slice.checked||s.glow.checked||s.dilate.checked||n.alternate||n.sampling||states.some(v=>v.node.alternate===n.id))throw Error('Turn off slices, glow, edge dilation, sampling and alternate art before trimming.');
    options.trim=true;
   }
   if(s.slice?.checked&&n.sampling&&n.sampling.mode!=='Stretch')throw Error('Choose Stretch before applying nine-slice.');
   if(s.slice?.checked)delete n.sampling;
   const rect=s.slice?.checked?sliceRect(s.edges.map(v=>v.value),s.result.width,s.result.height):null;
   if(s.rendered.empty&&n.type==='svg-raw'&&!n.children.length){delete n.assetKey;n.rasterSurface=false;n.rasterSubtree=false;doc.assets=doc.assets.filter(v=>v.key!==a.key);s.skip=true;return;}
   if(s.glow?.checked)options.glow={radius:Number(s.radius.value)};
   const started=performance.now();
   const v=s.rendered,result=await api.request('/assets','POST',{png:api.base64(new Uint8Array(v.bytes)),viewBox:v.viewBox,shapeWidth:v.shapeWidth,shapeHeight:v.shapeHeight,rotation:v.rotation,options});
   metrics.processMs+=performance.now()-started;
   const stored=doc.assets.find(v=>v.key===a.key);stored.contentHash=result.hash;stored.width=result.width;stored.height=result.height;
   if(a.kind!=='smooth')n.rasterBounds=result.bounds;
   if(result.trim)n.trim=result.trim;else delete n.trim;
   delete n.tintColor;delete n.slice;delete n.glow;
   if(s.eligible&&result.tintColor)n.tintColor=result.tintColor;
   const glowKey=a.key+':glow';doc.assets=doc.assets.filter(v=>v.key!==glowKey);
   if(result.glow){const color=s.glowColor.value;if(!/^#[\da-f]{6}$/i.test(color))throw Error('Glow color must be #RRGGBB');n.glow={key:glowKey,color,opacity:Number(s.glowOpacity.value),bounds:result.glow.bounds};if(n.glow.opacity<0||n.glow.opacity>1||!Number.isFinite(n.glow.opacity))throw Error('Glow opacity must be 0–1');doc.assets.push({key:glowKey,shapeId:n.id,name:a.name+' glow',contentHash:result.glow.hash,generatedGlow:true});}
   if(rect)n.slice={rect:sliceRect(s.edges.map(v=>v.value),result.width,result.height),scale:result.bounds.width/result.width};
   s.result=result;s.preview=await image(result.hash);s.glowPreview=result.glow?await image(result.glow.hash):null;
   if(s.previews){render(s);s.note.textContent=options.tint&&!result.tintColor?'Multiple colors detected; kept the original colors.':result.tintColor?'One white mask is reused; Studio applies '+result.tintColor+'.':'Original image colors retained.';}
   if(s.previews&&options.trim)s.note.textContent=result.trim?
    'Trimmed '+result.trim[4]+' × '+result.trim[5]+' to '+result.width+' × '+result.height+' px. Layer size stays the same.':
    'No removable transparent margin. Original pixels retained.';
  }
  function render(s){
   const n=s.node,img=s.preview;s.previews.replaceChildren();let slice=s.packedSlice;
   if(s.slice?.checked){try{slice={rect:sliceRect(s.edges.map(v=>v.value),s.result.width,s.result.height),scale:s.result.bounds.width/s.result.width}}catch{slice=n.slice}}
   for(const [w,h]of [[160,80],[80,160],[200,110]]){const frame=element('div',s.previews),canvas=element('canvas',frame),g=n.glow?.bounds;
    const b={...s.result.bounds};
    if(n.trim){
     const [x,y,cw,ch,ow,oh]=n.trim,dx=w-n.width,dy=h-n.height;
     b.x+=dx*x/ow;b.y+=dy*y/oh;b.width+=dx*(cw/ow-1);b.height+=dy*(ch/oh-1);
    }
    const left=Math.min(0,b.x,g?.x??0),top=Math.min(0,b.y,g?.y??0),right=Math.max(w,w+b.x+b.width-n.width,g?w+g.x+g.width-n.width:0),bottom=Math.max(h,h+b.y+b.height-n.height,g?h+g.y+g.height-n.height:0);
    canvas.width=Math.ceil(right-left);canvas.height=Math.ceil(bottom-top);canvas.setAttribute('aria-label',`${s.asset.name} preview ${w} by ${h}`);const ctx=canvas.getContext('2d');
    if(s.glowPreview){const glow=document.createElement('canvas');glow.width=Math.max(1,Math.round(w+g.width-n.width));glow.height=Math.max(1,Math.round(h+g.height-n.height));const gc=glow.getContext('2d');gc.drawImage(s.glowPreview,0,0,glow.width,glow.height);gc.globalCompositeOperation='source-in';gc.fillStyle=n.glow.color;gc.fillRect(0,0,glow.width,glow.height);ctx.globalAlpha=n.glow.opacity;ctx.drawImage(glow,g.x-left,g.y-top);ctx.globalAlpha=1;}
    const temp=document.createElement('canvas');temp.width=Math.max(1,Math.round(w+b.width-n.width));temp.height=Math.max(1,Math.round(h+b.height-n.height));const tc=temp.getContext('2d');if(slice)drawSlice(tc,img,slice.rect,slice.scale,temp.width,temp.height);else tc.drawImage(img,0,0,temp.width,temp.height);
    if(n.tintColor){tc.globalCompositeOperation='source-in';tc.fillStyle=n.tintColor;tc.fillRect(0,0,temp.width,temp.height);}ctx.drawImage(temp,b.x-left,b.y-top);element('small',frame,`${w} × ${h}`);
   }
  }
  for(let i=0;i<assets.length;i++){
   const a=assets[i],n=nodes.get(a.shapeId)||(a.field?{type:'field',children:[]}:null);api.status(`Preparing image ${i+1} of ${assets.length}: ${a.name}`);
   const s={asset:a,node:n,rendered:a.kind==='smooth'?await api.smoothPNG(a.spec):a.svgBytes?await renderLeaf(a,metrics,doc.source?.fileId):a,eligible:!a.field&&a.kind!=='smooth'&&!a.fallback&&!n.rasterSubtree};
   s.autoTint=s.eligible&&doc.options?.autoTint!==false&&['path','boolean','svg-raw','image','ellipse'].includes(n.type);states.push(s);api.status(`Preparing image ${i+1} of ${assets.length}: ${a.name}`);await process(s);
   if(s.skip)continue;
   if(!s.eligible)continue;
   const card=element('section',container);card.className='card';card.addEventListener('input',()=>s.dirty=true);card.addEventListener('change',()=>s.dirty=true);element('h2',card,a.name);s.note=element('p',card);s.note.className='muted';s.tint=checkbox(card,'Reuse monochrome image as a tintable mask',s.autoTint);s.dilate=checkbox(card,'Experimental RGB edge dilation (alpha unchanged)');s.glow=checkbox(card,'Add a silhouette glow');
   if(n.type==='image'&&!n.clip&&!n.children.length&&s.result.bounds.x===0&&s.result.bounds.y===0&&s.result.bounds.width===n.width&&s.result.bounds.height===n.height){
    const mode=element('select',card);for(const v of ['Stretch','Fit','Crop','Tile'])element('option',mode,v).value=v;
    const pixel=checkbox(card,'Pixelated sampling');
    mode.onchange=pixel.onchange=()=>{if(mode.value==='Stretch'&&!pixel.checked)delete n.sampling;else n.sampling={mode:mode.value,pixel:pixel.checked};render(s);dirty()};
   }
   const option=element('option',select,`${cards.length+1}. ${a.name}`);option.value=String(cards.length);card.hidden=cards.length>0;cards.push(card);chooser.hidden=cards.length<2;
   const row=element('div',card);row.className='image-fields';s.radius=number(row,'Glow radius',8,1,32);s.glowOpacity=number(row,'Glow opacity',.7,0,1);s.glowOpacity.step=.1;const gl=element('label',row,'Glow color ');s.glowColor=element('input',gl);s.glowColor.type='color';s.glowColor.value='#85b5ff';s.glowColor.oninput=dirty;
   s.slice=checkbox(card,'Use nine-slice scaling');s.slice.setAttribute('aria-label','Use nine-slice scaling');const toggle=s.slice.parentElement;toggle.className='switch-row slice-toggle';toggle.replaceChildren();const caption=element('span',toggle);element('strong',caption,'Nine-slice');toggle.append(s.slice);element('i',toggle);const edges=element('div',card);edges.className='image-fields';s.edges=['Left','Top','Right','Bottom'].map(name=>number(edges,name,0,0,1023));
   const changed=()=>{s.dirty=true;dirty();if(s.previews)render(s)};
   s.sliceEditor=createSliceEditor(card,s,changed);
   const suggest=element('button',card,'Suggest slices from source corners');suggest.className='secondary';const bounds=s.result.bounds,ratio=s.result.width/bounds.width;const canSuggest=n.radius>0&&n.radii?.every(v=>v===n.radius)&&Math.abs(bounds.x)<.1&&Math.abs(bounds.y)<.1&&Math.abs(bounds.width-n.width)<.1&&Math.abs(bounds.height-n.height)<.1;
   suggest.disabled=!canSuggest;suggest.onclick=()=>{const v=Math.min(Math.ceil(n.radius*ratio),Math.floor(Math.min(s.result.width,s.result.height)/2)-1);s.edges.forEach(e=>e.value=Math.max(0,v));s.slice.checked=true;s.sliceEditor.refresh();changed()};
   const apply=element('button',card,'Apply image settings');apply.className='apply-image';apply.onclick=async()=>{if(api.busy())return;api.processing(true);try{await process(s);checkAlternates();s.dirty=false;if(states.some(v=>v.dirty))api.dirty('Apply the remaining changed image settings before sending.');else {api.ready();api.status('Image settings applied. Review the previews, then send to Studio.')}}catch(e){s.dirty=true;api.dirty(e.message)}finally{api.processing(false);s.sliceEditor.refresh()}};
   s.previews=element('div',card);s.previews.className='image-previews';render(s);s.note.textContent=s.result.tintColor?'Tintable mask ready. Colors remain editable in Studio.':'Source colors preserved. Slicing and glow are optional styling changes.';
   card.insertBefore(s.sliceEditor.panel,s.slice.parentElement);
   const styling=element('details',card);styling.className='notes image-style';element('summary',styling,'Tint, edges & glow');styling.append(s.tint.parentElement,s.dilate.parentElement,s.glow.parentElement,row);
   if(!a.staticIcon&&!n.rotation&&!a.rotation&&!n.atlas){
    s.trim=checkbox(card,'Trim transparent margins');
    s.trim.onchange=changed;
    card.insertBefore(s.trim.parentElement,styling);
   }
   const compact=element('button',card,'Check compact slice');compact.className='secondary';
   let proposal;
   const resetCompact=()=>{proposal=null;compact.textContent='Check compact slice'};
   card.addEventListener('input',resetCompact);apply.addEventListener('click',resetCompact);
   compact.onclick=async()=>{
    if(api.busy())return;
    if(s.dirty||!n.slice||n.glow||n.alternate||states.some(v=>v.node.alternate===n.id)){s.note.textContent='Apply slice guides first. Use standalone art without glow or alternates.';return}
    const stored=doc.assets.find(v=>v.key===a.key);
    if(stored.contentHash!==s.result.hash){s.note.textContent='Apply image settings to restore the original first.';return}
    api.processing(true);
    try{
     const answer=await api.request('/compact-slice','POST',{hash:s.result.hash,rect:n.slice.rect,commit:!!proposal});
     if(!answer.x&&!answer.y){s.note.textContent='No identical stretch interval. Keeping original pixels.';return}
     if(!proposal){
      proposal=answer;compact.textContent='Use compact slice · experimental';
      s.note.textContent='Safe axes: '+(answer.x?'X ':'')+(answer.y?'Y':'')+' · '+stored.width+' × '+stored.height+' → '+answer.width+' × '+answer.height+' · center '+answer.rect.join(', ')+'. Check filtered edges in Studio.';
     }else{
      const packed=await image(answer.hash);
      Object.assign(stored,{contentHash:answer.hash,width:answer.width,height:answer.height});
      n.slice.rect=answer.rect;
      render({...s,preview:packed,slice:null,packedSlice:n.slice});resetCompact();
      s.note.textContent='Compact slice applied. Original guides retained. Apply image settings to restore.';
     }
    }catch(error){s.note.textContent=error.message}
    finally{api.processing(false);if(!states.some(v=>v.dirty))api.ready()}
   };
   const previews=element('details',card);previews.className='notes image-result-previews';element('summary',previews,'Stretch previews');previews.append(s.previews);card.append(apply);
  }
  for(const s of states){
   if(!s.eligible||s.skip||s.node.tintColor||s.asset.staticIcon)continue;
   const compatible=s.compatible=other=>!s.node.trim&&!other.node.trim&&!s.node.tintColor&&other!==s&&other.eligible&&!other.skip&&!other.node.tintColor&&!other.asset.staticIcon&&
    [s,other].every(v=>!v.node.glow&&!v.node.sampling)&&JSON.stringify([s.node.width,s.node.height,s.result.width,s.result.height,s.result.bounds,s.node.slice])===JSON.stringify([other.node.width,other.node.height,other.result.width,other.result.height,other.result.bounds,other.node.slice]);
   const choices=states.filter(compatible);
   if(!choices.length)continue;
   const label=element('label',s.note.parentElement,'Alternate artwork · same bounds and slice');
   const select=element('select',label);element('option',select,'No alternate').value='';
   for(const v of choices)element('option',select,v.asset.name).value=v.node.id;
   select.onchange=()=>{
    const alt=choices.find(v=>v.node.id===select.value);
    if(alt&&!compatible(alt)){select.value=s.node.alternate||'';api.dirty('Artwork settings no longer match. Restore matching settings and apply again.');return}
    s.node.alternate=alt?.node.id;
    render({...s,preview:alt?.preview||s.preview});dirty();
   };
  }
  return {destroy(){for(const url of urls)URL.revokeObjectURL(url);container.replaceChildren()},states};
 }
 return {create,drawSlice,rasterizeSVG,isolateSurface,sliceRect};
})();
