/* Corner geometry adapted from Supercorner/figma-squircle. See THIRD-PARTY-NOTICES.md. */
globalThis.P2RCorners=(()=>{
 function path(w,h,radii,smoothing){
  const r=radii.map(v=>Math.max(0,Math.min(v,Math.min(w,h)/2))),s=Math.max(0,Math.min(smoothing,.999999));
  const params=r.map(radius=>{
   if(!radius)return {r:0,p:0};
   const smooth=Math.min(s,Math.min(w,h)/2/radius-1),p=(1+smooth)*radius;
   const arc=Math.sin(Math.PI/4*(1-smooth))*radius*Math.SQRT2;
   const c=radius*Math.tan(Math.PI/8*smooth)*Math.cos(Math.PI/4*smooth),d=c*Math.tan(Math.PI/4*smooth);
   const b=(p-arc-c-d)/3;return {r:radius,p,a:2*b,b,c,d,arc};
  });
  const corner=(v,i)=>{if(!v.r)return '';const {a,b,c,d,arc,r}=v,ab=a+b,abc=ab+c,cb=c+b,cba=cb+a;
   return [
    `c ${a} 0 ${ab} 0 ${abc} ${d} a ${r} ${r} 0 0 1 ${arc} ${arc} c ${d} ${c} ${d} ${cb} ${d} ${cba}`,
    `c 0 ${a} 0 ${ab} ${-d} ${abc} a ${r} ${r} 0 0 1 ${-arc} ${arc} c ${-c} ${d} ${-cb} ${d} ${-cba} ${d}`,
    `c ${-a} 0 ${-ab} 0 ${-abc} ${-d} a ${r} ${r} 0 0 1 ${-arc} ${-arc} c ${-d} ${-c} ${-d} ${-cb} ${-d} ${-cba}`,
    `c 0 ${-a} 0 ${-ab} ${d} ${-abc} a ${r} ${r} 0 0 1 ${arc} ${-arc} c ${c} ${-d} ${cb} ${-d} ${cba} ${-d}`][i];};
  const [tl,tr,br,bl]=params;
  return `M ${tl.p} 0 L ${w-tr.p} 0 ${corner(tr,0)} L ${w} ${h-br.p} ${corner(br,1)} L ${bl.p} ${h} ${corner(bl,2)} L 0 ${tl.p} ${corner(tl,3)} Z`;
 }
 function surface(spec){
  const {radii,smoothing,fill,stroke}=spec;
  if(!Array.isArray(radii)||radii.length!==4||!radii.every(v=>Number.isFinite(v)&&v>=0&&v<=120)||!Number.isFinite(smoothing)||smoothing<0||smoothing>1)throw Error('Invalid smooth corner geometry');
  const paint=p=>{if(!p||!/^#[0-9a-f]{6}$/i.test(p.color)||!Number.isFinite(p.opacity)||p.opacity<0||p.opacity>1)throw Error('Invalid corner paint');return p};paint(fill);if(stroke){paint(stroke);if(!Number.isFinite(stroke.width)||stroke.width<0||stroke.width>120)throw Error('Invalid corner stroke');}
  const ext=radii.map(v=>Math.ceil(Math.max(v*(1+smoothing),stroke?.width||0))+1),[tl,tr,br,bl]=ext;
  const w=Math.max(tl,bl)+Math.max(tr,br)+2,h=Math.max(tl,tr)+Math.max(bl,br)+2;
  let svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${w*2}" height="${h*2}" viewBox="0 0 ${w} ${h}">`;
  const outer=path(w,h,radii,smoothing);
  svg+=`<path d="${outer}" fill="${fill.color}" fill-opacity="${fill.opacity}"/>`;
  if(stroke){const t=stroke.width;if(!Number.isFinite(t)||t<0||t>Math.min(w,h)/2)throw Error('Invalid corner stroke');
   const inner=path(w-2*t,h-2*t,radii.map(v=>Math.max(0,v-t)),smoothing);
   svg+=`<defs><mask id="ring"><path d="${outer}" fill="white"/><path d="${inner}" transform="translate(${t} ${t})" fill="black"/></mask></defs><path d="${outer}" fill="${stroke.color}" fill-opacity="${stroke.opacity}" mask="url(#ring)"/>`;
  }
  return {svg:svg+'</svg>',width:w,height:h,slice:[Math.max(tl,bl)*2,Math.max(tl,tr)*2,(w-Math.max(tr,br))*2,(h-Math.max(bl,br))*2]};
 }
 return {path,surface};
})();

/* Preserve source token definitions and bindings; resolve aliases without executing expressions. */
globalThis.P2RTokens=(()=>{
 const plain=v=>v==null?null:JSON.parse(JSON.stringify(v));
 function exportCatalog(catalog,warnings=[]){
  const sets=(catalog.sets||[]).map(s=>({id:s.id,name:s.name,active:!!s.active,tokens:(s.tokens||[]).map(t=>({id:t.id,name:t.name,type:t.type,value:plain(t.value),resolved:plain(t.resolvedValue??t.resolvedValueString)}))}));
  if(sets.length>64||sets.reduce((n,s)=>n+s.tokens.length,0)>2000)throw Error('Token catalog exceeds 64 sets or 2000 tokens.');
  const themes=(catalog.themes||[]).map(t=>({id:t.id,name:t.name,group:t.group||'',active:!!t.active,sets:(t.activeSets||[]).map(s=>s.id)}));
  if(themes.length>32)throw Error('Token catalog exceeds 32 themes.');
  const palette=(active,captured=false)=>{
   const raw=new Map();for(const s of sets)if(active.has(s.id))for(const t of s.tokens)raw.set(t.name,t);
   const cache=Object.create(null),visiting=new Set();
   const resolve=name=>{if(Object.hasOwn(cache,name))return cache[name];const t=raw.get(name);if(!t||visiting.has(name))return undefined;visiting.add(name);let value=t.value;
    const alias=typeof value==='string'&&value.trim().match(/^\{([^{}]+)\}$/);if(alias)value=resolve(alias[1])?.value;
    visiting.delete(name);const type=t.type;
    if(typeof value==='string'&&/^(?:dimension|sizing|spacing|borderRadius|borderWidth|fontSizes|fontWeights|opacity|rotation|number)$/.test(type)){const m=value.trim().match(/^(-?(?:\d+\.?\d*|\.\d+))(?:px)?$/);value=m?Number(m[1]):undefined;}
    if(type==='color'&&typeof value==='string'&&!/^#[\da-f]{6}$/i.test(value))value=undefined;
    if(type==='fontFamilies'&&typeof value!=='string')value=undefined;
    if(typeof value!=='number'&&typeof value!=='string')value=undefined;
    if(typeof value==='number'&&(!Number.isFinite(value)||Math.abs(value)>100000))value=undefined;
    if(captured&&type==='spacing'&&value===undefined&&Number.isFinite(t.resolved)&&Math.abs(t.resolved)<=100000)value=t.resolved;
    return cache[name]=value===undefined?null:{type,value};
   };
   for(const name of raw.keys())resolve(name);return cache;
  };
  const active=new Set(sets.filter(s=>s.active).map(s=>s.id)),palettes=Object.create(null);palettes.Default=palette(active,true);
  for(const theme of themes){const selected=new Set(active);const sameGroup=themes.filter(t=>t.group===theme.group);for(const t of sameGroup)for(const id of t.sets)selected.delete(id);for(const t of themes)if(t.active&&t.group!==theme.group)for(const id of t.sets)selected.add(id);for(const id of theme.sets)selected.add(id);palettes[theme.id]=palette(selected);}
  const unresolved=Object.entries(palettes.Default).filter(([,v])=>!v).map(([k])=>k);if(unresolved.length)warnings.push('Theme export: unresolved aliases/expressions/types retained as definitions and skipped at runtime: '+unresolved.join(', '));
  const bindingNames=Object.create(null);for(const set of sets)for(const token of set.tokens)if(typeof token.id==='string')bindingNames[token.id]=token.name;
  return {sets,themes,palettes,bindingNames};
 }
 return {exportCatalog};
})();

/* Shared between the companion plugin and the connected Penpot test harness. */
globalThis.P2R = (() => {
  const version = 4;
  function edgePaint(input){
    const strokes=JSON.parse(JSON.stringify(input||[])).filter(v=>v.strokeStyle!=='none');
    for(const v of strokes){
      if(v.strokeImage)return {strokes,reason:'image-painted border'};
      const edges=['Top','Right','Bottom','Left'].map(k=>v['strokeWidth'+k]);
      if(v.strokeWidthType==='multiple'||edges.some(w=>w!=null)&&v.strokeWidthType!=='simple'){
        if(!edges.every(w=>Number.isFinite(w)&&w===edges[0])||!v.strokeColor||v.strokeColorGradient||!['inner','center','outer'].includes(v.strokeAlignment))return {strokes,reason:'uneven or unresolved edge widths'};
        v.strokeWidth=edges[0];
      }
    }
    const visible=strokes.filter(v=>v.strokeWidth!==0);
    return {strokes:visible,reason:visible.length>1||visible.some(v=>v.strokeColorGradient||(v.strokeStyle&&v.strokeStyle!=='solid'))?'complex strokes':null};
  }
  // Penpot can serialize a multiple-width stroke as stroke-width:0.
  // Draw one compound ring so translucent corners never get painted twice.
  function edgeSVG(shape,fills,strokes,radii){
    const {width:w,height:h}=shape,s=strokes[0],f=fills[0];
    const valid=c=>/^#[0-9a-f]{6}$/i.test(c);
    if(!['board','rectangle'].includes(shape.type)||strokes.length!==1||s.strokeAlignment!=='inner'||s.strokeStyle&&s.strokeStyle!=='solid'||s.strokeImage||s.strokeColorGradient||!valid(s.strokeColor)||fills.length>1||f&&(!valid(f.fillColor)||f.fillColorGradient||f.fillImage))return;
    const [t,r,b,l]=['Top','Right','Bottom','Left'].map(k=>s['strokeWidth'+k]);
    if(![t,r,b,l,w,h,...radii].every(k=>Number.isFinite(k)&&k>=0)||l+r>w||t+b>h)return;
    const path=(x,y,w,h,rx,ry)=>{
      const [a,b,c,d]=rx,[e,f,g,i]=ry;
      return `M${x+a} ${y}H${x+w-b}A${b} ${f} 0 0 1 ${x+w} ${y+f}V${y+h-g}A${c} ${g} 0 0 1 ${x+w-c} ${y+h}H${x+d}A${d} ${i} 0 0 1 ${x} ${y+h-i}V${y+e}A${a} ${e} 0 0 1 ${x+a} ${y}Z`;
    };
    const rad=radii.map(n=>Math.min(n,w/2,h/2)),outer=path(0,0,w,h,rad,rad);
    const shrink=(sides,size)=>rad.map((n,i)=>Math.min(size/2,Math.max(0,n-sides[i])));
    const inner=path(l,t,w-l-r,h-t-b,shrink([l,r,r,l],w-l-r),shrink([t,t,b,b],h-t-b));
    const fill=f?`<path d="${outer}" fill="${f.fillColor}" fill-opacity="${Number(f.fillOpacity??1)}"/>`:'';
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}">${fill}<path fill-rule="evenodd" d="${outer}${inner}" fill="${s.strokeColor}" fill-opacity="${Number(s.strokeOpacity??1)}"/></svg>`;
  }
  function cornerRisk(n){
    if(!n.clip||n.nativeGroup||n.rasterSubtree||n.visualSuppressed||!n.radii.some(r=>r>0))return false;
    const visit=(c,x,y)=>{
      if(!c.visible||c.visualSuppressed)return false;
      x+=c.x;y+=c.y;
      if(c.rotation||c.shadows?.length||c.assetKey&&(!c.rasterBounds||c.rasterBounds.x<0))return true;
      if(n.radii.some((r,i)=>r>0&&(i===1||i===2?x+c.width>n.width-r&&x<n.width:x<r&&x+c.width>0)&&(i>=2?y+c.height>n.height-r&&y<n.height:y<r&&y+c.height>0)))return true;
      return !c.clip&&c.children.some(k=>visit(k,x,y));
    };
    return n.children.some(c=>visit(c,0,0));
  }
  function occupancy(s,n){
    const g=s.grid,cols=g.columns,rows=g.rows;
    if(!cols?.length||!rows?.length||rows.length*cols.length>5000)return;
    for(const tracks of [cols,rows])if(!tracks.every(t=>t.type==='fixed'&&t.value>0&&t.value===tracks[0].value))return;
    const used=new Set(),cells=[];
    const byId=new Map(n.children.map(c=>[c.id,c]));
    for(const child of s.children){
      const c=byId.get(child.id),l=child.layoutChild||{},cell=child.layoutCell;
      if(!c||!cell||cell.position!=='manual'||c.rotation||l.absolute||['topMargin','leftMargin','rightMargin','bottomMargin'].some(k=>l[k])||[l.horizontalSizing,l.verticalSizing].some(v=>v&&v!=='fix'))return;
      const {column:x,row:y,columnSpan:w=1,rowSpan:h=1}=cell;
      if(![x,y,w,h].every(v=>Number.isInteger(v)&&v>0)||x+w-1>cols.length||y+h-1>rows.length)return;
      for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){
        const key=j*cols.length+i;if(used.has(key))return;used.add(key);
      }
      const dx=cols[0].value+(g.columnGap||0),dy=rows[0].value+(g.rowGap||0);
      if([c.x-(g.leftPadding||0)-(x-1)*dx,c.y-(g.topPadding||0)-(y-1)*dy,c.width-w*dx+(g.columnGap||0),c.height-h*dy+(g.rowGap||0)].some(v=>!Number.isFinite(v)||Math.abs(v)>.1))return;
      cells.push({id:c.id,x,y,w,h});
    }
    return cells;
  }
  function hiddenCosts(document){
    const groups=[],map=new Map();
    function visit(n,owner){
      if(!owner&&!n.visible){owner={id:n.id,name:n.name,count:0,optional:0,interactive:false};groups.push(owner)}
      if(owner){map.set(n.id,owner);if(n.button||n.ref||n.template||n.behavior?.panel)owner.interactive=true}
      n.children.forEach(c=>visit(c,owner));
    }
    visit(document.design);
    for(const a of document.assets){const owner=map.get(a.shapeId);if(owner){owner.count++;if(a.fallback)owner.optional++}}
    return groups.filter(g=>g.count);
  }
  // Text-mode policy and underscore tag grammar adapted from figrbx; see THIRD-PARTY-NOTICES.md.
  function parseName(raw, enabled) {
    if(!enabled)return {name:raw,button:/\[button\]/i.test(raw)};
    const tags=[];
    let name=raw.replace(/\[(button|scroll|panel|closed|open|close)(?::([A-Za-z0-9_.-]{1,64}))?\]/gi,(_,kind,target)=>{tags.push({kind:kind.toLowerCase(),target});return ' '});
    name=name.replace(/_(button|scroll|panel|closed|close)(?![a-z0-9])|_(open):([A-Za-z0-9_.-]{1,64})/gi,(_,simple,targeted,target)=>{tags.push({kind:(simple||targeted).toLowerCase(),target});return ' '}).replace(/\s+/g,' ').trim()||'Layer';
    if(/\[(?:button|scroll|panel|closed|open|close)(?::|\])/i.test(name))throw Error(raw+': malformed tag. Use a target without spaces, for example [open:Shop].');
    if(tags.some(t=>t.target&&['button','scroll','closed'].includes(t.kind)))throw Error(raw+': this tag does not accept a target.');
    if(tags.filter(t=>t.kind==='panel').length>1)throw Error(raw+': use only one panel tag.');
    const actions=tags.filter(t=>t.kind==='open'||t.kind==='close');
    if(actions.length>1)throw Error(raw+': use only one open or close action.');
    const panel=tags.find(t=>t.kind==='panel');
    const action=actions[0];if(action?.kind==='open'&&!action.target)throw Error(raw+': open needs a panel name, for example [open:Shop].');
    if(panel&&action)throw Error(raw+': put panel actions on a separate button.');
    const scroll=tags.some(t=>t.kind==='scroll');if(scroll&&(action||tags.some(t=>t.kind==='button')))throw Error(raw+': a scrolling container cannot also be a button.');
    return {name,button:!!action||tags.some(t=>t.kind==='button'),scroll,panel:panel?(panel.target||name):'',closed:tags.some(t=>t.kind==='closed'),action:action?.kind||'',target:action?.target||''};
  }
  function fontMatch(family) {
    const key=String(family||'').toLowerCase().replace(/[\s_-]+/g,'');
    const native={arial:'Arial',sourcesanspro:'SourceSans',roboto:'Roboto',robotocondensed:'RobotoCondensed',robotomono:'RobotoMono',ubuntu:'Ubuntu',buildersans:'BuilderSans',gotham:'Gotham',fredokaone:'FredokaOne',nunito:'Nunito'};
    if(native[key])return {family:native[key],known:true,exact:true};
    const substitutions={inter:'BuilderSans',interdisplay:'BuilderSans',montserrat:'Gotham',poppins:'Gotham',nunitosans:'Nunito',opensans:'SourceSans',sourcesans3:'SourceSans',helvetica:'Arial',helveticaneue:'Arial',consolas:'RobotoMono',jetbrainsmono:'RobotoMono',fredoka:'FredokaOne'};
    return {family:substitutions[key]||'Arial',known:!!substitutions[key],exact:false};
  }
  function shouldBakeText(mode,match){if(mode==='live')return false;if(mode==='exact')return !match.exact;return !match.known;}
  // Penpot gradients use object-bounding-box coordinates, not pixel vectors.
  // Return only geometry representable by the released UIGradient properties.
  function gradientGeometry(g,w,h){
    if(!g||![w,h,g.startX,g.startY,g.endX,g.endY].every(Number.isFinite)||w<=0||h<=0)return null;
    const dx=g.endX-g.startX,dy=g.endY-g.startY,r=Math.hypot(dx,dy);
    if(r<1e-8)return null;
    let type,scale,rotation=0,offset;
    if(g.type==='linear'){
      const qx=dx/w,qy=dy/h,q=Math.hypot(qx,qy),cx=qx/q,cy=qy/q;
      type='Linear';rotation=Math.atan2(cy,cx)*180/Math.PI;
      // Roblox's unscaled segment intersects the rectangle's edges through its
      // center; its length is not the bounding box's projection onto the normal.
      scale=(r*r/q)/Math.min(Math.abs(cx)>1e-10?w/Math.abs(cx):Infinity,Math.abs(cy)>1e-10?h/Math.abs(cy):Infinity);
      offset=[(g.startX+g.endX)/2-.5,(g.startY+g.endY)/2-.5];
    }else if(g.type==='radial'){
      const width=g.width===undefined?1:g.width;if(!Number.isFinite(width)||width<.000001||width>10000)return null;
      // Ellipse covariance after Penpot's normalized rotation and aspect stretch.
      const ux=dx*w,uy=dy*h,vx=-dy*width*w,vy=dx*width*h;
      const a=ux*ux+vx*vx,b=ux*uy+vx*vy,c=uy*uy+vy*vy;
      const gap=Math.hypot(a-c,2*b),major=Math.sqrt((a+c+gap)/2),minor=Math.sqrt(Math.max(0,(a+c-gap)/2));
      if(minor<1e-8)return null;
      offset=[g.startX-.5,g.startY-.5];
      if(Math.abs(major-minor)<=major*1e-6){type='Radial';scale=major/((w+h)/4);}
      else if(Math.abs(major/minor-Math.max(w,h)/Math.min(w,h))<=1e-6){
        type='Elliptical';scale=major/(Math.max(w,h)/2);
        rotation=Math.atan2(2*b,a-c)*90/Math.PI-(w<h?90:0);
      }else return null;
    }else return null;
    if(!Number.isFinite(scale)||scale<.001||scale>10000||offset.some(v=>!Number.isFinite(v)||Math.abs(v)>10000))return null;
    return {type,scale,rotation,offset};
  }
  function nativeGradient(g,w,h){
    if(!gradientGeometry(g,w,h)||!Array.isArray(g.stops)||g.stops.length<2)return false;
    const stops=g.stops;let last=-1;
    for(const s of stops){if(!Number.isFinite(s.offset)||s.offset<=last||s.offset<0||s.offset>1||!/^#[0-9a-f]{6}$/i.test(s.color)||!Number.isFinite(s.opacity??1)||(s.opacity??1)<0||(s.opacity??1)>1)return false;last=s.offset;}
    return stops.length+(stops[0].offset>0?1:0)+(stops.at(-1).offset<1?1:0)<=20;
  }
  function textRuns(shape){
    if(typeof shape.getRange!=='function'||!shape.characters)return null;
    const out=[];let reads=0;
    const visit=(start,end)=>{
      if(++reads>8192)throw Error('Text exceeds 8192 style-range reads. Split it into smaller text layers.');
      const r=shape.getRange(start,end),keys=['fontFamily','fontSize','fontWeight','fontStyle','textDecoration','textTransform','direction','align','lineHeight','letterSpacing'];
      const mixed=keys.some(k=>r[k]==='mixed')||r.fills==='mixed';
      if(mixed&&end-start>1){let mid=Math.floor((start+end)/2);if(/[\uDC00-\uDFFF]/.test(shape.characters[mid]))mid++;if(mid<end){visit(start,mid);visit(mid,end);return;}}
      if(mixed)throw Error('Unresolved mixed text range.');
      const fills=r.fills||shape.fills,fill=Array.isArray(fills)&&fills.length===1?fills[0]:null;
      if(!fill?.fillColor||fill.fillImage||fill.fillColorGradient||Number(r.letterSpacing||0)!==0||r.direction==='rtl')throw Error('Unsupported text-range paint, spacing or direction.');
      const family=r.fontFamily||shape.fontFamily,match=fontMatch(family);
      const run={value:shape.characters.slice(start,end),family,robloxFamily:match.family,fontSubstituted:!match.exact,size:Number(r.fontSize||shape.fontSize),weight:Math.max(100,Math.min(900,Math.round(Number(r.fontWeight||shape.fontWeight||400)/100)*100)),italic:(r.fontStyle||shape.fontStyle)==='italic',color:fill.fillColor,alpha:fill.fillOpacity??1,decoration:r.textDecoration||'none',transform:r.textTransform||'none',lineHeight:r.lineHeight||shape.lineHeight,align:r.align||shape.align};
      if(!Number.isFinite(run.size)||run.size<1||run.size>1000||!Number.isFinite(run.weight)||!['none','underline','line-through'].includes(run.decoration)||!['none','uppercase','lowercase','capitalize'].includes(run.transform))throw Error('Unsupported range typography.');
      const style=JSON.stringify({...run,value:''}),last=out[out.length-1];if(last?.style===style)last.run.value+=run.value;else out.push({style,run});
    };
    visit(0,shape.characters.length);if(out.length>2048)throw Error('Text exceeds 2048 runs.');
    const runs=out.map(v=>v.run);if(new Set(runs.map(v=>v.align)).size>1||new Set(runs.map(v=>v.lineHeight)).size>1)throw Error('Mixed paragraph alignment or line height.');
    return runs;
  }
  function identity(s,file){
    try{
      const c=s.isComponentHead?.()&&s.component?.();
      if(c?.libraryId&&c.id)return {componentKey:file+':component:'+c.libraryId+':'+c.id,hasStates:!!c.variants?.properties?.includes('State')};
    }catch{}
    return {};
  }
  function states(s){
    const c=s.component(),props=c.variantProps,colors={};
    const geometry=(v,root=false)=>JSON.stringify([v.type,v.width,v.height,v.rotation,v.opacity,v.hidden,v.borderRadius,v.strokes,v.shadows,v.blur,root?null:[v.x-v.parent.x,v.y-v.parent.y,v.fills,v.characters],(v.children||[]).map(x=>geometry(x))]);
    for(const v of c.variants.variantComponents()){
      if(!Object.keys(props).every(k=>k==='State'||props[k]===v.variantProps[k]))continue;
      const key=v.variantProps.State;
      if(!['Default','Hover','Pressed'].includes(key))continue;
      const main=v.mainInstance(),fill=main.fills?.[0];
      if(colors[key]||geometry(main,true)!==geometry(c.mainInstance(),true)||s.width!==main.width||s.height!==main.height||main.fills.length!==1||!fill.fillColor||fill.fillColorGradient||fill.fillImage||(fill.fillOpacity??1)!==1)return;
      colors[key]=fill.fillColor;
    }
    if(colors.Default&&colors.Hover&&colors.Pressed&&s.fills?.[0]?.fillColor===colors.Default)return colors;
  }
  // A selection ID survives an edit. Recheck the exported inputs after async
  // host work, especially the layers completed before a later retry.
  function paintSnapshot(s){
    return JSON.stringify([s.id,s.name,s.type,s.x,s.y,s.width,s.height,s.rotation,s.hidden,s.opacity,s.blendMode,s.fills,s.strokes,s.shadows,s.blur,s.backgroundBlur,s.clipContent,
      s.borderRadiusTopLeft,s.borderRadiusTopRight,s.borderRadiusBottomLeft,s.borderRadiusBottomRight,s.characters,s.fontFamily,s.fontSize,s.fontWeight,s.flipX,s.flipY,
      s.type==='path'?s.content:null,s.children?.map(c=>c.id)]);
  }
  function exportSelection(api, selection = [...api.selection], options = {}) {
    const rules=options.layerRules||{};if(!rules||typeof rules!=='object'||Array.isArray(rules))throw Error('Invalid layer rules.');
    const masks=new Set(),edges=new Map(),skipRoots=[],omissions=new Map(),unsafe=new Set();
    const excludedIds=[],references=new Set();let custom=false,upgradedGradients=false;
    const textMode=options.textMode||'auto';if(!['auto','live','exact'].includes(textMode))throw Error('Invalid text mode.');
    const behaviors=options.behaviors===true,preferNativeGroups=options.nativeGroups!==false;
    if(options.runtimeThemes&&options.tokens===false)throw Error('Enable token bindings to generate a theme module.');
    const smoothing=options.smoothing==null?0:Number(options.smoothing);if(!Number.isFinite(smoothing)||smoothing<0||smoothing>1)throw Error('Invalid corner smoothing.');
    if (selection.length !== 1) throw Error('Select exactly one layer, group, or board.');
    const root = selection[0];
    if (!['board','group','rectangle','text','ellipse','path','boolean','svg-raw','image'].includes(root.type)) throw Error('Select a supported design layer, group, or board.');
    const warnings = [], assets = [], shapes = new Map();
    const markupCache=new Map(),markupFor=typeof api.generateMarkup==='function'?shape=>{if(!markupCache.has(shape.id))markupCache.set(shape.id,api.generateMarkup([shape],{type:'svg'}));return markupCache.get(shape.id)}:null;
    const warn = (s, text) => warnings.push(`${s.name} (${s.id}): ${text}`);
    const copy = o => JSON.parse(JSON.stringify(o));
    const num = (v, fallback = 0) => v != null && Number.isFinite(Number(v)) ? Number(v) : fallback;
    let count = 0;
    function visit(s, parent, depth, suppressed=false) {
      if (++count > 5000 || depth > 64) throw Error('Selection exceeds 5000 shapes or 64 levels.');
      shapes.set(s.id, s);
      const own=rules[api.currentFile.id+':'+s.id],shared=rules[identity(s,api.currentFile.id).componentKey];
      const rule=own||(!suppressed&&shared?{mode:shared.mode,template:shared.template}:{}),mode=rule.mode||'auto';
      if(!['auto','native','image','layout','skip','template'].includes(mode))throw Error(s.name+': invalid layer import mode.');
      if(rule.button!=null&&typeof rule.button!=='boolean')throw Error(s.name+': button control choice must be a boolean.');
      const fontWeight=rule.fontWeight;
      if(fontWeight!=null&&(s.type!=='text'||!Number.isInteger(fontWeight)||fontWeight<100||fontWeight>900||fontWeight%100!==0))throw Error(s.name+': font weight override requires a text layer and a weight from 100 to 900 in steps of 100.');
      const ref=String(rule.ref||'').trim(),template=String(rule.template||'').trim();
      if(ref&&!/^[A-Za-z_][A-Za-z0-9_]{0,63}$/.test(ref))throw Error(s.name+': gameplay reference must be an identifier of 1–64 characters.');
      if(ref&&references.has(ref))throw Error('Duplicate gameplay reference: '+ref);
      if(mode==='template'&&!/^[A-Za-z_][A-Za-z0-9_]{0,63}$/.test(template))throw Error(s.name+': choose a template key of 1–64 identifier characters.');
      if(mode!=='auto'||ref||fontWeight!=null||rule.button===true)custom=true;
      let masked=false;
      if(s.type==='group'){
        try{const flag=typeof s.isMask==='function'?s.isMask():s.isMask;masked=flag===true;
          if(flag==null)warn(s,'Mask status unavailable. Check this group in Penpot.');
        }catch{warn(s,'Mask status unavailable. Review this group or use Image.')}
      }
      if(masked||(s.blendMode&&s.blendMode!=='normal'))unsafe.add(s.id);
      if(mode==='skip'){
        skipRoots.push(s.id);
        if(!parent)throw Error('The root selection cannot be skipped. Select its parent to skip this layer.');
        const omit=(n,level)=>{if(excludedIds.length>=5000||level>64)throw Error('Selection exceeds 5000 shapes or 64 levels.');excludedIds.push(n.id);for(const c of n.children||[])omit(c,level+1)};omit(s,depth);return null;
      }
      if(ref)references.add(ref);
      const parsed=parseName(s.name,behaviors);
      if(rule.button===true&&!parsed.button){
        if(!['auto','native'].includes(mode)||suppressed||parsed.scroll||parsed.panel)warn(s,'Saved button control choice is inactive for this conversion mode or explicit behavior.');
        else parsed.button=true;
      }
      const rot = num(parent?.rotation) * Math.PI / 180;
      const dx = s.center.x - (parent?.center.x || 0), dy = s.center.y - (parent?.center.y || 0);
      const x = parent ? dx * Math.cos(rot) + dy * Math.sin(rot) + parent.width / 2 - s.width / 2 : 0;
      const y = parent ? -dx * Math.sin(rot) + dy * Math.cos(rot) + parent.height / 2 - s.height / 2 : 0;
      let fills = Array.isArray(s.fills) ? copy(s.fills.map(f => ({
        fillColor:f.fillColor, fillOpacity:f.fillOpacity, fillColorGradient:f.fillColorGradient,
        imageId:f.fillImage?.id
      }))) : [];
      const vector = ['path','boolean','svg-raw','image'].includes(s.type) || (s.type === 'ellipse' && Math.abs(s.width-s.height) > 0.1);
      const image = fills.some(f => f.imageId);
      const radii = [s.borderRadiusTopLeft,s.borderRadiusTopRight,s.borderRadiusBottomRight,s.borderRadiusBottomLeft].map(v=>num(v,num(s.borderRadius)));
      const shadows=copy((s.shadows||[]).filter(v=>!v.hidden));
      const nativeShadows=shadows.length>0&&s.type!=='text'&&fills.some(f=>(f.fillColor||f.fillColorGradient)&&num(f.fillOpacity,1)>0)&&shadows.every(v=>v.color?.color&&!v.color.gradient&&!v.color.image&&['drop-shadow','inner-shadow'].includes(v.style||'drop-shadow'));
      const reasons=[];
      if(markupFor&&!vector&&!image&&s.type!=='text'&&!s.children?.length&&fills.length===0){
        const markup=markupFor(s),paint=markup.match(/<g\b[^>]*\bclass="fills"[^>]*>([\s\S]*?)<\/g>/)?.[1]||'';
        if(/\bfill\s*=\s*["']\s*(?!none\b|transparent\b)[^"']+["']|\bfill\s*:\s*(?!none\b|transparent\b)[^;"']+/i.test(paint))reasons.push('SVG paint not exposed by Penpot');
      }
      if(fills.length>1)reasons.push('multiple fills');
      if(shadows.length)reasons.push('shadows');
      const blurred=[s.blur,s.backgroundBlur].some(b=>b&&!b.hidden&&Number(b.value??b)!==0);
      if(blurred)reasons.push('blur');
      if(masked){masks.add(s.id);reasons.push('group mask')}
      if(s.blendMode&&s.blendMode!=='normal')reasons.push('blend mode');
      if(s.flipX||s.flipY)reasons.push('mirroring');
      if(new Set(radii).size>1)reasons.push('individual corner radii');
      const {strokes,reason:edgeReason}=edgePaint(s.strokes);
      if(edgeReason)reasons.push(edgeReason);
      for(const f of fills){const g=f.fillColorGradient;if(g&&(!nativeGradient(g,s.width,s.height)||s.type==='text'||parsed.scroll))reasons.push('gradient geometry')}
      let match,runs;
      if(s.type==='text'){
        try{runs=textRuns(s)}catch(e){warn(s,'RichText fallback: '+e.message)}
        match=fontMatch(s.fontFamily);
        if(runs?.length)match=fontMatch(runs[0].family);
        const typography=[];
        if(!runs&&(s.fills==='mixed'||[s.fontFamily,s.fontSize,s.fontWeight,s.align,s.fontStyle].includes('mixed')))typography.push('mixed text styling');
        if(num(s.letterSpacing)||(!runs&&s.textDecoration&&s.textDecoration!=='none')||s.direction==='rtl')typography.push('text typography');
        if(mode!=='native'&&(runs?runs.some(r=>shouldBakeText(textMode,fontMatch(r.family))):shouldBakeText(textMode,match)))typography.push('font fidelity');
        if(!runs&&(s.characters.includes('\n')||s.textBounds?.height>num(s.fontSize,16)*1.8))typography.push('multiline typography');
        if(runs&&(s.characters.includes('\n')||runs.length>1))warn(s,'Editable RichText: review wrapping and font metrics in Studio.');
        if(textMode==='live'){if(typography.length||!match.exact)warn(s,'Editable text: typography/font may differ from Penpot.');}
        else reasons.push(...typography);
        if(!match.exact&&(mode==='native'||!shouldBakeText(textMode,match)))warn(s,'Editable font substitution: '+s.fontFamily+' → '+match.family+'.');
      }
      if(mode==='native'&&(vector||image||reasons.length))throw Error(s.name+': Native mode cannot preserve '+(vector?'vector geometry':image?'image fill':reasons.join(', '))+'. Use Auto or Image instead.');
      const ownLayout=mode==='layout'||mode==='template';
      const nativeGroup=!ownLayout&&mode!=='image'&&preferNativeGroups&&!suppressed&&!!s.children?.length&&num(s.opacity,1)<1&&s.clipContent===true&&reasons.length===0&&!vector&&!image&&!parsed.button&&!parsed.scroll;
      const edge=edgeReason&&mode==='auto'&&reasons.length===1&&num(s.opacity,1)===1&&!shadows.length&&!blurred&&!s.flipX&&!s.flipY&&edgeSVG(s,fills,strokes,radii);
      if(edge&&!suppressed)edges.set(s.id,edge);
      else if(edgeReason==='uneven or unresolved edge widths'&&!suppressed)warn(s,'Check the exported border. Penpot may flatten unequal widths for this paint or effect.');
      const subtree=!ownLayout&&!!s.children?.length&&(masked||mode==='image'||(num(s.opacity,1)<1&&!nativeGroup)||(s.clipContent&&(!edge&&reasons.length||new Set(radii).size>1))||(s.blendMode&&s.blendMode!=='normal')||(shadows.length>0&&!nativeShadows));
      if(subtree)reasons.push('composited subtree');
      const raster=!ownLayout&&!suppressed&&(mode==='image'||vector||image||reasons.length>0);
      const nativeVisual=mode!=='image'&&!ownLayout&&!suppressed&&raster&&!subtree&&!vector&&!image&&['board','group','rectangle'].includes(s.type)&&reasons.every(v=>v==='individual corner radii'||v==='shadows')&&(!shadows.length||(nativeShadows&&num(s.opacity,1)===1))&&!parsed.scroll;
      const solid=fills.length===1&&fills[0].fillColor&&!fills[0].fillColorGradient;

      const f=s.flex;
      const flexOK=allowGrow=>f&&['row','column'].includes(f.dir) &&
        ['start','center','end'].includes(f.alignItems || 'start') && ['start','center','end','space-between','space-around','space-evenly'].includes(f.justifyContent || 'start') &&
        (f.wrap!=='wrap'||((f.justifyContent||'start')==='start'&&(f.alignContent||'start')==='start'&&num(f.rowGap)===num(f.columnGap)))&&
        (s.children || []).every(c=>!c.layoutChild?.absolute &&
          (c.layoutChild?.verticalSizing!=='auto'||allowGrow&&c.type==='text'&&c.layoutChild.horizontalSizing==='fix')&&c.layoutChild?.horizontalSizing!=='auto' && !['auto','fill'].includes(f.dir==='row'?c.layoutChild?.verticalSizing:c.layoutChild?.horizontalSizing) &&
          !(f.wrap==='wrap'&&['fill'].includes(f.dir==='row'?c.layoutChild?.horizontalSizing:c.layoutChild?.verticalSizing))&&
          [null,undefined,'auto'].includes(c.layoutChild?.alignSelf)&&
          !['maxWidth','maxHeight','minWidth','minHeight'].some(k=>c.layoutChild?.[k]!=null)&&
          !['topMargin','rightMargin','bottomMargin','leftMargin'].some(k=>num(c.layoutChild?.[k])!==0));
      const supported=flexOK(false);
      const canSmooth=!edgeReason&&!supported&&!ownLayout&&mode!=='image'&&smoothing>0&&!suppressed&&!vector&&!image&&s.type!=='text'&&s.type!=='ellipse'&&solid&&radii.some(v=>v>0)&&radii.every(v=>v<=120)&&!shadows.length&&!blurred&&(!s.blendMode||s.blendMode==='normal')&&!s.flipX&&!s.flipY&&!(s.clipContent&&s.children?.length)&&!parsed.scroll&&num(s.opacity,1)===1&&strokes.length<=1&&strokes.every(v=>v.strokeAlignment==='inner'&&(!v.strokeStyle||v.strokeStyle==='solid')&&!v.strokeColorGradient&&num(v.strokeWidth,1)<=Math.min(120,s.width/2,s.height/2));
      let smooth;
      if(canSmooth){const normalized=radii.map(v=>Math.min(v,Math.min(s.width,s.height)/2));const spec={radii:normalized,smoothing,fill:{color:fills[0].fillColor,opacity:num(fills[0].fillOpacity,1)},...(strokes.length?{stroke:{color:strokes[0].strokeColor||'#000000',opacity:num(strokes[0].strokeOpacity,1),width:num(strokes[0].strokeWidth,1)}}:{})};
       const geometry=P2RCorners.surface(spec);smooth={key:`${api.currentFile.id}:${s.id}:smooth`,slice:geometry.slice};assets.push({key:smooth.key,shapeId:s.id,name:s.name+' smooth corners',kind:'smooth',spec});}
      else if(smoothing>0&&radii.some(v=>v>0)&&!suppressed)warn(s,supported?'Using ordinary rounded corners so the background stays out of the flex layout.':'Smooth corners skipped: use a solid surface, no shadows/blur, no clipped children, opacity 100%, radii ≤120px and at most one inner stroke.');
      if(parsed.scroll&&(raster||subtree))throw Error(s.name+': scrolling needs a native container. Remove its composited effects or opacity before exporting.');
      if((parsed.scroll||parsed.panel)&&s.type==='text')throw Error(s.name+': scroll/panel tags belong on a container.');
      if (raster) {
        const key = `${api.currentFile.id}:${s.id}`;
        if(!smooth)assets.push({key, shapeId:s.id, name:s.name, reason:[vector?'vector':image?'image-fill':null,...reasons].filter(Boolean).join(', '), ...(rule.staticIcon?{staticIcon:true}:{}),format:'png', scale:2,skipChildren:!subtree,fallback:!!nativeVisual});
        if(reasons.length&&!smooth)warn(s,`${nativeVisual?'Compatibility image fallback':'Automatic image surface'}: ${reasons.join(', ')}. Native source objects are retained${subtree?'; descendant visuals are included in this effect surface':''}.`);
      }
      const n = {
        id:s.id, name:behaviors?parsed.name:s.name, type:s.type, x, y, width:s.width, height:s.height,
        rotation:parent ? num(s.rotation)-num(parent.rotation) : options.keepAngle&&!s.clipContent&&!s.flex&&!s.grid?num(s.rotation):0,
        opacity:ownLayout?1:num(s.opacity,1), visible:!s.hidden,
        clip:!!s.clipContent, radius:radii[0],radii,shadows:nativeShadows?shadows:[],nativeVisual:!!nativeVisual&&!smooth,smooth, fills,
        strokes,
        constraints:{horizontal:s.constraintsHorizontal || 'left',vertical:s.constraintsVertical || 'top'},
        assetKey:raster&&!smooth ? `${api.currentFile.id}:${s.id}` : undefined,
        rasterSurface:raster&&!vector&&!image,rasterSubtree:subtree,
        visualSuppressed:suppressed||ownLayout,rasterOpacityBaked:raster,
        ...(mode!=='auto'?{importMode:mode}:{}),...(ref?{ref}:{}),...(mode==='template'?{template}:{}),
        button:parsed.button,nativeGroup,
        ...(behaviors?{behavior:{panel:parsed.panel||'',action:parsed.action||'',target:parsed.target||''},scroll:!!parsed.scroll,initiallyClosed:!!parsed.closed}:{}),
        children:[]
      };
      if(!suppressed&&!ownLayout&&(!raster||nativeVisual)&&fills[0]?.fillColorGradient){n.upgradedGradient=true;upgradedGradients=true;}
      if(raster&&mode==='auto'&&!subtree&&!image&&!vector&&!suppressed&&reasons.length===1&&(
       reasons[0]==='gradient geometry'&&s.type==='text'&&match?.exact&&!runs&&!num(s.letterSpacing)&&!s.textDecoration?.match(/underline|strike/)&&textMode!=='exact'||
       reasons[0]==='complex strokes'&&s.type==='rectangle'&&strokes.length===1&&strokes[0].strokeColorGradient&&strokes[0].strokeWidthType!=='multiple'&&(!strokes[0].strokeStyle||strokes[0].strokeStyle==='solid')&&!fills[0]?.fillColorGradient))n.livePaint=true;
      if(!parent&&options.keepAngle&&s.rotation&&!n.rotation)warn(s,'Keep angle needs a standalone selection without clipping or layout.');
      if (s.type === 'text') {
        n.text={value:s.characters,size:runs?.[0]?.size||num(s.fontSize,16),family:runs?.[0]?.family||s.fontFamily,robloxFamily:match.family,fontSubstituted:runs?runs.some(r=>r.fontSubstituted):!match.exact,weight:runs?.[0]?.weight||num(s.fontWeight,400),
          italic:s.fontStyle === 'italic',align:s.align,verticalAlign:s.verticalAlign,
          lineHeight:num(s.lineHeight,1.2),letterSpacing:num(s.letterSpacing),transform:s.textTransform,
          ...(Number.isFinite(s.textBounds?.width)&&Number.isFinite(s.textBounds?.height)&&s.textBounds.width>=0&&s.textBounds.height>=0?
            {measuredWidth:s.textBounds.width,measuredHeight:s.textBounds.height}:{}),...(runs&&(runs.length>1||runs[0].decoration!=='none')?{runs}:{} )};
        if(fontWeight!=null){
          if(!raster&&!suppressed&&!ownLayout){
            n.text.sourceWeight=n.text.weight;n.text.weight=fontWeight;n.text.weightOverride=fontWeight;
            if(n.text.runs)n.text.runs=n.text.runs.map(r=>({...r,sourceWeight:r.weight,weight:fontWeight}));
            warn(s,'Explicit native font weight: '+n.text.sourceWeight+' → '+fontWeight+'. Penpot text is unchanged.');
          }else warn(s,'Font weight override is inactive: this layer does not render as native text. Image conversions keep the original Penpot appearance.');
        }
      }
      if(options.tokens!==false&&s.tokens){n.tokens={};for(const [key,value]of Object.entries(s.tokens))if(typeof value==='string'&&value)n.tokens[key]=value;}
      if(n.text?.weightOverride!=null&&n.tokens?.fontWeight){delete n.tokens.fontWeight;warn(s,'Font-weight token binding skipped because this layer has an explicit native weight override.');}
      if (f) {
        n.layout={dir:f.dir,wrap:f.wrap,gap:f.dir.startsWith('row')?f.columnGap:f.rowGap,
          align:f.alignItems,justify:f.justifyContent,
          padding:[f.topPadding,f.rightPadding,f.bottomPadding,f.leftPadding]};
        n.layout.native= !!(supported&&(!raster||nativeVisual));
        if(!supported&&f.dir==='column'&&f.wrap!=='wrap'&&!raster&&!smooth&&flexOK(true)&&s.children.every(c=>c.layoutChild?.verticalSizing!=='fill'))n.layout.growable=true;
        if (!supported) warn(s, 'Complex flex is baked to measured desktop positions; resize constraints remain available.');
      }
      if (s.grid) {
        const g=s.grid;
        const unsupported=(s.children||[]).some(c=>{
          const cell=c.layoutCell||{},l=c.layoutChild||{};
          return (cell.rowSpan||1)!==1||(cell.columnSpan||1)!==1||l.absolute===true||
            ['auto','fill'].includes(l.horizontalSizing)||['auto','fill'].includes(l.verticalSizing)||
            ![null,undefined,'auto','start'].includes(l.alignSelf)||
            ['topMargin','rightMargin','bottomMargin','leftMargin'].some(k=>num(l[k])!==0)||
            ['maxWidth','maxHeight','minWidth','minHeight'].some(k=>l[k]!=null);
        });
        n.grid={dir:g.dir||'row',padding:[num(g.topPadding),num(g.rightPadding),num(g.bottomPadding),num(g.leftPadding)],
          columnGap:num(g.columnGap),rowGap:num(g.rowGap),columns:g.columns?.length||0,rows:g.rows?.length||0,unsupportedCells:unsupported};
        warn(s,'Grid uses measured positions by default. Enable Use native uniform grids in Studio Options to convert compatible cells.');
      }
      if(s.layoutChild)n.layoutChild={horizontalSizing:s.layoutChild.horizontalSizing,verticalSizing:s.layoutChild.verticalSizing};
      if(mode==='template'){
        const fields=[],seen=new Set();
        const read=(child,level)=>{
          if(level>64||++count>5000)throw Error('Template is too large.');
          const choice=rules[api.currentFile.id+':'+child.id];
          if(choice?.mode==='skip')return;
          if(choice?.slot){
            const name=choice.slot;
            if(seen.has(name)||!['Title','Price','Icon'].includes(name))throw Error(s.name+': duplicate or invalid field '+name);
            seen.add(name);
            if(name==='Icon'){
              if(child.children?.length)throw Error('Use a leaf image or vector path for an Icon field.');
              shapes.set(child.id,child);
              const key=api.currentFile.id+':'+child.id;
              assets.push({key,shapeId:child.id,name:child.name,format:'png',scale:2,skipChildren:false,field:true});
              fields.push({name,key});
            }else{
              if(child.type!=='text'||typeof child.characters!=='string')throw Error(name+' needs plain text');
              fields.push({name,value:child.characters});
            }
          }else for(const sub of child.children||[])read(sub,level+1);
        };
        for(const child of s.children||[])read(child,depth+1);
        if(fields.length)n.fields=fields;
      }
      if(rule.states&&!raster&&!suppressed&&!ownLayout&&solid&&!n.tokens?.fill&&!parsed.scroll){
        try{n.states=states(s)}catch{}
        if(n.states)n.button=true;else warn(s,'State variants need matching geometry and only a solid background change. Keeping static appearance.');
      }else if(rule.states)warn(s,'State colors conflict with this layer. Keeping static appearance.');
      if(rule.route&&!parsed.action&&!parsed.scroll&&!suppressed&&!ownLayout){
        const links=(s.interactions||[]).filter(i=>i.trigger==='click'&&['navigate-to','previous-screen'].includes(i.action?.type));
        if(links.length===1){const a=links[0].action;n.route=a.type==='previous-screen'?'@back':a.destination?.id;if(n.route)n.button=true}
        if(!n.route)warn(s,'Choose one click navigation or previous-screen interaction.');
      }
      if(rule.start&&s.type==='board')n.start=true;
      const firstSkip=skipRoots.length;
      n.children=mode==='template'?[]:(s.children || []).map(c=>visit(c,s,depth+1,suppressed||subtree)).filter(Boolean);
      if(masked){
        const risk=c=>c.button||c.text||c.ref||c.children.some(risk);
        warn(s,'Masked group. '+(n.children.some(risk)?'Check nested labels and click areas outside the mask. ':'')+(subtree?'Artwork rendered together.':'Use Image to keep the mask.'));
      }
      if(cornerRisk(n))warn(s,'Rounded clipping risk: child artwork may reach a corner. Review in Studio.');
      if(n.grid&&n.grid.unsupportedCells){
        const cells=occupancy(s,n);
        if(cells)n.grid.spans=cells;
        else warn(s,'Grid placement not verified. Keeping measured positions.');
      }
      if(raster&&subtree&&skipRoots.length>firstSkip){
        const dependent=node=>unsafe.has(node.id)||(node.children||[]).some(dependent);
        if(dependent(s))throw Error(s.name+': Skip inside a masked or blended image cannot be isolated safely. Separate the layers or remove Skip.');
        omissions.set(s.id,skipRoots.slice(firstSkip));
      }
      return n;
    }
    const document={format:'penpot-roblox',version,source:{fileId:api.currentFile.id,pageId:api.currentPage.id,rootId:root.id},
      design:visit(root,null,0),warnings,assets,assetMap:{},fontMap:{},options:{textMode,behaviors,nativeGroups:preferNativeGroups,smoothing,runtimeThemes:options.runtimeThemes===true,autoTint:options.autoTint!==false},capabilities:['text-modes','native-groups','behavior-tags','native-effects','flex-layouts','quality-report','smooth-corners','rich-text','tokens','image-controls']};
    if(custom){document.version=5;document.excludedIds=excludedIds;document.capabilities.push('layer-modes','gameplay-references','templates');}
    const screens=new Set(document.design.children.filter(n=>n.type==='board').map(n=>n.id));
    const routes=n=>{if(n.route&&!document.design.children.some(b=>b.start))throw Error("Choose a starting screen in Layers.");if(n.route&&n.route!=='@back'&&!screens.has(n.route))throw Error(n.name+': destination must be a board under the selected root.');n.children.forEach(routes)};
    routes(document.design);
    const starts=document.design.children.filter(n=>n.start);
    if(starts.length>1)throw Error('Choose a single starting screen.');
    if(upgradedGradients){document.version=6;document.capabilities.push('upgraded-gradients');}
    if(behaviors){
      const tabs=[],targets=new Set();
      const visitTabs=(n,ancestor)=>{
        const rule=rules[api.currentFile.id+':'+n.id];
        if(rule?.tab){
          const page=document.design.children.find(v=>v.id===rule.tab);
          if(!page||page.type!=='board'||targets.has(page.id)||page===n||page.initiallyClosed||page.behavior?.panel||n.route||n.behavior?.action||n.scroll||n.type==='text'||n.visualSuppressed||n.nativeGroup||starts.length)throw Error(n.name+': choose a unique top-level tab page without other behaviors.');
          targets.add(page.id);n.button=true;
          tabs.push({button:n.id,page:page.id,first:rule.tabDefault==='first',ancestor});
        }
        n.children.forEach(c=>visitTabs(c,ancestor||c.id));
      };visitTabs(document.design);
      if(tabs.length){
        if(tabs.length<2||tabs.filter(t=>t.first).length!==1||tabs.some(t=>targets.has(t.ancestor)))throw Error('Use two or more tabs outside their pages and exactly one default.');
        document.version=7;document.tabs=tabs.map(({ancestor,...t})=>t);document.capabilities.push('tab-group');
      }
    }
    if(options.tokens!==false){
      try{const source=api.library?.tokensSource||api.library?.local,catalog=source?.tokens;
        const shared=source&&source!==api.library.local&&(!source.id||source.id!==api.library.local?.id);
        if(catalog&&(!shared||source.id))document.tokens=P2RTokens.exportCatalog(catalog,warnings);
        if(shared){
          const data=document.tokens, ids=new Map(), active=new Map();
          if(data)data.libraryId=source.id;
          for(const set of data?.sets||[])for(const t of set.tokens){
            ids.set(t.id,ids.has(t.id)?null:t);
            if(set.active)active.set(t.name,active.has(t.name)?null:t);
          }
          // Penpot exposes names on shapes. Only promote an exact, resolved binding
          // from this source when its visible value agrees with the active token.
          function verified(t,seen=new Set()){
            if(!t?.id||ids.get(t.id)!==t||active.get(t.name)!==t||seen.has(t)||!data.palettes.Default[t.name])return false;
            seen.add(t);
            const alias=typeof t.value==='string'&&t.value.trim().match(/^\{([^{}]+)\}$/);
            return !alias||verified(active.get(alias[1]),seen);
          }
          function matches(n,k,t){
            const v=data.palettes.Default[t.name],visible=k==='fill'?n.fills?.[0]?.fillColor:k==='strokeColor'?n.strokes?.[0]?.strokeColor:undefined;
            if(visible)return v.type==='color'&&String(visible).toLowerCase()===String(v.value).toLowerCase();
            const actual=({width:n.width,height:n.height,rotation:n.rotation,opacity:n.opacity,strokeWidth:n.strokes?.[0]?.strokeWidth,fontSize:n.text?.size,fontWeight:n.text?.weight,fontFamilies:n.text?.family})[k];
            return actual!=null&&String(actual)===String(v.value);
          }
          const check=n=>{
            for(const [k,id]of Object.entries(n.tokens||{})){
              const direct=ids.has(id),t=direct?ids.get(id):active.get(id);
              if(verified(t)&&(direct||matches(n,k,t)))n.tokens[k]=t.id;
              else {
                delete n.tokens[k];warnings.push(n.name+': shared token unavailable or ambiguous. Kept the visible value.');
              }
            }
            n.children.forEach(check);
          };check(document.design);
        }}
      catch(error){
        if(!/Permission library:read is not granted/i.test(String(error?.message||error)))throw error;
        warnings.push('Design token definitions were skipped because library read permission is missing. Update or reinstall Penpot to Roblox from the helper manifest and approve library read access to export tokens. Current visual values are still exported.');
      }
    }
    if(options.runtimeThemes&&!document.tokens)warnings.push('No token catalog is exposed by this Penpot file; no runtime theme module will be generated.');
    if(behaviors){
      const panels=new Set();const collect=n=>{if(n.behavior.panel){if(panels.has(n.behavior.panel))throw Error('Duplicate panel name: '+n.behavior.panel);panels.add(n.behavior.panel);}n.children.forEach(collect)};collect(document.design);
      const resolve=(n,nearest)=>{const b=n.behavior;nearest=b.panel||nearest;if(n.initiallyClosed&&!b.panel)throw Error(n.name+': [closed] needs a [panel] tag.');if(b.action){if(!b.target)b.target=nearest||'';if(!panels.has(b.target))throw Error(n.name+': action has no matching panel: '+b.target);}n.children.forEach(c=>resolve(c,nearest))};resolve(document.design,'');
    }
    const snapshots=new Map();
    if(assets.length)for(const [id,s] of shapes)snapshots.set(id,paintSnapshot(s));
    function checkPaint(){
      for(const [id,stamp] of snapshots){
        const s=shapes.get(id);
        const live=api.currentPage.getShapeById?api.currentPage.getShapeById(id):s;
        if(!live||paintSnapshot(live)!==stamp)throw Error(s.name+': design changed during export. Prepare again.');
      }
    }
    return {document,shapes,checkPaint,masks,edges,omissions,generateMarkup:markupFor,hidden:hiddenCosts(document)};
  }
  async function exportAssets(bundle,{timeoutMs=30000,retryDelayMs=500,onProgress=()=>{},current=()=>true,metrics={}}={}) {
    const result=[];
    const assertActive=a=>{if(!current())throw Error(a.name+': selection or job changed. Prepare again.')};
    metrics.markupMs=0;metrics.exportMs=0;metrics.retries=0;
    for(const a of bundle.document.assets) {
      if(a.kind==='smooth'){result.push({...a});continue;}
      const shape=bundle.shapes.get(a.shapeId);
      assertActive(a);
      const edge=bundle.edges?.get(a.shapeId);
      if(edge){
        result.push({...a,viewBox:[0,0,shape.width,shape.height],shapeWidth:shape.width,shapeHeight:shape.height,rotation:shape.rotation||0,svgBytes:Array.from(edge,c=>c.charCodeAt(0))});
        continue;
      }
      const attempt=async options=>{
        const begin=Date.now();let timer;onProgress(`Exporting ${result.length+1} of ${bundle.document.assets.length}: ${a.name} (${options.type.toUpperCase()})`);
        try{return await Promise.race([
          Promise.resolve().then(()=>shape.export(options)),
          new Promise((_,reject)=>{timer=setTimeout(()=>reject(Error('Penpot export did not respond within '+Math.ceil(timeoutMs/1000)+' seconds')),timeoutMs)})
        ])}
        catch(error){throw Error(`Cannot export "${a.name}" (${a.shapeId}) as ${options.type.toUpperCase()}: ${error?.message||error}. Check that this layer's images and fonts have loaded in Penpot, then prepare again.`)}
        finally{clearTimeout(timer);metrics.exportMs+=Date.now()-begin}
      };
      const exportLayer=async options=>{
        let bytes;
        try{bytes=await attempt(options)}catch(error){
          const msg=String(error.message).split('Check that')[0].split(') as ').at(-1);
          if(/did not respond|timed?\s*out|cancel|http(?: error)?\s*4(?!08|29)/i.test(msg)||!/http error|http\s*(?:408|429|5\d\d)|network|fetch/i.test(msg))throw error;
          assertActive(a);metrics.retries++;
          onProgress('Retrying '+options.type.toUpperCase()+' export (2/2): '+a.name);
          await new Promise(resolve=>setTimeout(resolve,retryDelayMs));assertActive(a);bundle.checkPaint?.();
          bytes=await attempt(options);
        }
        assertActive(a);return bytes;
      };
      let svg,localMarkup=false;
      if(bundle.generateMarkup&&shape.type!=='text'&&(!a.skipChildren||!shape.children?.length)){
        try{
          const begin=Date.now(),markup=bundle.generateMarkup(shape);metrics.markupMs+=Date.now()-begin;
          if(typeof markup==='string'&&/<svg\b[^>]*\bviewBox="[^"]+"/.test(markup)){
            svg=[];for(const char of markup){let cp=char.codePointAt(0);if(cp>=0xD800&&cp<=0xDFFF)cp=0xFFFD;if(cp<128)svg.push(cp);else if(cp<2048)svg.push(192|(cp>>6),128|(cp&63));else if(cp<65536)svg.push(224|(cp>>12),128|((cp>>6)&63),128|(cp&63));else svg.push(240|(cp>>18),128|((cp>>12)&63),128|((cp>>6)&63),128|(cp&63));}
            localMarkup=true;onProgress(`Reading SVG ${result.length+1} of ${bundle.document.assets.length}: ${a.name}`);
          }
        }catch{/* Older Penpot builds can use the regular export API below. */}
      }
      if(!svg)svg=await exportLayer({type:'svg',skipChildren:a.skipChildren});
      const header=Array.from(svg.slice(0,1500),v=>String.fromCharCode(v)).join('');
      const match=header.match(/viewBox="([^"]+)"/);if(!match)throw Error('Export has no raster bounds: '+a.name);
      const viewBox=match[1].trim().split(/\s+/).map(Number),scale=Math.min(2,1024/viewBox[2],1024/viewBox[3]);
      if(viewBox.length!==4||!viewBox.every(Number.isFinite)||viewBox[2]<=0||viewBox[3]<=0)throw Error('Invalid SVG bounds: '+a.name);
      if(localMarkup){viewBox[0]-=shape.x;viewBox[1]-=shape.y;}
      const surface={...a,viewBox,shapeWidth:shape.width,shapeHeight:shape.height,rotation:shape.rotation||0};
      const skipped=bundle.omissions?.get(shape.id);
      if(skipped){
        result.push({...surface,svgBytes:Array.from(svg),surfaceShapeId:shape.id,omitShapeIds:skipped,strictIsolation:true});continue;
      }
      if(a.skipChildren&&shape.children?.length){
        // Some Penpot renderers return the entire subtree even with skipChildren.
        // A PNG cannot be inspected or separated afterwards. Isolate the named
        // SVG shape wrappers in the companion before rendering the background.
        const omitShapeIds=[];const collect=s=>{omitShapeIds.push(s.id);for(const child of s.children||[])collect(child)};
        for(const child of shape.children)collect(child);
        result.push({...surface,svgBytes:Array.from(svg),surfaceShapeId:shape.id,omitShapeIds});continue;
      }
      // Self-contained vectors can be rasterized in the companion without a second remote render.
      // Only inspect ASCII markup here; preserve the original UTF-8 bytes for the UI renderer.
      // Penpot's plugin sandbox does not expose browser TextDecoder constructors.
      const svgText=Array.from(svg,byte=>String.fromCharCode(byte)).join(''),localVector=shape.type!=='text'&&!/<(?:[\w-]+:)?(?:text|tspan|textPath|image|foreignObject)\b/i.test(svgText)&&!/@import|(?:https?:|\/\/)/i.test(svgText.replace(/\sxmlns(?::[\w-]+)?\s*=\s*(['"])[\s\S]*?\1/g,''));
      if(localVector){result.push({...surface,svgBytes:Array.from(svg),renderWarning:a.name+': vector rendered locally from its SVG.'});continue;}
      try{
        const bytes=await exportLayer({type:'png',scale,skipChildren:a.skipChildren});
        // Penpot clips a mask's PNG to the mask while generateMarkup can
        // report the full underlying photo. Use actual IHDR dimensions to
        // distinguish these coordinate systems. SVG fallback keeps its box.
        if(bundle.masks?.has(shape.id)&&!surface.rotation&&bytes.length>=24&&bytes[0]===137&&bytes[1]===80){
          const read=i=>bytes[i]*16777216+bytes[i+1]*65536+bytes[i+2]*256+bytes[i+3];
          const fits=(w,h)=>Math.abs(read(16)-w*scale)<1&&Math.abs(read(20)-h*scale)<1;
          if(!fits(viewBox[2],viewBox[3])&&fits(shape.width,shape.height))surface.viewBox=[0,0,shape.width,shape.height];
        }
        result.push({...surface,bytes:Array.from(bytes)});
      }
      catch(error){assertActive(a);onProgress('Using SVG fallback: '+a.name);result.push({...surface,svgBytes:Array.from(svg),renderWarning:a.name+': Penpot PNG export failed; trying the self-contained SVG locally.',pngError:error.message});}
    }
    bundle.checkPaint?.();
    return result;
  }
  function describeSelection(api){
   const selection=[...api.selection];if(selection.length!==1)throw Error('Select exactly one layer, group, or board.');
   const layers=[];const visit=(n,depth)=>{if(depth>64||layers.length>=5000)throw Error('Selection exceeds 5000 layers or 64 levels.');layers.push({id:n.id,name:n.name,type:n.type,depth,...identity(n,api.currentFile.id),...(n.interactions?.length?{links:true}:{}),...(n.type==='text'&&Number.isFinite(Number(n.fontWeight))?{sourceWeight:Number(n.fontWeight)}:{})});for(const c of n.children||[])visit(c,depth+1)};visit(selection[0],0);
   return {fileId:api.currentFile.id,layers};
  }
  return {occupancy,hiddenCosts,exportSelection,exportAssets,parseName,fontMatch,shouldBakeText,textRuns,describeSelection,gradientGeometry};
})();

penpot.ui.open('Penpot Bridge', 'http://127.0.0.1:43129/ui.html', {width:420,height:620});
let storageRoots=[],lastBundle,lastRequestId;
penpot.ui.onMessage(async message => {
  const requestId=message?.requestId;
  const send=value=>penpot.ui.sendMessage({...value,requestId});
  try {
    if(message?.type==='cancel'){if(requestId===lastRequestId)lastBundle=undefined;return}
    if(message?.type==='locate'){
      const {fileId,pageId,id}=message.options;
      const shape=penpot.currentPage.getShapeById(id);
      if(!shape||fileId!==penpot.currentFile.id||pageId!==penpot.currentPage.id)return send({type:'notice',message:'Different file or page, or the layer no longer exists.'});
      penpot.viewport.zoomIntoView([shape]);return;
    }
    if(message?.type==='queue'){storageRoots=[...penpot.selection];return send({type:'roots',roots:storageRoots.map(n=>n.name)})}
    if(message?.type==='layers') {
      send({type:'layer-list',...P2R.describeSelection(penpot)});
    } else if(message?.type === 'export') {
      lastBundle=undefined;lastRequestId=requestId;
      lastBundle=P2R.exportSelection(penpot,message.options?.queueIndex!=null?[storageRoots[message.options.queueIndex]]:[...penpot.selection],message.options||{});
      lastBundle.queued=message.options?.queueIndex!=null;
      lastBundle.selection=penpot.selection.map(s=>s.id).join(',');
      send({type:'document',document:lastBundle.document,hidden:lastBundle.hidden});
    } else if(message?.type === 'assets') {
      if(!lastBundle) throw Error('Export the selection first.');
      if(requestId!==lastRequestId)throw Error('Selection changed. Prepare the selection again.');
      const active=lastBundle,metrics={};
      const current=()=>active===lastBundle&&lastRequestId===requestId&&penpot.currentFile.id===active.document.source.fileId&&penpot.currentPage.id===active.document.source.pageId&&penpot.selection.map(s=>s.id).join(',')===active.selection;
      const assets=await P2R.exportAssets(active,{metrics,current,onProgress:message=>send({type:'progress',message})});
      if(!current())throw Error('Selection changed. Prepare again.');
      send({type:'assets',assets,metrics});
    }
  } catch(e) { send({type:'error',message:String(e.message || e)}); }
});
