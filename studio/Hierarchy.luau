-- layout and icons are injected from the measured Penpot exports by build.mjs.
return function(m,c)
 local root,rail,pages=m.root,m.rail,m.pages
 local home=layout.import
 m.icons=icons
 local strong=Font.new(Font.fromEnum(Enum.Font.BuilderSans).Family,Enum.FontWeight.SemiBold)
 local normal=Font.fromEnum(Enum.Font.SourceSans)
 local function box(parent,name,pos,size,role)
  local v=m:new('Frame',parent,{Name=name,Position=pos,Size=size,BorderSizePixel=0,BackgroundTransparency=role and 0 or 1})
  if role then m:style(v,{BackgroundColor3=role})end
  return v
 end
 local function label(p,text,x,y,w,h,bold,size)
  local t=m:label(p,text,size or 14,bold and 'text' or 'muted')
  t.Position=UDim2.fromOffset(x,y);t.Size=UDim2.new(1,w,0,h);t.AutomaticSize=Enum.AutomaticSize.None
  t.FontFace=bold and strong or normal;t.TextYAlignment=Enum.TextYAlignment.Center
  t.TextWrapped=false;t.TextTruncate=Enum.TextTruncate.AtEnd;t.LineHeight=1
  return t
 end
 local function icon(p,key,x,y,size)
  local i=m:icon(p,key,size or 17)
  if i then i.Position=UDim2.new(x<0 and 1 or 0,x,.5,y);m:style(i,{ImageColor3='muted'})end
  return i
 end
 local function click(b,fn)m:connect(b.MouseButton1Click,fn)end
 local function btn(p,name,fn)
  local b=m:button(p,'',false,true);b.Name=name
  if fn then click(b,fn)end
  return b
 end
 local function raised(b)
  local plate=box(b,'Surface',UDim2.new(),UDim2.fromScale(1,1),'button');m:round(plate,6)
  return plate
 end
 local parentTab={}
 local commands={}
 local function cmd(text,page,extra,fn)
  table.insert(commands,{text,page,extra or '',fn or function()c.go(page)end})
 end
 local function backLink(b,caption)
  b.Text=''
  local arrow=icon(b,'back',9,0,18)
  if arrow then m:style(arrow,{ImageColor3='text'})end
  local t=label(b,caption,23,0,-23,b.Size.Y.Offset,true,14)
  t.Name='Back label'
 end
 local function sub(id,name,hint,parent)
  local p=pages[id] or c.page(id,name,hint or '')
  parentTab[id]=parent or 'Design'
  local back=btn(p,'Back',function()if parentTab[id]=='Review' then c.show('Review')else c.go(parentTab[id])end end)
  backLink(back,({Design='Import',Setup='Settings'})[parentTab[id]] or parentTab[id])
  back.LayoutOrder=-25
  if hint=='' then p.Introduction.Description.Visible=false end
  return p
 end
 local function list(p,order)
  local f=m:stack(p,'Rows',0);f.LayoutOrder=order or 1;f.BackgroundTransparency=0;f.BorderSizePixel=0
  m:style(f,{BackgroundColor3='card'});m:round(f,9)
  return f
 end
 local function row(p,key,title,hint,fn,rect,button)
  local b=button or btn(p,title,fn)
  local index=(p:GetAttribute('RowCount') or 0)+1
  p:SetAttribute('RowCount',index)
  b.Parent=p;b.LayoutOrder=index;b.Text='';b.BackgroundTransparency=1
  local h=rect and rect[4] or hint and 56 or 42
  b.Size=UDim2.new(1,0,0,h)
  if rect then b:SetAttribute('PenpotLayer',rect[5])end
  if index>1 then box(b,'Divider',UDim2.new(),UDim2.new(1,0,0,1),'line')end
  icon(b,key,20,0);icon(b,'next',-19,0,14)
  local titleLabel=label(b,title,39,hint and 9 or (h-20)/2,-68,20,true)
  local desc=hint and label(b,hint,39,26,-68,20)
  return b,desc,titleLabel
 end
 local function link(p,key,title,hint,to,rect,extra)
  local function go()
   if to=='JSON' or to=='Source' then
    parentTab[to]=p:IsDescendantOf(pages.Tools) and 'Tools' or (to=='JSON' and 'Source' or 'Design')
    pages[to].Back['Back label'].Text=({Source='Open a design',Tools='Tools',Design='Import'})[parentTab[to]]
   end
   c.go(to)
  end
  cmd(title,to,extra or hint,go)
  return row(p,key,title,hint,go,rect)
 end
 m:round(root,12)
 root.Header.BackgroundTransparency=1
 local divider=box(rail,'Workflow divider',UDim2.new(),UDim2.fromOffset(32,1),'line')
 local tabs={{'Design','Import','import'},{'Review','Review','review'},{'Verify','Verify','verify'},{'Templates','Templates','templates'},{'Tools','Tools','tools'},{'Setup','Settings','connection'}}
 for _,v in tabs do
  local b=btn(rail,v[2],function()c.go(v[1])end);c.nav[v[1]]=b
  b:SetAttribute('PenpotLayer',home[v[3]=='review' and 'reviewTab' or v[3]][5])
  local i=m:icon(b,v[3],18)
  local t=label(b,v[2],0,28,0,17,false,13);t.Name='Caption';t.TextXAlignment=Enum.TextXAlignment.Center
  local marker=box(b,'Active indicator',UDim2.new(0,-5,.5,-11),UDim2.fromOffset(2,22),'text');m:round(marker,1)
  cmd(v[2],v[1])
 end
 local search=btn(root.Header,'Find tools')
 local tile=raised(search);icon(tile,'search',16,0,14);label(tile,'Find tools',32,0,-49,30)
 local key=box(tile,'Shortcut',UDim2.fromOffset(90,6),UDim2.fromOffset(17,18));m:round(key,4)
 local slash=label(key,'/',0,0,0,18,false,12);slash.TextXAlignment=Enum.TextXAlignment.Center
 for _,outline in {tile,key}do
  local stroke=m:new('UIStroke',outline,{Thickness=1});m:style(stroke,{Color='line'})
 end
 -- Only the visible page contributes to the canvas. Hidden pages can be much taller.
 local body=m.body
 body.AutomaticCanvasSize=Enum.AutomaticSize.None
 local function measure()
  local bottom=0
  for _,p in pages do
   if p.Visible then
    bottom=p.Position.Y.Offset+p:FindFirstChildOfClass('UIListLayout').AbsoluteContentSize.Y
    break
   end
  end
  local overflow=math.ceil(bottom)>body.AbsoluteSize.Y
  body.ScrollingEnabled=overflow
  body.CanvasSize=UDim2.fromOffset(0,overflow and math.ceil(bottom)+12 or 0)
  if not overflow then body.CanvasPosition=Vector2.zero end
 end
 local function arrange(height,compact,title,version,logo)
  local thin=root.AbsoluteSize.Y<515
  local w=compact and 56 or home.NAV[3];local pad=compact and 12 or home.Import[1]-w
  local top=home.NAV[2]
  root.Header.Size=UDim2.new(1,0,0,top);version.Visible=false
  logo.Size=UDim2.fromOffset(52,top);title.Position=UDim2.fromOffset(48,0);title.Size=UDim2.new(1,-180,1,0)
  title.FontFace=strong;title.TextSize=15
  search.Position=UDim2.new(1,-128,0,10);search.Size=UDim2.fromOffset(home.search[3],home.search[4])
  rail.Size=UDim2.new(0,w,1,-top);rail.Position=UDim2.fromOffset(0,top)
  divider.Position=UDim2.new(.5,-16,0,thin and 143 or 189)
  for j,v in tabs do
   local b=c.nav[v[1]];local d=home[v[3]=='review' and 'reviewTab' or v[3]]
   b.Size=UDim2.fromOffset(w-11,thin and 42 or d[4])
   b.Position=j==6 and UDim2.new(0,5,1,thin and -48 or -63)or UDim2.fromOffset(5,thin and (6+(j-1)*45+(j>3 and 10 or 0))or d[2]-top)
   local i=b:FindFirstChild('Icon');if i then i.Position=UDim2.new(.5,0,0,thin and 12 or 17)end
   b.Caption.Position=UDim2.fromOffset(-4,thin and 21 or 27);b.Caption.Size=UDim2.new(1,8,0,18)
   b.Caption.TextSize=compact and 11 or 13
   b['Active indicator'].Position=UDim2.new(0,-5,.5,-11)
  end
  local theme=rail:FindFirstChild('Switch appearance')
  if theme then theme.Size=UDim2.fromOffset(w-11,32);theme.Position=UDim2.new(0,5,1,thin and -83 or -100)end
  local short=root.AbsoluteSize.Y<558
  for id,p in pages do
   if p.Visible then
    local area=m.actions[id]
    if area:GetAttribute('BoardHeight') then
     height=area.Status.Visible and area.AbsoluteSize.Y+17 or 60
    elseif area.AbsoluteSize.Y==0 then height=0 end
   end
  end
  m.body.Position=UDim2.fromOffset(w,top);m.body.Size=UDim2.new(1,-w,1,-top-42-height)
  m.footer.Position=UDim2.new(0,w+pad,1,-42);m.footer.Size=UDim2.new(1,-w-2*pad,0,42)
  for id,p in pages do
   local dense=short and (id=='Settings' or id=='Rendering')
   p:FindFirstChildOfClass('UIListLayout').Padding=UDim.new(0,dense and 8 or m.workflow.gap)
   p.Position=UDim2.fromOffset(pad,dense and 10 or 16);p.Size=UDim2.new(1,-2*pad,0,0)
   local a=m.actions[id];a.Position=UDim2.new(0,w+pad,1,-56);a.Size=UDim2.new(1,-w-2*pad,0,a:GetAttribute('BoardHeight')or 0)
  end
  measure()
 end
 local f=c.front;local d=f.design;local ctl=c.controls
 local function primary(id,title,fn)
  local b=m:button(m.actions[id],title,true)
  b.LayoutOrder=100;b.FontFace=strong;b.TextSize=15
  b['Primary arrow'].FontFace=strong;b['Primary arrow'].Position=UDim2.new(1,-18,0,-1)
  if fn then click(b,fn)end
  return b
 end
 local function clean(b)
  for _,v in b:GetChildren()do
   if v:IsA('UIPadding') or v:IsA('UIStroke')then v:Destroy()end
  end
  b.Text='';b.BackgroundTransparency=1
  return b
 end
 local function actionRow(group,key,title,hint,b)
  return row(group,key,title,hint,nil,nil,clean(b))
 end
 local function empty(id,tab,title,description)
  local p=c.page(id,tab,'')
  p.Introduction.Description.Visible=false;parentTab[id]=tab
  local panel=m:card(p)
  local sym=box(panel,'Symbol',UDim2.new(),UDim2.new(1,0,0,32))
  local mark=m:icon(sym,tab:lower(),24);if mark then m:style(mark,{ImageColor3='muted'})end
  local t=m:label(panel,title,15);t.FontFace=strong;t.TextXAlignment=Enum.TextXAlignment.Center
  local h=m:label(panel,description,14,'muted');h.FontFace=normal;h.TextXAlignment=Enum.TextXAlignment.Center
  primary(id,'Go to import',function()c.go('Design')end)
 end
 empty('NoReview','Review','No design received','Receive a board or open a file to see its changes.')
 empty('NoVerify','Verify','No import to verify','Receive the design you want to check in Studio.')
 local target=sub('Destination','Destination','Choose where the design goes in Studio.')
 f.destination.frame.Visible=false
 local choices=list(target)
 local starter=row(choices,'destination','StarterGui',nil,nil)
 c.bind(starter,c.starter)
 local current,_,currentName=row(choices,'destination','Current destination','Selected destination',function()c.go('Design')end)
 local picked,pickInfo,pickName=row(choices,'destination','Explorer selection','Select a UI object in Explorer.')
 local selectButton=primary('Destination','Use selection')
 local function choose()c.chooseTarget(c.selection:Get()[1])end
 c.bind(picked,choose);c.bind(selectButton,choose)
 local function selection()
  local obj=c.selection:Get()[1]
  local dest=c.selectedTarget()
  if pages.Fields then
   pages.Fields.Introduction.Description.Text=obj and ('Explorer selection · '..obj.Name) or 'Select a label in Explorer to assign a field.'
  end
  current.Visible=dest~=game.StarterGui
  currentName.Text=dest:GetFullName()
  pickName.Text=obj and obj.Name..' / '..obj.ClassName or 'Explorer selection'
  pickInfo.Text=obj and 'Current Explorer selection' or 'Select a UI object in Explorer.'
  for _,item in {current,starter}do
   local img=item:FindFirstChild('Selected')
   if not img then
    img=m:icon(item,'workflowCheck',16)
    if img then img.Name='Selected';img.Position=UDim2.new(1,-19,.5,0)end
   end
   local on=(item==current)==current.Visible
   if img then img.Visible=on end
   for _,i in item:GetChildren()do if i.Name=='Icon' and i.Position.X.Scale==1 then i.Visible=not on end end
  end
 end
 m:connect(c.selection.SelectionChanged,selection);selection()
 local file=sub('Source','Open a design','')
 local fileRows=list(file)
 local inbox=sub('Inbox','Board inbox','Choose a board sent from Penpot.')
 c.inbox.Parent=file;c.inbox.LayoutOrder=3;c.browse.Parent=inbox;c.browse.LayoutOrder=1
 actionRow(fileRows,'archive','Saved Penpot file','Choose a board using the helper.',c.inbox['Open in helper'])
 for _,v in c.inbox:GetChildren()do
  if v:IsA('TextLabel')and v.Text~=''then v.Visible=false end
 end
 c.list.Parent=inbox;c.pick.Parent=inbox;c.choice.Parent=inbox
 local picks=m:stack(inbox,'Revisions',6);picks.LayoutOrder=3
 local pool={}
 function m.boardList(boards,receive)
  m.inboxCount(#boards)
  c.pick.Visible=false;c.choice.Visible=false;c.list.Visible=#boards==0
  for _,item in pool do item.b.Visible=false end
  for j,v in boards do
   local item=pool[j]
   if not item then
    item={b=m:button(picks,'Board '..j)};pool[j]=item
    c.bind(item.b,function()item.receive(j)end)
   end
   item.receive=receive;item.b.Visible=true;item.b.Text=v.name..'  ·  r'..v.revision
  end
 end
 local json=sub('JSON','Design JSON','Paste or inspect a design bundle.')
 local a=f.advanced
 a.frame.Visible=false
 a.json.Parent.Parent=json;a.json.Parent.Visible=true
 for _,i in a.json.Parent:GetChildren()do if i:IsA('TextLabel')then i.Visible=false end end
 actionRow(fileRows,'bundle','Open JSON bundle','Load a portable design with images.',a.openButton)
 link(fileRows,'json','Design JSON','Paste or inspect a document.','JSON')
 actionRow(fileRows,'direct','Direct .penpot import','Experimental · Simple native layers only.',c.archive)
 local function promote(id,b)
  b:SetAttribute('Promoted',true)
  b.Parent=m.actions[id];b.LayoutOrder=100;b.Size=UDim2.new(1,0,0,38)
  b.TextXAlignment=Enum.TextXAlignment.Left;b.FontFace=strong;b.TextSize=15
  local arrow=label(b,'→',0,0,0,38,true,15)
  arrow.Name='Primary arrow';arrow.TextXAlignment=Enum.TextXAlignment.Right
  arrow.Position=UDim2.new(1,-18,0,-1);arrow.Size=UDim2.fromOffset(18,38)
  local function paint()
   b.BackgroundTransparency=b.Interactable and 0 or .58;b.TextTransparency=b.BackgroundTransparency;arrow.TextTransparency=b.TextTransparency
   m:style(b,{BackgroundColor3='accent',TextColor3='ink'});m:style(arrow,{TextColor3='ink'})
  end
  m:connect(b:GetPropertyChangedSignal('Interactable'),paint);table.insert(m.painters,paint);paint()
 end
 promote('JSON',c.applyJSON)
 local settings=sub('Settings','Import settings','Choose how Studio handles this import.')
 local rendering=sub('Rendering','Advanced rendering','Only compatible layers are affected.')
 local function toggles(p,defs)
  local group=list(p)
  for j,v in defs do
   local b=v[3]
   b.Parent=group;b.LayoutOrder=j;b.Position=UDim2.new();b.Size=UDim2.new(1,0,0,57);b.TextTransparency=1
   b.Text='';b.BackgroundTransparency=1
   if b:FindFirstChildOfClass('UIPadding')then b:FindFirstChildOfClass('UIPadding'):Destroy()end
   if b:FindFirstChildOfClass('UIStroke')then b:FindFirstChildOfClass('UIStroke'):Destroy()end
   if j>1 then box(b,'Divider',UDim2.new(),UDim2.new(1,0,0,1),'line')end
   local t=label(b,v[1],12,8,-58,20,true);t.ZIndex=7
   local hint=label(b,v[2],12,26,-55,22,false,13);hint.ZIndex=7;hint.TextWrapped=true;hint.TextTruncate=Enum.TextTruncate.None
   local track=box(b,'Switch',UDim2.new(1,-39,.5,-8),UDim2.fromOffset(27,16),'line');m:round(track,8);track.ZIndex=7
   local knob=box(track,'Knob',UDim2.fromOffset(3,3),UDim2.fromOffset(10,10),'muted');m:round(knob,5);knob.ZIndex=8
   v.paint=function(on)
    b.TextTransparency=1;knob.Position=UDim2.fromOffset(on and 14 or 3,3)
    m:style(track,{BackgroundColor3=on and 'accent' or 'line'});m:style(knob,{BackgroundColor3=on and 'ink' or 'muted'})
   end
   cmd(v[1],p.Name,v[2])
  end
  primary(p.Name,'Done',function()c.go('Design')end)
  return function(values)
   local n=0
   for _,v in defs do local on=values[v[4]];v.paint(on);if on then n+=1 end end
   return n
  end
 end
 local function opt(k)return ctl.optionButtons[k][1]end
 local responsive=m:button(settings,'Responsive sizing')
 c.bind(responsive,function()c.options.responsive=not c.options.responsive;c.invalidate()end)
 local basic=toggles(settings,{
  {'Hide removed layers','Keep the objects and their references.',opt('hideRemoved'),'hideRemoved'},
  {'Native uniform grids','Use UIGridLayout on compatible grids.',opt('nativeGrids'),'nativeGrids'},
  {'Gameplay references','Generate a module to find imported UI.',opt('generateRefs'),'generateRefs'},
  {'Use design values','Overwrite unlocked local edits.',opt('force'),'force'},
  {'Responsive sizing','Follow constraints when resizing.',responsive,'responsive'}})
 local sw=c.switches
 local advanced=toggles(rendering,{
  {'Clip rounded cards','Clip art inside rounded corners.',sw.clip,'clip'},
  {'Live gradient counters','Keep compatible text editable.',sw.labels,'labels'},
  {'Live gradient outlines','Use a gradient on a native stroke.',sw.outlines,'outlines'},
  {'Flexible grid spans','Resize cards across columns.',sw.spans,'spans'},
  {'Grow column labels','Move siblings as text wraps.',sw.grow,'grow'}})

 local function topButton(p,title,fn)
  local heading=p.Introduction['Page title']
  local b=btn(heading,title,fn);b.Position=UDim2.new(1,-117,0,0);b.Size=UDim2.fromOffset(117,26)
  b.Text=title;b.FontFace=normal;b.TextSize=14;b.TextXAlignment=Enum.TextXAlignment.Right
  return b
 end
 local design=pages.Design;design.Introduction.Description.Visible=false
 local browse=topButton(design,'Board inbox',function()c.go('Inbox');c.refreshInbox()end)
 browse.Text=''
 local inboxIcon=m:icon(browse,'inbox',14);if inboxIcon then m:style(inboxIcon,{ImageColor3='muted'})end
 local inboxText=label(browse,'Board inbox',0,0,0,26,false,14)
 inboxText.Name='Inbox label';inboxText.Size=UDim2.fromOffset(0,26);inboxText.AutomaticSize=Enum.AutomaticSize.X
 inboxText.FontFace=Font.fromEnum(Enum.Font.BuilderSans);inboxText.TextTruncate=Enum.TextTruncate.None
 local inboxBadge=box(browse,'Count',UDim2.new(),UDim2.fromOffset(18,16),'button');m:round(inboxBadge,6)
 local amount=label(inboxBadge,'',0,0,0,16,false,12);amount.TextXAlignment=Enum.TextXAlignment.Center
 inboxBadge.Visible=false
 m:new('UIListLayout',browse,{FillDirection=Enum.FillDirection.Horizontal,VerticalAlignment=Enum.VerticalAlignment.Center,HorizontalAlignment=Enum.HorizontalAlignment.Right,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,5)})
 m:new('UIPadding',browse,{PaddingRight=UDim.new(0,6)})
 function m.inboxCount(n)
  inboxBadge.Visible=n~=nil
  amount.Text=n and (n>99 and '99+' or tostring(n))or ''
  inboxBadge.Size=UDim2.fromOffset(n and n>9 and 23 or 18,16)
 end
 cmd('Board inbox','Inbox','browse revisions')
 local card=d.frame
 local source=btn(card,'Open file',function()c.go('Source')end)
 source.Position=UDim2.new(1,-98,0,12);source.Size=UDim2.fromOffset(86,26);source.ZIndex=5
 local surface=raised(source);icon(surface,'source',16,0,16);label(surface,'Open file',32,0,-32,26,true,13)
 cmd('Open file','Source','saved Penpot file archive bundle')
 local receive=d.receive
 receive.AnchorPoint=Vector2.new(0,1);receive.Position=UDim2.new(0,12,1,-12);receive.Size=UDim2.new(1,-24,0,34)
 receive.TextXAlignment=Enum.TextXAlignment.Center;receive.FontFace=strong;receive.TextSize=14
 local function paintReceive()
  receive.BackgroundTransparency=0;m:style(receive,{BackgroundColor3='button',TextColor3='text'})
 end
 m:round(receive,6);paintReceive()
 local receiveIcon=m:icon(receive,'receive',15)
 if receiveIcon then
  receiveIcon.ZIndex=6
  m:new('UIPadding',receive,{PaddingLeft=UDim.new(0,23)})
  local function align()
   receiveIcon.Position=UDim2.new(.5,-math.round(receive.TextBounds.X/2)-16,.5,0)
  end
  m:connect(receive:GetPropertyChangedSignal('TextBounds'),align);align()
 end
 local image=box(card,'Board preview',UDim2.fromOffset(12,50),UDim2.fromOffset(62,48),'button')
 image.ZIndex=3;m:round(image,6);d.symbol.Visible=false
 local last
 local function thumbnail(doc)
  if last==doc and #image:GetChildren()>1 then return end
  last=doc
  for _,v in image:GetChildren()do if not v:IsA('UICorner')then v:Destroy()end end
  local rootNode=doc and doc.design
  local drawn=0
  if rootNode then
   local scale=math.min(58/math.max(1,rootNode.width),44/math.max(1,rootNode.height))
   local function visit(node,x,y)
    if drawn>=70 then return end
    local color=node.fills and node.fills[1] and node.fills[1].fillColor or node.color
    if type(color)=='table'then color=color.color end
    if type(color)=='string' and color:match('^#%x%x%x%x%x%x$')then
     local w,h=node.width*scale,node.height*scale
     if x>=0 and y>=0 and x+w<=62 and y+h<=48 then
      local part=box(image,'Layer',UDim2.fromOffset(x,y),UDim2.fromOffset(math.max(1,w),math.max(1,h)))
      part.BackgroundTransparency=0;part.BackgroundColor3=Color3.fromHex(color);part.ZIndex=4;drawn+=1
     end
    end
    for _,child in node.children or {}do visit(child,x+(child.x or 0)*scale,y+(child.y or 0)*scale)end
   end
   visit(rootNode,(62-rootNode.width*scale)/2,(48-rootNode.height*scale)/2)
  end
  if drawn<2 then local i=m:icon(image,'destination',21);if i then i.ZIndex=5 end end
 end
 local function fit()
  local h=math.max(18,d.name.AbsoluteSize.Y)
  d.name.Position=UDim2.fromOffset(86,57)
  d.meta.Position=UDim2.fromOffset(86,57+h)
  local reserve=receive.Visible and 54 or 12
  card.Size=UDim2.new(1,0,0,math.max(102,57+h+d.meta.AbsoluteSize.Y)+reserve)
 end
 d.fit=fit
 for _,v in {d.name,d.meta}do
  v.Size=UDim2.new(1,-98,0,18);v.LineHeight=1
  m:connect(v:GetPropertyChangedSignal('AbsoluteSize'),fit)
 end
 d.name.Position=UDim2.fromOffset(86,57);d.name.FontFace=strong;d.name.TextSize=15
 for _,p in {design,pages.Review,pages.Setup}do
  local t=p.Introduction['Page title'];t.Size=UDim2.new(1,0,0,27)
 end
 local rows=list(design,card.LayoutOrder+1)
 local _,dest=link(rows,'destination','Destination','StarterGui','Destination',home.destination,'Use selection')
 local settingsBtn=link(rows,'settings','Import settings',nil,'Settings',home.settings)
 local renderBtn=link(rows,'render','Advanced rendering',nil,'Rendering',home.render,'experimental options')
 local function badge(b)
  local t=label(b,'',0,0,-33,42,false,13);t.TextXAlignment=Enum.TextXAlignment.Right
  return t
 end
 local defaults=badge(settingsBtn);local count=badge(renderBtn)
 local tools=pages.Tools
 tools.Introduction.Description:SetAttribute('Section',true)
 tools.Introduction:FindFirstChildOfClass('UIListLayout').Padding=UDim.new(0,16)
 local gameList=list(tools)
 for _,v in {{'meter','Meter template','Health, XP and progress bars.','Meter'},{'preview','3D preview','Fit a collectible to a viewport.','Viewport'},{'focus','Controller focus','Check navigation and restore focus.','Focus'}}do
  link(gameList,v[1],v[2],v[3],v[4],layout.tools[v[1]])
  sub(v[4],v[2],nil,'Tools')
 end
 for _,id in {'Meter','Viewport','Focus'}do
  local action=({Meter='Create meter template',Viewport='Save preview as template',Focus='Audit controller focus'})[id]
  promote(id,pages[id]:FindFirstChild(action,true))
 end
 local files=m:label(tools,'Design files',14);files.LayoutOrder=2;files.FontFace=strong;files.Size=UDim2.new(1,0,0,17)
 local fileList=list(tools,3)
 link(fileList,'archive','Import saved design',nil,'Source',layout.tools.archive)
 local function external(p,key,title,route,rect)
  local b=row(p,key,title,nil,nil,rect)
  c.bind(b,function()c.openHelper(route)end)
  return b
 end
 external(fileList,'compare','Compare PNGs','open-tools',layout.tools.compare)
 link(fileList,'json','Design JSON',nil,'JSON',layout.tools.json)
 local setup=pages.Setup
 setup.Introduction.Description.Visible=false
 c.helper:FindFirstChildOfClass('UIListLayout').Padding=UDim.new(0,0)
 local links=list(setup,2)
 local upload=sub('Uploads','Image uploads','','Setup')
 c.upload.Parent=upload;m.cardTitles[c.upload].Text='Upload authorization'
 local _,uploadInfo=link(links,'uploads','Image uploads',c.uploadBadge.Text,'Uploads',layout.connection.uploads)
 m:connect(c.uploadBadge:GetPropertyChangedSignal('Text'),function()uploadInfo.Text=c.uploadBadge.Text end)
 external(links,'setup','Helper status & setup','open-setup',layout.connection.setup)
 external(links,'download','Download helper','open-download',layout.connection.download)
 external(links,'github','GitHub repository','open-github',layout.connection.github)
 local help=sub('Help','Setup help','','Setup')
 local helpPane=c.help['Setup help']
 helpPane.Parent=m:card(help);helpPane.Visible=true;c.help.Visible=false
 link(links,'help','Setup help',nil,'Help',layout.connection.help)
 promote('Setup',c.check)
 local review=c.review
 local rp=pages.Review
 rp.Introduction.Description.Visible=false
 backLink(topButton(rp,'Edit import',function()c.go('Design')end),'Edit import')
 review.actions.back.Visible=false
 local summary=review.summary
 summary.stackCounts=true
 local counts=summary.frame['Change counts']
 for _,cell in counts:GetChildren()do
  if cell:IsA('Frame')then
   cell.Size=UDim2.fromOffset(0,42)
   local flow=cell:FindFirstChildOfClass('UIListLayout')
   flow.FillDirection=Enum.FillDirection.Vertical;flow.Padding=UDim.new(0,1)
   for _,t in cell:GetChildren()do if t:IsA('TextLabel')then
    t.Size=UDim2.fromOffset(0,t.LayoutOrder==1 and 23 or 18)
    if t.LayoutOrder==1 then t.FontFace=strong;t.TextSize=18 else t.Text=t.Text:gsub('^%l',string.upper)end
   end end
  end
 end
 summary.preserved.Parent=review.warnings.details.Parent
 summary.preserved.LayoutOrder=-1;summary.preserved.Size=UDim2.new(1,0,0,18)
 local menu=list(rp,summary.frame.LayoutOrder+1)
 local inspector=rp:FindFirstChild('Inspect & adjust',true)
 local changes=sub('Changes','Layer changes','','Review')
 local images=sub('Images','Image assets','','Review')
 local warningPage=sub('Warnings','Review warnings','','Review')
 local inspectPage=sub('Inspect','Inspect & adjust','','Review')
 local function transfer(group,page)
  local content=group.details.Parent
  group.frame.Visible=false
  content.Parent=m:card(page);content.Visible=true
  content.Position=UDim2.new();content.Size=UDim2.new(1,0,0,0)
 end
 transfer(review.changes,changes);transfer(review.warnings,warningPage)
 review.quality.frame.Parent=changes;review.quality.frame.LayoutOrder=0
 review.images.frame.Parent=images
 local oldInspector=inspector.Parent
 inspector.Parent=m:card(inspectPage)
 local nextLayer=inspector.Next
 nextLayer.Parent=inspectPage.Introduction['Page title']
 nextLayer.Text='Next layer  →';nextLayer.AnchorPoint=Vector2.new(1,0);nextLayer.Position=UDim2.fromScale(1,0)
 nextLayer.Size=UDim2.fromOffset(80,24);nextLayer.FontFace=normal;nextLayer.TextSize=14
 local function inspectNow()
  c.show('Inspect');inspector.Visible=true
 end

 local function detail(key,title,hint,id)
  row(menu,key,title,hint,function()c.show(id)end,layout.review[key])
 end
 detail('changes','Layer changes',nil,'Changes')
 local _,uploadText=row(menu,'images','Image assets','No new uploads',function()c.show('Images')end,layout.review.images)
 uploadText.Name='Upload count';uploadText.Text=review.images.uploads.Text
 local _,warnings=row(menu,'warnings','Review warnings','No additional warnings',function()c.show('Warnings')end,layout.review.warnings)
 row(menu,'inspect','Inspect & adjust','Preview layers and font choices.',inspectNow,layout.review.inspect)
 for _,p in {images,warningPage}do
  row(list(p,60),'inspect','Inspect & adjust',nil,inspectNow)
 end
 promote('Inspect',inspector['Apply choice'])
 m:connect(review.images.uploads:GetPropertyChangedSignal('Text'),function()uploadText.Text=review.images.uploads.Text end)
 m:connect(review.warnings.toggle:GetPropertyChangedSignal('Text'),function()warnings.Text=review.warnings.toggle.Text end)
 local templateMenu=list(pages.Templates,0)
 local mapping=sub('Mapping','Map a component','','Templates')
 local fields=sub('Fields','Mark a template field','Select a label in Explorer to assign a field.','Templates')
 c.template.Parent=mapping;c.remap.Parent=mapping;c.mapping.Parent=m.actions.Mapping
 m.cardTitles[c.template].Text='Explorer selection'
 local fieldsPane=c.fields['Mark a template field']
 local fieldList=list(fields)
 for _,name in {'Title','Price','Icon','Clear field'}do
  actionRow(fieldList,'fields',name,nil,fieldsPane[name])
 end
 c.fields.Visible=false
 primary('Fields','Done',function()c.go('Templates')end)
 link(templateMenu,'map','Map a component','Link a selection to a Penpot key.','Mapping',layout.templates.map)
 link(templateMenu,'fields','Mark a template field','Title, price or icon.','Fields',layout.templates.fields)
 local mapped=c.mapped.Parent
 mapped:FindFirstChild('Toggle Mapped in this place').Visible=false
 c.mapped.Visible=true
 local mappedTitle=m:label(pages.Templates,'Mapped in this place',14)
 mappedTitle.FontFace=strong;mappedTitle.LayoutOrder=1
 m.actions.Templates.Status.Text=''
 local checks=sub('Checks','Verification checks','','Verify')
 local old=pages.Verify:FindFirstChild('What verification checks',true)
 local section=old.Parent
 old.Parent=m:card(checks);old.Visible=true
 section:Destroy()
 local verifyList=list(pages.Verify,65)
 link(verifyList,'checks','What verification checks',nil,'Checks',layout.verify.checks)
 -- Find tools is temporary. Keep the active page and its scroll position intact.
 local overlay=box(root,'Tool search',UDim2.new(),UDim2.fromScale(1,1))
 overlay.ZIndex=100;overlay.Visible=false
 local shade=m:new('TextButton',overlay,{Text='',Size=UDim2.fromScale(1,1),BorderSizePixel=0,AutoButtonColor=false,BackgroundColor3=Color3.new(),BackgroundTransparency=.42})
 local panel=box(overlay,'Palette',UDim2.fromOffset(8,8),UDim2.new(1,-16,0,350),'bg')
 panel.ZIndex=2;panel.Active=true;m:round(panel,9)
 local border=m:new('UIStroke',panel,{Thickness=1});m:style(border,{Color='line'})
 local bar=box(panel,'Search bar',UDim2.new(),UDim2.new(1,0,0,46))
 icon(bar,'search',19,0,17)
 local query=m:textbox(bar,'Find a tool or setting…')
 query.Position=UDim2.fromOffset(32,5);query.Size=UDim2.new(1,-86,0,36)
 query.FontFace=normal;query.TextSize=15;query.BackgroundTransparency=1;query.TextWrapped=false
 local close=btn(bar,'Close search');close.Text='Esc';close.Size=UDim2.fromOffset(44,34);close.Position=UDim2.new(1,-46,0,6)
 box(bar,'Divider',UDim2.fromOffset(0,45),UDim2.new(1,0,0,1),'line')
 local results=m:new('ScrollingFrame',panel,{Name='Results',Position=UDim2.fromOffset(4,50),Size=UDim2.new(1,-8,1,-54),CanvasSize=UDim2.new(),ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0})
 m:new('UIListLayout',results,{SortOrder=Enum.SortOrder.LayoutOrder})
 local function dismiss()
  overlay.Visible=false;query:ReleaseFocus()
 end
 click(shade,dismiss);click(close,dismiss)
 for _,v in {{'Check local connection','Setup','status helper'},{'GitHub repository','Setup'},{'Download helper','Setup'},{'Compare PNGs','Tools'},{'Receive from Penpot','Design'}}do cmd(v[1],v[2],v[3])end
 local function reviewCommand(title,id,alias)
  cmd(title,'Review',alias,function()
   c.go('Review')
   if rp.Visible then if id=='Inspect' then inspectNow()else c.show(id)end end
  end)
 end
 reviewCommand('Inspect & adjust','Inspect','fonts text measurements image assets overrides sprite sheet')
 reviewCommand('Layer changes','Changes','conversion report')
 reviewCommand('Review warnings','Warnings','local edits')
 reviewCommand('Image assets','Images','uploads')
 local matches={}
 local selected=1
 local function choose(v)
  dismiss();v[4]()
 end
 for j,v in commands do
  local b=btn(results,v[1],function()choose(v)end);b.LayoutOrder=j;b.Size=UDim2.new(1,0,0,42)
  icon(b,({Design='import',Setup='connection',Rendering='render',Mapping='map',Viewport='preview'})[v[2]] or (icons[v[2]:lower()] and v[2]:lower() or 'next'),17,0,16)
  label(b,v[1],36,0,-66,42,true);icon(b,'next',-16,0,14)
  v.button=b
 end
 local emptyLabel=m:label(results,'No matching tools',14,'muted')
 emptyLabel.TextXAlignment=Enum.TextXAlignment.Center;emptyLabel.Size=UDim2.new(1,0,0,40);emptyLabel.TextYAlignment=Enum.TextYAlignment.Center
 local function highlight()
  for i,v in matches do
   v.button.BackgroundTransparency=i==selected and 0 or 1
   m:style(v.button,{BackgroundColor3='button'})
  end
  local y=(selected-1)*42
  results.CanvasPosition=Vector2.new(0,math.max(0,math.min(y,math.max(results.CanvasPosition.Y,y+42-results.AbsoluteSize.Y))))
 end
 local function filter()
  table.clear(matches)
  for _,v in commands do
   local text=string.lower(v[1]..' '..v[2]..' '..v[3])
   local ok=true
   for word in string.lower(query.Text):gmatch('%S+')do if not text:find(word,1,true)then ok=false;break end end
   v.button.Visible=ok
   if ok then table.insert(matches,v)end
  end
  emptyLabel.Visible=#matches==0
  local h=math.max(1,#matches)*42
  panel.Size=UDim2.new(1,-16,0,math.min(h+54,390,root.AbsoluteSize.Y-16))
  results.CanvasSize=UDim2.fromOffset(0,h);selected=1;highlight()
 end
 -- Studio uses global draw order for dock widgets, even for nested controls.
 shade.ZIndex=101;panel.ZIndex=102
 for _,i in panel:GetDescendants()do
  if i:IsA('GuiObject')then
   local depth=103;local parent=i.Parent
   while parent~=panel do depth+=1;parent=parent.Parent end
   i.ZIndex=depth
  end
 end
 local function findTools()
  if not search.Interactable then return end
  query.Text='';overlay.Visible=true;filter();query:CaptureFocus()
 end
 click(search,findTools)
 m:connect(query:GetPropertyChangedSignal('Text'),filter)
 m:connect(query.FocusLost,function(enter,input)
  if enter and matches[selected]then choose(matches[selected])
  elseif input and input.KeyCode==Enum.KeyCode.Escape then dismiss()end
 end)
 m:connect(root:GetPropertyChangedSignal('AbsoluteSize'),function()if overlay.Visible then filter()end end)
 m:connect(root.InputBegan,function(input)
  if input.KeyCode==Enum.KeyCode.Slash and not game:GetService('UserInputService'):GetFocusedTextBox()then task.defer(findTools)end
 end)
 m:connect(query.InputBegan,function(input)
  local k=input.KeyCode
  if k==Enum.KeyCode.Escape then dismiss()
  elseif #matches>0 and (k==Enum.KeyCode.Down or k==Enum.KeyCode.Up)then
   selected=(selected-1+(k==Enum.KeyCode.Down and 1 or -1))%#matches+1;highlight()
  end
 end)
 for _,p in pages do
  m:connect(p:FindFirstChildOfClass('UIListLayout'):GetPropertyChangedSignal('AbsoluteContentSize'),measure)
 end
 m:connect(body:GetPropertyChangedSignal('AbsoluteSize'),measure)
 local routine={
  ['Receive the latest design sent from Penpot.']=true,
  ['Design received. Ready to review.']=true,
  ['Nothing has changed in Studio.']=true,
  ['Options saved for the next design.']=true,
  ['Import options changed. Review again.']=true,
  ['Options changed. Review again.']=true,
 }
 for _,id in {'Design','Review','Settings','Rendering'}do
  local status=m.actions[id].Status
  local function update()
   if routine[status.Text]then status.Text='' end
   status.Visible=status.Text~=''
   m:layout()
  end
  m:connect(status:GetPropertyChangedSignal('Text'),update)
  update()
 end
 m.arrange=arrange
 function m.refresh(tab,doc,flags,busy)
  local active=parentTab[tab] or tab
  if active=='Source'then active=parentTab.Source end
  if active=='Failure' or active=='Progress' or active=='Complete' then active='Design'end
  for id,b in c.nav do
   local on=id==active;local role=on and 'text' or 'muted'
   b.BackgroundTransparency=on and 0 or 1;m:style(b,{BackgroundColor3='button'})
   m:style(b.Caption,{TextColor3=role});b.Caption.FontFace=on and Font.fromEnum(Enum.Font.SourceSansSemibold)or normal
   if b:FindFirstChild('Icon')then m:style(b.Icon,{ImageColor3=role})end
   b['Active indicator'].Visible=on
  end
  oldInspector.Visible=false
  if tab=='Destination' or tab=='Fields' then selection()end
  if tab=='Review' then
   warnings.Text=review.warnings.toggle.Text:gsub('Warnings & local edits · ','Warnings · ')
  end
  defaults.Visible=root.AbsoluteSize.X>=380;count.Visible=defaults.Visible
  if doc then
   local name=m.cardTitles[c.verifyIntro];name.Text=doc.design.name;name.TextWrapped=false;name.TextTruncate=Enum.TextTruncate.AtEnd
  end
  local n=basic(c.options);defaults.Text=n>0 and n..' on' or 'Default';count.Text=advanced(flags)..' of 5'
  dest.Text=f.destination.target.Text
  receive.Text='Receive from Penpot';paintReceive();fit();thumbnail(doc)
 end
end
