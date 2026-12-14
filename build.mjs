import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import {zstdCompressSync,constants} from 'node:zlib';
const root=path.dirname(fileURLToPath(import.meta.url));
const read=p=>readFile(path.join(root,p),'utf8');
const xml=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const source=(name,cls,code,children='')=>`<Item class="${cls}"><Properties><string name="Name">${xml(name)}</string><ProtectedString name="Source">${xml(code)}</ProtectedString>${cls==='Script'?'<bool name="Disabled">false</bool>':''}</Properties>${children}</Item>`;
function encodeLayout(json,files){
 const encoded=zstdCompressSync(Buffer.from(json),{params:{[constants.ZSTD_c_compressionLevel]:19}}).toString('base64');
 return `-- Generated UI layout data, not executable content. Source: ${files}.\nlocal encoding=game:GetService('EncodingService')\nlocal bytes=encoding:Base64Decode(buffer.fromstring('${encoded}'))\nlocal decoded=encoding:DecompressBuffer(bytes,Enum.CompressionAlgorithm.Zstd)\nassert(buffer.len(decoded)==${Buffer.byteLength(json)},'Invalid bundled UI data')\nreturn game:GetService('HttpService'):JSONDecode(buffer.tostring(decoded))\n`;
}
const viewData=encodeLayout((await read('studio/view-data.json')).trim(),'studio/view-data.json');
await writeFile(path.join(root,'studio/ViewData.luau'),viewData);
const view=await read('studio/View.luau'),importView=await read('studio/ImportView.luau');
const references=await read('studio/References.luau'),templates=await read('studio/Templates.luau'),gradient=await read('studio/Gradient.luau');
const overlap=await read('studio/Overlap.luau');
const extras=await read('studio/Extras.luau'),gameTools=await read('studio/GameTools.luau');
const importer=(await read('studio/Importer.luau')).replace('require(script.Parent.Overlap)',()=>`(function()\n${overlap}\nend)()`).replace('local References=require(script.Parent.References)',()=>`local References=(function()\n${references}\nend)()`).replace('local Templates=require(script.Parent.Templates)',()=>`local Templates=(function()\n${templates}\nend)()`).replace('local Gradient=require(script.Parent.Gradient)',()=>`local Gradient=(function()\n${gradient}\nend)()`),inspector=await read('studio/Inspector.luau'),ui=await read('studio/UI.luau'),assets=await read('studio/Assets.luau'),behaviors=await read('studio/Behaviors.luau'),richText=await read('studio/RichText.luau'),themes=await read('studio/Themes.luau');
const boardJSON=JSON.stringify({boards:JSON.parse(await read('studio/boards.json')),icons:JSON.parse(await read('studio/board-icons.json'))});
const boardData=encodeLayout(boardJSON,'studio/boards.json + studio/board-icons.json');
const modules={Importer:importer,UI:await read('studio/BoardUI.luau'),BoardRenderer:await read('studio/BoardRenderer.luau'),BoardData:boardData,
 BoardSession:await read('studio/BoardSession.luau'),BoardSearch:await read('studio/BoardSearch.luau'),BoardDetails:await read('studio/BoardDetails.luau'),
 Extras:extras,GameTools:gameTools.split('function Tools.mount')[0]+'return Tools',Inspector:await read('studio/BoardInspector.luau'),
 Archive:await read('studio/Archive.luau'),Assets:assets,Behaviors:behaviors,RichText:richText,Themes:themes};
const children=Object.entries(modules).map(([name,code])=>source(name,'ModuleScript',code)).join('');
await writeFile(path.join(root,'PenpotRoblox.rbxmx'),`<roblox version="4">${source('PenpotRoblox','Script',await read('studio/Main.server.luau'),children)}</roblox>`);
if(process.argv.includes('--dev')){
 const model=await read('PenpotRoblox.rbxmx');
 const entry='require(script.UI)(plugin,require(script.Importer),require(script.Assets))';
 if(!model.includes(entry))throw Error('Studio entry point changed');
 await mkdir(path.join(root,'.qa'),{recursive:true});
 await writeFile(path.join(root,'.qa/PenpotBridgeDev.rbxmx'),model.replace(entry,entry.slice(0,-1)+',{development=true})'));
}
// Trim indentation in generated standalone-only sections to stay within Studio's source limit.
const compact=s=>s.replace(/^[ \t]+/gm,'').replace(/^--[^\n]*\n/gm,'');
// Remove spaces around punctuation in code only. Preserve quoted and long strings.
const locals=['previewPlan','parentNode','lastVerification','pendingImages','unknownUpload','inheritedOpacity','currentTab','progressCaption','refreshAction','progressValue','previewClick','nativeShadows','measuredWidthCache'];
const tight=source=>compact(source).replace(/\b[a-zA-Z_]\w*\b/g,key=>locals.includes(key)?'_pb'+locals.indexOf(key):key).replace(/'(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*"|\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*| *[(),;={}]+ */g,s=>s.trim());
const inlineImporter=tight((await read('studio/Importer.luau')).replace(/-- extra start[\s\S]*?-- extra end/g,'').replace(' or Extra and d.version==7 and type(d.tabs)=="table"','')).replace('require(script.Parent.Overlap)',()=>`(function()\n${compact(overlap)}\nend)()`).replace('local References=require(script.Parent.References)',()=>`local References=(function()\n${references}\nend)()`).replace('local Templates=require(script.Parent.Templates)',()=>`local Templates=(function()\n${templates}\nend)()`).replace('local Gradient=require(script.Parent.Gradient)',()=>`local Gradient=(function()\n${gradient}\nend)()`).replace('local Behaviors=require(script.Parent.Behaviors)','').replace('local RichText=require(script.Parent.RichText)','').replace('local Themes=require(script.Parent.Themes)','');
const inlineView=view.replace('local Data=require(script.Parent.ViewData)',()=>`local Data=(function()\n${viewData}\nend)()`);
const inlineUI=tight(ui.replace(/-- extra start[\s\S]*?-- extra end/g,'').replace('original or d','d').replace("Extra and selected:IsA('SurfaceGui')or ","").replace(/-- archive start[\s\S]*?-- archive end/, "")).replace('require(script.Parent.Inspector)',()=>`(function()\n${tight(inspector)}\nend)()`).replace('local View=require(script.Parent.View)',()=>`local View=(function()\n${inlineView}\nend)()`).replace('require(script.Parent.ImportView)',()=>`(function()\n${importView}\nend)()`);
await writeFile(path.join(root,'PenpotRoblox.plugin.lua'),`-- Generated standalone local plugin. Edit studio/ sources, then run node build.mjs.\nlocal Behaviors=(function()\n${behaviors}\nend)()\nlocal RichText=(function()\n${richText}\nend)()\nlocal Themes=(function()\n${themes}\nend)()\nlocal Importer=(function()\n${inlineImporter}\nend)()\nlocal Assets=(function()\n${tight(assets)}\nend)()\nlocal createUI=(function()\n${inlineUI}\nend)()\nassert(plugin,'Install as a Studio plugin')\ncreateUI(plugin,Importer,Assets)\n`);
await writeFile(path.join(root,'penpot/plugin.js'),await read('penpot/corners.js')+'\n'+await read('penpot/tokens.js')+'\n'+await read('penpot/exporter.js')+'\n'+await read('penpot/plugin-tail.js'));
console.log('Built PenpotRoblox.rbxmx, standalone plugin, and Penpot companion.');
