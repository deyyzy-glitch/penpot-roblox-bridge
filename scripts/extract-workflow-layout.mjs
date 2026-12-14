// Refresh the bundled measurements after a new bridge export. Normal builds use view-data.json.
import {readFile,writeFile} from 'node:fs/promises';
import assert from 'node:assert/strict';
const read=async path=>JSON.parse(await readFile(path,'utf8'));
const docs=await read('.qa/boards/fitted.json');
const view=await read('studio/view-data.json');
const child=(node,name)=>{const found=node.children.find(c=>c.name===name);assert(found,name);return found};
function extract(theme){
 const board=name=>docs.find(d=>d.design.name===name+' · '+theme).design;
 const progress=child(board('Importing'),'Validating design');
 const steps=progress.children.filter(c=>c.text).slice(2);
 const done=child(board('Complete'),'Surface');
 const verify=board('Verify · Findings');
 const finding=child(verify,'Surface');
 const templates=child(board('Templates'),'Map a component');
 const mapped=child(board('Templates · Mapped'),'Mapped in this place');
 const setup=board('Connection · Setup help');
 const help=child(setup,'Setup help');
 const failure=board('Import failed · Image setup');
 const actions=child(verify,'Actions');
 return {
  inset:child(help,'Setup instructions').x,
  gap:child(setup,'Image uploads').y-child(setup,'Local helper').y-child(setup,'Local helper').height,
  track:child(progress,'Progress track').height,
  stepIndent:steps[0].x-child(progress,'Progress track').x,
  stepPitch:steps[1].y-steps[0].y,
  steps:steps.map(s=>s.text.value),
  check:child(done,'check').width,
  resultIndent:child(done,'Shop panel').x-child(done,'check').x,
  findingHeading:child(finding,'Finding description').y-child(finding,'Finding description').x-8,
  findingLine:child(finding,'Finding description').height/2,
  disclosure:child(verify,'What verification checks').height,
  input:child(templates,'template key').height,
  mappingGap:mapped.children.at(-1).y-mapped.children.at(-2).y-mapped.children.at(-2).height,
  checkButton:child(child(setup,'Local helper'),'check').height,
  setupButton:child(failure,'failure setup').height,
  instructions:child(help,'Setup instructions').text.value,
  primary:child(actions,'verify').height,
  failedTitle:failure.children.find(c=>c.text).text.value
 };
}
const rounded=theme=>JSON.parse(JSON.stringify(extract(theme),(_,v)=>typeof v==='number'?Math.round(v):v));
view.workflow=rounded('Dark');
assert.deepEqual(view.workflow,rounded('Light'));
const complete=await read('.qa/boards/doc6.json');
const check=complete.assets.find(a=>a.name==='check');
const {width:w,height:h,pixels}=complete.assetPayloads[check.contentHash];
const alpha=Buffer.from(pixels,'base64').filter((_,i)=>i%4===3);
assert(alpha.length===w*h && alpha.some(Boolean));
view.masks.workflowCheck={w,h,alpha:alpha.toString('base64')};
await writeFile('studio/view-data.json',JSON.stringify(view)+'\n');
console.log(view.workflow);
