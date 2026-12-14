import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {zstdDecompressSync} from 'node:zlib';

test('generated plugins retain literal Luau patterns and inline their support modules',async()=>{
 const standalone=await readFile(new URL('../PenpotRoblox.plugin.lua',import.meta.url),'utf8');
 const xml=await readFile(new URL('../PenpotRoblox.rbxmx',import.meta.url),'utf8');
 assert.match(xml, /^<roblox version="4"><Item class="Script"><Properties>[\s\S]*?<bool name="Disabled">false<\/bool><\/Properties>/, 'plugin entry script must start enabled');
 const unescape=s=>s.replaceAll('&lt;','<').replaceAll('&gt;','>').replaceAll('&quot;','"').replaceAll('&amp;','&');
 for(const code of [standalone,unescape(xml)]){
  for(const file of ['References','Templates','Gradient']){
   const source=await readFile(new URL('../studio/'+file+'.luau',import.meta.url),'utf8');
   assert.ok(code.includes(source),file+' source must survive packaging byte for byte');
   assert.ok(!code.includes('require(script.Parent.'+file+')'));
  }
  assert.ok(code.includes("key:match('^[A-Za-z_][A-Za-z0-9_]*$')"));
 }
 assert.ok(Buffer.byteLength(standalone)<200000,'standalone plugin must fit Studio Source limits');
 for(const name of ['View','ViewData','ImportView','Hierarchy'])assert.ok(!xml.includes('<string name="Name">'+name+'</string>'),'obsolete '+name+' must stay out of the model');
 for(const name of ['BoardRenderer','BoardData','BoardSession','BoardSearch','BoardDetails'])assert.ok(xml.includes('<string name="Name">'+name+'</string>'),'packaged '+name+' module is required');
 assert.ok(standalone.includes(await readFile(new URL('../studio/ImportView.luau',import.meta.url),'utf8')),'Import presentation must survive standalone packaging');
 assert.ok(!standalone.includes('require(script.Parent.ImportView)'));
 const view=await readFile(new URL('../studio/View.luau',import.meta.url),'utf8'),data=await readFile(new URL('../studio/ViewData.luau',import.meta.url),'utf8');
 assert.ok(standalone.includes(view.replace('local Data=require(script.Parent.ViewData)',()=>`local Data=(function()\n${data}\nend)()`)));
 const encoded=data.match(/buffer\.fromstring\('([A-Za-z0-9+/=]+)'\)/)[1];
 assert.deepEqual(JSON.parse(zstdDecompressSync(Buffer.from(encoded,'base64'))),JSON.parse(await readFile(new URL('../studio/view-data.json',import.meta.url),'utf8')));
});

test('Studio ships the editable Studio boards in both themes and the Penpot vector masks',async()=>{
 const studio=async file=>readFile(new URL('../studio/'+file,import.meta.url),'utf8');
 const xml=await readFile(new URL('../PenpotRoblox.rbxmx',import.meta.url),'utf8');
 const encoded=xml.split('<string name="Name">BoardData</string>')[1].match(/buffer\.fromstring\('([\w+/=]+)'\)/)[1];
 const {boards,icons}=JSON.parse(zstdDecompressSync(Buffer.from(encoded,'base64')));
 assert.deepEqual(boards,JSON.parse(await studio('boards.json')));
 assert.deepEqual(icons,JSON.parse(await studio('board-icons.json')));
 const ids=new Set();
 for(const name of ['import','review','verify','templates','tools','connection','source','destination','inbox','settings','render','inspect','find']){
  const dark=boards[name][4];
  for(const key of [name,name+'Light']){
   const [source,id,,,rows]=boards[key];
   assert.equal(source.rootId,id);
   assert.deepEqual(rows.map(r=>r[0]),dark.map(r=>r[0]),key);
   for(const [label,x,y,w,h,uuid] of rows){
    assert.ok(!ids.has(uuid),key+' duplicate layer '+label);
    ids.add(uuid);
    assert.ok(x>=0&&y>=0&&x+w<=420&&y+h<=564,key+' bounds '+label);
   }
  }
  assert.equal(boards[name+'Light'][4][2][6],'#ffffff');
 }
 for(const [key,value] of Object.entries(icons)){
  const mask=Buffer.from(value,'base64');
  assert.equal(mask.length,36*36,key);
  assert.ok(mask.some(x=>x>0),key);
 }
});
