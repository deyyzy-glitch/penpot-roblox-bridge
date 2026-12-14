import {execFile} from 'node:child_process';
import {mkdir,readFile,rm,writeFile} from 'node:fs/promises';
import path from 'node:path';

// Pass input through stdin only. DPAPI binds the encrypted blob to this Windows account.
function protect(input,operation){
 const script=`$ErrorActionPreference='Stop'
 Add-Type -AssemblyName System.Security
 $data=[Convert]::FromBase64String([Console]::In.ReadToEnd())
 $bytes=[Security.Cryptography.ProtectedData]::${operation}($data,$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
 [Console]::Write([Convert]::ToBase64String($bytes))`;
 return new Promise((resolve,reject)=>{
  const exe=path.join(process.env.SystemRoot,'System32','WindowsPowerShell','v1.0','powershell.exe');
  const fail=()=>reject(Error('Windows could not access the saved upload key.'));
  const p=execFile(exe,['-NoProfile','-NonInteractive','-Command',script],{windowsHide:true,timeout:10000},(error,out)=>{
   if(error||!out)return fail();
   resolve(Buffer.from(out,'base64'));
  });
  p.stdin.on('error',fail);p.stdin.end(input.toString('base64'));
 });
}
export function windowsKey(directory=process.env.LOCALAPPDATA){
 if(process.platform!=='win32'||!directory)return null;
 const folder=path.join(directory,'Penpot Bridge'),file=path.join(folder,'uploads.dpapi');
 return {
  async read(){
   let data;
   try{data=await readFile(file)}catch(e){if(e.code==='ENOENT')return null;throw e}
   return (await protect(data,'Unprotect')).toString('utf8');
  },
  async write(key){
   const data=await protect(Buffer.from(key,'utf8'),'Protect');
   await mkdir(folder,{recursive:true});await writeFile(file,data);
  },
  async forget(){await rm(file,{force:true})}
 };
}
