import test from 'node:test';
import assert from 'node:assert/strict';
import {bridge,prepare,shape} from './regression-kit.mjs';
import {encodePNG} from '../bridge/png.mjs';

const doc=id=>prepare(shape(id));
const path=m=>'/inbox/'+m.session+'/'+m.revision;
const send=(get,id)=>get('/document',doc(id));
test('the 21st board evicts only the oldest inbox revision',bridge(async get=>{
 const first=await send(get,'old');
 for(let i=1;i<=20;i++)await send(get,'b'+i);
 const {items}=await get('/inbox');assert.equal(items.length,20);assert.equal(items.at(-1).rootId,'b1');
 assert.equal(items[0].rootId,'b20');assert.equal(await get(path(first)),410);
}));
test('equal board IDs from different files stay separate',bridge(async get=>{
 const first=await send(get,'shop');const d=doc('shop');d.source.fileId='other';await get('/document',d);
 assert.equal((await get('/inbox')).items.length,2);assert.equal((await get(path(first))).source.fileId,'f');
}));
test('rejected replacement cannot evict a valid pending board',bridge(async get=>{
 const first=await send(get,'keep');const bad=doc('keep');bad.design.id='changed';assert.equal(await get('/document',bad),400);
 assert.equal((await get('/inbox')).items[0].revision,first.revision);assert.equal((await get('/document')).design.id,'keep');
}));
test('session restart invalidates old revision numbers',bridge(async get=>{
 const old=await send(get,'a');await bridge(async next=>{const current=await send(next,'b');assert.equal(old.revision,current.revision);assert.equal(await next(path(old)),410)})();
}));
test('removing the final revision clears direct receive and bundle',bridge(async get=>{
 const m=await send(get,'a');await get(path(m)+'/remove',{});assert.equal(await get('/document'),404);assert.equal(await get('/bundle'),404);
}));
test('superseding a board discards its report and blocks late findings',bridge(async get=>{
 const old=await send(get,'a'),issues=[{id:'a',code:'missing'}];await get(path(old)+'/report',{issues});const fresh=await send(get,'a');
 assert.equal(await get(path(old)+'/report',{issues}),410);assert.deepEqual((await get(path(fresh)+'/report')).issues,[]);
}));
for(const [reason,issues]of [['unrelated layer',[{id:'b',code:'missing'}]],['free-form reason',[{id:'a',code:'private notes'}]],['101 issues',Array(101).fill({id:'a',code:'missing'})]])
 test('report rejects '+reason+' without destroying prior results',bridge(async get=>{
  const url=path(await send(get,'a'))+'/report',valid=[{id:'a',code:'size'}];await get(url,{issues:valid});
  assert.equal(await get(url,{issues}),400);assert.deepEqual((await get(url)).issues,valid);
 }));
test('missing bundle pixels leave the pending direct transfer unchanged',bridge(async get=>{
 await send(get,'a');const b=doc('b');b.assets=[{contentHash:'a'.repeat(64)}];assert.equal(await get('/bundle',b),400);assert.equal((await get('/document')).design.id,'a');
}));
async function icon(get,key,w,h,color){
 const pixels=Buffer.alloc(w*h*4);
 for(let i=0;i<w*h;i++)pixels.set([color,i%w,Math.floor(i/w),255],i*4);
 const png=encodePNG({width:w,height:h,pixels});
 const {hash}=await get('/assets',{png:png.toString('base64'),viewBox:[0,0,w,h],shapeWidth:w,shapeHeight:h});
 assert.ok(hash);return {key,hash};
}
const pair=async get=>[await icon(get,'a',5,4,50),await icon(get,'b',3,4,100)];
test('atlas extrusion duplicates the nearest edge including all four corners',bridge(async get=>{
 const entries=await pair(get),sheet=await get('/atlas',{entries,commit:true});
 const d=doc('packed');d.assets=[{contentHash:sheet.hash}];
 const bundle=await get('/bundle',d),pixels=Buffer.from(bundle.assetPayloads[sheet.hash].pixels,'base64');
 for(const [key,c]of [['a',50],['b',100]]){
  const [x,y,w,h]=sheet.rects[key];
  for(let i=-2;i<w+2;i++)for(let j=-2;j<h+2;j++){
   const off=4*((y+j)*sheet.width+x+i);
   assert.deepEqual([...pixels.subarray(off,off+4)],[c,Math.min(w-1,Math.max(0,i)),Math.min(h-1,Math.max(0,j)),255]);
  }
 }
}));
test('one icon edit changes the sheet hash but preserves equal-size slots',bridge(async get=>{
 const entries=await pair(get),before=await get('/atlas',{entries,commit:true});entries[1]=await icon(get,'b',3,4,55);
 const after=await get('/atlas',{entries,commit:true});assert.notEqual(before.hash,after.hash);assert.deepEqual(before.rects,after.rects);
}));
test('atlas estimate and commit agree on non-square geometry',bridge(async get=>{
 const entries=await pair(get);entries.push(await icon(get,'tall',2,14,30));
 const estimate=await get('/atlas',{entries});const actual=await get('/atlas',{entries,commit:true});
 assert.equal(estimate.area,60);assert.deepEqual(estimate,{...actual,hash:null});assert.deepEqual(actual.rects.tall.slice(0,2),[2,2]);
}));
test('atlas rejects an unprepared content hash',bridge(async get=>{
 const entries=await pair(get);entries[1].hash='e'.repeat(64);assert.equal(await get('/atlas',{entries}),400);
}));
test('atlas rejects an icon beyond the 256 pixel limit',bridge(async get=>{
 const entries=[await icon(get,'wide',257,2,70),await icon(get,'b',3,4,80)];assert.equal(await get('/atlas',{entries}),400);
}));
test('atlas blocks a set that cannot fit a 1024 pixel sheet',bridge(async get=>{
 const sample=await icon(get,'x',256,256,42);
 const entries=Array.from({length:10},(_,i)=>({...sample,key:String(i)}));assert.equal(await get('/atlas',{entries}),400);
}));
test('a portable bundle deduplicates shared sheet pixels across multiple placements',bridge(async get=>{
 const entries=await pair(get),sheet=await get('/atlas',{entries,commit:true}),d=doc('icons');
 d.assets=entries.map(({key})=>({key,contentHash:sheet.hash}));
 const bundle=await get('/bundle',d);assert.equal(bundle.assets.length,2);assert.deepEqual(Object.keys(bundle.assetPayloads),[sheet.hash]);
}));
