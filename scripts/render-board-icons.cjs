const {chromium}=require("playwright");
(async()=>{const b=await chromium.launch({executablePath:process.env.BROWSER_PATH});try{
const icons=await (await b.newPage()).evaluate(async data=>{
const out={};for(const [k,s] of Object.entries(data)){
const i=new Image;i.src="data:image/svg+xml;charset=utf-8,"+encodeURIComponent(s.replace(/width="[^"]+"/,'width="72"').replace(/height="[^"]+"/,'height="72"'));await i.decode()
const c=document.createElement("canvas");c.width=c.height=36;const ctx=c.getContext("2d");ctx.drawImage(i,0,0,36,36);
let a=ctx.getImageData(0,0,36,36).data.filter((_,i)=>i%4===3);out[k]=a.some(v=>v)?btoa(String.fromCharCode(...a)):null
}return out},require('../studio/board-vectors.json')); if(Object.values(icons).some(x=>!x))throw Error("Empty icon mask");require('fs').writeFileSync('studio/board-icons.json',JSON.stringify(icons))}finally{await b.close()}})()
