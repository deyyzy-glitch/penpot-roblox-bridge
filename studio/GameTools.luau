-- Authoring only. No fetching models, changing player focus or injecting gameplay.
local Tools={}
function Tools.meter()
 local track=Instance.new("Frame");track.Name="Meter";track.Size=UDim2.fromOffset(280,24)
 track.BackgroundColor3=Color3.fromRGB(34,35,41);track.BorderSizePixel=0
 local clip=Instance.new("Frame",track);clip.Name="Reveal";clip.BackgroundTransparency=1
 clip.Size=UDim2.fromScale(1,1);clip.ClipsDescendants=true
 local art=Instance.new("ImageLabel",clip);art.Name="Fill";art.Size=UDim2.fromScale(1,1);art.BorderSizePixel=0
 art.BackgroundColor3=Color3.fromRGB(99,204,161)
 local rim=Instance.new("UIStroke",track);rim.Color=Color3.fromRGB(191,224,210);rim.Thickness=2
 local label=Instance.new("TextLabel",track);label.Name="Value";label.BackgroundTransparency=1;label.Text="";label.Size=UDim2.fromScale(1,1);label.ZIndex=3
 local setter=Instance.new("ModuleScript",track);setter.Name="Meter";setter.Source=[=[
-- local set = require(track.Meter)(track)
-- set(25,100,false)  -- pass true to fill from the right
return function(track)
 local reveal=track.Reveal
 local fill=reveal.Fill
 local function resize()
  local width=track.AbsoluteSize.X
  local p=track
  while p do
   local scale=p:FindFirstChildOfClass("UIScale")
   if scale and scale.Scale>0 then width/=scale.Scale end
   p=p.Parent
  end
  fill.Size=UDim2.new(0,width,1,0)
 end
 local connection=track:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
 return function(value,maximum,reverse)
  local v=0
  if type(value)=="number" and type(maximum)=="number" and maximum>0 and math.abs(value)<math.huge and maximum<math.huge then v=math.clamp(value/maximum,0,1)end
  local x=reverse and 1 or 0
  reveal.Visible=v>0;reveal.Size=UDim2.fromScale(v,1)
  reveal.AnchorPoint=Vector2.new(x,0);reveal.Position=UDim2.fromScale(x,0)
  fill.AnchorPoint=reveal.AnchorPoint;fill.Position=reveal.Position
  resize()
 end,function()connection:Disconnect()end
end
]=]
 return track
end
function Tools.focus(panel)
 assert(panel and panel:IsA("GuiObject"),"Select a panel to audit")
 local eligible,notes={},{}
 local function active(i)
  if not i:IsA("GuiButton") or not i.Selectable or not i.Active or not i.Interactable then return false end
  while i do
   if i:GetAttribute("P2R_Stale") or i:GetAttribute("P2R_Retired") or i:IsA("GuiObject") and not i.Visible or i:IsA("LayerCollector") and not i.Enabled or i:IsA("CanvasGroup") and i.GroupTransparency>=1 then return false end
   if i~=panel and i:IsDescendantOf(panel) and i:GetAttribute("P2R_Design")then return false end
   if i:IsA("GuiObject") and not i.Interactable then return false end
   i=i.Parent
  end
  return true
 end
 local exit,count=false,0
 for _,i in panel:GetDescendants()do
  if active(i)then
   eligible[i]=true;count+=1
   if i:GetAttribute("P2R_Action")=="close" or i:GetAttribute("P2R_Route")=="@back" or i:GetAttribute("BridgeExit")==true then exit=true end
  end
 end
 if count==0 then table.insert(notes,"No selectable entry")end
 if not exit then table.insert(notes,"No selectable close or back action detected")end
 for i in eligible do
  for _,dir in {"Up","Down","Left","Right"}do
   local nextButton=i["NextSelection"..dir]
   if nextButton and not eligible[nextButton]then table.insert(notes,i.Name.." · "..dir.." points outside this panel or to an unavailable control")end
  end
 end
 return count,notes
