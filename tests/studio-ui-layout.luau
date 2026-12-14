-- Compact native layout checks in isolated hosts.
return function(createUI,plugin,Importer)
 local results={};local screen=Instance.new('ScreenGui');screen.Name='P2R Compact Layout QA';screen.IgnoreGuiInset=true;screen.Parent=game.CoreGui
 local function check(name,fn)local ok,e=pcall(fn);table.insert(results,{name=name,passed=ok,error=not ok and tostring(e)or nil})end
 for _,size in {{420,564},{420,540},{320,420},{624,740}}do
  local host=Instance.new('Frame');host.Size=UDim2.fromOffset(size[1],size[2]);host.Position=UDim2.fromOffset(-10000,0);host.Parent=screen
  local ui=createUI(plugin,Importer,nil,{preview=true,host=host});task.wait(.15);local root,body=ui.root,ui.root.Content;local name=size[1]..' x '..size[2]
  check(name..': root fills host and rail stays clear of Settings',function()assert(root.AbsoluteSize==host.AbsoluteSize);assert(not root:FindFirstChildWhichIsA('UIScale',true));local rail=root.Navigation;assert(rail.Settings.AbsolutePosition.Y>rail['Switch appearance'].AbsolutePosition.Y and rail['Switch appearance'].AbsolutePosition.Y>=rail.Tools.AbsolutePosition.Y+rail.Tools.AbsoluteSize.Y);assert(rail['Workflow divider'].AbsoluteSize==Vector2.new(32,1))end)
  check(name..': primary action stays between scroll area and connection',function()
   for _,page in {'Design','Review','Verify','Templates','Complete','Failure'}do ui.navigate(page);task.wait(.1);local area=root[page..' actions'];local primary
    for _,i in area:GetChildren()do if i:IsA('TextButton')and i.LayoutOrder==100 then primary=i end end
    if page=='Templates' then assert(not primary and body.Templates.Rows.Visible);continue end
    assert(primary and primary.AbsolutePosition.Y>=body.AbsolutePosition.Y+body.AbsoluteSize.Y)
    assert(primary.AbsolutePosition.Y+primary.AbsoluteSize.Y<=root.Connection.AbsolutePosition.Y)
    assert(primary.AbsolutePosition.Y>=root.AbsolutePosition.Y and primary.AbsolutePosition.Y+primary.AbsoluteSize.Y<=root.AbsolutePosition.Y+root.AbsoluteSize.Y)
   end
  end)
  check(name..': advanced options start collapsed and replacement is unique',function()assert(not ui.controls.advanced['More options'].Visible);assert(not ui.controls.replacement.Visible);assert(#ui.controls.optionButtons.allowClassChanges==1);assert(not body:FindFirstChild('Options'))end)
  check(name..': mockup navigation keeps details on separate pages',function()
   assert(body.Mapping:FindFirstChildWhichIsA("TextBox",true))
   assert(body.Fields.Rows.Title and body.Fields.Rows.Price and body.Fields.Rows.Icon)
   assert(body.Source.Rows["Open JSON bundle"] and body.Source.Rows["Try direct .penpot import"])
   assert(root["Destination actions"]["Use selection"] and root["JSON actions"]["Use this JSON"])
   assert(root["Tool search"].Visible==false)
   assert(body.Inspect:FindFirstChild("Inspect & adjust",true))
  end)
  check(name..': unused disclosure headers stay hidden',function()
   for _,title in {'Mark a template field','Inspect & adjust','Setup help','Mapped in this place'}do
    local toggle
    for _,obj in root:GetDescendants()do if obj:IsA('TextButton')and obj.Name=='Toggle '..title then toggle=obj;break end end
    assert(toggle,title)
    local pane=toggle.Parent:FindFirstChildWhichIsA('Frame')
    if not pane then assert(not toggle.Parent.Visible);continue end
    local marker=toggle:FindFirstChild('Disclosure marker')
    assert(marker and #marker:GetChildren()==4 and toggle.TextSize==14 and toggle.FontFace.Weight==Enum.FontWeight.SemiBold,title)
    local was=pane.Visible
    for _,open in {false,true,false}do
     pane.Visible=open;task.wait()
     assert(marker.Rotation==(open and 90 or 0) and toggle.Text==title,title)
    end
    pane.Visible=was
   end
  end)
  check(name..': direct settings and tools pages',function()
   assert(body.Tools:FindFirstChild('Meter template',true))
   assert(body.Setup:FindFirstChild('GitHub repository',true))
   assert(body.Settings:FindFirstChild('Responsive sizing',true))
   local switches=0;for _,v in body.Rendering.Rows:GetChildren()do if v:IsA('TextButton')and v:FindFirstChild('Switch') then switches+=1 end end;assert(switches==5)
   assert(root['Setup actions']:FindFirstChild('Check local connection'))
  end)
  check(name..': shared row dividers, empty switch captions and navigation',function()
   for _,p in body:GetChildren()do
    for _,group in p:GetChildren()do if group.Name=='Rows' then
     for _,b in group:GetChildren()do if b:IsA('TextButton') then
      assert((b:FindFirstChild('Divider')~=nil)==(b.LayoutOrder>1),p.Name..' '..b.Name)
      if b:FindFirstChild('Switch')then assert(b.Text=='',b.Name)end
     end end
    end end
   end
   assert(body.Tools:FindFirstChild('Compare PNGs',true) and not body.Verify:FindFirstChild('Compare PNGs',true))
   assert(body.Checks.Back:FindFirstChild('Icon') and body.Settings.Back:FindFirstChild('Icon'))
  end)
  if size[1]>=420 then
   check(name..': short pages fit without scrolling',function()
    for _,page in {'Design','Settings','Rendering','Tools','Verify','Setup','Checks'}do
     ui.navigate(page);task.wait(.2)
     assert(not body.ScrollingEnabled and body.CanvasPosition.Y==0,page..' '..tostring(body.AbsoluteSize)..' '..tostring(body.CanvasSize))
     local p=body[page]
     assert(p.AbsolutePosition.Y+p.UIListLayout.AbsoluteContentSize.Y<=body.AbsolutePosition.Y+body.AbsoluteSize.Y+1,page)
    end
   end)
  end
  check(name..': populated review counts remain inside their row',function()
   local fixture=require(script.Parent.Fixture);ui.loadDocument(fixture);ui.preview();task.wait(.2)
   local row=body.Review:FindFirstChild('Change counts',true)
   local function checkBounds()
    local right=row.AbsolutePosition.X+row.AbsoluteSize.X;local bottom=row.AbsolutePosition.Y+row.AbsoluteSize.Y
    for _,cell in row:GetChildren()do if cell:IsA('GuiObject')then
     assert(cell.AbsoluteSize.X>0 and cell.AbsolutePosition.X>=row.AbsolutePosition.X and cell.AbsolutePosition.X+cell.AbsoluteSize.X<=right+1)
     assert(cell.AbsolutePosition.Y+cell.AbsoluteSize.Y<=bottom+1,'Count escaped review row: '..cell.Name)
    end end
   end
   checkBounds()
   for _,key in {'added','updated','unchanged','removed'}do row:FindFirstChild(key,true).Text='5000'end
   task.wait(.2);checkBounds()
   ui.preview()
  end)
  check(name..': visible text fits in both themes',function()
   for _,theme in {'dark','light'}do ui.setTheme(theme)
    for _,page in {'Setup','Design','Review','Verify','Templates','Progress','Complete','Failure','Tools','Settings','Rendering','Meter','Viewport','Focus','Source','Destination','Inbox','Help','Uploads','JSON','Changes','Images','Warnings','Mapping','Fields','NoReview','NoVerify'}do ui.navigate(page);task.wait(.1)
     for _,i in root:GetDescendants()do if i:IsA('TextLabel')and i.Text~=''and i.TextTransparency<1 then
      local visible=true;local p=i;while p and p~=root do if p:IsA('GuiObject')and not p.Visible then visible=false end;p=p.Parent end
      if visible then assert(i.TextBounds.X<=i.AbsoluteSize.X+1 and i.TextBounds.Y<=i.AbsoluteSize.Y+1,page..' | '..i.Text..' | '..tostring(i.AbsoluteSize)..' | '..tostring(i.TextBounds))end
     end end
    end
   end
  end)
  if size[1]==420 and size[2]==564 then
   check('native 420 × 564 uses approved typography and insets',function()
    local title=body.Design.Introduction['Page title']
    for _,page in {'Progress','Complete','Verify','Templates','Setup','Failure'}do
     ui.navigate(page);task.wait(.1)
     local intro=body[page].Introduction
     assert(intro['Page title'].FontFace==title.FontFace and intro['Page title'].TextSize==title.TextSize)
     assert(intro.Description.FontFace==body.Design.Introduction.Description.FontFace)
     local primary=root[page..' actions']:FindFirstChild('Primary arrow',true)
     if primary then
      assert(primary.Parent.FontFace==root['Design actions']['Review import'].FontFace)
      assert(primary.Parent.AbsoluteSize.Y==38 and primary.Position.Y.Offset==-1)
     end
    end
    ui.navigate('Setup');task.wait(.1)
    local card=body.Setup['Local helper']
    assert(math.abs(card.AbsolutePosition.Y-root.AbsolutePosition.Y-106)<4)
    assert(math.abs(ui.controls.helperState.AbsolutePosition.X-card.AbsolutePosition.X-12)<1)
    for _,item in card['Group title']:GetChildren()do assert(item.TextYAlignment==Enum.TextYAlignment.Center)end
   end)
   check('native received design matches mockup positions without overlaps',function()
    ui.navigate('Design');task.wait(.25)
    local function pos(i,x,y,w,h)
     local d=i.AbsolutePosition-root.AbsolutePosition
     assert(math.abs(d.X-x)<=1 and math.abs(d.Y-y)<=1 and i.AbsoluteSize==Vector2.new(w,h),i.Name..' '..tostring(d)..' '..tostring(i.AbsoluteSize))
    end
    pos(root.Navigation['Workflow divider'],17,240,32,1)
    pos(root.Navigation.Settings,5,501,55,52)
    pos(root.Connection,83,522,320,42)
    pos(body.Design.Rows,83,274,320,140)
    pos(ui.controls.receive,95,216,296,34)
    local thumb=body.Design:FindFirstChild('Board preview',true)
    pos(thumb,95,156,62,48)
    for _,v in thumb.Parent:GetChildren()do
     if v:IsA('TextLabel') and v.AbsolutePosition.Y>=thumb.AbsolutePosition.Y then
      assert(v.AbsolutePosition.X>=thumb.AbsolutePosition.X+thumb.AbsoluteSize.X and v.AbsolutePosition.Y+v.AbsoluteSize.Y<=ui.controls.receive.AbsolutePosition.Y,v.Text)
     end
    end
   end)
   check('receive, retry, receive again and review use the correct design',function()
    local calls=0
    local mock={connect=function()return 'test'end,pending=function()return {}end}
    function mock.receive(token)
     assert(token=='test');calls+=1
     if calls==1 then error('Send a design first')end
     local fixture=table.clone(require(script.Parent.Fixture))
     fixture.design=table.clone(fixture.design);fixture.design.name='Selection '..calls
     return game:GetService('HttpService'):JSONEncode(fixture)
    end
    local test=createUI(plugin,Importer,mock,{preview=true,host=host})
    test.designAction()
    assert(test.controls.primary.Interactable and not test.getDocument())
    test.designAction()
    assert(test.getDocument().design.name=='Selection 2' and test.getCurrentTab()=='Design')
    assert(test.controls.primary.Text=='Review import' and test.controls.receive.Visible)
    test.receive()
    assert(test.getDocument().design.name=='Selection 3')
    test.designAction()
    assert(test.getCurrentTab()=='Review' and calls==3)
    test.destroy()
   end)
   check('helper status remains independent of image credentials',function()
    local mock={connect=function()return 'test'end,status=function()error('status unavailable')end}
    local test=createUI(plugin,Importer,mock,{preview=true,host=host})
    test.navigate('Setup');assert(test.checkConnection())
    assert(test.controls.connection.Text:find('Connected'))
    mock.connect=function()error('offline')end
    assert(not test.checkConnection() and test.controls.connection.Text:find('Not connected'))
    test.destroy()
   end)
   check('failed upload retry returns to review and ambiguous responses block retries',function()
    local mode='fail';local attempts=0
    local mock={pending=function()return mode=='done' and {} or {'asset'} end,upload=function()
     attempts+=1
     if mode=='fail' then error('Upload key required')elseif mode=='unknown' then error('Upload outcome unknown')end
    end}
    local safe=table.clone(Importer)
    safe.apply=function()error('Unexpected object creation')end
    local test=createUI(plugin,safe,mock,{preview=true,host=host})
    test.loadDocument(require(script.Parent.Fixture));test.preview();test.apply()
    assert(test.getCurrentTab()=='Failure' and attempts==1)
    mode='done';test.retry();assert(test.getCurrentTab()=='Review' and attempts==2)
    mode='unknown';test.apply();assert(test.getCurrentTab()=='Failure')
    test.retry();assert(attempts==3 and test.getCurrentTab()=='Failure')
    test.destroy()
   end)
   check('replacement drift blocks uploads or final apply depending on when the scene changed',function()
    for _,drift in {2,3}do
     local safe=table.clone(Importer)
     local calls,uploads,applies=0,0,0
     local mock={pending=function()return {}end,upload=function()uploads+=1 end}
     local fixture=require(script.Parent.Fixture)
     safe.prepare=function(doc,...)
      local plan=Importer.prepare(doc,...)
      if doc~=fixture then return plan end
      calls+=1
      if calls==drift then plan.stats.classChanges=1 end
      return plan
     end
     safe.apply=function()applies+=1;error('Unexpected object creation')end
     local test=createUI(plugin,safe,mock,{preview=true,host=host})
     test.loadDocument(require(script.Parent.Fixture));test.preview();test.apply()
     assert(test.getCurrentTab()=='Failure' and calls==drift and uploads==drift-2 and applies==0,table.concat({drift,test.getCurrentTab(),calls,uploads,applies},", "))
     test.destroy()
    end
   end)
   check('image progress rotates without changing counts or interpreting asset markup',function()
    local safe=table.clone(Importer)
    local test,rotated,counter
    local mock={pending=function()return {'image'}end}
    function mock.upload(_,_,_,progress)
     progress(6,44,'Waiting for Roblox: <svg> & icon')
     local caption=test.controls.progressCaption
     local first=caption.Text
     local detail=test.root.Content.Progress:FindFirstChild('Progress detail',true)
     counter=detail.RichText and detail.Text=='<b>Image 6 of 44:</b> Waiting for Roblox: &lt;svg&gt; &amp; icon'
     task.wait(3.2)
     rotated=caption.Text~=first and test.controls.progressValue.Text=='28%'
     error('End simulated upload')
    end
    safe.verify=function()return {checks=5245,issues={},errors=0,warnings=0,notes=0,omitted=0}end
    test=createUI(plugin,safe,mock,{preview=true,host=host})
    test.loadDocument(require(script.Parent.Fixture));test.preview();test.apply()
    assert(rotated and counter and test.getCurrentTab()=='Failure')
    test.verify();task.wait(.2)
    local card=test.controls.verifyList:FindFirstChild('Card')
    assert(card.AbsoluteSize.Y<=36 and card.Description.TextFits)
    local item=test.root.Content.Verify.Rows['What verification checks']
    assert(item:IsA('TextButton') and not item:FindFirstChild('Disclosure marker'))
    test.navigate('Checks');assert(test.root.Content.Checks.Visible)
    test.destroy()
   end)
   check('template mapping displays current revision and remap notice',function()
    local safe=table.clone(Importer);local registry={}
    safe.getTemplates=function()return registry end
    safe.mapTemplate=function(key)registry[key]={instance=host,revision='fixture1'}end
    local test=createUI(plugin,safe,nil,{preview=true,host=host})
    test.navigate('Mapping')
    local panel=test.root.Content.Mapping
    panel:FindFirstChildWhichIsA('TextBox',true).Text='PrimaryButton'
    test.mapTemplate()
    local list=test.root.Content.Templates:FindFirstChild('Mapped in this place',true)
    assert(list.Visible and list.Label.Text:find('fixture1'))
    test.mapTemplate();assert(panel['Remap notice'].Visible)
    test.destroy()
   end)
  end
  ui.destroy();host:Destroy()
 end
 screen:Destroy();return results
end
