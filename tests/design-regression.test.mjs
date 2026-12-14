import test from 'node:test';
import assert from 'node:assert/strict';
import {fixture,flat,prepare,shape} from './regression-kit.mjs';
function replay(n,x=0,y=0){
 x+=n.x;y+=n.y;
 const t=n.text;
 return {...n,center:{x:x+n.width/2,y:y+n.height/2},children:n.children.map(c=>replay(c,x,y)),
  ...(t?{characters:t.value,fontFamily:t.family,fontSize:t.size,fontWeight:t.weight,align:t.align,verticalAlign:t.verticalAlign,
   letterSpacing:t.letterSpacing,lineHeight:t.lineHeight,textBounds:{width:t.measuredWidth,height:t.measuredHeight}}:{})};
}
for(const name of ['progress','verify-actions','setup-help','store-flow'])
 test('current exporter preserves captured native text and geometry in '+name,()=>{
  const root=fixture(name).design;
  const nodes=flat(prepare(replay(root),{},{},{textMode:'live'}).design);
  for(const n of flat(root).filter(v=>v.text)){
   const current=nodes.find(v=>v.id===n.id);assert.ok(current,n.id);assert.equal(current.assetKey,undefined);
   for(const k of ['x','y','width','height'])assert.ok(Math.abs(current[k]-n[k])<.001,n.name+' '+k);
   for(const k of ['value','size','weight','robloxFamily'])assert.equal(current.text[k],n.text[k],n.name+' '+k);
  }
 });
