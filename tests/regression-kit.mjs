import {readFileSync} from 'node:fs';
import {deflateRawSync,crc32} from 'node:zlib';
import vm from 'node:vm';
import {createBridge} from '../bridge/server.mjs';

export const fixture=name=>JSON.parse(readFileSync(new URL('./fixtures/real/'+name+'.json',import.meta.url)));
export const flat=n=>[n,...n.children.flatMap(flat)];
const ctx=vm.createContext({setTimeout,clearTimeout});
for(const file of ['corners','tokens','exporter'])vm.runInContext(readFileSync(new URL('../penpot/'+file+'.js',import.meta.url),'utf8'),ctx);
export const engine=ctx.P2R;
export const shape=(id,props={})=>({id,name:id,type:'board',width:60,height:30,center:{x:30,y:15},children:[],fills:[{fillColor:'#abcdef'}],...props});
export const prepare=(root,layerRules={},api={},options={})=>engine.exportSelection({currentFile:{id:'f'},currentPage:{id:'p'},...api},[root],{layerRules,...options}).document;
export const sourceFiles=(layers=fixture('store-source'))=>[
 ['manifest.json',{type:'penpot/export-files',version:1,files:[]}],
 ...layers.map(s=>['files/real-regression/pages/captured-demo/'+s.id+'.json',s])
];
// Real local headers, checksums and offsets for both the browser and Luau readers.
export function zip(entries=sourceFiles(),compression=8){
 const parts=[],directory=[];let offset=0;
 for(const [path,value]of entries){
  const name=Buffer.from(path),raw=Buffer.isBuffer(value)?value:Buffer.from(JSON.stringify(value));
  const body=compression===8?deflateRawSync(raw):raw;
  const local=Buffer.alloc(30),record=Buffer.alloc(46);
  local.writeUInt32LE(0x04034b50);local.writeUInt16LE(20,4);local.writeUInt16LE(compression,8);
  local.writeUInt32LE(crc32(raw),14);local.writeUInt32LE(body.length,18);local.writeUInt32LE(raw.length,22);local.writeUInt16LE(name.length,26);
  record.writeUInt32LE(0x02014b50);record.writeUInt16LE(20,4);local.copy(record,6,4);record.writeUInt32LE(offset,42);
  parts.push(local,name,body);directory.push(record,name);offset+=30+name.length+body.length;
 }
 const end=Buffer.alloc(22),index=Buffer.concat(directory);
 end.writeUInt32LE(0x06054b50);end.writeUInt16LE(entries.length,8);end.writeUInt16LE(entries.length,10);
 end.writeUInt32LE(index.length,12);end.writeUInt32LE(offset,16);
 return Buffer.concat([...parts,index,end]);
}
export const bridge=fn=>async()=>{
 const {server,token}=createBridge();await new Promise(r=>server.listen(0,'127.0.0.1',r));
 try{
  const request=async(path,data)=>{
   const response=await fetch('http://127.0.0.1:'+server.address().port+path,{method:data?'POST':'GET',headers:{Authorization:'Bearer '+token},body:data&&JSON.stringify(data)});
   return response.ok?response.json():response.status;
  };
  return await fn(request);
 }finally{server.closeAllConnections();await new Promise(r=>server.close(r))}
};
