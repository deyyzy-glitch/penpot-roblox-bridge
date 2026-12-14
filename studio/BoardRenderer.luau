-- Expand the compact exporter rows into a Bridge document and
-- materialize the normal importer plan in the dock, outside place history.
local data=require(script.Parent.BoardData)
local Renderer={}
local offset=UDim2.fromOffset
local color=Color3.fromHex
local plans={}
local function prepare(key,Importer)
 if plans[key] then return plans[key] end
 local b=data.boards[key]
 local function layer(id,name,x,y,w,h,fill,radius)
  return {id=id,name=name,x=x,y=y,width=w,height=h,type="rectangle",fills=fill~="" and {{fillColor=fill,fillOpacity=1}} or {},radius=radius,children={},strokes={},shadows={},opacity=1,visible=true,rotation=0}
 end
 local root=layer(b[2],key,0,0,420,564,b[3],b[4])
 root.type="board"
 for _,r in b[5] do
  local n=layer(r[6],r[1],r[2],r[3],r[4],r[5],r[7],r[8])
  if r[9]>0 then
   n.type="text"
   n.text={value=r[11],size=r[9],weight=r[10],family="sourcesanspro",robloxFamily="SourceSans",align="left",lineHeight=1}
  end
  table.insert(root.children,n)
 end
 local target=Instance.new("ScreenGui")
 local ok,result=pcall(Importer.prepare,{format="penpot-roblox",version=4,source=b[1],design=root,assetMap={},assets={},fontMap={}},target,{})
 target:Destroy()
 assert(ok,result)
 local nodes={}
 for _,item in result.items do nodes[item.id]=item end
 plans[key]=nodes
 return nodes
end
local function new(kind,parent,x,y,w,h)
 local o=Instance.new(kind)
 o.BackgroundTransparency=1
 o.BorderSizePixel=0
 o.Position=offset(x,y)
 o.Size=offset(w,h)
 o.Parent=parent
 return o
end
local function round(o,r)
 if r>0 then Instance.new("UICorner",o).CornerRadius=UDim.new(0,r) end
end
local function font(o,size,weight)
 o.TextTruncate=Enum.TextTruncate.AtEnd
 o.TextWrapped=false
 o.TextXAlignment=Enum.TextXAlignment.Left
 o.TextYAlignment=Enum.TextYAlignment.Center
 o.TextScaled=false
 local heading=size>=18
 o.TextSize=heading and 19 or size+1
 o.FontFace=Font.new(Font.fromEnum(heading and Enum.Font.Gotham or Enum.Font.Roboto).Family,weight>=600 and Enum.FontWeight.SemiBold or Enum.FontWeight.Regular)