end
function Tools.viewport(model,size,margin,angle)
 assert(model and model:IsA("Model") and size.X>0 and size.Y>0,"Select a local Model and use a nonzero preview")
 assert(margin>=1 and margin<=3,"Use a margin from 1 to 3")
 local viewport=Instance.new("ViewportFrame");viewport.Name="Collectible";viewport.Size=UDim2.fromOffset(size.X,size.Y)
 viewport.BackgroundTransparency=1
 local display=Instance.new("Model");display.Name="Display"
 local count=0
 for _,obj in model:GetDescendants()do
  if obj:IsA("BasePart") and obj.Archivable and obj.Transparency<1 then
   count+=1;assert(count<=500,"Choose a display model with up to 500 visible parts")
   local part=Instance.fromExisting(obj)
   part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
   for _,tag in part:GetTags()do part:RemoveTag(tag)end
   for name in part:GetAttributes()do part:SetAttribute(name,nil)end
   part.Parent=display
  end
 end
 assert(count>0,"No display parts found")
 display.Parent=viewport
 local camera=Instance.new("Camera",viewport);camera.Name="BridgePreviewCamera";camera.FieldOfViewMode=Enum.FieldOfViewMode.Vertical;camera.FieldOfView=35
 local box,bounds=display:GetBoundingBox()
 local v=math.rad(camera.FieldOfView*.5)
 local distance=margin*bounds.Magnitude*.5/math.sin(math.min(v,math.atan(math.tan(v)*size.X/size.Y)))
 camera.CFrame=CFrame.lookAt(box.Position+(angle or Vector3.new(1,.55,1)).Unit*distance,box.Position)
 viewport.CurrentCamera=camera
 return viewport
end
-- Camera instances are not replicated into PlayerGui. Rebuild the saved
-- view on the client and refit only when the viewport changes dimensions.
function Tools.previewTemplate(viewport)
 local copy=viewport:Clone()
 local camera=assert(copy:FindFirstChild("BridgePreviewCamera"))
 copy.CurrentCamera=camera
 local box,bounds=copy.Display:GetBoundingBox()
 local half=math.rad(camera.FieldOfView/2)
 local size=viewport.AbsoluteSize
 if size.X<=0 or size.Y<=0 then size=Vector2.new(viewport.Size.X.Offset,viewport.Size.Y.Offset)end
 local vector=camera.CFrame.Position-box.Position
 copy:SetAttribute("BridgeDirection",vector.Unit)
 copy:SetAttribute("BridgeRadius",vector.Magnitude*math.sin(math.min(half,math.atan(math.tan(half)*size.X/size.Y))))
 local scriptObject=Instance.new("LocalScript")
 scriptObject.Name="Fit collectible"
 scriptObject.Source=[=[
local viewport=script.Parent
local camera=viewport:FindFirstChild("BridgePreviewCamera") or Instance.new("Camera")
camera.Name="BridgePreviewCamera"
camera.FieldOfView=35
camera.FieldOfViewMode=Enum.FieldOfViewMode.Vertical
camera.Parent=viewport
local center=viewport:WaitForChild("Display"):GetBoundingBox().Position
local function fit()
 local size=viewport.AbsoluteSize
 if size.X<=0 or size.Y<=0 then return end
 local half=math.rad(camera.FieldOfView/2)
 local distance=viewport:GetAttribute("BridgeRadius")/math.sin(math.min(half,math.atan(math.tan(half)*size.X/size.Y)))
 camera.CFrame=CFrame.lookAt(center+viewport:GetAttribute("BridgeDirection")*distance,center)
 viewport.CurrentCamera=camera
end
viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
]=]
 scriptObject.Parent=copy
 return copy
