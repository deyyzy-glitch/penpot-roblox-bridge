import test from 'node:test';
import assert from 'node:assert/strict';
import {zstdDecompressSync} from 'node:zlib';
import {randomBytes} from 'node:crypto';
import {engine,shape,prepare,bridge} from './regression-kit.mjs';
import {cases,text,stroke,gridRoot,tabRules,tabRoot,flex} from './volume-two-fixture.mjs';
import {encodePNG} from '../bridge/png.mjs';
import {compactSlice,encodePixels} from '../bridge/packing.mjs';
test('21 mask proxy errors are distinct from a definite false',()=>{
 const make=isMask=>prepare(shape('Mask',{type:'group',isMask,children:[text('caption')]}));
 assert.equal(make(()=>false).warnings.length,0);
 assert.match(make(()=>{throw Error()}).warnings.join(),/Mask status unavailable/);
 assert.match(make(()=>true).warnings.join(),/nested labels/);
});
test('21 photo mask PNG uses the actual mask extent, not the underlying photo',async()=>{
 const mask=shape('mask',{type:'group',isMask:()=>true,width:160,height:160,center:{x:140,y:90},children:[shape('photo',{width:280,height:175})]});
 const markup='<svg viewBox="-60 -10 280 175"><image href="photo.jpg"/></svg>';
 for(const [w,h,expected] of [[320,320,[0,0,160,160]],[560,350,[-60,-10,280,175]]]){
  mask.export=async({type})=>type==='svg'?new TextEncoder().encode(markup):encodePNG({width:w,height:h,pixels:Buffer.alloc(4*w*h)});
  const bundle=engine.exportSelection({currentFile:{id:'f'},currentPage:{id:'p'}},[mask]);
  const [asset]=await engine.exportAssets(bundle);
  assert.deepEqual([...asset.viewBox],expected);
  assert.equal(asset.bytes.length>24,true);
 }
});
const border=extra=>prepare(shape('tab',{borderRadius:5,strokes:[{...stroke,...extra}],children:[text('Title')]}),{},{},{smoothing:.6});
test('22 asymmetric and image borders isolate just the surface even with smoothing',()=>{
 for(const a of [{strokeWidthType:'multiple',strokeWidthTop:0,strokeWidthRight:1,strokeWidthBottom:6,strokeWidthLeft:1},{strokeImage:{id:'photo'}}]){
  const d=border(a);assert.equal(d.assets.length,1);assert.equal(d.assets[0].skipChildren,true);assert.ok(!d.design.smooth&&!d.design.nativeVisual);
  assert.equal(d.design.children[0].visualSuppressed,false);
 }
});
test('22 equal edges normalize common width, none and zero disappear',()=>{
 const sides=v=>({strokeWidthType:'multiple',strokeWidthTop:v,strokeWidthBottom:v,strokeWidthLeft:v,strokeWidthRight:v});
 assert.equal(border(sides(3)).design.strokes[0].strokeWidth,3);assert.equal(border(sides(0)).design.strokes.length,0);
 assert.equal(border({strokeStyle:'none',strokeImage:{id:'x'}}).design.strokes.length,0);
});
test('23 corner warnings ignore hidden and inset content',()=>{
 assert.match(cases.clip.warnings.join(),/Rounded clipping risk/);
 for(const child of [shape('x',{hidden:true}),shape('x',{width:10,height:10})])
  assert.doesNotMatch(prepare(shape('frame',{borderRadius:5,clipContent:true,children:[child]})).warnings.join(),/Rounded clipping/);
});
test('24–25 live paint options preserve a legacy image fallback',()=>{
 for(const d of [cases.labels,cases.outlined]){assert.ok(d.design.livePaint);assert.equal(d.assets.length,1)}
});
test('27 vertical gradient compacts only horizontally and preserves cap bytes',()=>{
 const w=100,h=50,pixels=Buffer.alloc(w*h*4);
 for(let y=0;y<h;y++)for(let x=0;x<w;x++)pixels.writeUInt32LE(y*256+(x<12||x>=88?x:50),4*(y*w+x));
 const input={pixels,width:w,height:h,bounds:{x:-2}},copy=Buffer.from(pixels);
 const result=compactSlice(input,[12,6,88,44]);
 assert.deepEqual(result.rect,[12,6,16,44]);assert.equal(result.image.width,28);assert.equal(result.image.height,50);
 for(let y=0;y<h;y++)for(let x=0;x<28;x++)assert.equal(result.image.pixels.readUInt32LE(4*(y*28+x)),pixels.readUInt32LE(4*(y*w+x+(x>=16?72:0))));
 assert.deepEqual(copy,input.pixels);assert.equal(result.image.bounds.x,-2);
});
test('27 alpha-only change in the rail prevents compaction on that axis',()=>{
 const a={width:64,height:64,pixels:Buffer.alloc(64*64*4)};
 assert.deepEqual(compactSlice(a,[8,8,56,56]).rect,[8,8,12,12]);a.pixels[4*30+3]=1;
 const r=compactSlice(a,[8,8,56,56]);assert.ok(!r.x&&r.y);assert.throws(()=>compactSlice(a,[9,8,3,7]));
});
test('28 compressible pixels round trip and noisy textures stay raw',()=>{
 const p=Object.values(cases.packed.document.assetPayloads)[0];assert.equal(p.codec,'zstd');
 assert.deepEqual(zstdDecompressSync(Buffer.from(p.pixels,'base64')),Buffer.alloc(16384,87));
 assert.equal(encodePixels({width:16,height:16,pixels:randomBytes(1024)}).codec,'raw');
});
test('27/28 helper preview, commit, raw restore and packed download share exact pixels',bridge(async request=>{
 const pixels=Buffer.alloc(64*64*4,87);
 const png=encodePNG({width:64,height:64,pixels}).toString('base64');
 const asset=await request('/assets',{png,viewBox:[0,0,32,32],shapeWidth:32,shapeHeight:32});
 const params={hash:asset.hash,rect:[8,8,56,56]};
 const preview=await request('/compact-slice',params);
 assert.equal(preview.hash,null);assert.equal(preview.width,20);
 const saved=await request('/compact-slice',{...params,commit:true});
 assert.ok(saved.hash&&saved.hash!==asset.hash);assert.deepEqual(saved.rect,[8,8,12,12]);
 const d=structuredClone(cases.outlined);
 assert.equal(typeof await request('/packed-bundle',d),'number');
 d.assets[0].contentHash=asset.hash;
 const raw=await request('/bundle',d),packed=await request('/packed-bundle',d);
 assert.deepEqual(Buffer.from(raw.assetPayloads[asset.hash].pixels,'base64'),pixels);
 const payload=packed.document.assetPayloads[asset.hash];
 assert.equal(payload.codec,'zstd');
 assert.deepEqual(zstdDecompressSync(Buffer.from(payload.pixels,'base64')),pixels);
 d.assets[0].contentHash=saved.hash;
 assert.equal((await request('/bundle',d)).assetPayloads[saved.hash].width,20);
}));
const batch=fn=>{
 const children=[1,2,3,4,5].map(i=>shape(String(i),{type:'path',export:async()=>{await fn(i);return new TextEncoder().encode('<svg viewBox="0 0 10 10"></svg>')}}));
 return engine.exportSelection({currentFile:{id:'f'},currentPage:{id:'p'}},[shape('root',{children})]);
};
test('30 transient fourth SVG retries only that item',async()=>{
 const log=[];const b=batch(i=>{log.push(i);if(log.length===4)throw Error('http error')});
 assert.equal((await engine.exportAssets(b,{retryDelayMs:0})).length,5);assert.deepEqual(log,[1,2,3,4,4,5]);
});
test('30 a completed icon edited during backoff invalidates the batch',async()=>{
 const log=[];const b=batch(i=>{log.push(i);if(i===4)throw Error('network')});
 await assert.rejects(engine.exportAssets(b,{retryDelayMs:0,onProgress:m=>{
  if(m.startsWith('Retrying'))b.shapes.get('2').fills=[{fillColor:'#ffffff'}];
 }}),/2: design changed/);
 assert.deepEqual(log,[1,2,3,4]);
});
test('30 cancellation during backoff stops before the next export',async()=>{
 let active=true,n=0;
 const b=batch(()=>{n++;throw Error('network')});
 await assert.rejects(engine.exportAssets(b,{retryDelayMs:1,current:()=>active,onProgress:m=>{if(m.startsWith('Retrying'))active=false}}),/job changed/);
 assert.equal(n,1);
});
test('30 permanent SVG errors and timeout never resubmit',async()=>{
 for(const cause of ['HTTP 403','timeout']){
  let n=0;const b=batch(()=>{n++;if(cause==='timeout')return new Promise(r=>setTimeout(r,25));throw Error(cause)});
  await assert.rejects(engine.exportAssets(b,{retryDelayMs:0,timeoutMs:3}),/Cannot export/);assert.equal(n,1);
 }
});
test('31 supported theme families use the same export names',()=>{
 for(const [name,expected] of [['Nunito','Nunito'],['Fredoka One','FredokaOne'],['Roboto Mono','RobotoMono']])
  assert.equal(engine.fontMatch(name).family,expected);
});
test('32 one-based grid accepts holes but rejects collisions and auto tracks',()=>{
 const g=structuredClone(gridRoot);g.children.pop();assert.equal(prepare(g).design.grid.spans.length,4);
 g.children[1].layoutCell.column=2;assert.equal(prepare(g).design.grid.spans,undefined);
 g.children[1].layoutCell.column=3;g.grid.columns[0].type='auto';assert.equal(prepare(g).design.grid.spans,undefined);
});
test('33 rotated selection changes the root once, child stays upright',()=>{
 for(const rotation of [-30,30,90]){
  const r=shape('sticker',{rotation,width:60.5,children:[shape('child',{rotation:0,center:{x:12,y:14}})]});
  const a=prepare(r).design,b=prepare(r,{},{},{keepAngle:true}).design;
  assert.equal(a.rotation,0);assert.equal(b.rotation,rotation);assert.equal(b.children[0].rotation+rotation,0);
  assert.deepEqual(a.children,b.children);
 }
});
test('34 hidden cost uses highest hidden ancestor, excludes closed and covered descendants',()=>{
 const root=shape('root',{children:[shape('draft',{hidden:true,children:[shape('inner',{hidden:true,children:[shape('path',{type:'path'})]})]}),shape('live',{type:'path'})]});
 const d=prepare(root,{'f:inner':{mode:'image'}});const costs=engine.hiddenCosts(d);
 assert.equal(costs.length,1);assert.equal(costs[0].id,'draft');assert.equal(costs[0].count,1);
});
for(const dir of ['row','column'])for(const axis of ['horizontal','vertical'])for(const mode of ['auto','fill'])
 test('35 flex '+[dir,axis,mode].join(' / '),()=>{
  const d=flex(dir,axis,mode),main=axis===(dir==='row'?'horizontal':'vertical');
  assert.equal(d.design.layout.native,mode==='fill'&&main);assert.equal(!!d.design.layout.growable,dir==='column'&&axis==='vertical'&&mode==='auto');
 });
test('37 versioned tabs require one default, unique pages and explicit behavior opt-in',bridge(async get=>{
 assert.equal(cases.tabs.version,7);assert.equal((await get('/document',cases.tabs)).ok,true);
 assert.equal(prepare(tabRoot,tabRules).tabs,undefined);
 const bad=structuredClone(tabRules);bad['f:b1'].tabDefault='';assert.throws(()=>prepare(tabRoot,bad,{},{behaviors:true}),/default/);
 bad['f:b3'].tab='page2';assert.throws(()=>prepare(tabRoot,bad,{},{behaviors:true}),/unique/);
}));
