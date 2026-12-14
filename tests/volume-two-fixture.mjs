import {readFileSync} from 'node:fs';
const live=JSON.parse(readFileSync(new URL('./volume-two-live.json',import.meta.url)));
import {createHash} from 'node:crypto';
import {encodePixels} from '../bridge/packing.mjs';
import {shape,prepare} from './regression-kit.mjs';
export const text=(id,props={})=>shape(id,{type:'text',characters:'100',fontFamily:'Arial',fontSize:14,align:'center',textBounds:{width:24,height:18},...props});
export const gradient={type:'linear',startX:0,startY:.5,endX:1,endY:.5,stops:[{color:'#00ffff',opacity:.8,offset:0},{color:'#ff8800',opacity:1,offset:1}]};
export const stroke={strokeColor:'#112233',strokeStyle:'solid',strokeAlignment:'inner',strokeWidth:1};
export const labels=prepare(text('score',{fills:[{fillColorGradient:gradient}]}));
export const outlined=prepare(shape('rare',{type:'rectangle',strokes:[{...stroke,strokeColorGradient:gradient}]}));
export const clip=prepare(shape('portrait',{clipContent:true,borderRadius:8,children:[shape('art')]}));
export function flex(dir,axis,mode){
 const layoutChild={horizontalSizing:'fix',verticalSizing:'fix',[axis+'Sizing']:mode};
 return prepare(shape('quest',{width:180,height:240,center:{x:90,y:120},flex:{dir,alignItems:'start',justifyContent:'start',wrap:'nowrap',columnGap:4,rowGap:4,topPadding:0,rightPadding:0,bottomPadding:0,leftPadding:0},children:[text('label',{layoutChild,width:140,height:22,center:{x:70,y:11}}),shape('reward',{center:{x:30,y:41}})]}));
}
export const tabRules=Object.fromEntries([1,2,3].map(i=>['f:b'+i,{tab:'page'+i,tabDefault:i===1?'first':''}]));
export const tabRoot=shape('tabs',{children:[1,2,3].flatMap(i=>[shape('b'+i),shape('page'+i,{name:'Page'})]).concat(shape('cart'))});
export const tabs=prepare(tabRoot,tabRules,{},{behaviors:true});
const tracks=(n,value)=>Array.from({length:n},()=>({type:'fixed',value}));
export const gridRoot=shape('offers',{width:320,height:130,center:{x:160,y:65},grid:{columns:tracks(3,100),rows:tracks(2,60),rowGap:10,columnGap:10},children:[[1,1,2],[1,3,1],[2,1,1],[2,2,1],[2,3,1]].map(([row,column,columnSpan],i)=>{
 const width=110*columnSpan-10;
 return shape('item'+i,{width,height:60,center:{x:(column-1)*110+width/2,y:(row-1)*70+30},layoutCell:{row,column,columnSpan,rowSpan:1,position:'manual'}});
})});
const pixels=Buffer.alloc(64*64*4,87),hash=createHash('sha256').update('[64,64]').update(pixels).digest('hex');
export const packed={format:'penpot-bridge-packed',version:1,document:{assets:[{contentHash:hash}],assetPayloads:{[hash]:encodePixels({pixels,width:64,height:64})}}};
const opacity=prepare(shape('swatch',{type:'rectangle',opacity:0,fills:[{fillColor:'#ffffff',fillOpacity:.8}],tokens:{opacity:'fade'}}));
opacity.options.runtimeThemes=true;opacity.tokens={sets:[],themes:[],palettes:{Default:{fade:{type:'opacity',value:0}},Dim:{fade:{type:'opacity',value:.5}}}};
export const cases={live,opacity,packed,labels,outlined,clip,tabs,grid:prepare(gridRoot),growth:flex('column','vertical','auto')};
