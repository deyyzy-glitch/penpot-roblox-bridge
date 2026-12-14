-- Local-only v3 reader. Nothing from the archive is evaluated or extracted to disk.
local Http=game:GetService("HttpService")
local Archive={}
local function tree(widths)
 local count,nextCode,lookup={},{},{}
 for _,n in ipairs(widths)do if n>0 then count[n]=(count[n] or 0)+1 end end
 local code=0
 for n=1,15 do
  code=(code+(count[n-1] or 0))*2
  assert(code+(count[n] or 0)<=2^n,"Invalid DEFLATE tree")
  nextCode[n]=code;lookup[n]={}
 end
 for i,n in ipairs(widths)do
  if n>0 then lookup[n][nextCode[n]]=i-1;nextCode[n]+=1 end
 end
 return function(read)
  local v=0
  for n=1,15 do
   v=v*2+read(1)
   local symbol=lookup[n][v]
   if symbol then return symbol end
  end
  error("Invalid DEFLATE code")
 end
end
local fixed={}
for i=0,287 do fixed[i+1]=if i<144 then 8 elseif i<256 then 9 elseif i<280 then 7 else 8 end
local literal,distance=tree(fixed),tree(table.create(32,5))
local function dynamic(read)
 local l,d,k=257+read(5),1+read(5),4+read(4)
 assert(l<=286 and d<=32)
 local order={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
 local widths=table.create(19,0)
 for i=1,k do widths[order[i]+1]=read(3)end
 local symbol=tree(widths);local all={}
 while #all<l+d do
  local n=symbol(read);local times=1
  if n==16 then n=assert(all[#all]);times=3+read(2)
  elseif n==17 then n=0;times=3+read(3)
  elseif n==18 then n=0;times=11+read(7)end
  assert(#all+times<=l+d)
  for _=1,times do table.insert(all,n)end
 end
 assert(all[257]>0)
 return tree(table.move(all,1,l,1,{})),tree(table.move(all,l+1,l+d,1,{}))
end
local lengths={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
local function inflate(src,start,len,size)
 local bit,limit=start*8,(start+len)*8
 local out=buffer.create(size);local pos,blocks=0,0
 local function read(n)
  if n==0 then return 0 end
  assert(bit+n<=limit,"Short DEFLATE stream")
  local v=buffer.readbits(src,bit,n);bit+=n;return v
 end
 local tick=0
 repeat
  blocks+=1;assert(blocks<4096,"Too many compressed blocks")
  local final,kind=read(1),read(2)
  if kind==0 then
   bit=math.ceil(bit/8)*8;local n=read(16);assert(n+read(16)==65535 and bit+n*8<=limit and pos+n<=size)
   buffer.copy(out,pos,src,bit/8,n);pos+=n;bit+=n*8
  else
   assert(kind~=3)
   local lit,dist=literal,distance
   if kind==2 then lit,dist=dynamic(read)end
   while true do
    if pos>=tick+65536 then task.wait();tick=pos end
    local v=lit(read)
    if v<256 then assert(pos<size);buffer.writeu8(out,pos,v);pos+=1
    elseif v==256 then break
    else
     assert(v<=285)
     local n=lengths[v-256]+read(v==285 and 0 or math.max(0,math.floor((v-261)/4)))
     local c=dist(read);assert(c<30)
     local extra=math.max(0,math.floor(c/2)-1)
     local offset=if c<4 then c+1 else (2+c%2)*2^extra+1+read(extra)
     assert(offset<=pos and pos+n<=size,"Invalid DEFLATE back-reference")
     for _=1,n do buffer.writeu8(out,pos,buffer.readu8(out,pos-offset));pos+=1 end
    end
   end
  end
 until final==1
 assert(pos==size and math.ceil(bit/8)==start+len,"Incorrect decompressed length")
 return out
end
local crcTable={}
for i=0,255 do
 local v=i
 for _=1,8 do v=bit32.bxor(bit32.rshift(v,1),v%2==1 and 0xedb88320 or 0)end
 crcTable[i]=v
end
local function checksum(data)
 local v=0xffffffff
 for j=0,buffer.len(data)-1 do
  v=bit32.bxor(bit32.rshift(v,8),crcTable[bit32.bxor(v%256,buffer.readu8(data,j))])
 end
 return bit32.bnot(v)
end
function Archive.read(data)
 assert(#data<=64000000 and #data>=22,"Choose a .penpot file up to 64 MB")
 local src=buffer.fromstring(data)
 local function u(i)return buffer.readu32(src,i)end
 local function h(i)return buffer.readu16(src,i)end
 local e=#data-22
 while e>=math.max(0,#data-65557) and u(e)~=0x06054b50 do e-=1 end
 assert(e>=0 and u(e)==0x06054b50 and h(e+4)==0 and h(e+6)==0 and h(e+10)<=12000,"Choose a current Penpot ZIP export")
 local pos,total=u(e+16),0
 local names,pages,boards,manifest={},{},{}
 for ix=1,h(e+10)do
  if ix%100==0 then task.wait()end
  assert(pos+46<=e and u(pos)==0x02014b50 and h(pos+8)%2==0,"Invalid archive directory")
  local name=buffer.readstring(src,pos+46,h(pos+28))
  local start,len,size,op,crc=u(pos+42),u(pos+20),u(pos+24),h(pos+10),u(pos+16)
  pos+=46+h(pos+28)+h(pos+30)+h(pos+32)
  assert(not names[name] and not name:find("..",1,true) and not name:find("[:%z\\]") and name:sub(1,1)~="/","Unsafe or duplicate archive path")
  names[name]=true
  local file,page,id=name:match("^files/([%w-]+)/pages/([%w-]+)/([%w-]+)%.json$")
  if not file and name~="manifest.json" then continue end
  total+=size;assert(size<=4000000 and total<=48000000 and u(start)==0x04034b50 and (op==0 or op==8),"Unsupported or oversized entry")
  local offset=start+30+h(start+26)+h(start+28)
  assert(offset+len<=u(e+16) and (op==8 or len==size) and buffer.readstring(src,start+30,h(start+26))==name)
  local raw=if op==8 then inflate(src,offset,len,size) else buffer.fromstring(buffer.readstring(src,offset,len))
  assert(checksum(raw)==crc,"Archive checksum mismatch")
  local s=Http:JSONDecode(buffer.tostring(raw))
  if not file then manifest=s;continue end
  local key=file.."/"..page
  pages[key]=pages[key] or {}
  assert(s.id==id and not pages[key][id],"Invalid layer identity")
  pages[key][id]=s
  if s.type=="frame" and id~="00000000-0000-0000-0000-000000000000" then
   table.insert(boards,{name=s.name,id=id,file=file,page=page,map=pages[key],area=s.selrect.width*s.selrect.height})
  end
 end
 assert(manifest and manifest.version==1 and manifest.type=="penpot/export-files" and #boards>0,"No supported boards")
 table.sort(boards,function(a,b)if a.area~=b.area then return a.area>b.area end;return a.id<b.id end)
 return boards
end
local fonts={sourcesanspro="SourceSans",inter="BuilderSans",roboto="Roboto",arial="Arial",nunito="Nunito",ubuntu="Ubuntu",robotomono="RobotoMono",fredokaone="FredokaOne"}
local function text(s,n,warn)
 local runs,style={},nil
 local function collect(v,level)
  assert(level<=32 and #runs<10000)
  if v.type=="paragraph" and #runs>0 then table.insert(runs,"\n")end
  if v.text then
   if style and (v.fontSize~=style.fontSize or v.fontWeight~=style.fontWeight or v.fontFamily~=style.fontFamily)then warn("Mixed text uses its first style")end
   style=style or v;table.insert(runs,v.text)
  end
  for _,c in v.children or {}do collect(c,level+1)end
 end
 collect(s.content or {},0);style=style or {}
 local family=style.fontFamily or "Inter";local font=fonts[family:lower():gsub("%s","")]
 local m=(s.positionData or {})[1]
 n.fills=style.fills or n.fills
 n.text={value=table.concat(runs),family=family,robloxFamily=font or "BuilderSans",fontSubstituted=not font,size=tonumber(style.fontSize) or 16,weight=tonumber(style.fontWeight) or 400,italic=style.fontStyle=="italic",align=style.textAlign or "left",verticalAlign=s.content and s.content.verticalAlign,lineHeight=tonumber(style.lineHeight) or 1.2,letterSpacing=tonumber(style.letterSpacing) or 0,transform=style.textTransform or "none",measuredWidth=m and #s.positionData==1 and m.width or n.width,measuredHeight=m and #s.positionData==1 and m.height or n.height}
end
function Archive.convert(board,start)
 local seen,warnings,notes,count={},{},{},0
 local function warn(s)if not notes[s]then notes[s]=true;table.insert(warnings,s)end end
 local function visit(id,parent,depth)
  count+=1
  assert(count<=5000 and depth<=64 and not seen[id],"Repeated layer or oversized board");seen[id]=true
  local s=assert(board.map[id],"Missing layer "..id)
  local r=s.selrect;local kind=({frame="board",rect="rectangle",text="text",circle="ellipse",group="group"})[s.type]
  local reason=s.name.." needs rendered artwork. Use the helper's Design tools or live Penpot."
  assert(kind and not s.maskedGroup and not s.flipX and not s.flipY and (not s.blendMode or s.blendMode=="normal") and not (s.blur and not s.blur.hidden and s.blur.value~=0),reason)
  for _,shadow in s.shadow or {}do assert(shadow.hidden,reason)end
  if s.layout then warn("Layout uses saved positions. Check resizing.")end
  local rot=math.rad(parent and parent.rotation or 0)
  local p=parent and parent.selrect or r
  local dx,dy=r.x+r.width/2-p.x-p.width/2,r.y+r.height/2-p.y-p.height/2
  local n={id=id,name=s.name,type=kind,x=parent and dx*math.cos(rot)+dy*math.sin(rot)+(p.width-r.width)/2 or 0,y=parent and dy*math.cos(rot)-dx*math.sin(rot)+(p.height-r.height)/2 or 0,width=r.width,height=r.height,rotation=parent and (s.rotation or 0)-(parent.rotation or 0) or 0,visible=not s.hidden,opacity=s.opacity or 1,clip=kind=="board" and not s.showContent,radius=s.r1 or 0,radii={s.r1 or 0,s.r2 or 0,s.r3 or 0,s.r4 or 0},constraints={horizontal=s.constraintsH or "left",vertical=s.constraintsV or "top"},fills=s.fills or {},strokes=s.strokes or {},children={},button=false}
  if kind=="text" then text(s,n,warn)end
  assert(#n.fills<=1 and #n.strokes<=1,reason)
  for _,fill in n.fills do assert(not fill.fillImage and not fill.fillColorGradient,reason)end
  for _,stroke in n.strokes do assert(not stroke.strokeColorGradient and (not stroke.strokeStyle or stroke.strokeStyle=="solid"),reason)end
  if kind=="ellipse" then assert(math.abs(n.width-n.height)<.1,reason)end
  if s.r1~=s.r2 or s.r2~=s.r3 or s.r3~=s.r4 then warn("Individual corners use the first radius.")end
  if start then
   n.start=id==start
   for _,v in s.interactions or {}do
    if v.eventType=="click" and (v.actionType=="navigate" or v.actionType=="prev-screen")then
     assert(not n.route,"Ambiguous click action");n.button=true;n.route=v.actionType=="prev-screen" and "@back" or v.destination
    end
   end
  end
  for _,child in s.shapes or {}do table.insert(n.children,visit(child,s,depth+1))end
  return n
 end
 warn("Saved board uses native shapes and text. Review fonts and component content.")
 return {format="penpot-roblox",version=4,source={fileId=board.file,pageId=board.page,rootId=board.id},design=visit(board.id,nil,0),warnings=warnings,assets={},assetMap={},fontMap={}}
end
return Archive
