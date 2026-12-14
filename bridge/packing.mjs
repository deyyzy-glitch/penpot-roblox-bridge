import * as zlib from 'node:zlib';

// Only collapse an axis if every texel on the stretch interval agrees, rails included.
export function compactSlice(image,rect){
 const {width:w,height:h,pixels}=image;
 if(![w,h].every(n=>Number.isInteger(n)&&n>=1&&n<=1024)||pixels.length!==w*h*4||
  !Array.isArray(rect)||rect.length!==4||!rect.every(Number.isInteger))throw Error('Invalid slice input');
 const [l,t,r,b]=rect;
 if(l<0||t<0||r>w||b>h||r<=l||b<=t)throw Error('Invalid slice center');
 let dx=Math.max(0,r-l-4),dy=Math.max(0,b-t-4);
 const rgba=new DataView(pixels.buffer,pixels.byteOffset,pixels.byteLength);
 const pixel=(x,y)=>rgba.getUint32(4*(y*w+x));
 for(let y=0;dx&&y<h;y++)for(let x=l+1;x<r;x++)if(pixel(x,y)!==pixel(l,y)){dx=0;break}
 for(let x=0;dy&&x<w;x++)for(let y=t+1;y<b;y++)if(pixel(x,y)!==pixel(x,t)){dy=0;break}
 const width=w-dx,height=h-dy,out=Buffer.alloc(width*height*4);
 for(let y=0;y<height;y++){
  const src=4*w*(y>=b-dy?y+dy:y),dest=4*width*y;
  out.set(pixels.subarray(src,src+4*(r-dx)),dest);
  out.set(pixels.subarray(src+4*r,src+4*w),dest+4*(r-dx));
 }
 return {image:{...image,width,height,pixels:out},rect:[l,t,r-dx,b-dy],x:!!dx,y:!!dy};
}
export function encodePixels({width,height,pixels}){
 if(![width,height].every(n=>Number.isInteger(n)&&n>=1&&n<=1024)||pixels.length!==width*height*4)throw Error('Invalid pixel dimensions');
 const packed=zlib.zstdCompressSync?.(pixels);
 const use=packed&&packed.length<pixels.length;
 return {width,height,codec:use?'zstd':'raw',pixels:(use?packed:pixels).toString('base64')};
}