end
function Renderer.create(host,Importer)
 local images={}
 local screen=new("Frame",host,0,0,420,564)
 screen.Name="PenpotBridge"
 screen.ClipsDescendants=true
 local scaler=Instance.new("UIScale",screen)
 local function resize()
  local s=host.AbsoluteSize
  if s.X<=0 or s.Y<=0 then return end
  -- Keep the 420 x 564 design coordinate system. Give any spare space
  -- back to the layout instead of centering a smaller fixed rectangle.
  local scale=math.min(s.X/420,s.Y/564,1)
  scaler.Scale=scale
  screen.Size=UDim2.fromScale(1/scale,1/scale)
 end
 resize()
 local conn=host:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 local api={root=screen}
 -- Adapt the assembled page once. Relative dimensions continue to track
 -- the dock during live resizing without rebuilding controls or losing focus.
 function api:fit()
  local function fitRow(o,width)
   if not o:IsA("GuiObject") then return end
   local p,s=o.Position,o.Size
   local x,y,w,h=p.X.Offset,p.Y.Offset,s.X.Offset,s.Y.Offset
   local bottom=width==420 and (y>=470 or x<66 and y>=464)
   local tall=width==420 and y==51 and h==513
   local stretch=w>=280
   local anchor=0
   if not stretch then
    if x>=width-160 then anchor=1
    elseif o.Name=="icon receive" or o.Name=="text Receive from Penpot" or
     o.Name=="icon nextlayer" or o.Name=="text Next layer" or
     (o:IsA("TextLabel") and o.TextXAlignment==Enum.TextXAlignment.Center and x>=80) or
     (o:IsA("ImageLabel") and x==230) then anchor=.5 end
   end
   o.Position=UDim2.new(anchor,x-width*anchor,bottom and 1 or 0,y-(bottom and 564 or 0))
   o.Size=UDim2.new(stretch and 1 or 0,w-(stretch and width or 0),tall and 1 or 0,h-(tall and 564 or 0))
   local wash=o:FindFirstChild("RowWash")
   if wash then
    for _,part in wash:GetChildren() do part.Size=UDim2.new(1,0,0,part.Size.Y.Offset)end
   end
   if o.Name=="Entries" then
    for _,child in o:GetChildren() do fitRow(child,320)end
   end
  end
  for _,o in self.page:GetChildren()do fitRow(o,420)end
 end
 local function image(key)
  if images[key] then return images[key] end
  local mask=data.icons[key]
  if not mask then return nil end
  local a=game:GetService("EncodingService"):Base64Decode(buffer.fromstring(mask))
  local rgba=buffer.create(36*36*4)
  for i=0,1295 do buffer.writeu32(rgba,4*i,16777215+16777216*buffer.readu8(a,i)) end
  local img=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(36,36)})
  if img then
   img:WritePixelsBuffer(Vector2.zero,img.Size,rgba)
   images[key]=img
  end
  return img
 end
 function api:destroy()
  conn:Disconnect()
  screen:Destroy()
  for _,i in images do i:Destroy() end
 end
 function api:open(name,light,click,include)
  if self.page then self.page:Destroy() end
  local function key(n)return n..(light and "Light" or "") end
  local b=data.boards[key(name)]
  local base=data.boards[key("import")][5]
  local page=new("Frame",screen,0,0,420,564)
  page.Size=UDim2.fromScale(1,1)
  self.page=page
  page.Name=name
  page.BackgroundTransparency=0
  page.BackgroundColor3=color(b[3])
  round(page,b[4])
  local ui={page=page,refs={},rows=b[5],fg=color(base[2][7]),muted=color(base[5][7]),card=color(base[34][7]),button=color(base[36][7]),accent=color(base[61][7]),ink=color(base[62][7]),good=color(base[67][7]),line=color(base[68][7])}
  function ui:label(x,y,w,h,t,size,bold,parent)
   local o=new("TextLabel",parent or page,x,y,w,h)
   font(o,size or 12,bold and 600 or 400)
   o.TextColor3=bold and self.fg or self.muted
   o.Text=t
   return o
  end
  function ui:box(x,y,w,h,c,r,parent)
   local o=new("Frame",parent or page,x,y,w,h)
   o.BackgroundTransparency=0;o.BackgroundColor3=c;round(o,r or 6)
   return o
  end
  function ui:hit(id,x,y,w,h,fn,parent)
   local o=new("TextButton",parent or page,x,y,w,h)
   o.Name="Go_"..id;o.Text="";o.ZIndex=5;o.AutoButtonColor=false
   o.BackgroundColor3=self.fg
   if x==83 and w==320 and h>=42 then
    -- List rows share one outside silhouette. Extend each hovered end
    -- across its inside corners without stacking translucent paint.
    local wash=Instance.new("CanvasGroup",o)
    wash.Name="RowWash";wash.Size=UDim2.fromScale(1,1)
    wash.BackgroundTransparency=1;wash.GroupTransparency=1;wash.Active=false
    self:box(0,0,w,h,self.fg,9,wash)
    local top=self:box(0,0,w,10,self.fg,0,wash);top.Visible=false
    local bottom=self:box(0,h-10,w,10,self.fg,0,wash);bottom.Visible=false;bottom.Name="Join"
    for _,other in o.Parent:GetChildren() do
     local prev=other:FindFirstChild("RowWash")
     if prev and math.abs(other.Position.Y.Offset+other.Size.Y.Offset-y)<=1 then
      prev.Join.Visible=true;top.Visible=true
     end
    end
    o.MouseEnter:Connect(function()wash.GroupTransparency=.94 end)
    o.MouseLeave:Connect(function()wash.GroupTransparency=1 end)
    o.Activated:Connect(function()click(id,fn)end)
    return o
   end
   if w~=402 and w~=420 and id:sub(1,5)~="entry" and not id:match("^row%d") then round(o,6) end
   o.MouseEnter:Connect(function()o.BackgroundTransparency=.94 end)
   o.MouseLeave:Connect(function()o.BackgroundTransparency=1 end)
   o.Activated:Connect(function()click(id,fn)end)
   return o
  end
  function ui:input(x,y,w,h,placeholder,parent)
   local o=new("TextBox",parent or page,x,y,w,h)
   o.Text="";o.PlaceholderText=placeholder;o.ClearTextOnFocus=false
   o.TextColor3=self.fg;o.PlaceholderColor3=self.muted
   o.TextSize=13;o.Font=Enum.Font.Roboto;o.TextXAlignment=Enum.TextXAlignment.Left
   o.ZIndex=4
   return o
  end
  function ui:icon(k,x,y,w,h,tint,parent)
   local o=new("ImageLabel",parent or page,x,y,w,h)
   local ok,img=pcall(image,k)
   if ok and img then o.ImageContent=Content.fromObject(img) end
   o.ImageColor3=tint or self.muted
   o.Name=k
   return o
  end
  function ui:layer(board,i,parent,dx,dy,passive)
   local src=key(board)
   local r=data.boards[src][5][i]
   local item=assert(prepare(src,Importer)[r[6]],r[1])
   local label,x,y,w,h,fill=r[1],r[2],r[3],r[4],r[5],r[7]
   local t,action=label:match("^(%S+) (.+)$")
   local o
   parent=parent or page
   if t=="icon" then
    local k=action.."_"..x.."_"..w
    if i==1 then k="brand" elseif x>=375 and w<=15 and y>95 and y<460 then k="next" end
    local tint=self.muted
    if i==1 or (i>7 and i<28 and data.boards[src][5][i-1][1]:match("^box")) or action=="receive" or action=="source" then tint=self.fg end
    if y>469 and y<510 and x>330 then tint=self.ink end
    if w>40 then
     o=self:box(x,y,w,h,self.button,6,parent)
     self:icon("destination_95_17",(w-18)/2,(h-18)/2,18,18,self.muted,o)
    else o=self:icon(k,x,y,w,h,tint,parent) end
   else
    o=Instance.new(item.class)
    for prop,v in item.props do o[prop]=v end
    o.BorderSizePixel=0
    o.Parent=parent
    if r[9]>0 then
     local selected=i>7 and i<=25 and data.boards[src][5][i-2][1]:match("^box")
     font(o,r[9],selected and 600 or r[10])
     if y==481 then
      o.Font=Enum.Font.SourceSansSemibold
      o.TextSize=16
     end
     if i==5 then o.TextSize=12 end
     if i<28 and x<65 and y>51 then o.TextSize=11 end
     o.TextColor3=color(fill)
     o.BackgroundTransparency=1
     if i==6 then x=382;w=16;o.TextSize=13;o.TextXAlignment=Enum.TextXAlignment.Center
     elseif i<28 and x<65 and y>51 then x=2;w=61;o.TextXAlignment=Enum.TextXAlignment.Center
     elseif r[10]==400 and r[9]==12 and y<470 and (x==83 or x==95 or x==122) then
      -- Body copy can use the space up to the chevron or switch.
      w=math.max(w+10,(x==83 and 403 or 356)-x)
     else w+=10 end
    else
     round(o,r[8])
     o.BackgroundTransparency=fill=="" and 1 or 0
     if fill~="" then o.BackgroundColor3=color(fill) end
     if t=="outline" then
      o.BackgroundTransparency=1
      local stroke=Instance.new("UIStroke",o);stroke.Color=color(fill)
     end
    end
   end
   o.ZIndex=1
   o.Name=label;o:SetAttribute("PenpotLayer",r[6])
   o.Position=offset(x+(dx or 0),y+(dy or 0));o.Size=offset(w,h)
   if not passive and (t=="hit" or (t=="box" and not action:match("^card") and not table.find({"NAV","badge","switch","filter","preview","palette","DIV"},action))) then
    self:hit(action,x+(dx or 0),y+(dy or 0),w,h,nil,parent)
   end
   return o
  end
  for i,r in b[5] do
   if not include or include(i,r) then ui.refs[i]=ui:layer(name,i) end
  end
  return ui
 end
 return api
end
return Renderer