end
function Tools.mount(model,page,bind,button,label,focus,preview)
 local content=model:card(page)
 local selection=game:GetService("Selection")
 local function save(obj)
  local history=game:GetService("ChangeHistoryService")
  local record=assert(history:TryBeginRecording("BridgeExample","Create Bridge template"))
  obj.Parent=game.ServerStorage
  history:FinishRecording(record,Enum.FinishRecordingOperation.Commit)
  selection:Set({obj})
 end
 local caption=label(content,"Preview",14)
 caption.FontFace=Font.new(Font.fromEnum(Enum.Font.BuilderSans).Family,Enum.FontWeight.SemiBold)
 local bar=model:new("TextButton",content,{Name="Preview fill",Text="",AutoButtonColor=false,Size=UDim2.new(1,0,0,18),BorderSizePixel=0})
 model:round(bar,6);model:style(bar,{BackgroundColor3="line"})
 local fill=model:new("Frame",bar,{Size=UDim2.fromScale(.65,1),BorderSizePixel=0})
 model:round(fill,6);model:style(fill,{BackgroundColor3="green"})
 local value=label(content,"65% · Drag the bar to preview the fill.",11,"muted")
 local dragging=false
 local function adjust(x)
  local pct=math.round(math.clamp((x-bar.AbsolutePosition.X)/math.max(bar.AbsoluteSize.X,1),0,1)*100)
  fill.Size=UDim2.fromScale(pct/100,1);value.Text=pct.."% · Drag the bar to preview the fill."
 end
 model:connect(bar.MouseButton1Down,function(x)dragging=true;adjust(x)end)
 model:connect(bar.MouseMoved,function(x)if dragging then adjust(x)end end)
 model:connect(bar.MouseButton1Up,function()dragging=false end)
 model:connect(bar.MouseLeave,function()dragging=false end)
 label(page,"Saves a reusable template in ServerStorage. Map it in Templates.",11,"muted")
 bind(button(content,"Create meter template"),function()save(Tools.meter())end)
 content=model:card(focus)
 local summary=label(content,"Select a panel to inspect controller navigation.",11,"muted")
 bind(button(content,"Audit controller focus"),function()
  local count,notes=Tools.focus(selection:Get()[1])
  summary.Text=count.." selectable · "..(#notes==0 and "No link issues found" or table.concat(notes,"\n",1,math.min(8,#notes)))
 end)
 bind(button(content,"Toggle panel focus restoration"),function()
  local panel=selection:Get()[1]
  assert(panel and panel:IsA("GuiObject") and (panel:GetAttribute("P2R_Panel") or "")~="","Select an imported panel with open and close actions.")
  local enabled=panel:GetAttribute("BridgeFocus")~=true
  local h=game:GetService("ChangeHistoryService")
  local recording=assert(h:TryBeginRecording("BridgeFocus","Toggle controller focus"))
  panel:SetAttribute("BridgeFocus",enabled)
  h:FinishRecording(recording,Enum.FinishRecordingOperation.Commit)
  summary.Text=panel.Name.." · Controller focus "..(enabled and "on" or "off")
 end)
 content=model:card(preview)
 label(content,"Select a local display Model. Preview copies visible parts only. A saved template keeps its own camera.",11,"muted")
 label(content,"Camera margin",12)
 local margin=model:textbox(content,"1.1")
 local host=model:new("Frame",content,{Size=UDim2.new(1,0,0,118),BackgroundTransparency=1});host.Visible=false
 local viewport
 bind(button(content,"Preview collectible"),function()
  host.Visible=true;task.wait()
  local nextView=Tools.viewport(selection:Get()[1],host.AbsoluteSize,tonumber(margin.Text) or 1.1)
  if viewport then viewport:Destroy()end
  viewport=nextView;viewport.Parent=host
 end)
 bind(button(content,"Save preview as template"),function()
  assert(viewport,"Preview a model first")
  save(Tools.previewTemplate(viewport))
 end)
end
return Tools
