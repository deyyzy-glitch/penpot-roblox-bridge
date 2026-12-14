// No archive entry is extracted to disk or rendered as markup.
const records=new WeakMap();
export async function inspect(file){
 if(file.size>64000000)throw Error('Archive exceeds 64 MB.');
 const bytes=new Uint8Array(await file.arrayBuffer()),view=new DataView(bytes.buffer);
 const u=i=>view.getUint32(i,true),h=i=>view.getUint16(i,true),decode=b=>new TextDecoder('utf-8',{fatal:true}).decode(b);
 let end=bytes.length-22;
 while(end>=0&&end>=bytes.length-65557&&u(end)!==0x06054b50)end--;
 if(end<0||u(end)!==0x06054b50||h(end+10)>12000||h(end+4)||h(end+6))throw Error('Expected a current Penpot ZIP with at most 12,000 entries.');
 let pos=u(end+16),budget=64000000;
 const blobs=new Map(),names=new Set(),pages=new Map(),media=new Map();let manifest;
 for(let i=0;i<h(end+10);i++){
  if(u(pos)!==0x02014b50||h(pos+8)&1)throw Error('Invalid or encrypted archive.');
  const size=u(pos+24),len=u(pos+20),op=h(pos+10),start=u(pos+42),name=decode(bytes.subarray(pos+46,pos+46+h(pos+28)));
  pos+=46+h(pos+28)+h(pos+30)+h(pos+32);
  if(!name||name.startsWith('/')||name.includes('\\')||name.includes(':')||name.includes('\0')||name.split('/').includes('..')||names.has(name))throw Error('Unsafe or duplicate path.');
  names.add(name);
  const match=name.match(/^files\/([^/]+)\/pages\/([^/]+)\/[^/]+\.json$/),asset=name.match(/^files\/([^/]+)\/media\/([^/]+)\.json$/);
  const image=name.match(/^objects\/([\w-]+)\.(png|jpg|jpeg|webp)$/i);
  if(!match&&!asset&&!image&&name!=='manifest.json')continue;
  if(size>(image?16000000:4000000)||(budget-=size)<0||u(start)!==0x04034b50||![0,8].includes(op))throw Error('Unsupported or oversized archive entry.');
  const offset=start+30+h(start+26)+h(start+28);
  if(offset+len>bytes.length)throw Error('Truncated archive.');
  const stream=new Blob([bytes.subarray(offset,offset+len)]).stream();
  const reader=(op===8?stream.pipeThrough(new DecompressionStream('deflate-raw')):stream).getReader();
  const out=new Uint8Array(size);let n=0;
  while(true){const {done,value}=await reader.read();if(done)break;if(n+value.length>size){await reader.cancel();throw Error('Expansion limit exceeded.')}out.set(value,n);n+=value.length}
  if(n!==size)throw Error('Truncated JSON.');
  if(image){blobs.set(image[1],out);continue}
  const data=JSON.parse(decode(out));
  if(asset)media.set(asset[1]+'/'+asset[2],data.mediaId||data.id);
  else if(match){
   const key=match[1]+'/'+match[2];if(!pages.has(key))pages.set(key,new Map());
   if(!data.id||pages.get(key).has(data.id))throw Error('Missing or duplicate shape ID.');
   pages.get(key).set(data.id,data);
  }else manifest=data;
 }
 if(manifest?.version!==1||manifest.type!=='penpot/export-files'||!Array.isArray(manifest.files))throw Error('Unsupported Penpot archive version.');
 const results=[],objects=new Set([...names].filter(x=>x.startsWith('objects/')&&!x.endsWith('.json')).map(x=>x.split('/').pop().split('.')[0]));
 let visits=0;
 for(const [key,map]of pages)for(const board of map.values()){
  if(board.type!=='frame'||/^0{8}-0000-0000-0000-000000000000$/.test(board.id))continue;
  const fonts=new Set(),missing=new Set(),types={},seen=new Set(),stack=[board];
  while(stack.length){
   const s=stack.pop();if(!s||seen.has(s.id))continue;
   if(++visits>100000)throw Error('Board nesting exceeds inspection limit.');
   seen.add(s.id);const kind=['frame','rect','circle','text','image','group','path','bool','svg-raw'].includes(s.type)?s.type:'unsupported';
   types[kind]=(types[kind]||0)+1;
   for(const [,font]of JSON.stringify(s).matchAll(/"fontFamily":"([^"]+)"/g))fonts.add(font);
   for(const id of [s.metadata?.id,...(s.fills||[]).map(f=>f.fillImage?.id)])if(id&&!objects.has(media.get(key.split('/')[0]+'/'+id)||id))missing.add(id);
   for(const id of s.shapes||[])stack.push(map.get(id));
  }
  const row={name:board.name,page:key,types,fonts:[...fonts],missingMedia:[...missing]};
  results.push(row);records.set(row,{map,board,key,media,blobs});
 }
 return results;
}
export function convert(row,engine=globalThis.P2R,start){
 const {map,board,key,media,blobs}=records.get(row),[fileId,pageId]=key.split('/');
 const rules={},seen=new Set(),warnings=new Set(),images=new Map(),raw=new Map();
 function visit(s,depth){
  if(!s||seen.has(s.id)||depth>64||seen.size>=5000)throw Error('Missing, duplicate or cyclic layer, or board too large.');
  seen.add(s.id);raw.set(s.id,s);
  const type=({frame:'board',rect:'rectangle',circle:'ellipse',group:'group',text:'text',image:'image',path:'path'})[s.type];
  const {x,y,width,height}=s.selrect||s;
  if(!type||![x,y,width,height].every(Number.isFinite)||width<=0||height<=0)throw Error(s.name+' needs live Penpot rendering.');
  if(s.layout)warnings.add('Layout uses saved positions. Check resizing in Studio.');
  if(s.componentId)warnings.add('Component copies use their saved content.');
  if(s.interactions?.length&&!start)warnings.add('Click navigation is off.');
  const node={id:s.id,name:s.name||type,type,width,height,x,y,center:{x:x+width/2,y:y+height/2},rotation:s.rotation||0,opacity:s.opacity??1,hidden:s.hidden,flipX:s.flipX,flipY:s.flipY,clipContent:type==='board'&&!s.showContent,
   constraintsHorizontal:s.constraintsH,constraintsVertical:s.constraintsV,
   borderRadiusTopLeft:s.r1,borderRadiusTopRight:s.r2,borderRadiusBottomRight:s.r3,borderRadiusBottomLeft:s.r4,
   fills:s.fills||[],strokes:s.strokes||[],blendMode:s.blendMode,blur:s.blur,shadows:s.shadow||[],isMask:!!s.maskedGroup,children:[]};
  if(type==='text'){
   const parts=[];let total=0;
   function collect(n,level){
    if(level>32||++total>10000)throw Error('Text nesting limit exceeded.');
    if(n.type==='paragraph'&&parts.length)parts.push({text:'\n'});
    if(typeof n.text==='string')parts.push(n);
    for(const c of n.children||[])collect(c,level+1);
   }
   collect(s.content||{},0);
   const t=parts.find(v=>v.fontFamily)||parts[0]||{};
   if(parts.some(v=>v.fontFamily&&(v.fontFamily!==t.fontFamily||v.fontSize!==t.fontSize||v.fontWeight!==t.fontWeight)))warnings.add('Mixed text uses the first style. Check typography.');
   const metrics=s.positionData||[];
   Object.assign(node,{characters:parts.map(v=>v.text).join(''),fontFamily:t.fontFamily||'Inter',fontWeight:Number(t.fontWeight)||400,fontSize:Number(t.fontSize)||16,fontStyle:t.fontStyle,lineHeight:Number(t.lineHeight)||1.2,letterSpacing:Number(t.letterSpacing)||0,align:s.content?.children?.[0]?.children?.[0]?.textAlign||'left',verticalAlign:s.content?.verticalAlign??null,textTransform:t.textTransform||'none',fills:t.fills||node.fills,textBounds:{width:metrics.length===1?metrics[0].width:width,height:metrics.length===1?metrics[0].height:height}});
   if(!metrics.length)warnings.add('Text uses saved box metrics. Review native fonts and wrapping.');
  }
  node.fills=node.fills.map(f=>({fillColorGradient:null,...f}));
  if(start&&s.id===start)rules[fileId+':'+s.id]={start:true};
  if(start&&s.interactions?.length){
   node.interactions=s.interactions.filter(v=>v.eventType==='click'&&['navigate','prev-screen'].includes(v.actionType)).map(v=>({trigger:'click',action:{type:v.actionType==='navigate'?'navigate-to':'previous-screen',destination:{id:v.destination}}}));
   if(node.interactions.length)rules[fileId+':'+s.id]={...rules[fileId+':'+s.id],route:true};
  }
  const id=s.metadata?.id||node.fills[0]?.fillImage?.id;
  if(id)images.set(s.id,blobs.get(media.get(fileId+'/'+id))||blobs.get(id));
  node.children=(s.shapes||[]).map(id=>visit(map.get(id),depth+1));
  return node;
 }
 const root=visit(board,0);
 const d=engine.exportSelection({currentFile:{id:fileId},currentPage:{id:pageId}},[root],{textMode:'live',tokens:false,layerRules:rules}).document;
 for(const a of d.assets){
  const s=raw.get(a.shapeId);
  if(!a.skipChildren||s.blur?.value||s.shadow?.length||s.strokes?.length||s.flipX||s.flipY||s.blendMode&&s.blendMode!=='normal'||(s.opacity??1)!==1||s.fills?.length>1||(!images.get(s.id)&&s.type!=='path'&&s.type!=='circle'))throw Error(s.name+' requires the Penpot plugin ('+a.reason+'). No incomplete board was sent.');
  if(s.type==='path'&&!Array.isArray(s.content))throw Error('Unsupported path in '+s.name);
 }
 d.warnings.push(...warnings);return {d,raw,images}
}
async function transfer({d,raw,images},send){
 const {token}=await (await fetch('/session')).json();
 const post=async(path,data)=>{
  const response=await fetch(path,{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify(data)});
  const result=await response.json();if(!response.ok)throw Error(result.error||'Helper unavailable');return result;
 };
 const nodes=new Map();function index(n){nodes.set(n.id,n);n.children.forEach(index)}index(d.design);
 for(const a of d.assets){
  const n=nodes.get(a.shapeId),s=raw.get(a.shapeId),{width:w,height:h}=n;
  const scale=Math.min(2,1024/w,1024/h),c=document.createElement('canvas');
  c.width=Math.max(1,Math.round(w*scale));c.height=Math.max(1,Math.round(h*scale));
  const g=c.getContext('2d');g.scale(c.width/w,c.height/h);
  const bytes=images.get(s.id),fill=s.fills?.[0];
  g.globalAlpha=fill?.fillOpacity??1;
  if(bytes){
   const b=await createImageBitmap(new Blob([bytes]));
   try{
    if(n.radius){g.beginPath();g.roundRect(0,0,w,h,n.radius);g.clip()}
    const k=Math.max(w/b.width,h/b.height);
    g.drawImage(b,(w-b.width*k)/2,(h-b.height*k)/2,b.width*k,b.height*k);
   }finally{b.close()}
  }else{
   if(!/^#[a-f0-9]{6}$/i.test(fill?.fillColor)||fill.fillColorGradient)throw Error(s.name+' needs live paint rendering.');
   g.fillStyle=fill.fillColor;g.beginPath();
   if(s.type==='circle')g.ellipse(w/2,h/2,w/2,h/2,0,0,Math.PI*2);
   else{
    if(!s.content.length||s.rotation)throw Error(s.name+' needs live path rendering.');
    g.translate(-s.selrect.x,-s.selrect.y);
    for(const {command,params:p}of s.content){
     if(command==='move-to')g.moveTo(p.x,p.y);
     else if(command==='line-to')g.lineTo(p.x,p.y);
     else if(command==='curve-to')g.bezierCurveTo(p.c1x,p.c1y,p.c2x,p.c2y,p.x,p.y);
     else if(command==='close-path')g.closePath();
     else throw Error('Unsupported path segment in '+s.name);
    }
   }
   g.fill();
  }
  const v=await post('/assets',{png:c.toDataURL().split(',')[1],viewBox:[0,0,w,h],shapeWidth:w,shapeHeight:h,options:{}});
  a.contentHash=v.hash;a.width=v.width;a.height=v.height;n.rasterBounds=v.bounds;
 }
 const result=await post(send?'/document':'/bundle',d);
 if(!send){
  const a=document.createElement('a');a.download='penpot-board.json';a.href=URL.createObjectURL(new Blob([JSON.stringify(result)],{type:'application/json'}));a.click();setTimeout(()=>URL.revokeObjectURL(a.href),1000);
 }
}
if(typeof document!=='undefined'){
 const el=id=>document.getElementById(id),boards=el('boards');
 for(const field of document.querySelectorAll('.pick input'))field.addEventListener('change',()=>{
  const text=field.parentElement.querySelector('.file-name');
  text.textContent=field.files[0]?.name||'No file selected';
  field.parentElement.title=field.files[0]?.name||'';
 });
 el('archive').onchange=async e=>{
  el('details').hidden=true;el('details').open=false;el('info').textContent='';
  boards.replaceChildren();boards.hidden=el('actions').hidden=true;el('status').textContent='';
  if(!e.target.files.length)return;
  e.target.disabled=true;el('status').textContent='Reading file…';
  try{const rows=await inspect(e.target.files[0]);if(!rows.length)throw Error('No supported board records.');
   rows.forEach((v,i)=>boards.add(new Option(v.name,i)));boards.hidden=false;el('details').hidden=false;
   boards.onchange=()=>{
    const row=rows[boards.value];el('actions').hidden=true;el('info').textContent=JSON.stringify(row,null,2);el('status').textContent='';
    try{
     const {d}=convert(row);
     el('status').textContent=[d.assets.length+' image surfaces',...d.warnings].join(' · ');
     const start=el('start'),flow=el('flow');start.replaceChildren();flow.checked=false;
     for(const n of d.design.children.filter(n=>n.type==='board'))start.add(new Option('Start · '+n.name,n.id));
     start.hidden=flow.parentElement.hidden=start.options.length<2;
     el('actions').hidden=false;
     for(const id of ['send','save'])el(id).onclick=async()=>{
      for(const field of ['send','save','archive','boards'])el(field).disabled=true;
      try{await transfer(convert(row,globalThis.P2R,flow.checked?start.value:null),id==='send');el('status').textContent=id==='send'?'Sent. Click Receive from Penpot in Studio.':'Portable bundle downloaded.'}
      catch(e){el('status').textContent=e.message}
      finally{for(const field of ['send','save','archive','boards'])el(field).disabled=false}
     }
    }catch(e){el('status').textContent=e.message}
   };boards.onchange()
  }catch(error){el('status').textContent=error.message}
  finally{e.target.disabled=false}
 };
 const images={},c=el('canvas'),ctx=c.getContext('2d',{willReadFrequently:true});let timer;
 for(const id of ['ref','studio'])el(id).onchange=async e=>{
  clearInterval(timer);c.hidden=true;el('controls').hidden=true;el('result').textContent='';
  images[id]?.close();delete images[id];
  if(!e.target.files.length)return;
  e.target.disabled=true;
  try{const f=e.target.files[0];if(f.size>32000000||f.type!=='image/png')throw Error('Select a PNG under 32 MB.');
   const v=new DataView(await f.slice(0,24).arrayBuffer());if(v.getUint32(0)!==0x89504e47||v.getUint32(16)*v.getUint32(20)>16000000)throw Error('Use a PNG under 16 megapixels.');
   images[id]=await createImageBitmap(f);draw()
  }catch(error){el('result').textContent=error.message}
  finally{e.target.disabled=false}
 };
 for(const id of ['mode','opacity','dx','dy'])el(id).oninput=draw;
 function draw(){
  clearInterval(timer);const {ref:a,studio:b}=images;if(!a||!b)return;
  c.hidden=true;const result=el('result');
  if(a.width!==b.width||a.height!==b.height){result.textContent='Scale or crop mismatch. Match '+a.width+' × '+a.height+' first.';return}
  el('controls').hidden=false;
  el('opacity').disabled=el('mode').value!=='Overlay';
  el('percent').value=el('opacity').value+'%';
  c.hidden=false;c.width=a.width;c.height=a.height;
  const paint=img=>ctx.drawImage(img,img===b?+el('dx').value:0,img===b?+el('dy').value:0);
  const redraw=img=>{ctx.clearRect(0,0,c.width,c.height);paint(img)};
  const read=img=>{redraw(img);return ctx.getImageData(0,0,c.width,c.height).data};
  result.textContent=c.width+' × '+c.height;
  if(el('mode').value==='Blink'){let odd=false;redraw(a);timer=setInterval(()=>redraw((odd=!odd)?b:a),600)}
  else if(el('mode').value==='Overlay'){paint(a);ctx.globalAlpha=el('opacity').value/100;paint(b)}
  else{
   const x=read(a),y=read(b),regions=new Set();let count=0;
   for(let i=0;i<x.length;i+=4)if(x[i]!==y[i]||x[i+1]!==y[i+1]||x[i+2]!==y[i+2]||x[i+3]!==y[i+3]){
    count++;regions.add(Math.floor(i/4%c.width/16)+','+Math.floor(i/4/c.width/16))
   }
   ctx.fillStyle='#ff406655';for(const k of regions){const [x,y]=k.split(',');ctx.fillRect(x*16,y*16,16,16)}
   result.textContent+=' · '+count+' changed pixels'
  }
 }
}
