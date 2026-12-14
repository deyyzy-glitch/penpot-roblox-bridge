import test from 'node:test';
import assert from 'node:assert/strict';
import {inspect,convert} from '../bridge/tools.js';
import {fixture,engine,flat,sourceFiles,zip} from './regression-kit.mjs';
const read=b=>inspect(new Blob([b]));
const shop=async(layers,compression)=>convert((await read(zip(sourceFiles(layers),compression))).find(r=>r.name==='Store flow'),engine).d;
const reference=fixture('store-flow');
const plain=v=>JSON.parse(JSON.stringify(v));
test('compressed Store flow matches all live geometry, hierarchy, fonts and fills',async()=>{
 const d=await shop();assert.deepEqual(plain(d.design),reference.design);assert.deepEqual(plain(d.source),reference.source);
});
test('stored and compressed archives produce identical native descriptors',async()=>{
 assert.deepEqual(plain(await shop(undefined,0)),plain(await shop()));
});
test('ZIP order never determines design stacking order',async()=>{
 assert.deepEqual(plain(await shop(fixture('store-source').reverse())),plain(await shop()));
});
test('board inventory includes nested boards and their own font scopes',async()=>{
 const rows=await read(zip());assert.equal(rows.length,8);
 const root=rows.find(r=>r.name==='Store flow');assert.equal(root.types.text,10);assert.equal(rows.find(r=>r.name==='Shop').types.text,6);assert.deepEqual(root.fonts,['sourcesanspro']);
});
test('prototype opt-in wires forward and back to the original screen IDs',async()=>{
 const row=(await read(zip()))[0],nodes=flat(convert(row,engine,'shop-1').d.design);
 assert.equal(nodes[1].start,true);assert.equal(nodes[9].route,'shop-11');assert.equal(nodes[13].route,'@back');
 assert.equal(flat(convert(row,engine).d.design).some(n=>n.route),false);
});
test('translated archive keeps coordinates relative to each parent',async()=>{
 const layers=fixture('store-source');for(const n of layers){n.selrect.x-=123.75;n.selrect.y+=511.5}
 assert.deepEqual(plain((await shop(layers)).design),reference.design);
});
test('non-ASCII labels survive archive decoding',async()=>{
 const layers=fixture('store-source');layers[3].name='Päivitä 🌲';assert.equal(flat((await shop(layers)).design)[3].name,layers[3].name);
});
test('saved layout and component limitations produce explicit warnings',async()=>{
 const layers=fixture('store-source');Object.assign(layers[3],{layout:'flex',componentId:'card'});
 const warnings=(await shop(layers)).warnings.join(' ');assert.match(warnings,/saved positions/);assert.match(warnings,/Component copies/);
});
test('missing bitmap is reported before conversion and blocks incomplete import',async()=>{
 const layers=fixture('store-source');Object.assign(layers[2],{type:'image',metadata:{id:'missing'}});
 const row=(await read(zip(sourceFiles(layers))))[0];assert.deepEqual(row.missingMedia,['missing']);assert.throws(()=>convert(row,engine),/requires the Penpot plugin/);
});
for(const [name,mutate,reason] of [
 ['dangling child',a=>a[0].shapes.push('gone'),/Missing/],
 ['cyclic parent',a=>a[1].shapes.push(a[0].id),/cyclic/],
 ['reused child across screens',a=>a[11].shapes.push(a[2].id),/duplicate/],
 ['zero-width frame',a=>a[1].selrect.width=0,/rendering/],
 ['unsupported vector boolean',a=>a[3].type='bool',/rendering/],
 ['excessive text nesting',a=>{for(let i=0;i<34;i++)a[2].content={children:[a[2].content]}},/Text nesting/]
])test('archive conversion rejects '+name,async()=>{const a=fixture('store-source');mutate(a);await assert.rejects(shop(a),reason)});
test('oversized input rejected before bytes are read',()=>assert.rejects(inspect({size:64000001,arrayBuffer(){assert.fail()}}),/64 MB/));
test('missing ZIP footer fails cleanly',()=>assert.rejects(read(zip().subarray(0,-12)),/ZIP/));
test('duplicate path rejected before parsing the second value',()=>assert.rejects(read(zip([...sourceFiles(),['manifest.json',{}]])),/duplicate path/));
test('different files cannot declare the same shape twice',()=>assert.rejects(read(zip([...sourceFiles(),['files/real-regression/pages/captured-demo/copy.json',fixture('store-source')[1]]])),/duplicate shape/));
test('invalid UTF-8 cannot be silently replaced',()=>assert.rejects(read(zip([['manifest.json',Buffer.from([255])]])),/encoded data|utf-8/i));
for(const [name,change,error]of [
 ['encrypted member',(b,p)=>b.writeUInt16LE(1,p+8),/encrypted/],
 ['unsupported codec',(b,p)=>b.writeUInt16LE(12,p+10),/Unsupported/],
 ['declared oversized JSON',(b,p)=>b.writeUInt32LE(4000001,p+24),/oversized/],
 ['expansion beyond advertised size',(b,p)=>b.writeUInt32LE(2,p+24),/Expansion/],
 ['truncated compressed entry',(b,p)=>b.writeUInt32LE(b.length,p+20),/Truncated/],
 ['multi-disk footer',b=>b.writeUInt16LE(1,b.length-18),/ZIP/],
 ['too many entries',b=>b.writeUInt16LE(12001,b.length-12),/12,000/]
])test('archive guard rejects '+name,async()=>{const bytes=zip();change(bytes,bytes.readUInt32LE(bytes.length-6));await assert.rejects(read(bytes),error)});
