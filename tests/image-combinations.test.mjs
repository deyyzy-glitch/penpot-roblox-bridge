import test from 'node:test';
import assert from 'node:assert/strict';
import {zstdDecompressSync} from 'node:zlib';
import {processImage,monochromeColor} from '../bridge/image-tools.mjs';
import {compactSlice,encodePixels} from '../bridge/packing.mjs';
import {encodePNG,decodePNG} from '../bridge/png.mjs';
import {cloudUploader} from '../bridge/cloud.mjs';
import {bridge} from './regression-kit.mjs';

function image(width=10,height=8){
 const pixels=Buffer.alloc(width*height*4);
 return {width,height,pixels,bounds:{x:-7,y:3,width:width/2,height:height/4}};
}
function paint(img,x,y,rgba=[8,90,201,255]){img.pixels.set(rgba,(y*img.width+x)*4);return img}
for(const [edge,x,y,box] of [
 ['left',0,4,[0,3,2,3]],['right',9,4,[8,3,2,3]],['top',4,0,[3,0,3,2]],
 ['bottom',5,7,[4,6,3,2]],['corner',9,7,[8,6,2,2]],['center',3,2,[2,1,3,3]]
])test('tint and trim preserve anisotropic placement at '+edge,()=>{
 const img=paint(image(),x,y,[8,90,201,1]),original=Buffer.from(img.pixels);
 const out=processImage(img,{trim:true,tint:true});
 const [l,t,w,h]=box;
 assert.deepEqual(out.trim,[l,t,w,h,10,8]);
 assert.deepEqual(out.image.bounds,{x:-7+l/2,y:3+t/4,width:w/2,height:h/4});
 assert.equal(out.tintColor,'#085AC9');
 const i=4*((y-t)*w+x-l);
 assert.deepEqual([...out.image.pixels.subarray(i,i+4)],[255,255,255,1]);
 assert.deepEqual(img.pixels,original);
});
test('monochrome tolerance includes three steps in all channels',()=>{
 const img=paint(paint(image(),0,0),1,0,[11,87,204,16]);
 assert.equal(monochromeColor(img),'#085AC9');
});
test('visible different hue prevents tint and preserves both colors',()=>{
 const img=paint(paint(image(),0,0),1,0,[12,90,201,16]);
 const out=processImage(img,{tint:true});assert.equal(out.tintColor,null);assert.deepEqual(out.image.pixels,img.pixels);
});
test('fully transparent tint and trim do not invent a color',()=>{
 const out=processImage(image(),{trim:true,tint:true});assert.equal(out.tintColor,null);assert.equal(out.trim,undefined);
});
test('glow stays separate from a white tint mask',()=>{
 const img=paint(image(),4,3);
 const out=processImage(img,{glow:{radius:2},tint:true});
 assert.equal(out.image.pixels[136],255);assert.equal(img.pixels[136],8);
 assert.ok(out.glow.width>img.width&&out.glow.bounds.x<img.bounds.x);
 assert.ok(out.glow.pixels.some((v,i)=>i%4===3&&v>0));
});
for(const [name,x,y] of [['horizontal rail',5,0],['vertical rail',0,4],['center',5,4],['outside',0,0]])
 test('nine-slice compaction respects '+name,()=>{
  const img=paint(image(14,12),x,y);
  const out=compactSlice(img,[2,2,12,10]);
  const w=x===5?14:8,h=y===4?12:8;
  assert.deepEqual([out.image.width,out.image.height],[w,h]);
  assert.deepEqual(out.rect,[2,2,w-2,h-2]);
  assert.equal(out.image.pixels[(y*w+x)*4+3],255);
 });
test('nonzero buffer offset survives PNG and packed storage',()=>{
 const pixels=Buffer.alloc(264,17).subarray(4,260);pixels[255]=99;
 const decoded=decodePNG(encodePNG({width:8,height:8,pixels}));
 const out=encodePixels(decoded),body=Buffer.from(out.pixels,'base64');
 assert.deepEqual(out.codec==='zstd'?zstdDecompressSync(body):body,pixels);
});
test('helper caches a single white mask for differently colored icons',bridge(async request=>{
 const hashes=[];
 for(const red of [12,86]){
  const png=encodePNG(paint(image(),5,4,[red,0,0,255])).toString('base64');
  const result=await request('/assets',{png,viewBox:[0,0,10,8],shapeWidth:10,shapeHeight:8,options:{tint:true}});
  assert.equal(result.tintColor,'#'+red.toString(16).padStart(2,'0').toUpperCase()+'0000');hashes.push(result.hash);
 }
 assert.equal(hashes[0],hashes[1]);
}));
function uploader(polls){
 let creates=0;
 const api=cloudUploader({fetchImpl:async url=>{
  if(url.endsWith('/introspect'))return Response.json({enabled:true,authorizedUserId:23,scopes:[{name:'asset',operations:['read','write']}]});
  if(url.endsWith('/v1/assets')){creates++;return Response.json({path:'operations/mock'})}
  assert.ok(url.endsWith('/operations/mock'));
  const r=polls.shift();return typeof r==='number'?new Response(null,{status:r}):Response.json(r);
 }});
 const send=overrides=>api.upload({name:'Test',hash:'a'.repeat(64),creator:{userId:'23'},requestedBy:'23',...overrides},paint(image(),1,1));
 return {configure:()=>api.configure('local-test-credential'),send,creates:()=>creates};
}
const done={done:true,response:{assetId:'12345'}};
for(const [title,first,reason] of [['rate limit',429,/429/],['service unavailable',503,/503/],['incomplete success',{done:true,response:{}},/without an image/]]){
 test('poll resumes without duplicate create after '+title,async()=>{
  const up=uploader([first,done]);await up.configure();
  await assert.rejects(up.send(),reason);
  assert.equal((await up.send()).assetId,'12345');assert.equal(up.creates(),1);
 });
}
test('a different Studio user cannot consume a completed cached upload',async()=>{
 const up=uploader([done]);await up.configure();await up.send();
 await assert.rejects(up.send({requestedBy:'90'}),/different Roblox account/);
 assert.equal(up.creates(),1);
});
