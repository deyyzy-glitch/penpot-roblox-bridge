local Selection=game:GetService("Selection")
local Tools=require(script.Parent.GameTools)
local Http=game:GetService("HttpService")
local offset=UDim2.fromOffset
local function row(ui,y,title,fn)
 local box=ui:layer("import",42,nil,-12,y-216,true)
 box.Size=offset(320,34)
 local label=ui:label(95,y,292,34,title,12,true)
 label.TextXAlignment=Enum.TextXAlignment.Center
 ui:hit(title,83,y,320,34,fn)
end
local function primary(ui,title,fn)
 ui:layer("import",61,nil,nil,nil,true)
 local text=ui:layer("import",62)
 text.Text=title;text.Size=offset(270,16)
 ui:layer("import",63)
 ui:hit("confirm",83,470,320,38,fn)
end
local function entry(ui,y,title)
 ui:layer("inspect",32,nil,0,y-143)
 return ui:input(95,y,296,34,title)
end
local function paragraph(ui,y,value,h)
 local l=ui:label(83,y,320,h or 80,value,12)
 l.TextWrapped=true;l.TextYAlignment=Enum.TextYAlignment.Top
 return l
end
local function rows(ui,list,items,h,y)
 y=y or 146
 local step=h or 56
 local l=list(ui,y,455-y,#items,step)
 if #items>0 then ui:box(0,0,315,#items*step,ui.card,9,l)end
 for j,v in items do
  local top=(j-1)*step
  if j>1 then ui:box(0,top,315,1,ui.line,0,l)end
  local heading=ui:label(12,top+6,282,17,v[1],12,true,l)
  local note=ui:label(12,top+24,284,step-34,v[2] or "",12,false,l)
  note.TextWrapped=true;note.TextYAlignment=Enum.TextYAlignment.Top
  if v[3] then
   ui:icon("next",290,top+step/2-11,14,17,ui.muted,l)
   ui:hit("row"..j,0,top,315,step,v[3],l)
  end
 end
end
local function record(label,fn)
 local history=game:GetService("ChangeHistoryService")
 local id=assert(history:TryBeginRecording("BridgeAction",label),"Another Studio operation is active.")
 local ok,err=pcall(fn)
 history:FinishRecording(id,ok and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
 if not ok then error(err)end
end
local function save(obj)
 record("Create Bridge template",function()obj.Parent=game.ServerStorage end)
 Selection:Set({obj})
end
local detail={}
detail.changes={"review","review","Layer changes",function(ui,s,show,dispatch,list)
 local plan=s.plan
 local items={}
 for _,replace in {true,false}do
  for _,c in plan.changes do
   if (c.action=="class")~=replace then continue end
   local id=plan.index[c.id] and c.id or c.parent
   local obj=id and plan.index[id]
   table.insert(items,{(replace and "Replace" or c.action).." · "..c.name,obj and (id==c.id and "Select object" or "Select parent") or "New in this import",obj and function()
    assert(obj:IsDescendantOf(plan.wrapper) and obj:GetAttribute("P2R_Id")==id and obj:GetAttribute("P2R_Source")==plan.key and not obj:GetAttribute("P2R_Retired"),"Review the design again.")
    Selection:Set({obj})
   end})
   if #items>=200 then break end
  end
  if #items>=200 then break end
 end
 if #items==0 then paragraph(ui,150,"No layer changes.")end
 if #plan.changes>#items then paragraph(ui,470,"Showing the first 200 changes, with replacements first.",42)end
 rows(ui,list,items)
end}
detail.images={"review","review","Image assets",function(ui,s,show,dispatch,list)
 local q=s.plan.quality
 local items={{s.pending.." new uploads",q.native.." native layers · "..q.images.." image surfaces · "..q.smoothed.." smoothed"},
 {"Import quality",q.covered.." covered layers · "..q.fonts.." substituted fonts · "..q.layouts.." layouts"}}
 for i,v in q.items do
  if i>150 then break end
  table.insert(items,{v.name,v.detail})
 end
 rows(ui,list,items,76)
 primary(ui,"Inspect & adjust",function()dispatch("inspect")end)
end}
detail.warnings={"review","review","Review warnings",function(ui,s,show,dispatch,list)
 local items={{s.plan.stats.conflicts.." protected properties",#s.warnings==0 and "No additional warnings." or "Review these before importing."}}
 for _,w in s.warnings do table.insert(items,{"Warning",w})end
 rows(ui,list,items,108)
end}
detail.approve={"review","review","Review replacements",function(ui,s,show,dispatch,list)
 local items={}
 for _,v in s.plan.items do
  if v.kind=="class" then table.insert(items,{v.props.Name,v.existing.ClassName.." → "..v.class..(v.template and " · Updated template" or "")})end
 end
 paragraph(ui,144,"These objects will be replaced. References to old instances may break.",50)
 rows(ui,list,items,58,197)
 primary(ui,"Approve and import",function()s.options.allowClassChanges=true;dispatch("progress")end)
end}
detail.findings={"verify","verify","Verification findings",function(ui,s,show,dispatch,list)
 local items={}
 if s.report then
  for ix,v in s.report.issues do
   if ix>150 then break end
   table.insert(items,{v.level.." · "..v.name,v.message,v.instance and function()
    assert(v.instance.Parent,"Verify again to locate this object.");Selection:Set({v.instance})
   end})
  end
 end
 if #items==0 then paragraph(ui,150,s.report and "No object-property findings. Visual review is still needed." or "Run verification to see results.")end
 rows(ui,list,items,105)
 primary(ui,"Verify import",function()dispatch("runverify")end)
end}
detail.checks={"verify","verify","What verification checks",function(ui)
 paragraph(ui,150,"Verification compares the received design with the imported objects in Studio. It checks properties, layout, fonts and image references without changing your place.\n\nSelect a finding to locate its object. Review the rendered result at your target screen sizes. For a visual comparison, use Compare PNGs in Tools.",240)
end}
detail.help={"connection","connection","Setup help",function(ui,s)
 paragraph(ui,150,"Start Penpot Bridge on this computer and keep it running. Allow Studio to connect to 127.0.0.1 if prompted.\n\nIn Penpot, prepare and send a selection. In Studio, choose Receive from Penpot, then review the import.\n\nYou only need upload authorization for new image assets.",240)
 primary(ui,"Helper status & setup",function()s:open("setup")end)
end}
detail.json={"tools","tools","Design JSON",function(ui,s,show)
 ui:label(83,134,320,17,"Paste or edit a Bridge document locally.")
 local card=ui:box(83,162,320,166,ui.card,8)
 Instance.new("UIStroke",card).Color=ui.line
 local scroll=Instance.new("ScrollingFrame",card)
 scroll.Position=offset(12,12);scroll.Size=UDim2.new(1,-24,1,-24)
 scroll.BackgroundTransparency=1;scroll.BorderSizePixel=0;scroll.ScrollBarThickness=3
 scroll.ScrollingDirection=Enum.ScrollingDirection.Y
 local input=ui:input(0,0,296,142,"Paste a Bridge document",scroll)
 input.Size=UDim2.new(1,-6,0,142)
 input.MultiLine=true;input.TextWrapped=true;input.TextYAlignment=Enum.TextYAlignment.Top
 input.Font=Enum.Font.Code;input.TextSize=14
 local function resize()
  local width=math.max(1,math.floor(scroll.AbsoluteSize.X/ui.page.Parent.UIScale.Scale)-6)
  local bounds=game:GetService("TextService"):GetTextSize(input.Text,14,Enum.Font.Code,Vector2.new(width,1000000))
  local height=math.max(142,bounds.Y+6)
  input.Size=UDim2.new(1,-6,0,height)
  scroll.CanvasSize=offset(0,height)
  scroll.ScrollingEnabled=height>142
 end
 if s.original then input.Text=Http:JSONEncode(s.original)end
 input:GetPropertyChangedSignal("Text"):Connect(resize)
 scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
 primary(ui,"Use design JSON",function()s:load(input.Text);show("import")end)
end}
detail.saved={"import","source","Saved boards",function(ui,s,show,dispatch,list)
 local start=entry(ui,145,"Starting screen name (optional)")
 local items={}
 for _,board in s.saved do
  local rect=board.map[board.id].selrect
  table.insert(items,{board.name,rect.width.." × "..rect.height,function()
   local id
   if start.Text~="" then
    for _,key in board.map[board.id].shapes or {} do
     local layer=board.map[key]
     if layer and layer.type=="frame" and layer.name==start.Text then assert(not id,"Ambiguous starting screen.");id=key end
    end
    assert(id,"Choose a direct child screen by name.")
   end
   s:load(require(script.Parent.Archive).convert(board,id));show("import")
  end})
 end
 rows(ui,list,items,56,192)
end}
local function watchSelection(ui,update)
 local function refresh()
  if not ui.page.Parent then return end
  local obj=Selection:Get()[1]
  local path=obj and ((obj.Parent and obj.Parent.Name.." / " or "")..obj.Name)
  update(obj,path)
 end
 refresh()
 local connection=Selection.SelectionChanged:Connect(refresh)
 return function()connection:Disconnect()end
end

local function slider(ui,y,initial,update)
 local track=ui:box(98,y+14,290,7,ui.line,4)
 local tint=ui.ink.R<.5 and Color3.fromRGB(153,201,255) or Color3.fromRGB(45,102,182)
 local fill=ui:box(0,0,1,7,tint,4,track)
 local knob=ui:box(0,-4,15,15,tint,8,track)
 local hit=ui:hit("slider",95,y,296,34,function()end)
 local dragging=false
 local function set(fraction)
  local pct=math.clamp(fraction,0,1)
  fill.Size=UDim2.fromScale(pct,1)
  knob.Position=UDim2.new(pct,-7,0,-4)
  update(pct)
 end
 local function adjust(x)set((x-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X))end
 hit.MouseButton1Down:Connect(function(x)dragging=true;adjust(x)end)
 hit.MouseMoved:Connect(function(x)if dragging then adjust(x)end end)
 hit.MouseButton1Up:Connect(function()dragging=false end)
 hit.MouseLeave:Connect(function()dragging=false end)
 set(initial)
end

detail.map={"templates","templates","Map a component",function(ui,s,show)
 ui:box(83,143,320,135,ui.card,9)
 ui:label(95,155,296,17,"Explorer selection")
 local selected=ui:label(95,180,296,17,"",12,true)
 ui:label(95,206,296,17,"Template key").TextColor3=ui.fg
 local field=ui:layer("inspect",32,nil,12,89)
 field.Size=offset(296,34)
 Instance.new("UIStroke",field).Color=ui.line
 local input=ui:input(105,232,276,34,"Enter a template key")
 input.Size=offset(280,34)
 input.Text=s.mapping or ""
 local note=paragraph(ui,290,"",78)
 note.LineHeight=1.25
 local function update()
  local mapped=s.importer.getTemplates()[input.Text]
  note.Text=(mapped and "Mapped to "..mapped.instance:GetFullName()..". " or "").."Existing copies stay unchanged until you approve the replacement during review."
 end
 input:GetPropertyChangedSignal("Text"):Connect(update);update()
 primary(ui,"Map selected component",function()
  s.importer.mapTemplate(input.Text,Selection:Get()[1]);s:reset();show("templates")
 end)
 return watchSelection(ui,function(obj,path)selected.Text=path or "Select a component in Explorer" end)
end}
detail.fields={"templates","templates","Mark a template field",function(ui,s,show)
 local info=ui:label(83,134,320,17,"")
 ui:box(83,162,320,168,ui.card,9)
 local marks={}
 local function refresh(obj,path)
  local slot=obj and obj:GetAttribute("BridgeSlot")
  info.Text=path and "Selected label · "..path or "Select a text or image label in Explorer."
  for name,mark in marks do mark.Visible=name==slot end
 end
 for i,name in {"Title","Price","Icon","Clear field"} do
  local y=162+(i-1)*42
  if i>1 then ui:box(83,y,320,1,ui.line,0)end
  ui:icon("fields_95_17",95,y+12,17,17)
  ui:label(122,y+13,224,16,name,12,true)
  local mark=ui:box(375,y+13,16,16,ui.good,8)
  ui:box(3,8,5,2,ui.ink,1,mark).Rotation=45
  ui:box(6,7,8,2,ui.ink,1,mark).Rotation=-45
  marks[name]=mark
  ui:hit("field"..i,83,y,320,42,function()
   local obj=Selection:Get()[1]
   assert(obj and (name=="Clear field" and obj:GetAttribute("BridgeSlot") or name=="Icon" and obj:IsA("ImageLabel") or (name=="Title" or name=="Price") and obj:IsA("TextLabel") and not obj.RichText),"Select a matching label in Explorer.")
   record("Mark template field",function()
    if name=="Clear field" then obj:SetAttribute("BridgeSlot",nil)else obj:SetAttribute("BridgeSlot",name)end
   end)
   s:reset()
   refresh(obj,(obj.Parent and obj.Parent.Name.." / " or "")..obj.Name)
  end)
 end
 primary(ui,"Done",function()show("templates")end)
 return watchSelection(ui,refresh)
end}
detail.meter={"tools","tools","Meter template",function(ui,s,show)
 ui:box(83,143,320,167,ui.card,9)
 ui:label(95,155,296,17,"Preview",12,true)
 local value=ui:label(330,155,61,17,"")
 value.TextXAlignment=Enum.TextXAlignment.Right
 local track=ui:box(95,194,296,18,ui.line,6)
 local fill=ui:box(0,0,1,18,ui.good,6,track)
 slider(ui,236,.65,function(pct)
  local amount=math.round(pct*100)
  fill.Size=UDim2.fromScale(amount/100,1)
  value.Text=amount.."%"
 end)
 ui:label(95,281,296,17,"Adjust the fill to preview the meter.")
 paragraph(ui,322,"Saves a reusable template in ServerStorage.")
 primary(ui,"Create meter template",function()save(Tools.meter());show("templates")end)
end}
detail.preview={"tools","tools","3D preview",function(ui,s,show)
 local info=ui:label(83,134,320,17,"")
 ui:box(83,162,320,213,ui.card,9)
 local host=ui:layer("inspect",36,nil,0,-52)
 local cube=Instance.new("Frame",host)
 cube.BackgroundTransparency=1;cube.Size=offset(70,80)
 cube.Name="PreviewCube"
 cube.AnchorPoint=Vector2.new(.5,.5);cube.Position=UDim2.fromScale(.5,.5)
 local cubeScale=Instance.new("UIScale",cube)
 local function edge(x,y,dx,dy)
  local line=ui:box(0,0,math.sqrt(dx*dx+dy*dy)+1,2,Color3.fromRGB(178,157,223),1,cube)
  line.AnchorPoint=Vector2.new(.5,.5);line.Position=offset(x+dx/2,y+dy/2)
  line.Rotation=math.deg(math.atan2(dy,dx))
 end
 for _,x in {0,70}do
  edge(x,20,0,40);edge(x,20,35-x,-20)
  edge(x,20,35-x,20);edge(x,60,35-x,20)
 end
 edge(35,40,0,40)
 ui:label(95,299,296,17,"Camera margin").TextColor3=ui.fg
 local value=ui:label(330,299,61,17,"")
 value.TextXAlignment=Enum.TextXAlignment.Right
 local view,model,origin,margin
 local function fitCamera()
  local camera=view.CurrentCamera
  local radius=view.Display:GetExtentsSize().Magnitude*.5
  camera.CFrame=origin*CFrame.new(0,0,(margin-1)*radius/math.sin(math.rad(camera.FieldOfView/2)))
 end
 slider(ui,327,.2,function(pct)
  margin=1+math.round(pct*20)/10
  value.Text=string.format("%.1f×",margin)
  cubeScale.Scale=1.4/margin
  if view then fitCamera()end
 end)
 primary(ui,"Save preview as template",function()
  assert(view and Selection:Get()[1]==model,"Select a display Model in Explorer first.")
  local template=Tools.previewTemplate(view)
  template.Size=offset(296,116)
  save(template);show("templates")
 end)
 return watchSelection(ui,function(obj,path)
  if view then view:Destroy();view=nil end
  cube.Visible=true
  info.Text="Select a display Model in Explorer."
  if not obj or not obj:IsA("Model")then return end
  local ok,result=pcall(Tools.viewport,obj,Vector2.new(296,116),1)
  if not ok then info.Text=tostring(result):gsub("^.-:%d+: ","");return end
  info.Text="Selected model · "..obj.Name
  view=result;model=obj;cube.Visible=false
  origin=view.CurrentCamera.CFrame
  fitCamera()
  view.Size=UDim2.fromScale(1,1);view.Parent=host
 end)
end}
detail.focus={"tools","tools","Controller focus",function(ui)
 local info=ui:label(83,134,320,17,"")
 ui:box(83,162,320,56,ui.card,9)
 ui:icon("focus_95_17",95,181,17,17)
 ui:label(122,173,225,16,"Restore focus on close",12,true)
 ui:label(122,190,225,17,"Return to the opening button.")
 local track=ui:box(364,182,27,16,ui.line,8)
 local dot=ui:box(3,3,10,10,ui.muted,5,track)
 local audit=ui:box(83,230,320,210,ui.card,9)
 audit.Visible=false
 local summary=ui:label(12,12,296,18,"",12,true,audit)
 local notes=ui:label(12,38,296,156,"",12,false,audit)
 notes.TextWrapped=true;notes.TextYAlignment=Enum.TextYAlignment.Top
 local function paint(on)
  track.BackgroundColor3=on and ui.accent or ui.line
  dot.BackgroundColor3=on and ui.ink or ui.muted
  dot.Position=offset(on and 14 or 3,3)
 end
 ui:hit("restore",83,162,320,56,function()
  local panel=Selection:Get()[1]
  assert(panel and panel:IsA("GuiObject") and (panel:GetAttribute("P2R_Panel") or "")~="","Select an imported panel with open and close actions.")
  local enabled=panel:GetAttribute("BridgeFocus")~=true
  record("Toggle controller focus",function()panel:SetAttribute("BridgeFocus",enabled)end)
  paint(enabled)
 end)
 primary(ui,"Audit controller focus",function()
  local count,issues=Tools.focus(Selection:Get()[1])
  audit.Visible=true
  summary.Text=count.." selectable "..(count==1 and "button" or "buttons")
  notes.Text=#issues==0 and "No link issues found." or table.concat(issues,"\n",1,math.min(8,#issues))
  local height=math.clamp(58+game:GetService("TextService"):GetTextSize(notes.Text,13,Enum.Font.Roboto,Vector2.new(296,500)).Y,76,210)
  audit.Size=UDim2.new(1,-100,0,height)
  notes.Size=offset(296,height-46)
 end)
 return watchSelection(ui,function(obj,path)
  audit.Visible=false
  info.Text=path and "Selected panel · "..obj.Name or "Select a panel in Explorer."
  paint(obj and obj:GetAttribute("BridgeFocus")==true)
 end)
end}
local captions={
  {'Validating design','Checking the import plan','Comparing Studio objects','Checking for changes','Reviewing the destination'},
  {'Resolving image assets','Preparing images','Working through images','Matching image assets','Getting images ready'},
  {'Creating and updating UI','Building the interface','Applying layer changes','Updating Studio objects','Putting the UI together'},
  {'Finalizing import','Finishing up','Wrapping up the import','Getting ready to verify','Almost done'},
 }
detail.progress={"review",false,"Importing",function(ui,s)
 paragraph(ui,104,s.doc.design.name.." → "..s.target:GetFullName(),50)
 ui:box(83,165,320,220,ui.card,9)
 local title=ui:label(95,177,291,22,"",13,true)
 local track=ui:box(95,210,296,5,ui.line,3)
 local fill=ui:box(0,0,1,5,ui.fg,3,track)
 local dots={}
 for j,label in {"Validate the reviewed design","Resolve image assets","Create and update UI","Finish the undo operation"}do
  dots[j]=ui:box(95,205+j*23,6,6,ui.muted,3)
  ui:label(112,198+j*23,276,20,label)
 end
 local count=ui:label(95,323,295,18,"",12,true)
 local message=paragraph(ui,347,"",36)
 message.Position=offset(95,347);message.Size=offset(296,35)
 local started=os.clock()
 local step=1
 local function caption()title.Text=captions[step][math.floor((os.clock()-started)/3)%5+1] end
 task.spawn(function()while title.Parent do caption();task.wait(1)end end)
 s.progress=function(stage,text,part,images)
  if not title.Parent then return end
  if stage~=step then step=stage;started=os.clock()end
  caption();message.Text=text;count.Text=images or ""
  fill.Size=UDim2.fromScale((stage-1+(part or 0))/4,1)
  for j,dot in dots do dot.BackgroundColor3=j<stage and ui.good or j==stage and ui.fg or ui.muted end
 end
end}
detail.complete={"review",false,"Import complete",function(ui,s,show,dispatch)
 local m=s.result
 paragraph(ui,110,s.doc.design.name.." → "..s.target:GetFullName(),60)
 ui:box(83,174,320,102,ui.card,9)
 ui:label(95,187,296,22,m.added.." added · "..m.updated.." updated · "..m.unchanged.." unchanged",12,true)
 ui:label(95,222,295,22,m.conflicts.." protected local properties")
 row(ui,298,"Back to import",function()show("import")end)
 primary(ui,"Verify import",function()dispatch("runverify")end)
end}
detail.failure={"review",false,"Import interrupted",function(ui,s,show,dispatch)
 paragraph(ui,110,s.failure,220)
 paragraph(ui,345,s.unknown and "Check Creator Dashboard before trying again. An upload may already exist." or "Your source is still available. Review the current scene before retrying.",95)
 primary(ui,s.unknown and "Back to import" or "Review again",function()dispatch(s.unknown and "import" or "review")end)
end}
return detail
