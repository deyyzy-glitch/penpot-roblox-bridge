import test from 'node:test';
import assert from 'node:assert/strict';
import {prepare,shape,engine} from './regression-kit.mjs';
const label=(id,props={})=>shape(id,{type:'text',characters:'Credit',fontFamily:'Roboto',fontWeight:400,fontSize:14,textBounds:{width:38,height:16},...props});
const board=(children,props={})=>shape('panel',{children,width:300,height:180,center:{x:150,y:90},...props});

for(const [name,bounds] of [['missing',undefined],['not measured',null],['partial',{width:4}],['negative',{width:1,height:-1}],['non-finite',{width:Infinity,height:3}]]){
 test('unavailable text measurements / '+name,()=>{
  const text=prepare(label('t',{textBounds:bounds}),{},{},{textMode:'live'}).design.text;
  assert.equal(text.value,'Credit');
  assert.ok(!('measuredWidth' in text)&&!('measuredHeight' in text));
 });
}
for(const [family,output,mode,baked] of [
 ['Source_Sans-Pro','SourceSans','exact',false],['ROBOTO mono','RobotoMono','exact',false],
 ['Inter Display','BuilderSans','exact',true],['Open Sans','SourceSans','live',false],
 ['Unknown Typeface','Arial','live',false],['JetBrains Mono','RobotoMono','live',false]
])test('typography policy / '+family,()=>{
 const d=prepare(label('t',{fontFamily:family}),{},{},{textMode:mode});
 assert.equal(engine.fontMatch(family).family,output);
 assert.equal(!!d.design.assetKey,baked);
 if(!baked)assert.equal(d.design.text.robloxFamily,output);
});
test('zero-sized empty measurement stays paired',()=>{
 const t=prepare(label('t',{characters:'',textBounds:{width:0,height:0}})).design.text;
 assert.deepEqual([t.measuredWidth,t.measuredHeight,t.value],[0,0,'']);
});
test('live text keeps hard breaks and Unicode when overriding weight',()=>{
 const t=prepare(label('t',{characters:'価格\n🎨 99',fontWeight:300}),{'f:t':{fontWeight:900}},{},{textMode:'live'}).design.text;
 assert.deepEqual([t.value,t.weight,t.sourceWeight],['価格\n🎨 99',900,300]);
});
test('weight override rejects fractional hundreds',()=>assert.throws(()=>prepare(label('t'),{'f:t':{fontWeight:550}}),/weight/));
test('text override cannot leak to a containing frame',()=>assert.throws(()=>prepare(board([label('t')]),{'f:panel':{fontWeight:400}}),/text layer/));

const template={mode:'template',template:'Offer'};
const offer=(children,rules={})=>prepare(board(children),{'f:panel':template,...rules});
const title={'f:t':{slot:'Title'}};
test('field traversal finds nested title and price in paint order',()=>{
 const n=offer([shape('wrap',{children:[label('t'),label('p',{characters:'$0'})]})],{...title,'f:p':{slot:'Price'}}).design;
 assert.deepEqual(Array.from(n.fields,f=>[f.name,f.value]),[['Title','Credit'],['Price','$0']]);assert.equal(n.children.length,0);
});
test('empty title is an explicit clear',()=>assert.equal(offer([label('t',{characters:''})],title).design.fields[0].value,''));
test('Icon field resolves through its own asset key',()=>{
 const d=offer([shape('coin',{type:'path'})],{'f:coin':{slot:'Icon'}});
 assert.equal(d.assets.length,1);assert.equal(d.assets[0].field,true);assert.equal(d.design.fields[0].key,d.assets[0].key);
});
test('skipped container suppresses nested template fields',()=>assert.equal(offer([shape('box',{children:[label('t')]})],{...title,'f:box':{mode:'skip'}}).design.fields,undefined));
test('duplicate cross-branch title rejected',()=>assert.throws(()=>offer([label('t'),shape('box',{children:[label('u')]})],{...title,'f:u':{slot:'Title'}}),/duplicate/));
test('unrecognized field rejected',()=>assert.throws(()=>offer([label('t')],{'f:t':{slot:'Discount'}}),/invalid field/));
test('template ID can reach exactly 64 characters',()=>assert.equal(offer([],{'f:panel':{...template,template:'_'+ 'B'.repeat(63)}}).design.template.length,64));
for(const [name,key] of [['too long','B'.repeat(65)],['empty after trim','  '],['path','Shop/Card'],['numeric prefix','2Card']])
 test('template rejects '+name,()=>assert.throws(()=>offer([],{'f:panel':{...template,template:key}}),/template key/));
const component=(id,libraryId='lib')=>shape(id,{isComponentHead:()=>true,component:()=>({libraryId,id:'C'})});
const shared={'f:component:lib:C':{...template,ref:'Shared',button:true}};
test('component rules are scoped to a library',()=>{
 const [a,b]=prepare(board([component('a'),component('b','other')]),shared).design.children;
 assert.equal(a.template,'Offer');assert.equal(b.template,undefined);
});
test('per-instance native choice overrides shared mapping',()=>assert.equal(prepare(component('a'),{...shared,'f:a':{mode:'native'}}).design.template,undefined));
test('template instance reference stays local',()=>{
 const d=prepare(board([component('a'),component('b')]),shared);
 assert.ok(d.design.children.every(n=>n.template==='Offer'&&!n.ref&&!n.button));
});
test('unavailable library leaves instance geometry usable',()=>{
 const n=prepare({...component('a'),component(){throw Error('offline')}},shared).design;
 assert.equal(n.template,undefined);assert.equal(n.width,60);
});
