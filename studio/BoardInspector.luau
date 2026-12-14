-- Inspect descriptors in the imported Inspect board. Never run design scripts.
return function(ui,Assets,bind,refresh)
 local Http=game:GetService("HttpService")
 local pane=ui.page
 local filter=ui:input(95,143,296,34,"Find a layer, property or preview")
 local title=ui.refs[34]
 title.Size=UDim2.fromOffset(296,18)
 local note=ui:label(100,233,286,100,"",12)
 note.TextWrapped=true;note.TextTruncate=Enum.TextTruncate.None
 local canvas=ui.refs[36]
 canvas.ClipsDescendants=true
 local input=ui:input(95,351,168,34,"Roblox asset ID")
 local action=ui:hit("apply",83,409,320,56)
 action.TextSize=15;action.Font=Enum.Font.SourceSansSemibold;action.TextColor3=ui.fg
 local nextRow=ui.page.Go_nextlayer
 local model={}
 function model:new(kind,parent,props)
  local o=Instance.new(kind)
  for k,v in props do o[k]=v end
  o.Parent=parent;return o
 end
 function model:connect(signal,fn)signal:Connect(fn)end
 local entries,index,resource,selected={},1
 local measures={}
 local fontRow={}
 for _,ix in {43,44,45,46,60}do fontRow[ix]=ui:layer("inspect",ix)end
 local function setFontRow(visible,on)
  for _,o in fontRow do o.Visible=visible end
  fontRow[46].BackgroundColor3=on and ui.accent or ui.line
  fontRow[60].BackgroundColor3=on and ui.ink or ui.muted
  fontRow[60].Position=UDim2.fromOffset(on and 378 or 367,432)
 end
 local hasPreview=false
 ui:hit("details",95,226,296,116,function()
  if hasPreview then canvas.Visible=not canvas.Visible;note.Visible=not canvas.Visible end
 end)
 local revision=0
 local function locked(obj,key)
  for field in (obj and obj:GetAttribute("P2R_Locks") or ""):gmatch("[^,%s]+")do
   if field=="*" or field==key then return true end
  end
 end
 local function clear()
  revision+=1
  canvas:ClearAllChildren();canvas.Visible=false
  if resource then resource:Destroy();resource=nil end
 end
 local function display()
  clear();hasPreview=false;setFontRow(false,false);note.Visible=true;input.Visible=false;input.Text="";action.Visible=false;selected=nil
  local list={}
  for _,e in entries do if e.name:lower():find(filter.Text:lower(),1,true)then table.insert(list,e)end end
  if index>#list then index=1 end
  local e=list[index];selected=e
  ui.refs[41].Visible=e~=nil and e.button~=nil
  nextRow.Visible=#list>1;ui.refs[38].Visible=#list>1;ui.refs[39].Visible=#list>1;ui.refs[40].Visible=#list>1;title.Text=e and index.." / "..#list.." · "..e.name or "No matches"
  note.Text=e and e.detail or ""
  if e then
   if e.button then action.Text=e.button;action.Visible=true end
   if e.render then e.render();hasPreview=canvas.Visible;note.Visible=not canvas.Visible end
   if e.fontChoice then
    action.Text=""
    setFontRow(true,e.fontChoice())
   end
   local x=input.Visible and 270 or 95
   nextRow.Position=UDim2.fromOffset(x,351);nextRow.Size=UDim2.fromOffset(391-x,34)
   ui.refs[39].Position=UDim2.fromOffset(input.Visible and 287 or 204,360)
   ui.refs[40].Position=UDim2.fromOffset(input.Visible and 354 or 267,361)
  end
 end
 bind(nextRow,function()index+=1;display()end)
 bind(action,function()if selected then selected.apply()end end)
 model:connect(filter.FocusLost,function()index=1;display()end)
 model:connect(pane:GetPropertyChangedSignal("Visible"),function()if pane.Visible then display()else clear()end end)
 local function add(name,detail,button,apply,render)
  local e={name=name,detail=detail,button=button,apply=apply,render=render};table.insert(entries,e);return e
 end
 local function build(plan,token,retain)
  clear();selected=nil;entries={};if not retain then index=1 end
  if not plan then measures={};filter.Text="";return end
  local d=plan.document
  local nodes,paths,names,oldNames,aliases,lockedFields={},{},{},{},{},{}
  local function claim(key,id)
   if key and key~="" and aliases[key]~=id then aliases[key]=aliases[key]==nil and id or false end
  end
  for id,obj in plan.index do
   local owner=id:match("^(.-)::") or id
   local fields=obj:GetAttribute("P2R_Locks")
   if fields and fields~="" then
    lockedFields[owner]=lockedFields[owner] or {}
    table.insert(lockedFields[owner],obj.Name.." · "..fields)
   end
   if not id:find("::",1,true)then
    oldNames[obj.Name]=oldNames[obj.Name]==nil and obj or false
    claim(obj:GetAttribute("P2R_Alias"),id)
   end
  end
  local function walk(n,path)
   claim(n.ref,n.id)
   names[n.name]=(names[n.name] or 0)+1;nodes[n.id]=n;paths[n.id]=path..n.name
   for _,c in n.children do walk(c,paths[n.id].." / ")end
  end
  walk(d.design,"")
  for _,r in plan.rows do
   if r.conflict and r.prop~="Image" then
    local entry
    entry=add("Property · "..r.object.Name.." · "..(r.field or r.prop),"Last: "..tostring(r.last or "unknown").."\nLocal: "..r.current.."\nDesign: "..r.incoming..(r.locked and "\nLocked" or ""),not r.locked and "Use Penpot once",function()
     r.accept=not r.accept;entry.button=r.accept and "Keep local instead" or "Use Penpot once";display()
    end)
   end
  end
  local missing,seen,reused,icons,cold=0,{},0,{},{}
  local count=0
  for _,a in d.assets or {}do
   local id=d.assetMap[a.key];local node=nodes[a.shapeId]
   if a.staticIcon and a.contentHash and not a.fallback and not a.generatedGlow and node and node.assetKey==a.key and not (node.slice or node.sampling or node.glow or node.atlas or node.alternate or node.rasterSubtree) and (a.width or 0)<=256 and (a.height or 0)<=256 then
    local hash=a.contentHash
    if not cold[hash] then cold[hash]=true;count+=1 end
    if id then reused+=1 else
     table.insert(icons,{key=a.key,hash=hash,node=node,asset=a})
     if not seen[hash] then seen[hash]=true;missing+=1 end
    end
   end
   local name=paths[a.shapeId] or a.name or a.key
   if node and node.atlas then add("Sheet · "..name,"Packed icon. Receive the original design to review individual images.");continue end
   add("Image · "..name,(a.width or "?").." × "..(a.height or "?").." · "..(id or "New upload").."\nOriginal pixels on left, mapping on right.","Set ID & review",function()
    Assets.override(d,a.key,input.Text~="" and "rbxassetid://"..input.Text or nil);refresh()
   end,function()
    input.Visible=true;canvas.Visible=true
    local left=model:new("ImageLabel",canvas,{BackgroundTransparency=1,Size=UDim2.fromScale(.48,1),ScaleType=Enum.ScaleType.Fit})
    if id then local right=left:Clone();right.Position=UDim2.fromScale(.52,0);right.Image=id;right.Parent=canvas end
    local ok=pcall(function()
     local w,h,b=Assets.pixels(d,a,token)
     if not left.Parent then return end
     resource=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(w,h)})
     resource:WritePixelsBuffer(Vector2.zero,Vector2.new(w,h),b);left.ImageContent=Content.fromObject(resource)
    end)
    if not ok and left.Parent then note.Text..="\nOriginal preview unavailable. Mapping still works."end
   end)
  end
  if count>0 then
   add("Sprite sheet estimate","Static icons · "..reused.." mapped · "..missing.." distinct missing\nUploads (separate / one sheet)\nCold "..count.." / 1 · Fully cached 0 / 0 · One edit 1 / 1\nOne edit replaces the whole sheet. "..(missing<2 and "Keep separate." or "Only missing icons are offered for packing."))
  end
  if #icons>=2 and token and not d.assetPayloads then
   local entries={}
   for _,v in icons do table.insert(entries,{key=v.key,hash=v.hash})end
   if #icons<=64 and missing>1 and #icons==missing then
    local confirmed=false
    add("Pack static icons",#icons.." opted-in icons. Separate by default.","Calculate sheet",function()
     local rev=revision
     local sheet=Assets.atlas(token,entries,confirmed)
     if rev~=revision then return end
     if not confirmed then
      note.Text=missing.." uploads → 1 · "..sheet.width.." × "..sheet.height.." px\n"..sheet.area.." source pixels → "..sheet.width*sheet.height.." pixels. One edit replaces the sheet."
      action.Text="Pack & review";confirmed=true;return
     end
     for _,v in icons do v.node.atlas=sheet.rects[v.key];v.asset.contentHash=sheet.hash end
     refresh()
    end,function()confirmed=false end)
   end
  end
  for _,i in plan.items do
   local n=nodes[i.id]
   local a=i.attributes or {}
   if a.P2R_BaseArt and a.P2R_BaseArt~="" then
    local base=a.P2R_BaseArt
    local alt=a.P2R_Alternate
    local fixed=locked(i.existing,"Image")
    if fixed then base=i.existing.Image end
    add("Artwork · "..paths[i.parent],fixed and "Image locked · keeping local art" or alt=="" and "Alternate not mapped · showing base" or "Base / alternate · original and stretched",nil,nil,function()
     canvas.Visible=true
     for j,image in {base,fixed and base or alt~="" and alt or base}do
      for row,w in {1,1.6}do
       local p=i.props
       local scale=math.min(56/nodes[i.parent].height,canvas.AbsoluteSize.X*.46/nodes[i.parent].width/1.6)
       model:new("ImageLabel",canvas,{BackgroundTransparency=1,Image=image,ScaleType=p.ScaleType,SliceCenter=p.SliceCenter,SliceScale=p.SliceScale,Position=UDim2.fromScale((j-1)*.5,(row-1)*.5),Size=UDim2.fromOffset(nodes[i.parent].width*scale*w,nodes[i.parent].height*scale)})
      end
     end
    end)
   end
   if n and n.text and not n.visualSuppressed and not n.assetKey and not n.text.runs and i.props.Text then
    local p=i.props
    local choice=add((p.Text:find("\n") and "Multiline · " or "Text · ")..paths[n.id],n.width.." × "..n.height.." · Current / Builder Sans","Toggle Builder Sans & review",function()
     local fonts=plan.options.fonts;fonts[n.id]=not fonts[n.id];refresh()
    end,function()
     canvas.Visible=true
     for j,font in {p.FontFace,Font.fromEnum(Enum.Font.BuilderSans)}do
      local l=model:new("TextLabel",canvas,{Size=UDim2.fromOffset(n.width,n.height),Position=UDim2.fromOffset(0,(j-1)*60),Text=p.Text,TextSize=p.TextSize,FontFace=font,TextXAlignment=p.TextXAlignment,TextYAlignment=p.TextYAlignment,TextWrapped=true,LineHeight=p.LineHeight,TextColor3=Color3.new(1,1,1),BackgroundColor3=Color3.fromRGB(54,54,60)})
      task.wait()
      if not l.Parent then return end
      local key=Http:JSONEncode({p.Text,font.Family,font.Weight.Name,font.Style.Name,p.TextSize,p.LineHeight,n.width,n.height})
      if not measures[key]then
       local q=Instance.new("GetTextBoundsParams");q.Font=font;q.Text=p.Text;q.Size=p.TextSize;q.Width=1000000
       local ok,size=pcall(function()return game:GetService("TextService"):GetTextBoundsAsync(q)end);q:Destroy()
       if not l.Parent then return end
       measures[key]=tostring(l.TextBounds)..(ok and size.X>n.width and " · may wrap" or "")..(l.TextFits and " fits" or " · check overflow")
      end
      note.Text..="\n"..measures[key]
     end
    end)
    choice.fontChoice=function()return plan.options.fonts[n.id]end
   end
   if i.fields then for field,value in i.fields do add("Template · "..paths[i.id].." / "..field,value)end end
   if i.kind=="add" and n then
    local old=oldNames[i.props.Name]
    if old and names[n.name]==1 and not plan.wanted[old:GetAttribute("P2R_Id")] and not old:GetAttribute("P2R_Stale") and old.ClassName==i.class and old.Parent==plan.index[i.parent]then
     local id=old:GetAttribute("P2R_Id")
     local alias=old:GetAttribute("P2R_Alias")
     if aliases[alias]~=false and aliases[n.ref]~=false then
      local locks=lockedFields[id] or {}
      add("Possible replacement · "..i.props.Name,"Read only · "..id.." → "..i.id.."\nParent: "..old.Parent.Name.." · References: "..(alias and alias~="" and alias or "none").." → "..(n.ref or "none").."\nLocks: "..(#locks>0 and table.concat(locks,", ") or "none").."\nNo IDs will change.")
     end
    end
   end
  end
  local function preview(values,palette,screen)
   canvas.Visible=true
   local rev=revision
   task.wait();if rev~=revision or not pane.Visible then return end
   local root=screen or d.design
   local scene=model:new("Frame",canvas,{Size=UDim2.fromOffset(root.width,root.height),BackgroundTransparency=1})
   model:new("UIScale",scene,{Scale=math.min(1,canvas.AbsoluteSize.X/root.width,128/root.height)})
   local made,found={},{}
   local notes={}
   for _,i in plan.items do
    if i.class:find("Script") or not (made[i.parent] or i.id==root.id or not screen and not i.parent)then continue end
    local obj=Instance.new(i.class)
    for k,v in i.props do obj[k]=v end
    if screen and i.id==screen.id then obj.AnchorPoint=Vector2.zero;obj.Position=UDim2.new();obj.Size=UDim2.fromScale(1,1);obj.Visible=true end
    made[i.id]=obj;obj.Parent=made[i.parent] or scene
    local n=nodes[i.id]
    local alias=n and n.ref
    if alias and values[alias] and obj:IsA("TextLabel") and not obj.RichText then
     found[alias]=true;obj.Text=values[alias]
    end
    if i.template then
     for _,child in i.template:GetDescendants()do
      local key=child:GetAttribute("BridgeSlot")
      if key and child:IsA("TextLabel") and not child.RichText then
       local l=Instance.new("TextLabel")
       for _,k in {"Position","Size","AnchorPoint","FontFace","TextSize","TextColor3","TextXAlignment","TextYAlignment","TextWrapped","BackgroundTransparency"}do l[k]=child[k]end
       l.Text=values[key] or i.fields[key] or child.Text;l.Parent=obj;found[key]=true
       if values[key] and not l.TextFits then table.insert(notes,obj.Name.." / "..key.." overflows")end
      end
     end
    end
    if palette then
     local owner=nodes[i.parent]
     if obj:IsA("ImageLabel") and not (owner and owner.tintColor)then table.insert(notes,(n and n.name or obj.Parent.Name).." · painted")end
     for _,b in Http:JSONDecode((i.attributes or {}).P2R_ThemeTargets or "[]")do
      local prop=b.property;local v=palette[(d.tokens.bindingNames or {})[b.token] or b.token]
      if v and v.type=="color" and typeof(obj[prop])=="Color3" then
       local lock=locked(i.existing,prop)
       local before=obj[prop]
       obj[prop]=lock and i.existing[prop] or Color3.fromHex(v.value)
       table.insert(notes,obj.Name.." · "..prop..(lock and " locked" or before==obj[prop] and " unchanged" or " changed"))
      end
     end
    end
   end
   task.wait();if not scene.Parent then return end
   for alias in values do if not found[alias]then table.insert(notes,"Missing text reference "..alias)end end
   for id,obj in made do
    if not nodes[id] or not values[nodes[id].ref] or not obj:IsA("TextLabel") then continue end
    if not obj.TextFits then table.insert(notes,obj.Name.." overflows")end
    local pos,size=obj.AbsolutePosition,obj.AbsoluteSize
    for _,other in obj.Parent:GetChildren() do
     if other==obj or not other:IsA("GuiObject") or not other.Visible then continue end
     local q,z=other.AbsolutePosition,other.AbsoluteSize
     if pos.X<q.X+z.X and q.X<pos.X+size.X and pos.Y<q.Y+z.Y and q.Y<pos.Y+size.Y then
      table.insert(notes,obj.Name.." overlaps "..other.Name);break
     end
    end
   end
   note.Text..="\n"..table.concat(notes," · ",1,math.min(8,#notes))..(#notes>8 and " · +"..(#notes-8).." more" or "")
  end
  for _,sample in {{"Normal","Level 8","$240"},{"Long","Level 100","$9,999,999"},{"Complete","MAX","Owned"}}do
   add("Sample · "..sample[1],sample[2].." · "..sample[3],nil,nil,function()preview({Title=sample[2],Price=sample[3]})end)
  end
  if d.tokens then
   local screens,labels={},{}
   for _,n in d.design.children do if n.type=="board" then table.insert(screens,n)end end
   if #screens<2 then screens={d.design}end
   for _,t in d.tokens.themes do labels[t.id]=t.name end
   for key,palette in d.tokens.palettes do
    for _,screen in screens do
     add("Theme · "..(labels[key] or key).." · "..screen.name,"Native colors · preview only",nil,nil,function()preview({},palette,screen~=d.design and screen or nil)end)
    end
   end
  end
  if pane.Visible then display()end
 end
 return build,function()clear()end
end
