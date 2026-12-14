-- Run through scripts/create-studio-ui-qa.mjs on an isolated Studio baseplate.
return function(ui)
 local results={}
 local function check(name,run)
  local ok,msg=pcall(run)
  table.insert(results,{name=name,passed=ok,error=not ok and tostring(msg) or nil})
 end
 local selection=game.Selection:Get()
 local host=Instance.new("ScreenGui",game.ServerStorage)
 local function sample(a)
a.loadDocument({format="penpot-roblox",version=4,source={fileId="BoardQA",pageId="p",rootId="qa"},assets={},assetMap={},fontMap={},design={visible=true,rotation=0,opacity=1,radius=0,type="board",name="Studio layout test",id="qa",x=0,y=0,width=200,height=100,children={{visible=true,rotation=0,opacity=1,radius=0,type="text",id="label",name="Title",text={value="Test",size=14,weight=400,family="SourceSans"},x=20,y=20,width=100,height=26,children={},fills={{fillColor="#ffffff"}}}},fills={{fillColor="#333333"}}}})
 end
 sample(ui)
 check("Native board and resized dock fill the entire host",function()
  local frame=ui.root.Parent
  local initial=frame.Size
  for _,size in {Vector2.new(420,564),Vector2.new(418,540),Vector2.new(496,575),Vector2.new(320,420)} do
   frame.Size=UDim2.fromOffset(size.X,size.Y)
   task.wait(.15)
   local page=ui.root.import
   assert((page.AbsoluteSize-size).Magnitude<0.1,tostring(page.AbsoluteSize))
   assert((page.AbsolutePosition-frame.AbsolutePosition).Magnitude<0.1)
   if size.X==420 then assert(ui.root.UIScale.Scale==1)end
  end
  frame.Size=initial
  task.wait(.15)
 end)
 check("Import settings switches between Default and Custom",function()
  local function expect(label)
   assert(ui.go("import"))
   local summary=ui.root.import["text Default"]
   assert(summary.Text==label and summary.TextFits,summary.Text)
  end
  expect("Default")
  for i,flag in {"flag0","flag1","flag0","flag1"}do
   assert(ui.go("settings"));assert(ui.go(flag))
   expect(i==4 and "Default" or "Custom")
  end
 end)
 ui.state.target=host
 for _,theme in {"dark","light"}do
  for _,id in {"import","source","destination","settings","flag0","flag1","flag2","flag3","flag4","render","flag0","flag1","flag2","flag3","flag4","review","changes","warnings","images","inspect","verify","findings","checks","templates","map","fields","tools","meter","preview","focus","json","connection","help","theme"}do
   check(theme.." / "..id,function()
    assert(ui.go(id));task.wait()
    if id=="map" or id=="fields" then
     local page=ui.root.templates
     local hit,label=page.Go_back,page["text Import"]
     assert(hit.AbsolutePosition.X+hit.AbsoluteSize.X>=label.AbsolutePosition.X+label.TextBounds.X+5,"Templates hover is too short")
    end
    for _,v in ui.root:GetDescendants()do
     if v:IsA("TextLabel") and v.Visible and v.Text~="" then assert(v.TextFits,"Overflow in "..v.Text)end
     if v:IsA("TextLabel") and v.Position.Y.Scale==1 and v.Position.Y.Offset==-83 then
      assert(v.Font==Enum.Font.SourceSansSemibold and v.TextSize==16,"Primary action weight: "..v.Text)
     end
     if v:IsA("ImageLabel") and v.Name:match("^icon ") then assert(v.ImageContent.SourceType~=Enum.ContentSourceType.None,v.Name)end
     if v:IsA("ScrollingFrame") and v.AbsoluteCanvasSize.Y<=v.AbsoluteWindowSize.Y then assert(not v.ScrollingEnabled,"Unneeded scrolling")end
    end
   end)
  end
 end
 check("Template and tool details respond to Explorer selection",function()
  local model=Instance.new("Model",host);model.Name="Preview collectible"
  Instance.new("Part",model)
  local panel=Instance.new("Frame",host);panel.Name="Shop"
  local label=Instance.new("TextLabel",panel);label.Name="Title";label:SetAttribute("BridgeSlot","Title")
  game.Selection:Set({panel})
  assert(ui.go("map"))
  local page=ui.root.templates
  local key=page:FindFirstChildWhichIsA("TextBox",true)
  key.Text="ShopCard"
  game.Selection:Set({label});task.wait(.12)
  local function contains(text)
   for _,item in page:GetDescendants()do
    if item:IsA("TextLabel") and item.Text:find(text,1,true)then return true end
   end
   return false
  end
  assert(contains("Shop / Title") and key.Text=="ShopCard")
  assert(ui.go("fields"))
  page=ui.root.templates
  assert(contains("Selected label") and page.Go_field4)
  assert(ui.go("meter"));assert(ui.root.tools.Go_slider)
  assert(ui.go("focus"));assert(ui.root.tools.Go_restore and ui.root.tools.Go_confirm)
  game.Selection:Set({model});assert(ui.go("preview"))
  assert(ui.root.tools:FindFirstChildWhichIsA("ViewportFrame",true))
  game.Selection:Set({panel});task.wait(.12)
  assert(not ui.root.tools:FindFirstChildWhichIsA("ViewportFrame",true))
  assert(ui.go("json"))
  local input=ui.root.tools:FindFirstChildWhichIsA("TextBox",true)
  assert(input.Parent.Parent.Size.Y.Offset==166)
  input.Text=string.rep("Test\n",60);task.wait(.15)
  assert(input.Parent.ScrollingEnabled,"Long JSON needs scrolling")
  input.Text="{}";task.wait(.15)
  assert(not input.Parent.ScrollingEnabled,"Short JSON must fit")
 end)
 game.Selection:Set(selection)
 check("Find tools filters the Penpot overlay",function()
  assert(ui.go("search"))
  local palette=ui.root:FindFirstChild("Palette",true)
  palette:FindFirstChildWhichIsA("TextBox",true).Text="template";task.wait()
  assert(palette:FindFirstChild("Go_fields",true) and not palette:FindFirstChild("Go_receive",true))
  palette:Destroy()
 end)
 check("Search opens the exact option without toggling it",function()
  assert(ui.go("search"))
  local palette=ui.root:FindFirstChild("Palette",true)
  local query=palette:FindFirstChildWhichIsA("TextBox",true)
  query.Text="values  design";task.wait()
  assert(palette:FindFirstChild("Go_findsettings3",true))
  query.Text="gradient outlines";task.wait()
  assert(palette:FindFirstChild("Go_findrender2",true))
  palette:Destroy()
  local before=ui.state.options.force
  assert(ui.go("findsettings3"))
  assert(ui.root.settings.SearchFocus and ui.state.options.force==before)
  assert(ui.root.settings.Go_flag0.RowWash.Join.Visible)
  assert(not ui.root.settings.Go_flag4.RowWash.Join.Visible)
 end)
 check("Verify waits for an import",function()
  assert(ui.go("verify"))
  assert(not ui.root.verify:FindFirstChild("Go_runverify"))
  assert(not ui.root.verify:FindFirstChild("Go_checks"))
 end)
 check("Import, verify, reimport and gate replacements",function()
  assert(ui.go("review"))
  assert(ui.state.plan.stats.added==2)
  assert(ui.go("progress"),ui.state.failure)
  local first=ui.state.last
  assert(ui.go("verify"))
  assert(ui.root.verify.Go_checks and not ui.root.verify:FindFirstChild("Go_findings"))
  assert(not ui.root.verify:FindFirstChild("Go_report"))
  assert(ui.go("runverify"))
  assert(ui.state.report.errors==0 and ui.state.report.checks>0)
  assert(ui.go("review"))
  assert(ui.state.plan.stats.unchanged==2)
  assert(ui.go("progress"),ui.state.failure)
  assert(ui.state.last==first)
  local label=ui.state.doc.design.children[1]
  label.type="rectangle";label.text=nil
  assert(ui.go("review"))
  assert(ui.state.plan.stats.classChanges>0)
  assert(ui.go("progress"))
  assert(ui.root.review:FindFirstChild("Go_confirm"))
  assert(not ui.state.options.allowClassChanges)
  ui.state.options.allowClassChanges=true
  assert(ui.go("progress"),ui.state.failure)
  assert(ui.go("runverify"))
  assert(ui.state.report.errors==0)
 end)
 -- Exercise actual dock layout at the minimum size and at a wide aspect.
 -- Include the subpages that used to clip after navigation.
 local frame=ui.root.Parent
 local initialSize=frame.Size
 local state=ui.state
 local I=state.importer
 local function near(actual,expected,what)
  assert(math.abs(actual-expected)<1.1,what.." expected "..expected..", got "..actual)
 end
 local function open(id)
  local ok,err=ui.go(id)
  assert(ok,err)
  task.wait()
  return ui.root:FindFirstChildOfClass("Frame")
 end
 sample(ui)
 for _,size in {Vector2.new(320,420),Vector2.new(550,600)}do
  frame.Size=UDim2.fromOffset(size.X,size.Y)
  task.wait(.12)
  for _,id in {"import","source","settings","render","review","inspect","verify","templates","tools","connection","map","fields"}do
   check("Dock "..tostring(size).." / "..id,function()
    local page=open(id)
    local scale=ui.root.UIScale.Scale
    near(page.AbsoluteSize.X,size.X,"page width")
    near(page.AbsoluteSize.Y,size.Y,"page height")
    local search=page.Go_search
    near(search.AbsolutePosition.X+search.AbsoluteSize.X,page.AbsolutePosition.X+size.X-14*scale,"search inset")
    local actions=0
    for _,v in page:GetChildren()do
     if v:IsA("TextButton") and v.Visible then
      local pos=v.AbsolutePosition-page.AbsolutePosition
      local edge=pos+v.AbsoluteSize
      assert(pos.X>=-1 and pos.Y>=-1 and edge.X<=size.X+1 and edge.Y<=size.Y+1,"clipped "..v.Name)
      if v.Position.Y.Scale==1 and v.Size.Y.Offset==38 then
       actions+=1
       near(edge.X,size.X-17*scale,v.Name.." action inset")
       near(edge.Y,size.Y-56*scale,v.Name.." footer clearance")
      end
     end
    end
    assert(page.Go_theme and page.Go_connection)
    assert(actions==((id=="source" or id=="templates" or id=="tools") and 0 or 1),"primary action count "..actions)
   end)
  end
 end
 frame.Size=initialSize;task.wait(.1)

 -- Check wiring through the same command paths as the dock. A search result
 -- must focus its own row without silently switching on a destructive option.
 local groups={settings={"hideRemoved","nativeGrids","generateRefs","force","responsive"},
  render={"clip","labels","outlines","spans","grow"}}
 for _,section in {"settings","render"}do
  for index,key in groups[section]do
   check("Search, review invalidation and reset / "..key,function()
    local function values()return section=="settings" and state.options or state.flags end
    local before=not not values()[key]
    local row=tostring(index-1)
    open("review");assert(state.plan)
    local page=open("find"..section..row)
    assert(page.SearchFocus.Position.Y.Offset==page["Go_flag"..row].Position.Y.Offset+12)
    assert((not not values()[key])==before and state.plan)
    open("flag"..row)
    assert((not not values()[key])~=before and state.plan==nil)
    open("review");assert(state.plan)
    open(section);open("flag"..row)
    assert((not not values()[key])==before and not state.plan)
   end)
  end
 end

 -- Use a visible hierarchy for Roblox to compute AbsolutePosition and
 -- AbsoluteSize. Isolate it from the place's own GUI and hide its contents.
 local live=Instance.new("ScreenGui",game.CoreGui)
 live.Name="Bridge resize checks";live.IgnoreGuiInset=true
 local function withTarget(name,fn)
  check(name,function()
   local target=Instance.new("CanvasGroup",live)
   target.Size=UDim2.fromOffset(200,100);target.GroupTransparency=1
   local ok,err=pcall(fn,target)
   target:Destroy()
   assert(ok,err)
  end)
 end
 local function imported(root,id)
  for _,o in root:GetDescendants()do
   if o:GetAttribute("P2R_Id")==id and not o:GetAttribute("P2R_Retired")then return o end
  end
  error("Missing imported layer "..id)
 end
 local Http=game:GetService("HttpService")
 local baseline=Http:JSONEncode(state.doc)
 local function fresh()return Http:JSONDecode(baseline)end
 local function apply(doc,target,opts)return I.apply(I.prepare(doc,target,opts or {}))end
 for _,axis in {"horizontal","vertical"}do
  local x=axis=="horizontal"
  local cases=x and {{"left",20,100},{"right",120,100},{"center",70,100},{"leftright",20,200},{"scale",30,150}}
   or {{"top",20,26},{"bottom",120,26},{"center",70,26},{"topbottom",20,126},{"scale",40,52}}
  for _,rule in cases do
   withTarget("Live resize / "..axis.." "..rule[1],function(target)
    local doc=fresh()
    doc.design.children[1].constraints={horizontal="left",vertical="top"}
    doc.design.children[1].constraints[axis]=rule[1]
    local wrapper=apply(doc,target,{responsive=true})
    local label=imported(wrapper,"label")
    local function measure(px,py,w,h)
     task.wait()
     local pos=label.AbsolutePosition-target.AbsolutePosition
     near(pos.X,px,"x");near(pos.Y,py,"y")
     near(label.AbsoluteSize.X,w,"width");near(label.AbsoluteSize.Y,h,"height")
    end
    measure(20,20,100,26)
    target.Size=UDim2.fromOffset(300,200)
    if x then measure(rule[2],20,rule[3],26)else measure(20,rule[2],100,rule[3])end
    target.Size=UDim2.fromOffset(200,100)
    measure(20,20,100,26)
    local plan=I.prepare(doc,target,{responsive=true})
    assert(plan.stats.unchanged==2 and plan.stats.conflicts==0,"resizing dirtied import")
   end)
  end
 end
 local function revision(name,fn)
  withTarget("Reimport / "..name,function(target)
   local doc=fresh()
   local root=apply(doc,target)
   local obj=imported(root,"label")
   doc.design.children[1].text.value="Updated"
   local function commit(opts)
    local result=apply(doc,target,opts)
    assert(result==root and imported(result,"label")==obj,"lost layer identity")
   end
   fn(doc,obj,commit,target,root)
  end)
 end
 revision("unmodified text receives the new value",function(_,o,commit)
  commit();assert(o.Text=="Updated")
 end)
 revision("keep a local edit while moving the same layer",function(d,o,commit)
  o.Text="Local";d.design.children[1].x=38
  commit();assert(o.Text=="Local" and o.Position.X.Offset==38)
 end)
 revision("force replaces unlocked local text",function(_,o,commit)
  o.Text="Local";commit({force=true});assert(o.Text=="Updated")
 end)
 revision("explicit text lock beats force",function(_,o,commit)
  o.Text="Local";o:SetAttribute("P2R_Locks","Text")
  commit({force=true});assert(o.Text=="Local")
 end)
 revision("wildcard protects geometry and text",function(d,o,commit)
  o:SetAttribute("P2R_Locks","*");d.design.children[1].x=60
  commit({force=true});assert(o.Position.X.Offset==20 and o.Text=="Test")
 end)
 revision("local child survives parent edits",function(_,o,commit)
  local keep=Instance.new("Folder",o)
  commit({force=true});assert(keep.Parent==o and o.Text=="Updated")
 end)
 revision("visible stale object can return",function(d,o,commit,target)
  local child=table.remove(d.design.children)
  apply(d,target)
  assert(o.Visible and o:GetAttribute("P2R_Stale"))
  table.insert(d.design.children,child);commit()
  assert(o.Visible and not o:GetAttribute("P2R_Stale"))
 end)
 revision("hidden stale object restores previous visibility",function(d,o,commit,target)
  local child=table.remove(d.design.children)
  apply(d,target,{hideRemoved=true})
  assert(not o.Visible and o:GetAttribute("P2R_HiddenByImporter"))
  table.insert(d.design.children,child);commit()
  assert(o.Visible and not o:GetAttribute("P2R_HiddenByImporter"))
 end)
 revision("scene edit between review and apply is refused",function(d,o,_,target)
  local reviewed=I.prepare(d,target,{})
  o.Text="New local value"
  local current=I.prepare(d,target,{})
  assert(not pcall(I.checkRows,reviewed,current))
  assert(o.Text=="New local value")
 end)
 revision("verification is read only after local change",function(d,o,_,target)
  o.Text="Local"
  local before=o:GetAttribute("P2R_Last")
  local report=I.verify(d,target,{})
  assert(report.checks>0 and #report.issues>0)
  assert(o.Text=="Local" and before==o:GetAttribute("P2R_Last"))
 end)
 revision("identical IDs from a second file stay separate",function(d,o,_,target,root)
  d.source.fileId="other-file"
  local second=apply(d,target)
  assert(second~=root and imported(second,"label").Text=="Updated" and o.Text=="Test")
 end)
 live:Destroy()
 game.Selection:Set(selection);host:Destroy()
 ui.state.target=game.StarterGui
 sample(ui)
 return results
end