test('new real captures exclude original identities, media payloads and private metadata',()=>{
 for(const name of ['store-source','store-flow','progress','verify-actions','setup-help']){
  const d=fixture(name);
  assert.doesNotMatch(JSON.stringify(d),/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}|rbxassetid:\/\/[1-9]|Bearer |api[-_]?key|base64|"pixels"|contentHash|assetPayloads/i);
  const a=Array.isArray(d)?d:flat(d.design);assert.equal(new Set(a.map(n=>n.id)).size,a.length);
 }
});
const root=()=>replay(fixture('store-flow').design);
const card={'f:shop-3':{mode:'template',template:'UpgradeCard'},'f:shop-4':{slot:'Title'},'f:shop-5':{slot:'Price'}};
test('real shop cards keep their own field values under a shared template',()=>{
 const d=prepare(root(),{...card,'f:shop-6':card['f:shop-3'],'f:shop-7':{slot:'Title'},'f:shop-8':{slot:'Price'}});
 const cards=flat(d.design).filter(n=>n.template);
 assert.deepEqual(cards.map(n=>Array.from(n.fields,f=>f.value)),[['Molder','$240'],['Conveyor','$12,441']]);
});
test('skipping the Price slot leaves the title binding intact',()=>{
 const n=flat(prepare(root(),{...card,'f:shop-5':{slot:'Price',mode:'skip'}}).design)[3];assert.deepEqual(Array.from(n.fields,f=>f.name),['Title']);
});
test('template icon cannot swallow an interactive subtree',()=>{
 assert.throws(()=>prepare(root(),{'f:shop-1':card['f:shop-3'],'f:shop-3':{slot:'Icon'}}),/leaf/);
});
test('template title cannot point at a board',()=>{
 assert.throws(()=>prepare(root(),{'f:shop-1':card['f:shop-3'],'f:shop-3':{slot:'Title'}}),/plain text/);
});
test('same gameplay reference on two copies is rejected',()=>{
 assert.throws(()=>prepare(root(),{'f:shop-3':{ref:'Card'},'f:shop-6':{ref:'Card'}}),/Duplicate gameplay/);
});
test('skipping a real card excludes both nested labels but keeps its sibling',()=>{
 const d=prepare(root(),{'f:shop-3':{mode:'skip'}});
 assert.deepEqual([...d.excludedIds],['shop-3','shop-4','shop-5']);assert.ok(flat(d.design).some(v=>v.id==='shop-6'));
});
const nav={'f:shop-1':{start:true},'f:shop-9':{route:true}};
const click={trigger:'click',action:{type:'navigate-to',destination:{id:'shop-11'}}};
function linked(links){const r=root();flat(r)[9].interactions=links;return r}
test('navigation requires one starting screen',()=>assert.throws(()=>prepare(linked([click]),{'f:shop-9':{route:true}}),/starting screen/));
test('two starting screens are rejected even without links',()=>assert.throws(()=>prepare(root(),{...nav,'f:shop-11':{start:true}}),/single starting/));
test('ambiguous click actions stay static with a warning',()=>{
 const d=prepare(linked([click,click]),nav);assert.equal(flat(d.design)[9].route,undefined);assert.ok(d.warnings.some(w=>w.includes('one click')));
});
test('hover-only interactions never become click actions',()=>{
 assert.equal(flat(prepare(linked([{...click,trigger:'hover'}]),nav).design)[9].route,undefined);
});
test('skipping a linked destination blocks preparation',()=>assert.throws(()=>prepare(linked([click]),{...nav,'f:shop-11':{mode:'skip'}}),/destination/));
test('removed shared alias target keeps the last visible fill',()=>{
 const catalog={sets:[{id:'one',active:true,tokens:[{id:'token',name:'accent',type:'color',value:'{gone}'}]}]};
 const d=prepare(shape('n',{tokens:{fill:'accent'}}),{},{library:{local:{id:'local'},tokensSource:{id:'shared',tokens:catalog}}});
 assert.equal(d.design.fills[0].fillColor,'#abcdef');assert.equal(d.design.tokens.fill,undefined);assert.ok(d.warnings.some(v=>v.includes('shared token')));
});
test('alias cycle cannot displace a valid unrelated palette entry',()=>{
 const tokens=['a','b','stable'].map((name,i)=>({name,id:name,type:'color',value:['{b}','{a}','#112233'][i]}));
 const d=prepare(shape('n'),{},{library:{local:{tokens:{sets:[{id:'s',active:true,tokens}]}}}});
 const p=d.tokens.palettes.Default;assert.equal(p.a,null);assert.equal(p.b,null);assert.equal(p.stable.value,'#112233');
});
test('denied library read still permits a native design transfer',()=>{
 const d=prepare(shape('n'),{},{library:{get tokensSource(){throw Error('Permission library:read is not granted')}}});
 assert.equal(d.tokens,undefined);assert.equal(d.design.fills[0].fillColor,'#abcdef');assert.match(d.warnings.join(' '),/permission/);
});
test('overriding text weight detaches only the conflicting weight binding',()=>{
 const d=prepare(shape('t',{type:'text',characters:'Title',fontFamily:'Inter',fontSize:14,textBounds:{width:40,height:18},tokens:{fontWeight:'bold',fill:'ink'}}),{'f:t':{fontWeight:600}});
 assert.equal(d.design.tokens.fontWeight,undefined);assert.equal(d.design.tokens.fill,'ink');assert.equal(d.design.text.weightOverride,600);
});
test('exactly 5000 native layers retain the first and last IDs without images',()=>{
 const d=prepare(shape('root',{children:Array.from({length:4999},(_,i)=>shape('item'+i))}));
 assert.equal(d.design.children.length,4999);assert.equal(d.design.children[0].id,'item0');assert.equal(d.design.children.at(-1).id,'item4998');assert.equal(d.assets.length,0);
});
test('the 5001st layer stops a partial export',()=>{
 assert.throws(()=>prepare(shape('root',{children:Array.from({length:5000},(_,i)=>shape('item'+i))})),/5000/);
});
test('64 levels are allowed and the next level is refused',()=>{
 let n=shape('leaf');for(let i=0;i<64;i++)n=shape('n'+i,{children:[n]});
 assert.equal(flat(prepare(n).design).at(-1).id,'leaf');assert.throws(()=>prepare(shape('tooDeep',{children:[n]})),/64 levels/);
});
