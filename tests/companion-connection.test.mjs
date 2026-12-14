import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import vm from 'node:vm';
import {createBridge} from '../bridge/server.mjs';
const source=await readFile(new URL('../penpot/ui.js',import.meta.url),'utf8');
const flush=()=>new Promise(resolve=>setImmediate(resolve));
async function companion({online=true,rejectUploadStatus=false}={}){
 const nodes=new Map(),connection=[],transfers=[],intervals=[];let listener;
 const get=id=>{if(!nodes.has(id))nodes.set(id,{textContent:'',disabled:false,checked:true,value:id==='text-mode'?'auto':'0',querySelectorAll:()=>[]});return nodes.get(id)};
 const parent={postMessage(){}},origin='https://design.penpot.app';
 const context={URL,AbortController,console,parent,document:{hidden:false,referrer:origin+'/',getElementById:get},localStorage:{getItem:()=>null,setItem(){}},window:{addEventListener:(type,fn)=>{if(type==='message')listener=fn}},P2RShell:{status(){},connection:value=>connection.push(value),transfer:value=>transfers.push(value)},setTimeout:()=>1,clearTimeout(){},setInterval:fn=>{intervals.push(fn);return 1},clearInterval(){},fetch:async path=>{if(!online)throw TypeError('Connection refused');return {ok:path!=='/upload-status'||!rejectUploadStatus,json:async()=>path==='/session'?{token:'real-session'}:rejectUploadStatus?{error:'Status unavailable'}:{configured:false}}}};
 vm.runInNewContext(source,context);await flush();
 return {get,connection,transfers,setOnline:value=>{online=value},check:async()=>{await get('connection-check').onclick();await flush()},poll:async()=>{intervals[0]();await flush()},receive:async data=>{await listener({source:parent,origin,data});await flush()}};
}
test('companion shows checking then offline, and manually reconnects without an upload key',async()=>{
 const c=await companion({online:false});assert.equal(c.connection[0],'checking');assert.equal(c.connection.at(-1),false);assert.match(c.get('connection').textContent,/Cannot reach/);
 c.setOnline(true);await c.check();assert.equal(c.connection.at(-1),true);assert.match(c.get('connection').textContent,/no key required/);assert.equal(c.get('connection-check').disabled,false);
});
test('live helper loss is detected and recovery preserves the prepared design',async()=>{
 const c=await companion();c.get('export').onclick();await c.receive({type:'document',requestId:1,document:{design:{name:'Kept selection',width:80,height:40,children:[]},assets:[],warnings:[]}});const json=c.get('json').value;
 assert.equal(c.transfers.at(-1).ready,true);c.setOnline(false);await c.poll();assert.equal(c.connection.at(-1),false);assert.match(c.get('status').textContent,/connection unavailable/);
 c.setOnline(true);await c.poll();assert.equal(c.connection.at(-1),true);assert.equal(c.get('json').value,json);assert.equal(c.get('send').disabled,false);assert.match(c.get('status').textContent,/current design is still available/);
});
test('upload-status errors do not mislabel a reachable companion as disconnected',async()=>{
 const c=await companion({rejectUploadStatus:true});assert.equal(c.connection.at(-1),true);assert.match(c.get('connection').textContent,/Upload status is unavailable/);
});
test('compact UI styles and logo are served through the explicit helper allowlist',async()=>{
 const {server}=createBridge();await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));const base='http://127.0.0.1:'+server.address().port;
 try{for(const [route,type]of [['/logo.png','image/png'],['/image-layout.css','text/css']]){const r=await fetch(base+route);assert.equal(r.status,200);assert.equal(r.headers.get('content-type'),type);assert.ok((await r.arrayBuffer()).byteLength>100)}assert.equal((await fetch(base+'/package.json')).status,401)}finally{server.closeAllConnections();await new Promise(resolve=>server.close(resolve))}
});
test('one-click setup requires authentication and opens only the fixed local setup URL',async()=>{
 const opened=[];const {server,token}=createBridge({openSetup:url=>opened.push(url)});await new Promise(r=>server.listen(0,'127.0.0.1',r));const base='http://127.0.0.1:'+server.address().port;
 try{
  assert.equal((await fetch(base+'/open-setup',{method:'POST'})).status,401);
  assert.equal((await fetch(base+'/open-setup',{method:'POST',headers:{Authorization:'Bearer '+token,Origin:'https://example.com'}})).status,403);
  assert.deepEqual(opened,[]);
  assert.equal((await fetch(base+'/open-setup',{method:'POST',headers:{Authorization:'Bearer '+token},body:JSON.stringify({url:'https://example.com'})})).status,200);
  assert.deepEqual(opened,[base+'/setup']);
  assert.equal((await fetch(base+'/open-download',{method:'POST'})).status,401);
  assert.equal((await fetch(base+'/open-download',{method:'POST',headers:{Authorization:'Bearer '+token,Origin:'https://example.com'}})).status,403);
  assert.equal((await fetch(base+'/open-download',{method:'POST',headers:{Authorization:'Bearer '+token},body:JSON.stringify({url:'https://example.com'})})).status,200);
  assert.deepEqual(opened,[base+'/setup','https://github.com/deyyzy-glitch/penpot-roblox-bridge/releases/latest']);
  assert.equal((await fetch(base+'/open-tools',{method:'POST'})).status,401);
  assert.equal((await fetch(base+'/open-tools',{method:'POST',headers:{Authorization:'Bearer '+token},body:'{"url":"https://example.com"}'})).status,200);
  assert.equal(opened.at(-1),base+'/tools');
  assert.equal((await fetch(base+'/open-github',{method:'POST'})).status,401);
  assert.equal((await fetch(base+'/open-github',{method:'POST',headers:{Authorization:'Bearer '+token},body:'{"url":"https://example.com"}'})).status,200);
  assert.equal(opened.at(-1),'https://github.com/deyyzy-glitch/penpot-roblox-bridge');
 }finally{server.closeAllConnections();await new Promise(r=>server.close(r))}
});
