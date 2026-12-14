import assert from "node:assert/strict";
import {trimTransparent} from "../bridge/image-tools.mjs";
import {readFileSync} from "node:fs";
export function replay(d){
 let before=0,after=0,count=0;
 for(const {width,height,pixels} of Object.values(d.assetPayloads)){
  const src=Buffer.from(pixels,"base64"),bounds={x:0,y:0,width:width/2,height:height/2};
  const {image,trim}=trimTransparent({width,height,pixels:src,bounds});
  const l=trim?.[0]||0,t=trim?.[1]||0;
  const canvas=Buffer.alloc(src.length);
  for(let y=0;y<image.height;y++)image.pixels.copy(canvas,4*((y+t)*width+l),4*y*image.width,4*(y+1)*image.width);
  for(let i=0;i<src.length;i+=4){
   assert.equal(canvas[i+3],src[i+3]);
   if(src[i+3])assert.equal(canvas.readUInt32LE(i),src.readUInt32LE(i));
  }
  assert.equal(image.bounds.x,l/2);assert.equal(image.bounds.y,t/2);
  before+=width*height;after+=image.width*image.height;count++;
 }
 return {before,after,count};
}
if(process.argv[1]?.endsWith('check-trim.mjs')&&process.argv[2])console.log(replay(JSON.parse(readFileSync(process.argv[2],"utf8").replace(/^\uFEFF/,""))));
