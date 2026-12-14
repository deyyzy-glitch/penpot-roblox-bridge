-- The plugin runs the same native conversion as a user import. Mount the prepared
-- objects directly in the dock, without creating an undo operation in the place.
local function mount(model,Importer,key)
 local doc=model.front[key]
 local target=Instance.new('ScreenGui')
 local plan=Importer.prepare(doc,target,{})
 target:Destroy()
 local page,area=model.pages[key],model.actions[key]
 local objects,byId,refs={},{},{}
 local function index(n)
  byId[n.id]=n
  for _,c in n.children do index(c)end
 end
 index(doc.design)
 local function button(i)
  table.insert(model.buttons,i)
  local function paint()i.TextTransparency=i.Interactable and 0 or .55 end
  model:connect(i:GetPropertyChangedSignal('Interactable'),paint)
  paint()
 end
 for _,item in plan.items do
  local n=byId[item.id]
  if not item.parent then objects[item.id]=page;continue end
  if item.parent==doc.design.id and not n then continue end
  local parent=objects[item.parent]
  if not parent then continue end
  local class=item.class
  if n and (n.slot=='receive' or n.slot=='choose' or n.slot=='caption' or n.slot=='back')then class='TextButton'end
  local i=Instance.new(class)
  objects[item.id]=i
  for prop,value in item.props do i[prop]=value end
  if n then
   i:SetAttribute('PenpotLayer',n.id)
   i.ZIndex=if n.slot=='plate' then 1 elseif n.text then 3 else 2
   if i:IsA('TextButton')then i.AutoButtonColor=false;button(i)end
   if n.role then model:style(i,{[n.text and 'TextColor3' or 'BackgroundColor3']=n.role})end
   if n.text then
    i.TextYAlignment=Enum.TextYAlignment.Center
    local h=math.max(n.height,i.TextSize+2)
    i.Size=UDim2.fromOffset(math.ceil(n.width)+6,h)
    i.Position=UDim2.fromOffset(math.round(n.x),math.round(n.y))
   end
   if parent==page then
    refs[n.slot]={frame=i,data=n}
    if n.text then
     parent=page.Introduction
     i.Name=n.slot=='title' and 'Page title' or 'Description'
     i.LayoutOrder=n.slot=='title' and 0 or 1
     i.Size=UDim2.new(1,0,0,n.slot=='title' and 24 or 16)
     i.AutomaticSize=Enum.AutomaticSize.Y
     if n.slot=='title'then i.AutomaticSize=Enum.AutomaticSize.None;model:new('UIPadding',i,{PaddingTop=UDim.new(0,3)})end
    elseif n.slot=='actions' then
     parent=area;i.Size=UDim2.fromScale(1,1)
    else
     i.Size=UDim2.new(1,0,0,math.round(n.height))
    end
   else
    local group=refs[byId[item.parent].slot]
    group[n.slot]=i
    if n.slot=='toggle'then i.Name='Disclosure title'end
    if n.slot=='plate'then i.Name='Background'; i.Size=UDim2.fromScale(1,1);i.Position=UDim2.new()end
   end
  elseif i:IsA('UIStroke')then model:style(i,{Color='line'})end
  i.Parent=parent
 end
 local actions=refs.actions
 local b=actions.caption
 local plate=actions.primary
 local rect=actions.data.children[#actions.data.children-2]
 area:FindFirstChildOfClass('UIListLayout'):Destroy()
 area.AutomaticSize=Enum.AutomaticSize.None
 area.Size=UDim2.new(1,-89,0,math.round(actions.data.height))
 area:SetAttribute('BoardHeight',math.round(actions.data.height))
 actions.frame.Position=UDim2.new()
 local status=actions.status
 area.Status:Destroy();status.Parent=area;status.Name='Status'
 status.Size=UDim2.new(1,0,0,22);status.Position=UDim2.new(0,0,1,-68)
 status.AutomaticSize=Enum.AutomaticSize.Y
 local baseHeight=math.round(actions.data.height)
 local function sizeStatus()
  local extra=math.max(0,status.AbsoluteSize.Y-22)
  status.Position=UDim2.new(0,0,1,-68-extra)
  area:SetAttribute('BoardHeight',baseHeight+extra)
  model:layout()
 end
 model:connect(status:GetPropertyChangedSignal('AbsoluteSize'),sizeStatus)
 b.Parent=area;b.LayoutOrder=100;b.Size=UDim2.new(1,0,0,math.round(rect.height));b.Position=UDim2.new(0,0,1,-math.round(rect.height))
 b.BackgroundTransparency=0;b.TextXAlignment=Enum.TextXAlignment.Left
 model:style(b,{BackgroundColor3='accent'})
 model:new('UIPadding',b,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})
 for _,child in plate:GetChildren()do child.Parent=b end
 plate:Destroy()
 local arrow=actions.arrow
 arrow.Parent=b;arrow.Name='Primary arrow';arrow.Size=UDim2.new(0,18,1,0)
 arrow.Position=UDim2.new(1,-18,0,-1);arrow.TextXAlignment=Enum.TextXAlignment.Right
 local function paint()
  b.BackgroundTransparency=b.Interactable and 0 or .58
  arrow.TextTransparency=b.Interactable and 0 or .55
 end
 model:connect(b:GetPropertyChangedSignal('Interactable'),paint);paint()
 if actions.back then
  actions.back.Size=UDim2.new(1,0,0,28);actions.back.Position=UDim2.fromOffset(0,14)
  actions.back.TextXAlignment=Enum.TextXAlignment.Center
 end
 return refs
