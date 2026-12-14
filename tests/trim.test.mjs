import test from 'node:test';
import assert from 'node:assert/strict';
import {trimTransparent,processImage} from '../bridge/image-tools.mjs';
import {replay} from '../scripts/check-trim.mjs';
const input=()=>({pixels:Buffer.alloc(10*12*4),width:10,height:12,bounds:{x:-2,y:3,width:5,height:6}});
test('trim keeps alpha 1, an asymmetric gutter and logical offsets',()=>{
 const src=input();src.pixels[4*(10*3+2)+3]=1;src.pixels[4*(10*8+9)+3]=255;
 const {image,trim}=trimTransparent(src);
 assert.deepEqual(trim,[1,2,9,8,10,12]);
 assert.deepEqual(image.bounds,{x:-1.5,y:4,width:4.5,height:4});
 assert.equal(image.pixels[4*10+3],1);
 assert.equal(src.pixels.length,480);
});
test('transparent and already tight images stay unchanged',()=>{
 const i=input();assert.equal(trimTransparent(i).image,i);
 i.pixels.fill(255);assert.equal(trimTransparent(i).image,i);
 assert.throws(()=>processImage(i,{trim:true,dilate:true}));
 assert.throws(()=>processImage(i,{trim:true,glow:{radius:2}}));
});
test('compositing 80 crops reproduces the visible RGBA including translucent pixels',()=>{
 const assetPayloads={};
 for(let i=0;i<80;i++){
  const src=input();
  for(let j=0;j<=i%8;j++)src.pixels.writeUInt32LE(0x015692fe+0x1000000*(i%50),4*((i*17+j*31)%120));
  assetPayloads[i]={...src,pixels:src.pixels.toString('base64')};
 }
 const result=replay({assetPayloads});
 assert.equal(result.count,80);assert.ok(result.after<result.before);
});
