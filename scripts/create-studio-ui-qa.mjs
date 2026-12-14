// Local, unpublished Studio place for checking the actual compiled plugin.
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {document} from '../tests/feature-fixture.mjs';
import {fixture,zip} from '../tests/regression-kit.mjs';
import {cases} from '../tests/volume-two-fixture.mjs';
const root=new URL('../',import.meta.url);
const read=p=>readFile(new URL(p,root),'utf8');
const xml=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const module=(name,code)=>`<Item class="ModuleScript"><Properties><string name="Name">${name}</string><ProtectedString name="Source">${xml(code)}</ProtectedString></Properties></Item>`;
const compiled=await read('PenpotRoblox.rbxmx');
const packageXML=compiled.replace(/^<roblox version="4">/,'').replace(/<\/roblox>$/,'').replace('<bool name="Disabled">false</bool>','<bool name="Disabled">true</bool>');
const harness=`local folder=script.Parent
local main=folder.PenpotRoblox
local event=Instance.new('BindableEvent')
local adapter={GetSetting=function()return nil end,SetSetting=function()end,Unloading=event.Event}
local createUI=require(main.UI);local importer=require(main.Importer)
local screen=Instance.new('ScreenGui');screen.Name='Penpot Bridge preview';screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;screen.IgnoreGuiInset=true;screen.Parent=game.CoreGui
local host=Instance.new('Frame');host.Size=UDim2.fromOffset(420,564);host.Position=UDim2.fromOffset(420,60);host.Parent=screen
local assets={connect=function()return 'test-session'end,status=function()return {configured=false}end,pending=function()return {}end,upload=function()end}
local ui=createUI(adapter,importer,assets,{preview=true,host=host})
return {ui=ui,run=function()
 local results=require(folder.Boards)(ui)
 for _,r in require(folder.Audit)(importer,require(folder.Fixture))do table.insert(results,r)end
 for _,r in require(folder.Replay)(importer,require(main.Archive),require(folder.Captures))do table.insert(results,r)end
 for _,r in require(folder.VolumeTwo)(main,require(folder.Captures).cases)do table.insert(results,r)end
 local passed=0;for _,r in results do if r.passed then passed+=1 else warn('P2R FAIL: '..r.name..' | '..tostring(r.error))end end
 print('P2R UI QA: '..passed..'/'..#results..' passed')
 ui.show('import');return results
end}
`;
const captures={cases,zip:zip().toString('base64')};
for(const name of ['mine-panel','machine-icon','svg-chart','progress','setup-help','verify-actions','store-flow'])captures[name]=fixture(name);
const replay=module('Replay',await read('tests/studio-replay.luau'))+module('Captures',`return game:GetService('HttpService'):JSONDecode([==[${JSON.stringify(captures)}]==])`);
const contents=packageXML+replay+module('Artwork',await read('tests/studio-artwork.luau'))+module('PlayVolumeTwo',await read('tests/studio-play-volume-two.luau'))+module('VolumeTwo',await read('tests/studio-volume-two.luau'))+module('Audit',await read('tests/studio-audit.luau'))+module('Boards',await read('tests/studio-boards.luau'))+module('Fixture',`return game:GetService('HttpService'):JSONDecode([==[${JSON.stringify(document)}]==])`)+module('Harness',harness);
await mkdir(new URL('.qa/',root),{recursive:true});
await writeFile(new URL('.qa/StudioUI.rbxlx',root),`<roblox version="4"><Item class="ServerStorage"><Properties><string name="Name">ServerStorage</string></Properties><Item class="Folder"><Properties><string name="Name">PenpotQA</string></Properties>${contents}</Item></Item><Item class="Workspace"><Properties><string name="Name">Workspace</string></Properties></Item></roblox>`);
console.log('Created .qa/StudioUI.rbxlx. In its Command Bar: _G.P2RQA=require(game.ServerStorage.PenpotQA.Harness); _G.P2RQA.run()');