end

local function build(model,Importer,options,controls,invalidate,approve)
 local design=mount(model,Importer,'Design')
 local review=mount(model,Importer,'Review')
 local function hit(parent,name,top,height)
  local b=model:new('TextButton',parent,{Name=name,Position=UDim2.fromOffset(0,top),Size=UDim2.new(1,0,0,height),Text='',BackgroundTransparency=1,AutoButtonColor=false,ZIndex=6})
  table.insert(model.buttons,b);return b
 end
 local function icon(layer,key,role)
  local i=model:icon(layer,key,layer.Size.X.Offset+(key=='boardArrow' and 0 or 4))
  if i then i.ZIndex=4;model:style(i,{ImageColor3=role})end
 end
 local function right(i,width)
  i.AnchorPoint=Vector2.new(1,.5);i.TextXAlignment=Enum.TextXAlignment.Right
  i.Position=UDim2.new(1,-12,0,math.round(i.Position.Y.Offset+6))
  i.Size=UDim2.fromOffset(width,24)
 end
 local function wrap(i,inset)
  i.Size=UDim2.new(1,-i.Position.X.Offset-(inset or 12),0,i.Size.Y.Offset)
  i.AutomaticSize=Enum.AutomaticSize.Y
 end
 local function follow(card,items)
  local baseline={}
  local function update()
   if card.fit then return card.fit()end
   local shift=0
   for _,i in items do
    local p=baseline[i]
    i.Position=UDim2.new(p.X.Scale,p.X.Offset,p.Y.Scale,p.Y.Offset+shift)
    shift+=math.max(0,i.AbsoluteSize.Y-i.Size.Y.Offset)
   end
   card.frame.Size=UDim2.new(1,0,0,math.round(card.data.height)+shift)
  end
  for _,i in items do baseline[i]=i.Position;model:connect(i:GetPropertyChangedSignal('AbsoluteSize'),update)end
  update()
 end
 local d,t=design.design,design.destination
 right(d.receive,127);right(t.choose,96)
 icon(d.symbol,'boardSource','muted')
 for _,n in d.data.children do if n.empty then d[n.slot].Text=n.empty end end
 for _,i in {d.name,d.meta,t.target,t.hint}do wrap(i)end
 follow(d,{d.name,d.meta});follow(t,{t.target,t.hint})
 local function disclosure(card,caption)
  local h=math.round(card.data.collapsed or card.data.height)
  local content=model:stack(card.frame,caption,8);content.ZIndex=4
  content.Position=UDim2.fromOffset(12,h);content.Size=UDim2.new(1,-24,0,0);content.Visible=false
  local b=hit(card.frame,'Toggle '..caption,0,h)
  icon(card.arrow,'boardArrow','text')
  card.toggle.Position=UDim2.fromOffset(28,12)
  local function refresh()
   card.arrow.Rotation=content.Visible and 90 or 0
   card.frame.Size=UDim2.new(1,0,0,h+(content.Visible and content.AbsoluteSize.Y+12 or 0))
  end
  model:connect(content:GetPropertyChangedSignal('AbsoluteSize'),refresh)
  model:connect(content:GetPropertyChangedSignal('Visible'),refresh)
  model:connect(b.MouseButton1Click,function()content.Visible=not content.Visible end)
  refresh();return content
 end
 local a=design.advanced
 local advanced=disclosure(a,'More options')
 local function toggle(group,key,box,update)
  local label=group[key]
  local b=hit(label.Parent,label.Text,label.Position.Y.Offset-8,34)
  box.Position=UDim2.new(1,key=='allowClassChanges' and -30 or -18,0,box.Position.Y.Offset)
  local tick=model:checkmark(box)
  local function paint()
   tick.Visible=options[key];model:style(box,{BackgroundColor3=options[key] and 'accent' or 'button'})
  end
  model:connect(b.MouseButton1Click,function()options[key]=not options[key];paint();update()end)
  controls.optionButtons[key]={b};paint();return paint
 end
 local function section(order,height)
  return model:new('Frame',advanced,{Name='Options section',BackgroundTransparency=1,LayoutOrder=order,Size=UDim2.new(1,0,0,height)})
 end
 local settings=section(1,188)
 local bundle=section(3,81)
 local jsonHeader=section(2,22)
 local jsonArea=model:stack(advanced,'JSON contents',8);jsonArea.LayoutOrder=3;jsonArea.Visible=false;bundle.LayoutOrder=4
 for j,n in a.data.children do if j>3 then
  local i=a[n.slot];local y=i.Position.Y.Offset
  local block,offset=settings,41
  if j>=16 then block,offset=bundle,263 elseif j>=14 then block,offset=jsonHeader,231 end
  i.Parent=block;i.Position=UDim2.fromOffset(i.Position.X.Offset-12,y-offset)
 end end
 for _,pair in {{'hideRemoved','hideBox'},{'generateRefs','refsBox'},{'nativeGrids','gridsBox'},{'force','forceBox'}}do toggle(a,pair[1],a[pair[2]],invalidate)end
 a.note.Text=a.note.Text..' '..a.note2.Text;a.note2:Destroy()
 wrap(a.note,0);wrap(a.bundleNote,0)
 local function sizeOptions()
  settings.Size=UDim2.new(1,0,0,math.max(184,a.note.Position.Y.Offset+a.note.AbsoluteSize.Y+4))
  local shift=math.max(0,a.bundleNote.AbsoluteSize.Y-16)
  bundle.Size=UDim2.new(1,0,0,81+shift)
  for _,i in {a.openBorder,a.open,a.folder,a.openButton}do
   local y=i:GetAttribute('OriginalY') or i.Position.Y.Offset;i:SetAttribute('OriginalY',y)
   i.Position=UDim2.new(i.Position.X.Scale,i.Position.X.Offset,0,y+shift)
  end
 end
 for _,item in {a.jsonArrow,a.jsonToggle}do
  item.AnchorPoint=Vector2.new(0,.5)
  item.Position=UDim2.new(0,item.Position.X.Offset,.5,0)
 end
 icon(a.jsonArrow,'boardArrow','text');icon(a.folder,'boardFolder','text')
 local jsonButton=hit(jsonHeader,'Toggle Design JSON',0,22)
 model:connect(jsonButton.MouseButton1Click,function()jsonArea.Visible=not jsonArea.Visible;a.jsonArrow.Rotation=jsonArea.Visible and 90 or 0 end)
 model:label(jsonArea,'Paste or inspect the document. Asset and font mappings are fields within this JSON.',11,'muted')
 a.json=model:textbox(jsonArea,'Design JSON',true);a.useJSON=model:button(jsonArea,'Use this JSON')
 a.divider.Size=UDim2.new(1,0,0,1);a.openBorder.Size=UDim2.new(1,0,0,39)
 a.open.Position=UDim2.new(.5,-62,0,a.open.Position.Y.Offset);a.folder.Position=UDim2.new(.5,54,0,a.folder.Position.Y.Offset)
 a.openButton=hit(bundle,'Open JSON bundle',41,39)
 model:connect(a.note:GetPropertyChangedSignal('AbsoluteSize'),sizeOptions)
 model:connect(a.bundleNote:GetPropertyChangedSignal('AbsoluteSize'),sizeOptions)
 sizeOptions()
 local summary=review.summary
 summary.destination.Name='Review destination'
 right(summary.destination,125)
 summary.destination.AnchorPoint=Vector2.new(1,0);summary.destination.Position=UDim2.new(1,-12,0,10)
 summary.destination.Size=UDim2.new(.44,-12,0,22);summary.destination.AutomaticSize=Enum.AutomaticSize.Y
 summary.name.Size=UDim2.new(.56,-20,0,22);summary.name.Position=UDim2.fromOffset(12,10);summary.name.AutomaticSize=Enum.AutomaticSize.Y
 local row=model:stack(summary.frame,'Change counts',14)
 row.Size=UDim2.new(1,-24,0,0)
 local list=row:FindFirstChildOfClass('UIListLayout')
 list.FillDirection=Enum.FillDirection.Horizontal;list.Wraps=true
 for j,pair in {{'added','newLabel'},{'updated','changedLabel'},{'unchanged','sameLabel'},{'removed','removedLabel'}}do
  local cell=model:new('Frame',row,{Name=pair[1]..' count',Size=UDim2.fromOffset(0,22),AutomaticSize=Enum.AutomaticSize.X,BackgroundTransparency=1,LayoutOrder=j})
  model:new('UIListLayout',cell,{FillDirection=Enum.FillDirection.Horizontal,VerticalAlignment=Enum.VerticalAlignment.Center,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,4)})
  for k,key in pair do
   local i=summary[key];i.Parent=cell;i.LayoutOrder=k;i.Name=key
   i.Size=UDim2.fromScale(0,1);i.AutomaticSize=Enum.AutomaticSize.X;i.TextWrapped=false
  end
 end
 wrap(summary.preserved)
 local function reflow()
  local y=math.max(summary.name.AbsoluteSize.Y,summary.destination.AbsoluteSize.Y,22)+18
  row.Position=UDim2.fromOffset(12,y)
  if summary.stackCounts then summary.frame.Size=UDim2.new(1,0,0,y+math.max(42,row.AbsoluteSize.Y)+12);return end
  local bottom=y+math.max(row.AbsoluteSize.Y,22)+11
  summary.preserved.Position=UDim2.fromOffset(12,bottom)
  summary.frame.Size=UDim2.new(1,0,0,math.max(math.round(summary.data.height),bottom+summary.preserved.AbsoluteSize.Y+12))
 end
 for _,i in {row,summary.name,summary.destination,summary.preserved}do model:connect(i:GetPropertyChangedSignal('AbsoluteSize'),reflow)end
 reflow()
 local images=review.images
 images.uploads.Name='Upload count';right(images.uploads,128)
 images.continuation:Destroy();wrap(images.description)
 images.description.LineHeight=1.35
 local function fitImages()images.frame.Size=UDim2.new(1,0,0,math.max(math.round(images.data.height),images.description.AbsoluteSize.Y+52))end
 model:connect(images.description:GetPropertyChangedSignal('AbsoluteSize'),fitImages)
 for _,card in {review.quality,review.changes,review.warnings}do
  local content=disclosure(card,card.toggle.Text)
  card.details=model:label(content,'',11,'muted')
  wrap(card.toggle)
 end
 local r=review.approval
 r.frame.Visible=false;r.allowClassChanges=r.allow
 r.repaint=toggle(r,'allowClassChanges',r.box,approve)
 r.hint.Text=r.hint.Text..' '..r.hint2.Text;r.hint2:Destroy()
 wrap(r.detail);wrap(r.hint)
 local function grow()
  local extra=math.max(0,r.detail.AbsoluteSize.Y-r.detail.Size.Y.Offset)
  for _,i in {r.box,r.allow,r.hint,controls.optionButtons.allowClassChanges[1]}do
   local y=i:GetAttribute('OriginalY') or i.Position.Y.Offset;i:SetAttribute('OriginalY',y)
   i.Position=UDim2.new(i.Position.X.Scale,i.Position.X.Offset,0,y+extra)
  end
  r.frame.Size=UDim2.new(1,0,0,math.max(math.round(r.data.height)+extra,r.hint.Position.Y.Offset+r.hint.AbsoluteSize.Y+10))
 end
 model:connect(r.detail:GetPropertyChangedSignal('AbsoluteSize'),grow);model:connect(r.hint:GetPropertyChangedSignal('AbsoluteSize'),grow)
 return design,review
