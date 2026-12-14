import test from 'node:test';
import assert from 'node:assert/strict';
import {prepare,shape} from './regression-kit.mjs';
const label=(id,props={})=>shape(id,{type:'text',characters:'Credit',fontFamily:'Roboto',fontWeight:400,fontSize:14,textBounds:{width:38,height:16},...props});
const board=(children,props={})=>shape('panel',{children,width:300,height:180,center:{x:150,y:90},...props});

for(const [x,y,extra] of [
 ['right','bottom',{hidden:true}],['center','scale',{rotation:30}],
 ['leftright','topbottom',{clipContent:true}],['scale','center',{opacity:0}],
 ['left','bottom',{layoutChild:{absolute:true}}],['right','topbottom',{type:'ellipse'}],
 ['center','center',{type:'rectangle',borderRadius:7}],['scale','scale',{type:'group'}],
 ['leftright','center',{layoutChild:{horizontalSizing:'fill'}}],['scale','bottom',{name:'Buy [button]'}]
])test('nested resize metadata / '+x+' + '+y,()=>{
 const child=shape('nested',{...extra,center:{x:106.25,y:75.5},constraintsHorizontal:x,constraintsVertical:y});
 const parent=shape('wrap',{center:{x:90,y:70},width:120,height:80,children:[child]});
 const root=board([parent]);
 const read=()=>prepare(root).design.children[0].children[0];
 for(const shift of [0,400]){
  for(const node of [root,parent,child])node.center.x+=shift;
  const n=read();
  assert.equal(n.constraints.horizontal,x);assert.equal(n.constraints.vertical,y);
  assert.deepEqual([n.x,n.y,n.width,n.height],[46.25,30.5,60,30]);
 }
});
const flex=(f,layoutChild={},text=false,second=[])=>prepare(board([
 (text?label:shape)('first',{layoutChild}),...second
],{flex:{dir:'row',columnGap:9,rowGap:4,topPadding:1,rightPadding:2,bottomPadding:3,leftPadding:4,...f}}));
for(const [title,container,child,expected] of [
 ['main axis fill',{justifyContent:'space-evenly'},{horizontalSizing:'fill'},true],
 ['column fill',{dir:'column',alignItems:'center'},{verticalSizing:'fill'},true],
 ['cross axis fill',{dir:'column'},{horizontalSizing:'fill'},false],
 ['automatic width',{},{horizontalSizing:'auto'},false],
 ['absolute sibling',{alignItems:'end'},{absolute:true},false],
 ['alignment override',{},{alignSelf:'end'},false],
 ['negative margin',{},{rightMargin:-1},false],
 ['zero minimum still constrains sizing',{},{minHeight:0},false],
 ['wrapping equal gaps',{wrap:'wrap',rowGap:9},{},true],
 ['wrapping unequal gaps',{wrap:'wrap'},{},false],
 ['wrapped child fills row',{wrap:'wrap',rowGap:9},{horizontalSizing:'fill'},false],
 ['wrapped content distribution',{wrap:'wrap',rowGap:9,alignContent:'center'},{},false]
])test('layout eligibility / '+title,()=>{
 const doc=flex(container,child),layout=doc.design.layout;
 assert.equal(layout.native,expected);
 assert.equal(layout.gap,container.dir==='column'?4:9);
 assert.deepEqual([...layout.padding],[1,2,3,4]);
 assert.equal(doc.warnings.some(w=>w.includes('Complex flex')),!expected);
});
for(const [title,dir,siblings,grow] of [
 ['fixed width text','column',[],true],
 ['fill sibling prevents growth','column',[shape('s',{layoutChild:{verticalSizing:'fill'}})],false],
 ['row text stays measured','row',[],false]
])test('growing columns / '+title,()=>{
 const layout=flex({dir},{horizontalSizing:'fix',verticalSizing:'auto'},true,siblings).design.layout;
 assert.equal(layout.native,false);assert.equal(!!layout.growable,grow);
});
