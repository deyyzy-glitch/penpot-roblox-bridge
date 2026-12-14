import test from 'node:test';
import assert from 'node:assert/strict';
import {bridge,prepare,shape,flat} from './regression-kit.mjs';
const label=(id,props={})=>shape(id,{type:'text',characters:'Credit',fontFamily:'Roboto',fontWeight:400,fontSize:14,textBounds:{width:38,height:16},...props});
const board=(children,props={})=>shape('panel',{children,width:300,height:180,center:{x:150,y:90},...props});

// Replay the real exporter -> local helper -> Studio receive contract.
// A fresh revision must replace prior values, including cleared and removed fields.
const base=()=>board([label('price'),shape('icon'),shape('body',{children:[shape('badge')]})]);
const path=m=>'/inbox/'+m.session+'/'+m.revision;
const changes=[
 ['rename while retaining identity',n=>n.name='Inventory',d=>d.design.name,'Inventory'],
 ['move child past a sibling',n=>n.children.reverse(),d=>d.design.children.map(c=>c.id),['body','icon','price']],
 ['delete nested child',n=>n.children[2].children=[],d=>flat(d.design).map(c=>c.id),['panel','price','icon','body']],
 ['reparent without replacing ID',n=>n.children[2].children.push(n.children.shift()),d=>d.design.children[1].children.map(c=>c.id),['badge','price']],
 ['insert before existing objects',n=>n.children.unshift(shape('new')),d=>d.design.children.map(c=>c.id),['new','price','icon','body']],
 ['clear a label',n=>n.children[0].characters='',d=>d.design.children[0].text.value,''],
 ['change an object class',n=>n.children[0]=shape('price',{type:'rectangle'}),d=>[d.design.children[0].type,!!d.design.children[0].text],['rectangle',false]],
 ['zero opacity',n=>n.children[1].opacity=0,d=>d.design.children[1].opacity,0],
 ['hide panel without discarding descendants',n=>n.children[2].hidden=true,d=>[d.design.children[2].visible,d.design.children[2].children[0].id],[false,'badge']],
 ['negative fractional movement',n=>n.children[1].center.x=12.25,d=>d.design.children[1].x,-17.75],
 ['child local rotation',n=>n.children[1].rotation=17,d=>d.design.children[1].rotation,17],
 ['text alignment',n=>n.children[0].align='right',d=>d.design.children[0].text.align,'right'],
 ['font family substitution',n=>n.children[0].fontFamily='Inter',d=>d.design.children[0].text.robloxFamily,'BuilderSans'],
 ['replace solid fill',n=>n.children[1].fills=[{fillColor:'#FF1133'}],d=>d.design.children[1].fills[0].fillColor,'#FF1133'],
 ['clear previous fill',n=>n.children[1].fills=[],d=>d.design.children[1].fills,[]],
 ['switch resize anchor',n=>n.children[2].constraintsVertical='bottom',d=>d.design.children[2].constraints.vertical,'bottom'],
 ['fresh root geometry',n=>n.width=412.5,d=>d.design.width,412.5],
 ['rename with non-Latin characters',n=>n.children[1].name='価格 🪙',d=>d.design.children[1].name,'価格 🪙'],
 ['keep identical sibling names distinct',n=>n.children[1].name='price',d=>d.design.children.filter(c=>c.name==='price').map(c=>c.id),['price','icon']],
 ['move a board between pages',()=>{},d=>d.source.pageId,'other',{},'other']
];
for(const [title,mutate,select,expected,rules={},page='p'] of changes){
 test('resend / '+title,bridge(async request=>{
  const root=base(),old=await request('/document',prepare(root));
  mutate(root);
  const updated=prepare(root,rules,{currentPage:{id:page}},{textMode:'live'});
  const next=await request('/document',updated);
  assert.ok(next.revision>old.revision);
  assert.equal((await request('/inbox')).items.length,1);
  assert.equal(await request(path(old)),410);
  const received=await request('/document');
  assert.deepEqual(select(received),expected);
  assert.deepEqual(await request(path(next)),received);
 }));
}
for(const [name,rules,read,expected] of [
 ['skip branch',{'f:body':{mode:'skip'}},d=>d.excludedIds,['body','badge']],
 ['make a button',{'f:icon':{button:true}},d=>!!d.design.children[1].button,true],
 ['add reference',{'f:icon':{ref:'  Buy  '}},d=>d.design.children[1].ref,'Buy'],
 ['force image subtree',{'f:body':{mode:'image'}},d=>d.design.children[2].children[0].visualSuppressed,true],
 ['keep layout only',{'f:body':{mode:'layout'}},d=>d.design.children[2].visualSuppressed,true],
 ['map template',{'f:body':{mode:'template',template:'Card'}},d=>d.design.children[2].template,'Card'],
 ['bind title',{'f:panel':{mode:'template',template:'Card'},'f:price':{slot:'Title'}},d=>d.design.fields[0].value,'Credit'],
 ['set explicit weight',{'f:price':{fontWeight:700}},d=>d.design.children[0].text.weight,700],
 ['force native',{'f:price':{mode:'native'}},d=>d.design.children[0].importMode,'native'],
 ['exclude a leaf only',{'f:badge':{mode:'skip'}},d=>d.design.children[2].children.length,0]
])test('reverting layer rules clears previous revision / '+name,bridge(async request=>{
 const root=base(),plain=prepare(root);
 await request('/document',prepare(root,rules));
 assert.deepEqual(read(await request('/document')),expected);
 await request('/document',prepare(root));
 assert.deepEqual(await request('/document'),JSON.parse(JSON.stringify(plain)));
}));
