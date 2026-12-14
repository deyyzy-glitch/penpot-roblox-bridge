-- Optional conversions only. Keep the received document and its original artwork.
local E={}
local Encoding=game:GetService("EncodingService")
function E.unpack(envelope)
 if envelope.format~="penpot-bridge-packed" then return envelope end
 assert(envelope.version==1,"Unknown packed bundle")
 local d=envelope.document
 local total,encoded=0,0
 for hash,p in d.assetPayloads do
  local w,h=p.width,p.height
  assert(type(w)=="number" and type(h)=="number" and w%1==0 and h%1==0 and w>=1 and w<=1024 and h>=1 and h<=1024,"Invalid pixel dimensions")
  local size=4*w*h
  total+=size;encoded+=#p.pixels
  assert(total<=44000000 and encoded<=60000000 and #p.pixels<=4*math.ceil(size/3),"Packed bundle exceeds size limit")
  local b=Encoding:Base64Decode(buffer.fromstring(p.pixels))
  if p.codec=="zstd" then
   assert(Encoding:GetDecompressedBufferSize(b,Enum.CompressionAlgorithm.Zstd)==size,"Invalid declared decompressed size")
   b=Encoding:DecompressBuffer(b,Enum.CompressionAlgorithm.Zstd)
  else assert(p.codec=="raw","Unknown pixel codec")end
  assert(buffer.len(b)==size,"Incomplete pixels")
  local digest=Encoding:ComputeStringHash("["..w..","..h.."]"..buffer.tostring(b),Enum.HashAlgorithm.Sha256)
  assert(hash==(digest:gsub(".",function(c)return string.format("%02x",string.byte(c))end)),"Pixel hash mismatch")
  p.pixels=buffer.tostring(Encoding:Base64Encode(b));p.codec=nil
 end
 for _,asset in d.assets do assert(asset.contentHash and d.assetPayloads[asset.contentHash],"Missing packed pixels")end
 return d
end

local function linear(g)
 if not g or g.type~="linear" or g.startX~=0 or g.endX~=1 or g.startY~=.5 or g.endY~=.5 or #g.stops<2 or #g.stops>20 then return false end
 local last=-1
 for _,stop in g.stops do
  if type(stop.offset)~="number" or stop.offset<=last or stop.offset>1 or stop.offset<0 or not stop.color:match("^#%x%x%x%x%x%x$") or (stop.opacity or 1)<0 or (stop.opacity or 1)>1 then return false end
  last=stop.offset
 end
 return g.stops[1].offset==0 and last==1
end
local function hasInput(n)
 if n.button or n.scroll or n.template or n.behavior and (n.behavior.action or "")~="" then return true end
 for _,c in n.children do if hasInput(c)then return true end end
 return false
end
local function nearCorner(n)
 if not n.clip or n.rotation~=0 or (n.radius or 0)<=0 or n.button or n.scroll or n.layout or n.grid then return false end
 local r=n.radius
 for _,c in n.children do
  if c.visible~=false and (c.x<r or c.x+c.width>n.width-r) and (c.y<r or c.y+c.height>n.height-r)then return true end
 end
 return false
end
function E.adjust(source,flags)
 if not(flags.labels or flags.outlines or flags.grow or flags.clip or flags.spans)then return source end
 local d=table.clone(source)
 local removed={}
 d.warnings=table.clone(d.warnings or {})
 local function walk(old)
  local n=table.clone(old)
  n.children={}
  for _,c in old.children do table.insert(n.children,walk(c))end
  if n.visualSuppressed or n.importMode=="image" or n.rasterSubtree or n.smooth or n.glow or n.slice or n.atlas or n.alternate then return n end
  local f=(n.fills or {})[1]
  local t=n.text
  local stroke=(n.strokes or {})[1]
  local gradient=flags.labels and t and not t.runs and not n.button and not stroke and t.align=="center" and not t.value:find("\n") and (t.measuredWidth or math.huge)<=n.width and (t.measuredHeight or math.huge)<=n.height and f and linear(f.fillColorGradient) and not (n.tokens and n.tokens.fill)
  local outline=flags.outlines and n.type=="rectangle" and #(n.strokes or {})==1 and stroke.strokeAlignment=="inner" and not stroke.strokeImage and not (n.tokens and n.tokens.strokeColor) and linear(stroke.strokeColorGradient)
  if (gradient or outline) and n.rotation==0 and n.assetKey and n.livePaint and #(n.fills or {})<=1 and #n.children==0 then
   removed[n.assetKey]=true
   n.assetKey=nil;n.rasterSurface=false;n.rasterOpacityBaked=false
   if gradient then n.upgradedGradient=true;d.version=math.max(6,d.version)
   else
    local s=table.clone(stroke);s.strokeColor="#ffffff";s.strokeColorGradient=nil;n.strokes={s}
   end
   table.insert(d.warnings,n.name.." · Experimental live gradient. Check the full box at game size.")
  end
  if flags.clip and not n.assetKey and not n.nativeGroup and nearCorner(n)then
   if hasInput(n)then
    table.insert(d.warnings,n.name.." · Kept ordinary clipping. Rounded corners would hide part of a rectangular click target.")
   else
    n.nativeGroup=true;table.insert(d.warnings,n.name.." · CanvasGroup clips artwork only. Button hit areas remain rectangular.")
   end
  end
  if flags.grow and n.layout and n.layout.growable and n.layout.dir=="column" and n.layout.wrap~="wrap" and not n.assetKey then n.layout=table.clone(n.layout);n.layout.native=true end
  return n
 end
 d.design=walk(source.design)
 d.assets={}
 for _,a in source.assets or {}do if not removed[a.key]then table.insert(d.assets,a)end end
 return d
end

-- Grid positions are one-based in Penpot. Require both the declared span and measured box.
function E.spans(n)
 local g=n.grid
 if not g or not g.spans or #g.spans~=#n.children or g.columns*g.rows>5000 or g.columns<1 or g.rows<1 then return end
 local col,row=g.columns,g.rows
 local top,right,bottom,left=table.unpack(g.padding)
 local gap,gy=g.columnGap,g.rowGap
 local cw=(n.width-left-right+gap)/col
 local rh=(n.height-top-bottom+gy)/row
 if cw<=gap or rh<=gy then return end
 local children,used,result={},{},{}
 for _,c in n.children do children[c.id]=c end
 for _,v in g.spans do
  local c=children[v.id]
  if not c or result[v.id] or c.rotation~=0 then return end
  local x,y,w,h=v.x,v.y,v.w,v.h
  for _,k in {"x","y","w","h"}do if type(v[k])~="number" or v[k]%1~=0 or v[k]<1 then return end end
  if x+w-1>col or y+h-1>row then return end
  for j=y,y+h-1 do for i=x,x+w-1 do
   local k=j*col+i;if used[k]then return end;used[k]=true
  end end
  if math.abs(c.x-left-(x-1)*cw)>.1 or math.abs(c.y-top-(y-1)*rh)>.1 or math.abs(c.width-w*cw+gap)>.1 or math.abs(c.height-h*rh+gy)>.1 then return end
  local a,b,u,z=(x-1)/col,(y-1)/row,w/col,h/row
  -- UDim truncates fractional offsets. Round shared boundaries once so a
  -- multi-track card and the next card still leave exactly the declared gap.
  local dx,dy=gap-left-right,gy-top-bottom
  local ox,oy=math.round(a*dx),math.round(b*dy)
  result[v.id]={Position=UDim2.new(a,left+ox,b,top+oy),Size=UDim2.new(u,math.round((a+u)*dx)-ox-gap,z,math.round((b+z)*dy)-oy-gy)}
 end
 return result
end
-- Avoid partially reflowing a grid around protected local geometry.
function E.guard(d,items,target,wrapper,warnings,locked,signature,decode,force)
 local existing,groups={},{}
 for _,item in items do
  if item.span then groups[item.span]=true end
  if item.id==d.design.id and d.design.rotation~=0 and target and target:IsA("GuiObject") and math.abs(target.AbsoluteRotation)>.01 then
   item.props.Rotation=0
   table.insert(warnings,"Kept the original placement because the destination is already rotated.")
  end
 end
 if not wrapper or not next(groups)then return end
 for _,i in wrapper:GetDescendants()do
  local id=i:GetAttribute("P2R_Id")
  if id and i:GetAttribute("P2R_Source")==wrapper:GetAttribute("P2R_Design") and not i:GetAttribute("P2R_Retired")then existing[id]=i end
 end
 for _,item in items do
  local i=existing[item.id]
  if i and item.span and i:IsA("GuiObject") then
   local last=decode(i:GetAttribute("P2R_Last"))
   for _,k in {"Position","Size"}do
    if (locked(i,k) or (not force and last[k] and last[k]~=signature(i[k]))) and i[k]~=item.props[k] then
     if groups[item.span]then table.insert(warnings,"Protected grid geometry on "..i.Name..". Keeping measured positions.")end
     groups[item.span]=false
    end
   end
  end
 end
 for _,item in items do
  if item.span and not groups[item.span]then
   item.props.Size=item.beforeSize;item.props.Position=item.beforePosition
  end
 end
end
function E.canvas(host)
 if host.SizingMode==Enum.SurfaceGuiSizingMode.FixedSize then return host.CanvasSize end
 local part=host.Adornee or host.Parent
 assert(part and part:IsA("BasePart"),"SurfaceGui needs a part or Adornee for density sizing")
 local v=part.Size
 local f=host.Face.Name
 local size=if f=="Top" or f=="Bottom" then Vector2.new(v.X,v.Z) elseif f=="Left" or f=="Right" then Vector2.new(v.Z,v.Y) else Vector2.new(v.X,v.Y)
 return size*host.PixelsPerStud
end
function E.decorate(original,d,flags,host,items,add,warnings,Gradient)
 local map={}
 for _,i in items do map[i.id]=i end
 local function visit(n,old,parent)
  local i=map[n.id]
  if i and flags.outlines and old.assetKey and not n.assetKey and not n.text then
   local g=old.strokes[1].strokeColorGradient
   local props=assert(Gradient.geometry(g,n.width,n.height))
   props.Name="Outline gradient";props.Enabled=true;props.Color,props.Transparency=Gradient.sequences(g.stops)
   add(n.id.."::strokeGradient",n.id.."::stroke","UIGradient",props)
  end
  if i and flags.grow and parent and parent.layout and parent.layout.native and parent.layout.growable and n.layoutChild and n.layoutChild.verticalSizing=="auto" and i.class=="TextLabel" and not n.assetKey and not n.text.runs then
   i.props.AutomaticSize=Enum.AutomaticSize.Y;i.props.Size=UDim2.fromOffset(n.width,n.height)
  end
  if flags.spans and n.grid and n.grid.spans then
   local positions=E.spans(n)
   if positions then
    local function resize(obj,p)
     obj.span=n.id;obj.beforePosition=obj.props.Position;obj.beforeSize=obj.props.Size
     obj.props.Position=p.Position;obj.props.Size=p.Size
    end
    if not parent and i and host and host:IsA("GuiObject") then
     resize(i,{Position=i.props.Position,Size=UDim2.fromScale(1,1)})
    end
    for id,p in positions do
     local obj=map[id];if obj then resize(obj,p)end
    end
    table.insert(warnings,n.name.." · Fixed-track spans. Check the narrowest parent.")
   else table.insert(warnings,n.name.." · Ambiguous grid. Keeping measured positions.")end
  end
  for k,c in n.children do visit(c,old.children[k],n)end
 end
 visit(d.design,original.design)
 if host and host:IsA("SurfaceGui")then
  local root=d.design;local p=map[root.id].props
  local size=E.canvas(host)
  assert(size.X>0 and size.Y>0 and root.width>0 and root.height>0,"Cannot resolve canvas size")
  local scale=math.min(size.X/root.width,size.Y/root.height)
  p.Size=UDim2.fromOffset(root.width,root.height);p.AnchorPoint=Vector2.new(.5,.5);p.Position=UDim2.fromScale(.5,.5)
  add(root.id.."::surfaceFit",root.id,"UIScale",{Name="Surface fit",Scale=scale})
  table.insert(warnings,string.format("%s · %.0f × %.0f · fit %.3f · aspect %.2f / %.2f. Check PlayerGui, Adornee and CanQuery for input.",host.Face.Name,size.X,size.Y,scale,root.width/root.height,size.X/size.Y))
  local part=host.Adornee or host.Parent
  if not part or not part:IsA("BasePart") then table.insert(warnings,"SurfaceGui needs a BasePart Adornee to display.")
  elseif not part.CanQuery then table.insert(warnings,"Target part has CanQuery off. Pointer input may not reach this kiosk.")end
  if not host:IsDescendantOf(game.StarterGui) and not host:FindFirstAncestorWhichIsA("PlayerGui")then table.insert(warnings,"World sign only. For input put the SurfaceGui in StarterGui with an Adornee.")end
  if not host.Enabled then table.insert(warnings,"SurfaceGui is disabled.")end
 end
end
-- Focus belongs to the game unless this panel explicitly opts in.
E.focus=[=[
local gui=game:GetService("GuiService")
local input=game:GetService("UserInputService")
local openers={}
local function toggle(root,panel,button,opening,owned)
 local selected=gui.SelectedObject
 local function valid(obj)
  if not obj or not obj:IsA("GuiButton") or not obj.Selectable or not obj.Active or not owned(obj)then return false end
  while obj do
   if obj:IsA("GuiObject") and (not obj.Visible or not obj.Interactable)
     or obj:IsA("CanvasGroup") and obj.GroupTransparency>=1
     or obj:IsA("LayerCollector") and not obj.Enabled then return false end
   obj=obj.Parent
  end
  return true
 end
 local controller=input.PreferredInput==Enum.PreferredInput.Gamepad and not input:GetFocusedTextBox()
 local restore=openers[panel]
 if not opening then
  openers[panel]=nil
  -- Hiding the selected button first lets Studio pick an unrelated sibling.
  if controller and selected==button then gui.SelectedObject=nil end
 end
 panel.Visible=opening
 if not controller or selected~=button then return end
 if opening then openers[panel]=button end
 task.defer(function()
  game:GetService("RunService").Heartbeat:Wait()
  if not panel.Parent or panel.Visible~=opening or input:GetFocusedTextBox() or input.PreferredInput~=Enum.PreferredInput.Gamepad then return end
  if gui.SelectedObject and gui.SelectedObject~=button then return end
  if opening then
   local entry=panel:GetAttribute("BridgeEntry")
   local first
   for _,i in panel:GetDescendants()do
    if valid(i)then
     first=first or i
     if entry and i:GetAttribute("P2R_Id")==entry then first=i;break end
    end
   end
   if first then gui.SelectedObject=first end
  elseif valid(restore)then gui.SelectedObject=restore
  elseif gui.SelectedObject==button then gui.SelectedObject=nil end
 end)
end
]=]
-- One explicit group. Use source IDs so order and display names are irrelevant.
function E.tabs(d,items,add,warnings)
 assert(d.options and d.options.behaviors and #d.tabs>=2 and #d.tabs<=100,"Invalid tab group")
 local map,used,first={},{},0
 for _,i in items do map[i.id]=i end
 for _,t in d.tabs do
  local a,b=map[t.button],map[t.page]
  assert(a and b and a~=b and not used[a.id] and not used[b.id] and type(t.first)=="boolean","Duplicate or missing tab")
  assert((a.class=="TextButton" or a.class=="ImageButton") and a.parent and b.parent==d.design.id and b.class=="Frame","Choose a button and a direct page frame")
  assert((a.attributes.P2R_Action or "")=="" and (a.attributes.P2R_Route or "")=="" and (b.attributes.P2R_Panel or "")=="" and not b.attributes.P2R_Screen,"Tab behavior conflict")
  used[a.id]=true;used[b.id]=true
  if t.first then first+=1 end
  b.props.Visible=t.first
  table.insert(warnings,a.props.Name.." → "..b.props.Name..(t.first and " (default tab)" or " (tab)"))
 end
 assert(first==1,"Choose one default tab")
 for _,t in d.tabs do
  local obj=map[t.button]
  while obj.parent do obj=map[obj.parent];assert(not used[obj.id],"Place tabs outside page content")end
 end
 add(d.design.id.."::tabs",nil,"LocalScript",{Name="Penpot Tabs",Disabled=false,Source=[=[
local root=script.Parent
local pairs=game:GetService("HttpService"):JSONDecode(script:GetAttribute("P2R_Tabs"))
local function owned(obj)
 if not obj or obj:GetAttribute("P2R_Source")~=root:GetAttribute("P2R_Design") then return false end
 while obj and obj~=root do
  if obj:GetAttribute("P2R_Retired") or obj:GetAttribute("P2R_Stale") or obj:GetAttribute("P2R_Design")then return false end
  obj=obj.Parent
 end
 return obj==root
end
local index={}
for _,obj in root:GetDescendants()do
 local key=obj:GetAttribute("P2R_Id")
 if key and owned(obj)then if index[key]then return end;index[key]=obj end
end
local function valid()
 for _,t in pairs do
  local a,b=index[t.button],index[t.page]
  if not owned(a) or not owned(b) or not a:IsA("GuiButton") or not b:IsA("Frame")then return false end
  for k in (b:GetAttribute("P2R_Locks") or ""):gmatch("[^,%s]+")do if k=="Visible" or k=="*" then return false end end
 end
 return true
end
if not valid()then warn("Review Penpot tab links or visibility locks");return end
for _,t in pairs do
 index[t.button].Activated:Connect(function()
  if not valid()then return end
  for _,p in pairs do index[p.page].Visible=p.page==t.page end
 end)
end
]=]},{P2R_Tabs=game:GetService("HttpService"):JSONEncode(d.tabs)})
end
return E
