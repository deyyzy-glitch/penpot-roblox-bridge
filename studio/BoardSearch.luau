-- Overlay from Bridge / find. Duplicate the authored result row for matches.
local icons=require(script.Parent.BoardData).icons
local commands={
 {"import","Import"},{"receive","Receive from Penpot"},{"inbox","Board inbox"},{"source","Open a design"},{"destination","Destination"},
 {"settings","Import settings","more options"},
 {"render","Advanced rendering","experimental import options"},
 {"review","Review import"},{"changes","Layer changes"},{"images","Image assets"},{"warnings","Review warnings"},
 {"inspect","Inspect & adjust","fonts atlas overrides properties"},{"verify","Verify import"},{"checks","What verification checks"},
 {"templates","Templates"},{"map","Map a component"},{"fields","Template fields"},{"meter","Meter template"},
 {"tools","Tools"},{"preview","3D preview"},{"focus","Controller focus"},{"archive","Import saved design"},{"bundle","Open JSON bundle"},
 {"direct","Direct .penpot import"},{"compare","Compare PNGs"},{"json","Design JSON"},
 {"connection","Settings","helper connection check"},{"uploads","Image uploads"},{"setup","Helper status & setup"},
 {"download","Download helper"},{"github","GitHub repository"},{"help","Setup help"},{"theme","Switch theme","appearance"},{"dest1","Use selection"},{"runverify","Verify import"},{"ping","Check local connection"}
}
local aliases={meter="health xp bar",fields="mark title price icon",focus="audit gamepad restore",preview="viewport collectible model",archive="helper file penpot",bundle="portable file",source="open file",inbox="browse revisions",inspect="text fit builder sans",uploads="api key",compare="diff screenshots"}
local boards=require(script.Parent.BoardData).boards
for _,section in {"settings","render"}do
 local rows=boards[section][5]
 for index=0,4 do
  local i=35+4*index
  table.insert(commands,{"find"..section..index,rows[i][11],rows[i+1][11],rows[31][11],section})
 end
end
return function(ui,dispatch,state)
 if ui.page:FindFirstChild("Palette") then return end
 local overlay=Instance.new("Frame")
 overlay.Name="Palette";overlay.Size=UDim2.fromScale(1,1);overlay.BackgroundTransparency=1
 overlay.ZIndex=10;overlay.Active=true;overlay.Parent=ui.page
 local function close()overlay:Destroy()end
 local shade=ui:layer("find",79,overlay)
 shade.Size=UDim2.fromScale(1,1)
 shade.BackgroundTransparency=.6;shade.Active=true
 local outside=ui:hit("dismiss",0,0,420,564,close,overlay)
 outside.ZIndex=1;outside.Size=UDim2.fromScale(1,1)
 local content=Instance.new("Frame",overlay)
 content.BackgroundTransparency=1;content.ZIndex=2
 content.Size=UDim2.fromOffset(420,564);content.Position=UDim2.new(.5,-210,0,0)
 local panel=ui:layer("find",80,content)
 panel.Active=true;panel.ZIndex=2
 Instance.new("UIStroke",panel).Color=ui.line
 for _,i in {81,83,97}do ui:layer("find",i,content).ZIndex=3 end
 ui:hit("close",373,19,28,25,close,content)
 local query=ui:input(44,14,322,33,"Find a tool or setting…",content)
 local list=Instance.new("ScrollingFrame",content)
 list.Name="Results";list.BackgroundTransparency=1;list.BorderSizePixel=0
 list.Position=UDim2.fromOffset(9,54);list.ZIndex=3
 list.ScrollBarThickness=3;list.ScrollBarImageColor3=ui.muted
 list.ScrollingDirection=Enum.ScrollingDirection.Y
 local choices=table.clone(commands)
 if state.report and #state.report.issues>0 then table.insert(choices,{"findings","Verification findings"})end
 if state.report and state.revision then table.insert(choices,{"report","Send findings to Penpot"})end
 local results,focus={},1
 local function choose(ix)
  if overlay.Parent and results[ix] then close();dispatch(results[ix].id)end
 end
 local function highlight(index)
  if #results==0 then return end
  results[focus].bg.Visible=false
  focus=math.clamp(index,1,#results)
  local r=results[focus];r.bg.Visible=true
  local y=list.CanvasPosition.Y
  list.CanvasPosition=Vector2.new(0,math.clamp(y,math.max(0,r.bottom-list.Size.Y.Offset),r.top))
 end
 local function filter()
  focus=1;results={};list:ClearAllChildren()
  local y=0
  for _,cmd in choices do
   local id,title,detail,section,source=unpack(cmd)
   local haystack=table.concat({id,title,detail or "",section or "",aliases[id] or ""}," "):lower()
   local match=true
   for word in query.Text:lower():gmatch("%S+")do
    if not haystack:find(word,1,true)then match=false;break end
   end
   if not match then continue end
   local height=section and 56 or 42
   local bg=ui:box(0,y,402,height,ui.button,0,list)
   local ix=#results+1;bg.Visible=ix==1
   results[ix]={id=id,bg=bg,top=y,bottom=y+height}
   local k=({templates="templates_21_17",fields="fields_95_17",receive="receive_176_15",inbox="inbox_292_14",source="source_313_17",meter="meter_21_17",connection="connection_24_18"})[id] or (source or id).."_95_17"
   if not icons[k] then k=id.."_24_18" end
   if not icons[k] then k="next" end
   ui:icon(k,12,y+height/2-8,17,17,ui.muted,list)
   local label=ui:layer("find",86,list,-9,y-54-(section and 2 or 0))
   label.Size=UDim2.fromOffset(312,15);label.Text=title
   if section then ui:label(39,y+28,312,16,section,12,false,list)end
   ui:layer("find",87,list,-9,y-54+(section and 7 or 0))
   ui:hit(id,0,y,402,height,function()choose(ix)end,list)
   y+=height
  end
  if y==0 then y=54;ui:label(14,0,370,y,"No matching tools",12,false,list)end
  local h=math.min(450,y)
  panel.Size=UDim2.fromOffset(404,h+47)
  list.Size=UDim2.fromOffset(402,h);list.CanvasSize=UDim2.fromOffset(0,y)
  list.ScrollingEnabled=y>h;list.CanvasPosition=Vector2.zero
 end
 query:GetPropertyChangedSignal("Text"):Connect(filter)
 local function key(input)
  if input.KeyCode==Enum.KeyCode.Escape then close()
  elseif input.KeyCode==Enum.KeyCode.Up then highlight(focus-1)
  elseif input.KeyCode==Enum.KeyCode.Down then highlight(focus+1)end
 end
 query.InputBegan:Connect(key)
 query.FocusLost:Connect(function(enter,input)
  if input and input.KeyCode==Enum.KeyCode.Escape then close()
  elseif enter then choose(focus)end
 end)
 filter();query:CaptureFocus()
end
