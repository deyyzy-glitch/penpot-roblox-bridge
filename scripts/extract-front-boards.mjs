// Compile live Penpot Bridge exports into runtime documents. Keep native layer IDs and
// typography. The plugin supplies its shared chrome and replaces raster groups with local masks.
import fs from 'node:fs';
import assert from 'node:assert/strict';
const read=p=>JSON.parse(fs.readFileSync(p,'utf8'));
const view=read('studio/view-data.json');
const load=i=>read('.qa/front/doc'+i+'.json');
const [loaded,empty,expanded,review,approval]=[1,2,3,4,12].map(load);
const light=[15,14,16,17,25].map(load);
const boards=[loaded,empty,expanded,review,approval];
const card=(d,name)=>d.design.children.find(n=>n.name===name&&n.type==='board');
for(const [i,d] of boards.entries()){
 const alt=light[i];
 assert.equal(d.design.width,420);
 for(const n of d.design.children.filter(n=>n.type==='board')){
  const other=card(alt,n.name);
  assert(other&&Math.abs(n.width-other.width)<1&&Math.abs(n.height-other.height)<2,n.name);
 }
}
const roles={'#ededf0':'text','#a1a1ab':'muted','#19191c':'ink','#e2e2e8':'accent','#1e1e22':'card','#2b2b30':'line','#d7bd85':'amber','#222226':'button'};
function mask(d,n,name){
 const a=d.assets.find(a=>a.shapeId===n.id);
 const {width:w,height:h,pixels}=d.assetPayloads[a.contentHash];
 const alpha=Buffer.from(pixels,'base64').filter((_,i)=>i%4===3);
 assert(alpha.some(Boolean),name);
 view.masks[name]={w,h,alpha:alpha.toString('base64')};
}
for(const [icon,key] of Object.entries({download:'compactDownload','scan-line':'compactScan',component:'compactComponent',plug:'compactPlug',sun:'compactSun'})){
 mask(loaded,card(loaded,'Studio pages').children.find(n=>n.name===icon),key);
}
mask(loaded,card(loaded,'More options').children[1],'boardArrow');
mask(loaded,card(loaded,'Design').children[3],'boardSource');
mask(expanded,card(expanded,'More options').children.at(-1),'boardFolder');
const options=card(expanded,'More options');
options.collapsed=card(loaded,'More options').height;
loaded.design.children[6]=options;
const emptyGroup=card(empty,'Design').children;
const source=card(loaded,'Design').children;
for(const i of [4,5])source[i].empty=emptyGroup[i].text.value;
card(loaded,'Actions').children[0].text.value=card(empty,'Actions').children[0].text.value;
const warning=card(approval,'replace warning');
review.design.children.splice(review.design.children.indexOf(card(review,'Actions')),0,warning);
const slots={
 Design:[['design','plate title receive symbol name meta'],['destination','plate title choose target hint'],['advanced','plate arrow toggle hideRemoved hideBox generateRefs refsBox nativeGrids gridsBox force forceBox note note2 jsonArrow jsonToggle divider bundleNote openBorder open folder'],['actions','status primary caption arrow']],
 Review:[['summary','plate name destination added newLabel updated changedLabel unchanged sameLabel removed removedLabel preserved'],['images','plate title uploads description continuation'],['quality','plate arrow toggle'],['changes','plate arrow toggle'],['warnings','plate arrow toggle'],['approval','plate detail allow box hint hint2'],['actions','back status primary caption arrow']]
};
function extract(doc,page){
 const root=doc.design;
 root.children=root.children.filter(n=>!['Header','Studio pages','Helper status'].includes(n.name));
 const [title,intro,...groups]=root.children;
 title.slot='title';intro.slot='intro';
 assert.equal(groups.length,slots[page].length);
 groups.forEach((g,i)=>{
  const [slot,keys]=slots[page][i];g.slot=slot;
  const names=keys.split(' ');assert.equal(names.length,g.children.length);
  g.children.forEach((n,j)=>n.slot=names[j]);
 });
 function trim(n){
  if(n.assetKey){n.children=[];n.type='rectangle';n.fills=[];delete n.assetKey}
  n.role=roles[n.fills?.[0]?.fillColor];
  for(const k of Object.keys(n))if(!['id','type','name','slot','x','y','width','height','radius','rotation','opacity','fills','strokes','children','text','role','empty','collapsed'].includes(k))delete n[k];
  n.children.forEach(trim);
 }
 trim(root);
 return {format:doc.format,version:doc.version,source:doc.source,design:root,assets:[]};
}
view.front={Design:extract(loaded,'Design'),Review:extract(review,'Review')};
fs.writeFileSync('studio/view-data.json',JSON.stringify(view)+'\n');
