import {readFile,writeFile} from 'node:fs/promises';
import {decodePNG} from '../bridge/png.mjs';
const file=new URL('../studio/view-data.json',import.meta.url),data=JSON.parse(await readFile(file,'utf8'));
const image=decodePNG(await readFile(new URL('../penpot/logo.png',import.meta.url)));
const size=48,alpha=Buffer.alloc(size*size);
for(let y=0;y<size;y++)for(let x=0;x<size;x++){
 const sx=Math.min(image.width-1,Math.floor((.34+x/size*.32)*image.width)),sy=Math.min(image.height-1,Math.floor((.25+y/size*.48)*image.height)),i=(sy*image.width+sx)*4;
 const level=Math.max(0,(image.pixels[i]+image.pixels[i+1]+image.pixels[i+2])/3-10);
 alpha[y*size+x]=Math.round(Math.min(255,level*255/215)*image.pixels[i+3]/255);
}
data.masks.bridgeBrand={w:size,h:size,alpha:alpha.toString('base64')};
data.compactIcons={};
for(const scene of data.scenes){const items=new Map(scene.items.map(i=>[i.id,i]));for(const item of scene.items){if(!item.mask)continue;let current=items.get(item.parent);while(current){const name=current.props?.Name;if(typeof name==='string'&&name.startsWith('Icon / ')){data.compactIcons[name]=item.mask;break}current=items.get(current.parent)}}}
await writeFile(file,JSON.stringify(data));