end

local function style(model,controls)
 local root=model.root
 local builder=Font.new(Font.fromEnum(Enum.Font.BuilderSans).Family,Enum.FontWeight.SemiBold)
 local sourceSans=Font.fromEnum(Enum.Font.SourceSans)
 local function lineBox(label,height)
  local minimum=Instance.new('UISizeConstraint')
  minimum.Name='Text line box';minimum.MinSize=Vector2.new(0,height);minimum.Parent=label
  label.TextYAlignment=Enum.TextYAlignment.Center
 end
 local function typeface(label,font,size)
  label.FontFace=font
  label.TextSize=size
 end
 for name,view in model.pages do
  if model.front[name]then continue end
  local intro=view.Introduction
  local heading=intro['Page title']
  typeface(heading,builder,22);lineBox(heading,24)
  for _,label in intro:GetChildren()do
   if label:IsA('TextLabel')and label~=heading then
    typeface(label,label:GetAttribute("Section") and builder or sourceSans,14);lineBox(label,16)
   end
  end
 end

 for _,card in controls.workflowCards do
  local title=model.cardTitles[card]
  typeface(title,builder,15)
  if title.Parent==card then lineBox(title,17)else title.Parent.Size=UDim2.new(1,0,0,19)end
 end
 for _,label in controls.workflowLabels do typeface(label,builder,15)end
 for _,button in controls.externalButtons do
  button.Size=UDim2.new(1,0,0,model.workflow.setupButton)
  button.TextXAlignment=Enum.TextXAlignment.Left
  typeface(button,builder,14)
  local arrow=model:label(button,'↗',14)
  arrow.AutomaticSize=Enum.AutomaticSize.None;arrow.Size=UDim2.new(0,18,1,0)
  arrow.Position=UDim2.new(1,-18,0,0);arrow.TextYAlignment=Enum.TextYAlignment.Center
  arrow.TextXAlignment=Enum.TextXAlignment.Right
 end
 for _,button in controls.primaryButtons do
  typeface(button,builder,15)
  local arrow=button['Primary arrow']
  typeface(arrow,builder,15)
  arrow.Position=UDim2.new(1,-18,0,-1)
 end
 for name,area in model.actions do
  if model.front[name]then continue end
  local status=area.Status
  lineBox(status,18)
  local function update()status.Visible=status.Text~=''end
  model:connect(status:GetPropertyChangedSignal('Text'),update);update()
 end
 typeface(root.Header.Label,builder,16)
 local brandIcon=root.Header.Brand:FindFirstChild('Icon')
 if brandIcon then brandIcon.Size=UDim2.fromOffset(35,35)end
end
return {build=build,style=style}
