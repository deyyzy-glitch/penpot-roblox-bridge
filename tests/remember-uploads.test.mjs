import test from 'node:test';
import assert from 'node:assert/strict';
import {createBridge} from '../bridge/server.mjs';

test('only opt-in validated credentials survive helper restarts and Forget removes them',async()=>{
 let saved=null;
 const keyStore={read:async()=>saved,write:async key=>{saved=key},forget:async()=>{saved=null}};
 const cloudFetch=async(url,{body})=>{
  assert.equal(url,'https://apis.roblox.com/api-keys/v1/introspect');
  return Response.json({enabled:JSON.parse(body).apiKey==='test-credential-only',authorizedUserId:42,scopes:[{name:'asset',operations:['read','write']}]});
 };
 async function run(fn){
  const {server,token}=createBridge({keyStore,cloudFetch});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const request=async(route,data)=>{
   const response=await fetch('http://127.0.0.1:'+server.address().port+'/'+route,{
    headers:{Authorization:'Bearer '+token},method:data?'POST':'GET',body:JSON.stringify(data)
   });
   const result=await response.json();
   assert(!JSON.stringify(result).includes('test-credential-only'));
   return result;
  };
  try{await fn(request)}finally{server.closeAllConnections();await new Promise(resolve=>server.close(resolve))}
 }
 await run(async request=>{
  await request('configure',{key:'test-credential-only'});
  assert.equal(saved,null);
  await request('configure',{key:'invalid-credential',remember:true});
  assert.equal(saved,null);
  assert.equal((await request('configure',{key:'test-credential-only',remember:true})).remembered,true);
 });
 await run(async request=>{
  const status=await request('upload-status');
  assert(status.configured&&status.remembered);
  assert.equal((await request('forget-key',{})).configured,false);
  assert.equal(saved,null);
 });
 await run(async request=>assert.equal((await request('upload-status')).configured,false));
});
