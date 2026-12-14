local Selection=game:GetService("Selection")

local offset=UDim2.fromOffset
local options={"hideRemoved","nativeGrids","generateRefs","force","responsive"}
local experiments={"clip","labels","outlines","spans","grow"}
local function enabled(keys,t)
 local n=0
 for _,k in keys do if t[k] then n+=1 end end
 return n
end
local function write(o,value,width)
 o.Text=tostring(value)
 if width then o.Size=offset(width,o.Size.Y.Offset)end
end
local function selectable(i)
 return i and (i==game.StarterGui or i:IsA("GuiObject") or i:IsA("ScreenGui") or i:IsA("SurfaceGui"))
end
local function list(ui,y,height,count,step)
 local l=Instance.new("ScrollingFrame")
 l.Name="Entries";l.Position=offset(83,y);l.Size=offset(320,height)
 l.BorderSizePixel=0;l.BackgroundTransparency=1;l.ScrollBarThickness=3
 l.ScrollingDirection=Enum.ScrollingDirection.Y
 l.ScrollingEnabled=count*step>height
 l.CanvasSize=offset(0,count*step);l.Parent=ui.page
 return l
end
return function(plugin,Importer,Assets,presentation)
 local config=presentation or {}
 local title=config.development and "Penpot Bridge Dev" or "Penpot Bridge"
 local toolbar,button,widget
 if config.host then widget=config.host else
  toolbar=plugin:CreateToolbar(title)
  button=toolbar:CreateButton(title,"Open "..title,"",title)
  widget=plugin:CreateDockWidgetPluginGuiAsync(config.development and "PenpotBridge.Dev.Boards" or "PenpotBridge.Boards",DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Float,config.development==true,false,420,564,320,420))
  widget.Title=title
  widget.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
  button.Click:Connect(function()widget.Enabled=not widget.Enabled end)
  widget:GetPropertyChangedSignal("Enabled"):Connect(function()button:SetActive(widget.Enabled)end)
  button:SetActive(widget.Enabled)
 end
 local render=require(script.Parent.BoardRenderer).create(widget,Importer)
 local state=require(script.Parent.BoardSession).new(plugin,Importer,Assets)
 local search=require(script.Parent.BoardSearch)
 local details=require(script.Parent.BoardDetails)
 local light=plugin:GetSetting("BridgeAppearance")=="light"
 local current,ui,cleanup,busy,closed,show,dispatch
 local function notify(t)
  local p=ui.page
  local old=p:FindFirstChild("Notice")
  if old then old:Destroy()end
  local bounds=game:GetService("TextService"):GetTextSize(t,13,Enum.Font.Roboto,Vector2.new(288,500))
  local height=math.clamp(bounds.Y+16,31,96)
  local width=math.clamp(bounds.X+26,100,320)
  local box=ui:box(0,0,width,height,ui.button,7)
  box.AnchorPoint=Vector2.new(.5,1)
  box.Position=UDim2.new(.5,33,1,-102)
  box.Name="Notice";box.ZIndex=20;box.Active=true
  Instance.new("UIStroke",box).Color=ui.line
  local msg=ui:label(10,4,width-20,height-8,t,13,false,box)
  msg.TextWrapped=true;msg.TextColor3=ui.fg;msg.TextXAlignment=Enum.TextXAlignment.Center
  ui:hit("dismiss",0,0,width,height,function()box:Destroy()end,box)
  task.delay(4,function()box:Destroy()end)
 end
 local function click(id,fn)
  if busy or closed then return end
  busy=true
  local ok,err=pcall(function()if fn then fn()else dispatch(id)end end)
  busy=false
  if not ok and not closed then
   local msg=tostring(err):gsub("^.-:%d+: ","")
   if current=="progress" then
    state:reset();state.failure=msg;show("failure")
   else notify(msg) end
   warn("[Penpot Bridge] "..msg)
   return false,msg
  end
  return true
 end
 local function footer()
  local status=state.token and "Connected" or "Offline"
  for i,r in ui.rows do
   local o=ui.refs[i]
   if o and r[3]==536 and r[2]>300 then
    o.Text=status;o.TextColor3=state.token and ui.good or ui.muted
    o.Size=offset(56,14)
   elseif o and r[3]==541 then o.BackgroundColor3=state.token and ui.good or ui.muted end
  end
 end
 local function collection(id)
  local inbox=id=="inbox"
  local rows={}
  if inbox then
   for _,b in state.boards do table.insert(rows,{b.name,"Revision "..b.revision,function()
    local path="/"..b.session.."/"..b.revision
    state:load(Assets.inbox(state:connect(),path),path);show("import")
   end})end
  else
   for k,v in Importer.getTemplates()do
    table.insert(rows,{k,v.instance:GetFullName(),function()
     Selection:Set({v.instance});state.mapping=k;show("map")
    end})
   end
   table.sort(rows,function(a,b)return a[1]<b[1]end)
  end
  local y,step=inbox and 162 or 279,inbox and 71 or 57
  if #rows==0 then
   ui:label(83,y,316,22,inbox and "No boards yet. Send a selection from Penpot." or "No templates mapped yet.")
   return
  end
  local l=list(ui,y,510-y,#rows,step)
  ui:box(0,0,320,#rows*step,ui.card,9,l)
  for j,entry in rows do
   local d=(j-1)*step
   if j>1 then ui:box(0,d,320,1,ui.line,0,l)end
   local first=inbox and 35 or 44
   for i=first,first+3 do
    local o=ui:layer(id,i,l,-83,d-y)
    if i==first+1 or i==first+2 then write(o,entry[i-first],inbox and 201 or 247)end
   end
   ui:hit("entry"..j,0,d,320,step,entry[3],l)
  end
 end
 local function canVerify()
  if not state.doc then return false end
  local key=state.doc.source.fileId.."/"..state.doc.source.rootId
  local obj=Selection:Get()[1]
  while obj do
   if obj:GetAttribute("P2R_Design")==key then return true end
   obj=obj.Parent
  end
  if state.last and state.last.Parent then return true end
  for _,child in state.target:GetChildren()do
   if child:GetAttribute("P2R_Design")==key then return true end
  end
  return false
 end
 local function openBoard(id)
  if cleanup then cleanup();cleanup=nil end
  current=id
  local empty=id=="review" and not state.plan or id=="verify" and not canVerify()
  local extra=details[id]
  local board=extra and extra[1] or id
  ui=render:open(board,light,click,function(i,r)
   if i<=27 or r[3]>=522 or r[2]<66 or r[3]<=50 then return true end
   if extra or empty then return false end
   if id=="templates" then return i<42 or i==58 end
   if id=="inbox" then return i<33 end
   if id=="verify" and ((i>=34 and i<=52) or i>=66) then return false end
   if id=="inspect" and (i==35 or i==37 or i>=42 and i<=46 or i==60)then return false end
   if id=="destination" and (i>=42 and i<=47 or i>=62) then return false end
   return true
  end)
  footer()
  if extra then
   local back=extra[2]
   if back then
    for i=28,31 do
     local o=ui:layer("source",i)
     if i==30 then
      write(o,back=="connection" and "Settings" or back:sub(1,1):upper()..back:sub(2),92)
      local hit=ui.page.Go_back
      local textWidth=game:GetService("TextService"):GetTextSize(o.Text,o.TextSize,o.Font,Vector2.new(1000,25)).X
      local width=math.max(hit.Size.X.Offset,o.Position.X.Offset-hit.Position.X.Offset+textWidth+7)
      hit.Size=offset(width,hit.Size.Y.Offset)
     elseif i==31 then write(o,extra[3],319)end
    end
   else ui:label(83,67,320,23,extra[3],19,true) end
   cleanup=extra[4](ui,state,show,dispatch,list)
   return
  end
  local a=ui.refs
  local d=state.doc
  if empty then
   local review=id=="review"
   ui:layer(id,28)
   ui:box(83,106,320,135,ui.card,9)
   ui:icon(id.."_24_18",230,126,25,25)
   local title=ui:label(93,161,300,17,review and "No design received" or "No import to verify",12,true)
   title.TextXAlignment=Enum.TextXAlignment.Center
   local hint=ui:label(128,183,230,36,review and "Receive a board or open a file to see its changes." or "Import a design first to check its layout and properties.")
   hint.TextWrapped=true;hint.TextXAlignment=Enum.TextXAlignment.Center
   ui:layer("import",61,nil,nil,nil,true)
   local action=ui:layer("import",62)
   action.Text=d and "Review import" or "Go to import"
   ui:layer("import",63)
   ui:hit(d and "review" or "import",83,470,320,38)
   return
  end
  if id=="import" then
   write(a[33],#state.boards>9 and "9+" or #state.boards,14)
   if d then
    write(a[40],d.design.name,222)
    write(a[41],state.count.." layers · "..#(d.assets or {}).." images",222)
   else
    for i=39,41 do a[i].Visible=false end
    ui:label(95,154,296,49,"Prepare a selection in Penpot and send it to Studio, or open a saved file.").TextWrapped=true
   end
   write(a[49],state.target:GetFullName(),249)
   write(a[54],enabled(options,state.options)==0 and "Default" or "Custom",46)
   write(a[59],enabled(experiments,state.flags).." of 5",38)
   if not d then
    a[61].BackgroundColor3=ui.button;a[62].TextColor3=ui.muted;a[63].ImageColor3=ui.muted
    for _,v in ui.page:GetChildren() do
     if v.Name=="Go_review" and v.Position.X.Offset==83 then v.Interactable=false end
    end
   end
  elseif id=="review" then
   local s=state.plan.stats
   write(a[33],d.design.name,164)
   a[34].TextSize=12;a[34].Position=offset(263,118);a[34].TextXAlignment=Enum.TextXAlignment.Right
   write(a[34],state.target:GetFullName(),128)
   for j,v in {s.added,s.updated,s.unchanged,s.removed}do
    for i=j*2+33,j*2+34 do
     a[i].Position=offset(95+(j-1)*74,a[i].Position.Y.Offset)
     a[i].Size=offset(72,a[i].Size.Y.Offset)
    end
    a[j*2+33].Text=tostring(v)
   end
   write(a[51],state.pending==0 and "No new uploads" or state.pending.." new uploads",230)
   write(a[56],#state.warnings..(#state.warnings==1 and " warning" or " warnings").." · "..s.conflicts.." protected properties",250)
   if s.classChanges>0 then write(a[64],"Review replacements ("..s.classChanges..")",265)end
  elseif id=="verify" then
   local report=state.report
   local first=report and report.issues[1]
   write(a[31],d.design.name,218)
   write(a[33],report and (report.errors.." issues · "..report.warnings.." warnings · "..report.notes.." notes · "..report.checks.." checks") or "Ready to check "..state.count.." layers.",296)
   local card=ui:layer("verify",34)
   local y=195
   local function add(from,to,h)
    if y>195 then ui:box(83,y,320,1,ui.line,0)end
    for i=from,to do a[i]=ui:layer("verify",i,nil,0,y-ui.rows[from][3])end
    y+=h
   end
   if first then
    add(35,39,56)
    write(a[37],first.name,245);write(a[38],first.message,245)
   end
   if report and state.revision then add(40,43,42)end
   add(44,47,42)
   card.Size=offset(320,y-195)
   if not report then write(a[54],"Run verification",255)end
  elseif id=="templates" or id=="inbox" then collection(id)
  elseif id=="connection" then
   write(a[31],state.token and "Connected" or "Offline",66)
   if not state.token then a[31].TextColor3=ui.muted;a[68].BackgroundColor3=ui.muted end
   write(a[37],state.uploads and "Enabled" or "Optional",230)
  elseif id=="destination" then
   a[33].Size=offset(320,99)
   local obj=Selection:Get()[1]
   write(a[40],selectable(obj) and obj:GetFullName() or "Use Explorer selection",249)
   write(a[41],"ScreenGui, SurfaceGui or UI container",249)
  elseif id=="settings" or id=="render" then
   local normal=id=="settings"
   for j,k in (normal and options or experiments) do
    local track,dot=a[33+j*4],a[65+j*2]
    if (normal and state.options or state.flags)[k] then
     track.BackgroundColor3=ui.accent;dot.BackgroundColor3=ui.ink
     dot.Position+=offset(11,0)
    end
   end
  elseif id=="inspect" then
   local build,release
   build,release=require(script.Parent.Inspector)(ui,Assets,function(o,fn)
    o.Activated:Connect(function()click(nil,fn)end)
   end,function()state:review();build(state.plan,state.token,true)end)
   cleanup=release;build(state.plan,state.token)
  end
 end
 show=function(id)
  openBoard(id)
  render:fit()
 end
 local routes={setup="setup",uploads="setup",github="github",download="download",compare="tools",archive="tools"}
 dispatch=function(id)
  if id=="search" then search(ui,function(key)task.defer(click,key)end,state)
  elseif id:match("^find%a+%d$") then
   show(id:sub(5,-2))
   local hit=ui.page["Go_flag"..id:sub(-1)]
   hit.RowWash.GroupTransparency=.88
   local line=ui:box(84,hit.Position.Y.Offset+12,3,hit.Size.Y.Offset-24,ui.fg,2)
   line.Name="SearchFocus"
  elseif id=="theme" then
   light=not light;plugin:SetSetting("BridgeAppearance",light and "light" or "dark");show(current)
  elseif id=="back" then show(details[current] and details[current][2] or current=="inspect" and "review" or "import")
  elseif id=="receive" then state:load(Assets.receive(state:connect()));show("import")
  elseif id=="review" then
   if state.doc and not (current=="inspect" and state.plan) then state:review()end
   show(id)
  elseif id=="ping" then
   local ok=pcall(function()state:ping()end)
   show("connection")
   local note=ui.refs[32]
   write(note,ok and "Connection checked just now" or "Start the local helper and try again.",296)
   note.TextColor3=ok and ui.good or ui.muted
   task.delay(4,function()
    if note.Parent then note.Text="127.0.0.1 · This computer";note.TextColor3=ui.muted end
   end)
  elseif id=="inbox" then state.boards=Assets.inbox(state:connect(),"").items;show(id)
  elseif routes[id] then state:open(routes[id])
  elseif id=="bundle" or id=="direct" then
   local file=game:GetService("StudioService"):PromptImportFileAsync({id=="bundle" and "json" or "penpot"})
   if not file then return end
   local raw=file:GetBinaryContents()
   if id=="bundle" then
    assert(#raw<=64000000,"Bundle exceeds 64 MB");state:load(raw);show("import")
   else
    state.saved=require(script.Parent.Archive).read(raw);show("saved")
   end
  elseif id=="dest0" or id=="dest1" then
   local target=id=="dest0" and game.StarterGui or Selection:Get()[1]
   assert(selectable(target),"Select a ScreenGui, SurfaceGui or UI object in Explorer.")
   state.target=target;state:reset();show("import")
  elseif id:match("^flag%d") then
   local exp=current=="render"
   state:toggle((exp and experiments or options)[tonumber(id:sub(5))+1],exp)
   show(current)
  elseif id=="progress" then
   if state.plan.stats.classChanges>0 and not state.options.allowClassChanges then show("approve");return end
   show("progress");state:apply(state.progress);show("complete")
  elseif id=="runverify" then if canVerify()then state:verify()end;show("verify")
  elseif id=="report" then state:send();notify("Refresh the Penpot inbox to view findings.")
  elseif id=="map" then state.mapping=nil;show(id)
  elseif id=="changes" or id=="images" or id=="warnings" or id=="inspect" then
   if not state.plan then state:review()end
   show(id)
  elseif id=="apply" or id=="nextlayer" then return
  else show(id) end
 end
 local input=game:GetService("UserInputService")
 render.root.InputBegan:Connect(function(event)
  if event.KeyCode~=Enum.KeyCode.Escape then return end
  local palette=ui.page:FindFirstChild("Palette")
  if palette then palette:Destroy();return end
  if details[current] and details[current][2] or table.find({"settings","render","source","destination","inbox","inspect"},current) then click("back")end
 end)
 local hotkey=input.InputBegan:Connect(function(key,used)
  if used or busy or key.KeyCode~=Enum.KeyCode.Slash or input:GetFocusedTextBox() or config.host or not widget.Enabled then return end
  if widget:GetAttribute("HasPointer") then click("search")end
 end)
 render.root.MouseEnter:Connect(function()widget:SetAttribute("HasPointer",true)end)
 render.root.MouseLeave:Connect(function()widget:SetAttribute("HasPointer",false)end)
 local function destroy()
  if closed then return end
  closed=true;hotkey:Disconnect()
  if cleanup then cleanup()end
  render:destroy()
  if toolbar then toolbar:Destroy();widget:Destroy()end
 end
 plugin.Unloading:Connect(destroy)
 show("import")
 if not config.host then task.spawn(function()
  pcall(function()state:ping()end)
  if not closed then
   if current=="connection" and not busy and not ui.page:FindFirstChild("Palette") then show("connection")end
   footer()
   if current=="import" then write(ui.refs[33],#state.boards>9 and "9+" or #state.boards,14)end
  end
 end)end
 return {root=render.root,widget=widget,state=state,go=click,show=show,destroy=destroy,loadDocument=function(v)state:load(v);show("import")end}
end
