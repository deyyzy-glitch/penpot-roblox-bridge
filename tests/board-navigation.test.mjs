import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {zstdDecompressSync} from 'node:zlib';

const model=readFileSync(new URL('../PenpotRoblox.rbxmx',import.meta.url),'utf8');
const compressed=model.split('<string name="Name">BoardData</string>')[1].match(/buffer\.fromstring\('([\w+/=]+)'\)/)[1];
const {boards}=JSON.parse(zstdDecompressSync(Buffer.from(compressed,'base64')));
const inside=([,x,y,w,h],[,a,b,c,d])=>x>=a&&y>=b&&x+w<=a+c+1&&y+h<=b+d+1;
for(const [page,actions] of Object.entries({
 import:'destination settings render',review:'changes images warnings inspect',
 templates:'map fields mapped0',tools:'meter preview focus archive compare json',
 connection:'uploads setup download github help',settings:'flag0 flag1 flag2 flag3 flag4',
 render:'flag0 flag1 flag2 flag3 flag4',source:'archive bundle json direct'
})){
 test('packaged navigation labels and hit areas stay together / '+page,()=>{
  for(const suffix of ['','Light']){
   const rows=boards[page+suffix][4];
   const hits=rows.filter(([name,x,y])=>name.startsWith('hit ')&&x===83&&y<470);
   assert.deepEqual(hits.map(r=>r[0].slice(4)),actions.split(' '));
   let bottom=0;
   for(const hit of hits){
    assert.ok(hit[2]>=bottom,hit[0]+' overlaps previous control');
    bottom=hit[2]+hit[4];
    assert.ok(rows.some(r=>r[0]==='box card list'&&inside(hit,r)),hit[0]+' outside group');
    assert.ok(rows.some(r=>r[9]>=600&&r[10]&&inside(r,hit)),hit[0]+' missing label');
    if(hit[0].startsWith('hit flag'))assert.equal(rows.filter(r=>r[0]==='box switch'&&inside(r,hit)).length,1);
   }
  }
 });
}
test('search text stays readable on every dock header',()=>{
 function luminance(hex){
  const rgb=hex.slice(1).match(/../g).map(s=>parseInt(s,16)/255).map(x=>x<=.04045?x/12.92:((x+.055)/1.055)**2.4);
  return rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722;
 }
 for(const [name,b] of Object.entries(boards)){
  const rows=b[4],field=rows[2],label=rows[4];
  assert.ok(inside(label,field));assert.equal(label[10],'Find tools');
  const [low,high]=[field,label].map(v=>luminance(v[6])).sort((a,b)=>a-b);
  assert.ok((high+.05)/(low+.05)>=4.5,name);
 }
});
test('back labels and arrows stay inside authored controls in both themes',()=>{
 for(const page of ['settings','render','source','destination','inbox','inspect']){
  for(const suffix of ['','Light']){
   const [hit,icon,label]=boards[page+suffix][4].slice(27,30);
   assert.equal(hit[0],'hit back');assert.equal(icon[0],'icon back');
   assert.ok(inside(icon,hit)&&inside(label,hit));assert.ok(icon[1]+icon[3]<label[1]);
   assert.equal(label[10],page==='inspect'?'Review':'Import');
  }
 }
});
