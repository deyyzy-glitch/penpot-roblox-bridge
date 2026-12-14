import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {cloudUploader} from '../bridge/cloud.mjs';

const image={width:1,height:1,pixels:Buffer.from([90,16,50,255])};
const item={hash:'c'.repeat(64),name:'Panel',creator:{userId:'47'},requestedBy:'47'};
const auth={enabled:true,expired:false,authorizedUserId:47,scopes:[{name:'asset',operations:['read','write']}]};
const key='local-mock-for-regression';
const done={done:true,response:{assetId:'1234'}};
const response=value=>typeof value==='number'?new Response(null,{status:value}):Response.json(value);
function harness({credentials=auth,creates=[],polls=[],storageDir}={}){
 const calls={creates:0,polls:0};
 const api=cloudUploader({storageDir,fetchImpl:async url=>{
  if(url.endsWith('/introspect'))return response(credentials);
  if(url.endsWith('/v1/assets')){
   calls.creates++;const value=creates.shift();
   if(value instanceof Error)throw value;
   return response(value??{path:'operations/job'+calls.creates});
  }
  assert.match(url,/\/operations\/job\d+$/);calls.polls++;return response(polls.shift()??done);
 }});
 return {api,calls,configure:()=>api.configure(key),send:(opts={})=>api.upload({...item,...opts},image)};
}
for(const [reason,override]of [
 ['disabled',{enabled:false}],['expired',{expired:true}],
 ['read only',{scopes:[{name:'asset',operations:['read']}]}],
 ['missing read scope',{scopes:[{name:'asset',operations:['write']}]}]
])test('upload setup rejects '+reason,async()=>{
 const h=harness({credentials:{...auth,...override}});await assert.rejects(h.configure(),/disabled|expired|Read and Write/);
 assert.equal(h.api.status().configured,false);assert.equal(h.calls.creates,0);
});
test('forgetting authorization stops even cached image requests',async()=>{
 const h=harness();await h.configure();await h.send();h.api.clear();await assert.rejects(h.send(),/Set up/);assert.equal(h.calls.creates,1);
});
test('concurrent identical image requests share one create and poll',async()=>{
 const h=harness();await h.configure();const results=await Promise.all(Array.from({length:12},()=>h.send()));
 assert.ok(results.every(v=>v.assetId==='1234'));assert.deepEqual(h.calls,{creates:1,polls:1});
});
test('group and user caches are separate even for equal numeric IDs',async()=>{
 const h=harness();await h.configure();await h.send();await h.send({creator:{groupId:'47'}});assert.equal(h.calls.creates,2);
});
test('a different content hash requires a fresh upload under the same name',async()=>{
 const h=harness();await h.configure();await h.send();await h.send({hash:'d'.repeat(64)});assert.equal(h.calls.creates,2);
});
test('definitive quota refusal permits a clean retry',async()=>{
 const h=harness({creates:[429]});await h.configure();await assert.rejects(h.send(),/429/);assert.equal((await h.send()).assetId,'1234');assert.equal(h.calls.creates,2);
});
for(const [label,failure]of [['lost connection',new Error('lost')],['gateway error',502],['request timeout',408],['invalid operation path',{path:'unknown'}]])
 test('no duplicate create after '+label,async()=>{
  const h=harness({creates:[failure]});await h.configure();await assert.rejects(h.send(),/unknown|HTTP|Unexpected/);await assert.rejects(h.send(),/unknown outcome/);
  assert.equal(h.calls.creates,1);
 });
test('temporary polling failure resumes the original operation',async()=>{
 const h=harness({polls:[503]});await h.configure();await assert.rejects(h.send(),/503/);assert.equal((await h.send()).state,'done');assert.deepEqual(h.calls,{creates:1,polls:2});
});
test('moderation refusal remains attached to the failed image',async()=>{
 const h=harness({polls:[{error:{message:'declined'}}]});await h.configure();
 for(let i=0;i<2;i++)await assert.rejects(h.send(),/declined/);
 assert.deepEqual(h.calls,{creates:1,polls:1});
});
test('completed operation missing its ID never counts as success',async()=>{
 const h=harness({polls:[{done:true,response:{}}]});await h.configure();await assert.rejects(h.send(),/without an image ID/);
 assert.equal((await h.send()).assetId,'1234');assert.equal(h.calls.creates,1);
});
test('restart resumes a persisted pending operation without creating a duplicate',async t=>{
 const storageDir=await mkdtemp(join(tmpdir(),'bridge-test-'));t.after(()=>rm(storageDir,{recursive:true,force:true}));
 const a=harness({storageDir,polls:[{done:false}]});await a.configure();assert.equal((await a.send()).state,'pending');
 const b=harness({storageDir});await b.configure();assert.equal((await b.send()).assetId,'1234');assert.deepEqual(b.calls,{creates:0,polls:1});
 const c=harness({storageDir});await c.configure();assert.equal((await c.send()).assetId,'1234');assert.deepEqual(c.calls,{creates:0,polls:0});
});
