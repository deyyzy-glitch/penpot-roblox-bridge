-- Run outside the MCP recording with an isolated UI host and synthetic fixture.
return function(ui,fixture)
 local Http=game:GetService('HttpService');local selection=game:GetService('Selection');local previous=selection:Get();local results={};local imported
 local function check(name,fn)local ok,e=pcall(fn);table.insert(results,{name=name,passed=ok,error=not ok and tostring(e)or nil})end
 local root=ui.root or ui.widget.PenpotBridge;local body=root.Content
 check('empty import offers Receive first and verifier errors remain readable',function()
  ui.navigate('Design');assert(ui.controls.primary.Interactable and ui.controls.primary.Text=='Receive from Penpot' and not ui.controls.receive.Visible);assert(ui.verify()==nil);local text=body.Design['Error details'];assert(text.Visible and text.Text:find('Receive the same design'))
 end)
 check('sidebar routes isolate compact workflow pages',function()
  for _,name in {'Setup','Design','Review','Verify','Templates'}do ui.navigate(name);assert(ui.getCurrentTab()==name);local n=0;for _,p in body:GetChildren()do if p:IsA('Frame')and p.Visible then n+=1;assert(p.Name==name)end end;assert(n==1)end
 end)
 check('settings and templates leave the import action on its own hidden page',function()ui.navigate('Setup');assert(not body.Design.Visible and not body.Review.Visible);ui.navigate('Templates');assert(not body.Design.Visible and not body.Review.Visible)end)
 check('connection test gives explicit connected state across themes',function()assert(ui.checkConnection());assert(ui.controls.connection.Text:find('Connected'));ui.setTheme('light');assert(ui.controls.connection.TextColor3==Color3.fromRGB(50,103,71));ui.setTheme('dark');assert(ui.controls.connection.TextColor3==Color3.fromRGB(131,189,148))end)
 local d=Http:JSONDecode(Http:JSONEncode(fixture));d.source.fileId='ui-overhaul-regression';d.design.name='UI workflow fixture';d.assets={};d.assetMap={};local keep={};for _,n in d.design.children do if n.type~='path'then table.insert(keep,n)end end;d.design.children=keep
 check('loading a design enables review and clears the error notice',function()ui.loadDocument(d);assert(ui.getDocument()==d and ui.getCurrentTab()=='Design'and ui.controls.primary.Interactable and not body.Design['Error details'].Visible)end)
 check('review navigation shows counts, destination and the import action',function()
  assert(ui.controls.primary.Text=='Review import' and ui.controls.receive.Visible and ui.controls.receive.Text=='Receive from Penpot')
  ui.designAction();assert(ui.getCurrentTab()=='Review'and ui.controls.primary.Text=='Import design')
  for _,name in {'added','updated','unchanged','removed'}do assert(tonumber(body.Review:FindFirstChild(name,true).Text))end
  assert(body.Review:FindFirstChild('Review destination',true).Text==ui.getTarget():GetFullName())
  assert(body.Review:FindFirstChild('Upload count',true).Text=='No new uploads')
  assert(not ui.controls.replacement.Visible)
 end)
 check('Review inspector opens a safe sample and clears it on collapse',function()
  ui.navigate("Inspect")
  local pane=body.Inspect:FindFirstChild("Inspect & adjust",true)
  assert(pane and pane:IsA("Frame"))
  pane:FindFirstChildWhichIsA("TextBox").Text="Sample"
  pane.Visible=true;task.wait(.25)
  assert(pane:FindFirstChildWhichIsA("UIScale",true))
  assert(not pane:FindFirstChildWhichIsA("LuaSourceContainer",true))
  pane.Visible=false;task.wait()
  assert(not pane:FindFirstChildWhichIsA("UIScale",true));pane:FindFirstChildWhichIsA("TextBox").Text="";ui.navigate("Review")
 end)
 check('reviewed UI imports through the approved completion screen',function()imported=ui.apply();assert(imported and imported.Parent and ui.getCurrentTab()=='Complete');assert(tonumber(ui.controls.results.added.Text)>0 and ui.controls.results.updated.Text=='0'and ui.controls.results.images.Text=='0');assert(ui.getVerification()==nil)end)
 check('verification opens its own page and renders findings',function()local r=ui.verify();assert(r and r.errors==0 and ui.getCurrentTab()=='Verify');assert(ui.controls.verifySummary.Text:find('checks'));assert(ui.getVerification()==r)end)
 check('finding selection still selects the affected object',function()local r=ui.getVerification();assert(#r.issues>0);ui.selectFinding(1);assert(selection:Get()[1]==r.issues[1].instance)end)
 check('leaving verification does not clear results or disable reimport',function()local r=ui.getVerification();ui.navigate('Templates');ui.navigate('Verify');assert(ui.getVerification()==r);ui.navigate('Design');assert(ui.controls.primary.Interactable)end)
 check('unchanged reimport reports real zero creation rather than example counts',function()ui.preview();assert(ui.apply()==imported);assert(ui.controls.results.added.Text=='0'and ui.controls.results.updated.Text=='0')end)
 check('class-changing reimport requires approval only in its reviewed plan',function()
  local changed=Http:JSONDecode(Http:JSONEncode(d));local node
  for _,child in changed.design.children do if child.type=='text'then node=child;break end end
  assert(node,'Fixture needs an editable text layer');node.type='rectangle';ui.loadDocument(changed);ui.preview()
  ui.selectChange(1);assert(selection:Get()[1]:GetAttribute('P2R_Id')==node.id,'Wrong replacement selected')
  assert(ui.controls.replacement.Visible and not ui.controls.primary.Interactable and not ui.getOptions().allowClassChanges)
  assert(ui.apply()==nil and imported.Parent,'Unapproved replacements must be blocked');ui.loadDocument(d);ui.preview();assert(not ui.controls.replacement.Visible and ui.controls.primary.Interactable)
 end)
 check('Review distinguishes identically named replacements and rejects a detached object',function()
  local copy=Http:JSONDecode(Http:JSONEncode(d))
  local ids={}
  for _,child in copy.design.children do
   if child.type=='text' or child.type=='rectangle' then
    child.name='Identical card';child.type='rectangle';child.behavior=nil;child.button=not child.button
    table.insert(ids,child.id)
   end
  end
  assert(#ids==2)
  ui.loadDocument(copy);ui.preview()
  ui.selectChange(1);local one=selection:Get()[1];assert(one:GetAttribute('P2R_Id')==ids[1])
  ui.selectChange(2);local two=selection:Get()[1];assert(two:GetAttribute('P2R_Id')==ids[2])
  local parent=two.Parent;two.Parent=nil;selection:Set({one});ui.selectChange(2)
  local retained=selection:Get()[1]==one;two.Parent=parent;assert(retained)
  ui.loadDocument(d);ui.preview()
 end)
 check('light and dark retain imported typography and geometry',function()
  local title=body.Design:FindFirstChild('Page title',true);local size,font,position=title.TextSize,title.FontFace,title.Position
  ui.setTheme('light');assert(ui.getTheme()=='light'and root.BackgroundColor3==Color3.fromRGB(246,246,248));assert(title.TextSize==size and title.FontFace==font and title.Position==position)
  ui.setTheme('dark');assert(ui.getTheme()=='dark'and root.BackgroundColor3==Color3.fromRGB(21,21,23))
 end)
 check('approved import page retains authored coordinates',function()ui.navigate('Design');body.CanvasPosition=Vector2.zero;task.wait();local title=body.Design:FindFirstChild('Page title',true);local delta=title.AbsolutePosition-root.AbsolutePosition;assert(math.abs(delta.X-83)<1 and math.abs(delta.Y-67)<1);assert(root.AbsoluteSize.X==420);assert(title:GetAttribute('PenpotLayer') and ui.controls.receive:GetAttribute('PenpotLayer'));assert(body.Review:FindFirstChild('Review destination',true):GetAttribute('PenpotLayer'))end)
 if imported then imported:Destroy()end;selection:Set(previous);return results
end
