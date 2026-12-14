local Data=require(script.Parent.ViewData)
local View={}
local function new(class,parent,props)
 local i=Instance.new(class)
 for key,value in props or {} do i[key]=value end
 if parent and i:IsA('GuiObject')and not(props and props.LayoutOrder)then i.LayoutOrder=#parent:GetChildren()end
 i.Parent=parent
 return i
end
function View.create(parent,palette)
 local self={front=Data.front,workflow=Data.workflow,palette=palette,bindings={},buttons={},connections={},images={},painters={},cardTitles={}}
 function self:style(i,props)
  self.bindings[i]=self.bindings[i] or {}
  for property,role in props do self.bindings[i][property]=role;i[property]=self.palette[role] end
 end
 function self:connect(signal,fn)local c=signal:Connect(fn);table.insert(self.connections,c);return c end
 function self:theme(colors)
  self.palette=colors
  for i,props in self.bindings do if i.Parent then for property,role in props do i[property]=colors[role] end end end
  for _,paint in self.painters do paint() end
 end
 function self:new(class,parent,props)return new(class,parent,props)end
 function self:round(i,r)new('UICorner',i,{CornerRadius=UDim.new(0,r or 8)})end
 function self:stack(parent,name,gap,padding)
  local f=new('Frame',parent,{Name=name,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1})
  new('UIListLayout',f,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,gap or 8)})
  if padding then new('UIPadding',f,{PaddingTop=UDim.new(0,padding),PaddingBottom=UDim.new(0,padding),PaddingLeft=UDim.new(0,padding),PaddingRight=UDim.new(0,padding)})end
  return f
 end
 function self:label(parent,text,size,role)
  local i=new('TextLabel',parent,{Name='Label',Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Text=text,TextSize=size or 12,LineHeight=1.45,FontFace=Font.fromEnum(Enum.Font.Arial),TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Top})
  self:style(i,{TextColor3=role or 'text'});return i
 end
 function self:button(parent,text,primary,quiet)
  local b=new('TextButton',parent,{Name=text,Size=UDim2.new(1,0,0,primary and Data.workflow.primary or quiet and 24 or 38),Text=text,TextSize=primary and 12 or quiet and 11 or 12,FontFace=Font.fromEnum(Enum.Font.Arial),AutoButtonColor=false,BorderSizePixel=0,TextWrapped=true})
  self:round(b,7)
  if not quiet then new('UIPadding',b,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})end
  if not quiet and not primary then local stroke=new('UIStroke',b,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1});self:style(stroke,{Color='line'})end
  local arrow
  if primary then
   b.TextXAlignment=Enum.TextXAlignment.Left
   arrow=self:label(b,'→',15,'ink');arrow.Name='Primary arrow';arrow.AutomaticSize=Enum.AutomaticSize.None;arrow.Size=UDim2.new(0,18,1,0);arrow.Position=UDim2.new(1,-18,0,0);arrow.TextYAlignment=Enum.TextYAlignment.Center;arrow.TextXAlignment=Enum.TextXAlignment.Right
  end
  local function paint()
   if b:GetAttribute('Promoted')then return end
   b.BackgroundTransparency=quiet and 1 or 0
   self:style(b,{BackgroundColor3=primary and 'accent' or 'card',TextColor3=b:GetAttribute('TextRole') or (primary and 'ink' or quiet and 'muted' or 'text')})
   b.BackgroundTransparency=quiet and 1 or not b.Interactable and .58 or not primary and 1 or 0;b.TextTransparency=b.Interactable and 0 or .58
   if arrow then arrow.TextTransparency=b.TextTransparency end
  end
  table.insert(self.buttons,b);table.insert(self.painters,paint);self:connect(b:GetPropertyChangedSignal('Interactable'),paint);paint();return b
 end
 function self:card(parent,title)
  local f=self:stack(parent,title or 'Card',8,Data.workflow.inset);f.BackgroundTransparency=0;f.BorderSizePixel=0;self:style(f,{BackgroundColor3='card'});self:round(f)
  if title then local t=self:label(f,title,12);t.LayoutOrder=-10;self.cardTitles[f]=t end
  return f
 end
 function self:cardAction(card,b,width)
  local title=self.cardTitles[card];local row=new('Frame',card,{Name='Group title',Size=UDim2.new(1,0,0,24),BackgroundTransparency=1,LayoutOrder=-10})
  title.Parent=row;title.AutomaticSize=Enum.AutomaticSize.None;title.Size=UDim2.new(1,-width-8,1,0);title.TextYAlignment=Enum.TextYAlignment.Center
  if b:IsA('TextLabel')then b.TextYAlignment=Enum.TextYAlignment.Center end
  b.Parent=row;b.AnchorPoint=Vector2.new(1,0);b.Position=UDim2.fromScale(1,0);b.Size=UDim2.new(0,width,1,0);b.TextXAlignment=Enum.TextXAlignment.Right
  return row
 end
 function self:disclosure(parent,title,compact)
  local f=self:card(parent)
  local toggle=self:button(f,title,false,true);toggle.Name='Toggle '..title
  toggle:SetAttribute('TextRole','text');self:style(toggle,{TextColor3='text'})
  toggle.FontFace=Font.new(Font.fromEnum(Enum.Font.BuilderSans).Family,Enum.FontWeight.SemiBold)
  toggle.TextSize=14;toggle.TextXAlignment=Enum.TextXAlignment.Left;toggle.TextYAlignment=Enum.TextYAlignment.Center
  toggle.LayoutOrder=-5
  toggle.Size=UDim2.new(1,0,0,compact and 18 or self.workflow.disclosure-2*self.workflow.inset)
  if compact then
   local pad=f:FindFirstChildOfClass('UIPadding')
   pad.PaddingTop=UDim.new(0,8);pad.PaddingBottom=UDim.new(0,8)
  end
  local content=self:stack(f,title,8);content.Visible=false;content.LayoutOrder=1
  self:new('UIPadding',toggle,{PaddingLeft=UDim.new(0,16)})
  local marker=self:new('Frame',toggle,{Name='Disclosure marker',Size=UDim2.fromOffset(6,8),AnchorPoint=Vector2.new(0,.5),Position=UDim2.new(0,-16,.5,0),BackgroundTransparency=1})
  for _,r in {{0,0,1,8},{1,1,2,6},{3,2,2,4},{5,3,1,2}}do
   local pixel=self:new('Frame',marker,{Position=UDim2.fromOffset(r[1],r[2]),Size=UDim2.fromOffset(r[3],r[4]),BorderSizePixel=0})
   self:style(pixel,{BackgroundColor3='text'})
  end
  local function paint()
   marker.Rotation=content.Visible and 90 or 0
   for _,pixel in marker:GetChildren()do pixel.BackgroundTransparency=toggle.TextTransparency end
  end
  self:connect(content:GetPropertyChangedSignal('Visible'),paint)
  self:connect(toggle:GetPropertyChangedSignal('TextTransparency'),paint)
  paint()
  self:connect(toggle.MouseButton1Click,function()content.Visible=not content.Visible end)
  return content,f,toggle,function(value)toggle.Text=value end
 end
 function self:textbox(parent,placeholder,multiline)
  local t=new('TextBox',parent,{Name=placeholder,Size=UDim2.new(1,0,0,multiline and 180 or 34),Text='',PlaceholderText=placeholder,ClearTextOnFocus=false,MultiLine=multiline==true,TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=multiline and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,TextSize=12,FontFace=Font.fromEnum(multiline and Enum.Font.RobotoMono or Enum.Font.BuilderSans),BorderSizePixel=0})
  new('UIPadding',t,{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),PaddingTop=UDim.new(0,6),PaddingBottom=UDim.new(0,6)});self:round(t,5);self:style(t,{BackgroundColor3='button',TextColor3='text',PlaceholderColor3='dim'});return t
 end
 function self:checkmark(box)
  -- The Penpot check includes transparent margins around its strokes.
  local mark=self:icon(box,'workflowCheck',17)
  if mark then
   self:style(mark,{ImageColor3='ink'})
  else
   -- Keep selection visible even if Studio runs out of editable image memory.
   mark=new('Frame',box,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1})
   for _,line in {{5,8,5,45},{9,7,9,-45}}do
    local stroke=new('Frame',mark,{AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromOffset(line[1],line[2]),Size=UDim2.fromOffset(line[3],2),Rotation=line[4],BorderSizePixel=0,ZIndex=5})
    self:round(stroke,1);self:style(stroke,{BackgroundColor3='ink'})
   end
  end
  mark.Name='Checkmark';mark.ZIndex=5
  return mark
 end
 local masks={}
 for _,scene in Data.scenes do for _,item in scene.items do if item.mask then masks[item.props.Name]=item.mask end end end
 function self:icon(parent,key,size)
  if self.icons and self.icons[key]then Data.masks[key]=self.icons[key]end
  local source=Data.masks[key] and key or(Data.compactIcons or {})[key]or masks[key];if not source then return end
  local data=Data.masks[source];local cached=self.images[source]
  if not cached then
   local ok,result=pcall(function()
    local image=game:GetService('AssetService'):CreateEditableImage({Size=Vector2.new(data.w,data.h)});assert(image,'Icon memory unavailable')
    local alpha=game:GetService('EncodingService'):Base64Decode(buffer.fromstring(data.alpha));local rgba=buffer.create(data.w*data.h*4)
    for i=0,data.w*data.h-1 do for c=0,2 do buffer.writeu8(rgba,i*4+c,255)end;buffer.writeu8(rgba,i*4+3,buffer.readu8(alpha,i))end
    image:WritePixelsBuffer(Vector2.zero,Vector2.new(data.w,data.h),rgba);return image
   end)
   if not ok then return end;cached=result;self.images[source]=cached
  end
  local i=new('ImageLabel',parent,{Name='Icon',AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(size or 18,size or 18),BackgroundTransparency=1,ImageContent=Content.fromObject(cached)})
  self:style(i,{ImageColor3='text'});return i
 end
 local root=new('Frame',parent,{Name='PenpotBridge',Size=UDim2.fromScale(1,1),BorderSizePixel=0,ClipsDescendants=true});self.root=root;self:style(root,{BackgroundColor3='bg'})
 local header=new('Frame',root,{Name='Header',Size=UDim2.new(1,0,0,54),BorderSizePixel=0});self:style(header,{BackgroundColor3='bg'})
 local logo=new('Frame',header,{Name='Brand',Size=UDim2.fromOffset(53,54),BackgroundTransparency=1});self:icon(logo,'bridgeBrand',25)
 local title=self:label(header,'Penpot Bridge',13);title.AutomaticSize=Enum.AutomaticSize.None;title.Position=UDim2.fromOffset(71,0);title.Size=UDim2.new(1,-125,1,0);title.TextYAlignment=Enum.TextYAlignment.Center
 local version=self:label(header,'Studio',11,'muted');version.AutomaticSize=Enum.AutomaticSize.None;version.Position=UDim2.new(1,-63,0,0);version.Size=UDim2.new(0,45,1,0);version.TextYAlignment=Enum.TextYAlignment.Center;version.TextXAlignment=Enum.TextXAlignment.Right
 local function line(parent,name,pos,size)local f=new('Frame',parent,{Name=name,Position=pos,Size=size,BorderSizePixel=0});self:style(f,{BackgroundColor3='line'});return f end
 line(header,'Divider',UDim2.new(0,0,1,-1),UDim2.new(1,0,0,1))
 local rail=new('Frame',root,{Name='Navigation',Position=UDim2.fromOffset(0,54),Size=UDim2.new(0,53,1,-54),BorderSizePixel=0});self.rail=rail;self:style(rail,{BackgroundColor3='sidebar'})
 line(rail,'Divider',UDim2.new(1,-1,0,0),UDim2.new(0,1,1,0))
 local body=new('ScrollingFrame',root,{Name='Content',Position=UDim2.fromOffset(53,54),Size=UDim2.new(1,-53,1,-97),BorderSizePixel=0,BackgroundTransparency=1,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=UDim2.new(),ScrollBarThickness=3,ScrollingDirection=Enum.ScrollingDirection.Y});self.body=body;self:style(body,{ScrollBarImageColor3='line'})
 local footer=self:button(root,'○  Not checked',false,true);footer.Name='Connection';footer.Position=UDim2.new(0,71,1,-43);footer.Size=UDim2.new(1,-89,0,43);footer.TextXAlignment=Enum.TextXAlignment.Right;self.footer=footer
 line(footer,'Divider',UDim2.new(),UDim2.new(1,0,0,1))
 local helper=self:label(footer,'Local helper',11,'muted');helper.AutomaticSize=Enum.AutomaticSize.None;helper.Position=UDim2.fromOffset(23,0);helper.Size=UDim2.new(0,80,1,0);helper.TextYAlignment=Enum.TextYAlignment.Center
 local plug=self:icon(footer,'compactPlug',19);if plug then plug.Position=UDim2.new(0,7,0.5,0);self:style(plug,{ImageColor3='muted'})end
 local pages,actions={},{};self.pages=pages;self.actions=actions
 function self:page(name,title,description)
  local page=self:stack(body,name,Data.workflow.gap);page.Position=UDim2.fromOffset(18,16);page.Size=UDim2.new(1,-36,0,0);page.Visible=false
  local heading
  local layout=page:FindFirstChildOfClass('UIListLayout');layout.Padding=UDim.new(0,Data.workflow.gap)
  -- Keep the title and description together, with the mockup's four-pixel gap.
  local intro=self:stack(page,'Introduction',4);intro.LayoutOrder=-20
  if not Data.front[name]then
  heading=self:label(intro,title,18);heading.Name='Page title';heading.LayoutOrder=0
  local hint=self:label(page,description,11,'muted');hint.LayoutOrder=-19
  hint.Parent=intro;hint.LayoutOrder=1;hint.Name="Description"
  end
  local area=self:stack(root,name..' actions',11,0);area.AnchorPoint=Vector2.new(0,1);area.Position=UDim2.new(0,71,1,-59);area.Size=UDim2.new(1,-89,0,0);area.Visible=false
  pages[name]=page;actions[name]=area;self:connect(area:GetPropertyChangedSignal('AbsoluteSize'),function()self:layout()end);return page,area
 end
 function self:layout()
  local compact=root.AbsoluteSize.X<380;local railWidth=compact and 46 or 53;local inset=compact and 12 or 19;local left=railWidth+inset
  if self.arrange then
   local reserved=0
   for _,area in actions do if area.Visible then reserved=area.AbsoluteSize.Y+(area:GetAttribute('BoardHeight')and 17 or 24) end end
   return self.arrange(reserved,compact,title,version,logo)
  end
  rail.Size=UDim2.new(0,railWidth,1,-54);logo.Size=UDim2.fromOffset(railWidth,54);title.Position=UDim2.fromOffset(left,0)
  title.Size=UDim2.new(1,-left-66,1,0);version.Position=UDim2.new(1,-45-inset,0,0)
  body.Position=UDim2.fromOffset(railWidth,54)
  footer.Position=UDim2.new(0,left,1,-43);footer.Size=UDim2.new(1,-left-inset,0,43)
  for _,b in rail:GetChildren()do if b:IsA('TextButton')then b.Position=UDim2.new(0,math.floor((railWidth-37)/2),b.Position.Y.Scale,b.Position.Y.Offset);local marker=b:FindFirstChild('Active indicator');if marker then marker.Position=UDim2.new(0,-b.Position.X.Offset,.5,-9)end end end
  for _,page in pages do page.Position=UDim2.fromOffset(inset,16);page.Size=UDim2.new(1,-inset*2,0,0)end
  for _,area in actions do area.Position=UDim2.new(0,left,1,-60);area.Size=UDim2.new(1,-left-inset,0,area:GetAttribute('BoardHeight')or 0)end
  for card in self.cardTitles do local pad=card:FindFirstChildOfClass('UIPadding');if pad then local n=Data.workflow.inset;pad.PaddingLeft=UDim.new(0,n);pad.PaddingRight=UDim.new(0,n);pad.PaddingTop=UDim.new(0,n);pad.PaddingBottom=UDim.new(0,n)end end
  local height=0;for _,area in actions do if area.Visible then height=area.AbsoluteSize.Y+(area:GetAttribute('BoardHeight')and 17 or 24) end end
  body.Size=UDim2.new(1,-railWidth,1,-97-height)
 end
 function self:show(name)
  for key,page in pages do page.Visible=key==name;actions[key].Visible=key==name end
  body.CanvasPosition=Vector2.zero;self:layout();task.defer(function()if root.Parent then self:layout()end end)
 end
 function self:destroy()for _,c in self.connections do c:Disconnect()end;root:Destroy();for _,image in self.images do image:Destroy()end end
 self:connect(root:GetPropertyChangedSignal('AbsoluteSize'),function()self:layout()end)
 return self
end
return View
