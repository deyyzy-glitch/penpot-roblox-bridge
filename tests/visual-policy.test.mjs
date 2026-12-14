import test from 'node:test';
import assert from 'node:assert/strict';
import {engine,prepare,shape} from './regression-kit.mjs';
const geometry=(type,startX,startY,endX,endY,width)=>engine.gradientGeometry({type,startX,startY,endX,endY,width},180,90);
const close=(actual,expected)=>assert.ok(Math.abs(actual-expected)<1e-6,actual+' != '+expected);
for(const [name,coords,angle,scale,shift] of [
 ['reversed horizontal',[1,.5,0,.5],180,1,[0,0]],
 ['offset vertical',[.25,.25,.25,.75],90,.5,[-.25,0]],
 ['outside both edges',[-.5,0,1.5,0],0,2,[0,-.5]],
 ['negative vertical',[.8,.7,.8,.2],-90,.5,[.3,-.05]]
])test('gradient export / '+name,()=>{
 const g=geometry('linear',...coords);
 close(g.rotation,angle);close(g.scale,scale);shift.forEach((v,i)=>close(g.offset[i],v));
});
test('radial width compensates for landscape aspect',()=>{
 const g=geometry('radial',.5,.5,1,.5,2);
 assert.equal(g.type,'Radial');close(g.scale,4/3);
});
test('representable ellipse retains an off-center focus',()=>{
 const g=geometry('radial',.25,.25,.75,.25,1);
 assert.equal(g.type,'Elliptical');assert.deepEqual([...g.offset],[-.25,-.25]);
});
test('nonrepresentable ellipse declines native conversion',()=>assert.equal(geometry('radial',.5,.5,1,.5,3),null));
test('near-zero gradient never produces extreme native scale',()=>assert.equal(geometry('linear',0,0,.00001,0),null));
const surface=(props={},options={},rules={})=>prepare(shape('card',{children:[shape('child')],...props}),rules,{},options);
test('clipped translucent parent can keep live child content',()=>{
 const d=surface({opacity:.4,clipContent:true});assert.ok(d.design.nativeGroup);assert.ok(!d.design.children[0].visualSuppressed);
});
test('native group opt-out keeps a single flattened surface',()=>{
 const d=surface({opacity:.4,clipContent:true},{nativeGroups:false});
 assert.ok(d.design.rasterSubtree);assert.equal(d.assets.length,1);assert.ok(d.design.children[0].visualSuppressed);
});
test('opaque nested child of a mask is suppressed exactly once',()=>{
 const d=surface({type:'group',isMask:()=>true});assert.equal(d.assets.length,1);assert.ok(d.design.children[0].visualSuppressed);
});
test('flex containers avoid a competing smoothed list child',()=>{
 const d=surface({borderRadius:8,flex:{dir:'row'}},{smoothing:.6});
 assert.ok(d.design.layout.native);assert.ok(!d.design.smooth);assert.equal(d.assets.length,0);
});
test('smoothed art retains an editable child and its own unique key',()=>{
 const d=surface({borderRadius:9},{smoothing:.5});
 assert.equal(d.design.smooth.key,d.assets[0].key);assert.notEqual(d.design.smooth.key,'f:card');
 assert.ok(!d.design.children[0].visualSuppressed);
});
test('forced raster wins over smooth corner generation',()=>{
 const d=surface({borderRadius:7},{smoothing:1},{'f:card':{mode:'image'}});
 assert.equal(d.assets.length,1);assert.ok(!d.design.smooth);assert.ok(d.design.rasterSubtree);
});
test('layout-only corner controls do not generate image dependencies',()=>{
 const d=surface({borderRadius:8},{smoothing:1},{'f:card':{mode:'layout'}});
 assert.equal(d.assets.length,0);assert.ok(!d.design.children[0].visualSuppressed);
});
