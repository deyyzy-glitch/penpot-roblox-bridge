// Local alpha masks for the approved mockup's 24-unit outline icons.
// Render at 3x with analytic round strokes; no uploaded image assets required.
import {readFile,writeFile} from 'node:fs/promises';
const file=new URL('../studio/view-data.json',import.meta.url);
const data=JSON.parse(await readFile(file,'utf8'));
const circle=(x,y,r)=>Array.from({length:49},(_,i)=>[x+r*Math.cos(i*Math.PI/24),y+r*Math.sin(i*Math.PI/24)]);
const icons={
 compactDownload:[[[21,15],[21,19],[20,20],[4,20],[3,19],[3,15]],[[7,10],[12,15],[17,10]],[[12,3],[12,15]]],
 compactScan:[[[4,9],[4,5],[5,4],[9,4]],[[15,4],[19,4],[20,5],[20,9]],[[20,15],[20,19],[19,20],[15,20]],[[9,20],[5,20],[4,19],[4,15]],[[7,12],[17,12]]],
 compactComponent:[[[12,3],[15,6],[12,9],[9,6],[12,3]],[[6,9],[9,12],[6,15],[3,12],[6,9]],[[18,9],[21,12],[18,15],[15,12],[18,9]],[[12,15],[15,18],[12,21],[9,18],[12,15]]],
 compactPlug:[[[12,22],[12,17]],[[7,8],[7,12],[8,15],[10,17],[14,17],[16,15],[17,12],[17,8]],[[5,8],[19,8]],[[9,3],[9,8]],[[15,3],[15,8]]],
 compactSun:[circle(12,12,4),...Array.from({length:8},(_,i)=>{const a=i*Math.PI/4;return [[12+8*Math.cos(a),12+8*Math.sin(a)],[12+10*Math.cos(a),12+10*Math.sin(a)]]})],
 compactMoon:[[[20.9,13],[20,16.5],[17.5,19],[14,20.8],[10,20.8],[6.5,19],[4,16],[3,12],[4,8],[6.5,5],[10,3.2],[11,3],[9.4,6],[9.2,9],[10.5,12],[13,14],[16,14.8],[19,14.3],[20.9,13]]],
 compactSource:[[[21,15],[21,4],[20,3],[4,3],[3,4],[3,20],[4,21],[10,21]],[[3,9],[21,9]],[[9,9],[9,21]],[[13,13],[22,13],[22,22],[13,22],[13,13]]],
};
for(const [key,paths]of Object.entries(icons)){
 const size=72,alpha=Buffer.alloc(size*size);
 const segments=paths.flatMap(p=>p.slice(1).map((b,i)=>[p[i],b]));
 for(let y=0;y<size;y++)for(let x=0;x<size;x++){
  const px=(x+.5)/3,py=(y+.5)/3;let distance=Infinity;
  for(const [[ax,ay],[bx,by]]of segments){const dx=bx-ax,dy=by-ay,t=Math.max(0,Math.min(1,((px-ax)*dx+(py-ay)*dy)/(dx*dx+dy*dy||1)));distance=Math.min(distance,Math.hypot(px-ax-t*dx,py-ay-t*dy));}
  alpha[y*size+x]=Math.round(255*Math.max(0,Math.min(1,(1-distance)*3+.5)));
 }
 data.masks[key]={w:size,h:size,alpha:alpha.toString('base64')};
}
await writeFile(file,JSON.stringify(data));
console.log('Prepared compact Studio outline icons.');
