import test from 'node:test';
import assert from 'node:assert/strict';
import {bridge,prepare,shape} from './regression-kit.mjs';

const doc=()=>prepare(shape('root',{children:[shape('a'),shape('b')]}));
const path=m=>'/inbox/'+m.session+'/'+m.revision;
for(const [name,code] of [['absent',undefined],['numeric',42],['boolean',true],['nested',['size']],['null',null],['too long','x'.repeat(61)]]){
 test('invalid report codes cannot overwrite previous results / '+name,bridge(async req=>{
  const url=path(await req('/document',doc()))+'/report';
  const issues=[{id:'a',code:'text-fit'}];
  await req(url,{issues});
  assert.equal(await req(url,{issues:[...issues,{id:'b',code}]}),400);
  assert.deepEqual((await req(url)).issues,issues);
 }));
}
for(const [name,change] of [
 ['behaviors disabled',d=>d.options.behaviors=false],
 ['two defaults',d=>d.tabs[1].first=true],
 ['reused button',d=>d.tabs[1].button='button1'],
 ['unknown page',d=>d.tabs[0].page='gone'],
 ['duplicate page',d=>d.tabs[1].page='a']
])test('invalid tab group leaves active inbox untouched / '+name,bridge(async req=>{
 const d=doc();d.version=7;d.options.behaviors=true;
 d.tabs=[{button:'button1',page:'a',first:true},{button:'button2',page:'b',first:false}];
 for(const [i,page] of d.design.children.entries())page.children=[shape('button'+(i+1))];
 const meta=await req('/document',d);assert.ok(meta.ok);
 change(d);
 assert.equal(await req('/document',d),400);
 assert.equal((await req('/inbox')).items[0].revision,meta.revision);
 assert.equal((await req('/document')).tabs[1].page,'b');
}));
test('report projection strips arbitrary notes and unrelated object properties',bridge(async req=>{
 const url=path(await req('/document',doc()))+'/report';
 const result=await req(url,{issues:[{id:'b',code:'size',note:'local',path:'example'}]});
 assert.deepEqual(result.issues,[{id:'b',code:'size'}]);
}));
test('removing latest board restores prior bundle as well as direct receive',bridge(async req=>{
 await req('/document',doc());const latest=await req('/document',prepare(shape('second')));
 await req(path(latest)+'/remove',{});
 assert.equal((await req('/bundle')).source.rootId,'root');assert.equal((await req('/document')).source.rootId,'root');
}));
test('bundle generation refuses malformed asset hashes without replacing inbox',bridge(async req=>{
 await req('/document',doc());
 const other=prepare(shape('other'));other.assets=[{contentHash:'no-pixels'}];
 assert.equal(await req('/bundle',other),400);assert.equal((await req('/document')).source.rootId,'root');
}));
test('inbox metadata truncation does not truncate imported design names',bridge(async req=>{
 const d=doc();d.design.name='a'.repeat(135);
 const m=await req('/document',d);assert.equal(m.name.length,120);assert.equal((await req(path(m))).design.name,d.design.name);
}));
