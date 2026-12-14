import test from 'node:test';
import assert from 'node:assert/strict';
import {shape,prepare,engine,bridge as withBridge,zip} from './regression-kit.mjs';
import {encodePNG} from '../bridge/png.mjs';
import {inspect,convert} from '../bridge/tools.js';

test('component rules match by library, honor explicit Auto and never copy an alias',()=>{
 const copy=(id,lib,linked=true)=>shape(id,{name:'Shared',isComponentHead:()=>linked,component:()=>({libraryId:lib,id:'badge'})});
 const root=shape('root',{children:[copy('one','lib'),copy('two','lib'),copy('three','other'),copy('four','lib',false),copy('five','lib')]});
 const d=prepare(root,{'f:component:lib:badge':{mode:'image',ref:'Forbidden'},'f:two':{mode:'auto'}});
 assert.deepEqual(Array.from(d.assets,a=>a.shapeId),['one','five']);assert(!d.design.children.some(n=>n.ref));
});
test('template slots stop traversal, validate uniqueness and keep icon pixels in the resolver',()=>{
 const root=shape('card',{children:[shape('title',{type:'text',characters:'Molder'}),shape('icon')]});
 const rules={'f:card':{mode:'template',template:'Card'},'f:title':{slot:'Title'},'f:icon':{slot:'Icon'}};
 const d=prepare(root,rules);assert.equal(d.design.children.length,0);assert.equal(d.design.fields[0].value,'Molder');assert.equal(d.design.fields[1].key,d.assets[0].key);
 rules['f:icon'].slot='Title';assert.throws(()=>prepare(root,rules),/duplicate/);
});
test('navigation uses IDs and rejects destinations outside the selection',()=>{
 const link=shape('next',{interactions:[{trigger:'click',action:{type:'navigate-to',destination:{id:'b'}}}]});
 const root=shape('root',{children:[shape('a',{name:'Screen',children:[link]}),shape('b',{name:'Screen'})]});
 const rules={'f:a':{start:true},'f:next':{route:true}};
 assert.equal(prepare(root,rules).design.children[0].children[0].route,'b');root.children.pop();assert.throws(()=>prepare(root,rules),/destination/);
});
test('only equal-size State colors with matching axes are interactive',()=>{
 const v=['Default','Hover','Pressed'].map((State,i)=>{const main=shape(State,{fills:[{fillColor:['#abcdef','#ffffff','#000000'][i]}]});return {variantProps:{State,Size:'S'},mainInstance:()=>main}});
 v[0].variants={variantComponents:()=>v,properties:['State']};
 const b=shape('b',{component:()=>v[0],isComponentHead:()=>true}),rules={'f:b':{states:'State'}};
 assert.equal(prepare(b,rules).design.states.Hover,'#ffffff');v[1].mainInstance().width=120;
 assert.equal(prepare(b,rules).design.states,undefined);
});
test('shared token source rejects a name-only match',()=>{
 const source={id:'shared',tokens:{sets:[{active:true,id:'s',tokens:[{id:'tok',type:'color',name:'accent',value:'#ffffff'}]}]}};
 const d=prepare(shape('n',{tokens:{fill:'tok',stroke:'accent'}}),{},{library:{local:{id:'local'},tokensSource:source}});
 assert.equal(d.tokens.libraryId,'shared');assert.equal(d.design.tokens.fill,'tok');assert.equal(d.design.tokens.stroke,undefined);
});
test('shared Penpot name bindings require an unambiguous active ID, alias chain and matching visible value',()=>{
 const base={name:'bridge.base',id:'base',type:'color',value:'#ABCDEF'};
 const accent={name:'bridge.accent',id:'a',type:'color',value:'{bridge.base}'};
 const sets=[{id:'s',active:true,tokens:[base,accent]},{id:'f',active:false,tokens:[{...base,id:'forest',value:'#58C995'},{...accent,id:'a2'}]}];
 const source={id:'shared',tokens:{sets,themes:sets.map(s=>({id:s.id,group:'test',name:s.id,active:s.active,activeSets:[s]}))}};
 const run=()=>prepare(shape('n',{tokens:{fill:'bridge.accent'}}),{},{library:{local:{id:'local'},tokensSource:source}});
 const d=run();assert.equal(d.design.tokens.fill,'a');assert.equal(d.tokens.palettes.f['bridge.accent'].value,'#58C995');
 const skipped=()=>{const doc=run();assert.equal(doc.design.tokens.fill,undefined);assert.equal(doc.design.fills[0].fillColor,'#abcdef');assert.ok(doc.warnings.some(w=>w.includes('shared token')))};
 sets[1].active=true;skipped();sets[1].active=false;
 base.value='#000000';skipped();base.value='#ABCDEF';
 base.name='renamed';skipped();base.name='bridge.base';
 accent.id='base';skipped();accent.id='a';
 source.tokens=undefined;skipped();
});
test('inbox A1 B1 A2, exact revision reports, downloads and removal',()=>withBridge(async get=>{
 const send=(id,name)=>get('/document',prepare(shape(id,{name})));
 const path=v=>'/inbox/'+v.session+'/'+v.revision;
 const a=await send('a','A1'),b=await send('b','B1'),a2=await send('a','A2');
 assert.equal(await get(path(a)),410);assert.equal((await get(path(b)+'/bundle')).design.name,'B1');
 assert.equal((await get('/document')).design.name,'A2');assert.equal((await get('/inbox')).items.length,2);
 const report=await get(path(b)+'/report',{issues:[{id:'b',code:'missing-object',text:'private'}]});
 assert.deepEqual(report.issues,[{id:'b',code:'missing-object'}]);await get(path(a2)+'/remove',{});assert.equal((await get('/document')).design.name,'B1');
}));
test('eight static icons estimate a padded 192 by 96 sheet without a committed hash',()=>withBridge(async get=>{
 const entries=[];
 for(const [i,w]of [24,38,40,44,44,44,44,44].entries()){
  const png=encodePNG({width:w,height:w,pixels:Buffer.alloc(w*w*4,100+i)});
  const {hash}=await get('/assets',{png:png.toString('base64'),viewBox:[0,0,w,w],shapeWidth:w,shapeHeight:w});
  entries.push({key:'i'+i,hash});
 }
 const a=await get('/atlas',{entries,commit:false});
 assert.deepEqual([a.width,a.height,a.hash],[192,96,null]);
 assert.deepEqual(a.rects.i3.slice(0,4),[2,2,44,44]);
 assert.deepEqual(a,await get('/atlas',{entries:entries.reverse()}));
}));
test('sprite packing is stable, padded and independent of layer order',()=>withBridge(async get=>{
 const entries=[];
 for(const key of ['b','a']){
  const png=encodePNG({width:2,height:2,pixels:Buffer.alloc(16,key==='b'?255:100)});
  const {hash}=await get('/assets',{png:png.toString('base64'),viewBox:[0,0,2,2],shapeWidth:2,shapeHeight:2});
  entries.push({key,hash});
 }
 const a=await get('/atlas',{entries,commit:true});assert.ok(a.hash);assert.equal(a.width,12);
 const b=await get('/atlas',{entries:entries.reverse(),commit:true});assert.deepEqual(a,b);assert.equal(a.rects.a[0],2);assert.equal(a.rects.b[0],8);
 assert.equal(await get('/atlas',{entries:[entries[0],entries[0]]}),400);
}));
const archive=files=>new Blob([zip(Object.entries(files),0)]);
test('archive inspector inventories boards and rejects unsafe paths or old formats',async()=>{
 const files={'manifest.json':{version:1,type:'penpot/export-files',files:[]},'files/f/pages/p/card.json':{id:'c',name:'Card',type:'frame',x:10,y:15,width:240,height:100,shapes:['t']},'files/f/pages/p/text.json':{id:'t',type:'text',x:20,y:21,width:100,height:20,content:{children:[{text:'Shop',fontFamily:'Inter'}]}}};
 const {d}=convert((await inspect(archive(files)))[0],engine);
 assert.equal(d.design.children[0].text.value,'Shop');assert.equal(d.design.children[0].x,10);assert.equal(d.source.rootId,'c');
 assert.deepEqual((await inspect(archive(files)))[0].fonts,['Inter']);await assert.rejects(inspect(archive({...files,'../escape':{}})),/Unsafe/);await assert.rejects(inspect(archive({'manifest.json':{version:0}})),/Unsupported/);
});
import {probe} from './oauth-probe.mjs';
test('mock public client cancels in-flight consent, expires and separates creators',async()=>{
 let time=0;
 const auth=probe('fixture',async args=>{assert.ok(args.code_verifier);assert(!args.client_secret);return {expires_in:30,allowedCreators:['user:1','group:2']}},()=>time);
 let state=auth.start().get('state');
 await assert.rejects(auth.finish({state:'wrong',code:'x'}));
 assert.equal(await auth.finish({state,error:'denied'}),false);
 state=auth.start().get('state');const task=auth.finish({state,code:'x'});auth.cancel();assert.equal(await task,false);
 state=auth.start().get('state');await auth.finish({state,code:'x'});assert(auth.permitted('group:2'));assert(!auth.permitted('user:2'));
 time=30000;assert(!auth.permitted('group:2'));assert(!auth.permitted('user:1'));
});
