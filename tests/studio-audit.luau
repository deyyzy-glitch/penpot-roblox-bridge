-- Offscreen Edit-mode regression checks using the compiled plugin and real layouts.
return function(I,fixture)
 local results={}
 local function check(name,run)
  local ok,e=pcall(run)
  table.insert(results,{name=name,passed=ok,error=not ok and tostring(e) or nil})
 end
 local H=game:GetService("HttpService")
 local target=Instance.new("ScreenGui");target.Name="Penpot audit fixture";target.Parent=game.CoreGui
 local host=Instance.new("Frame");host.Position=UDim2.fromOffset(-2000,0);host.Size=UDim2.fromOffset(320,100);host.Parent=target
 local t=Instance.new("TextButton");t.Text="Authored";Instance.new("LocalScript",t);Instance.new("Frame",t)
 local opt={responsive=true,templates={Buy={instance=t,revision="1"},Sell={instance=t,revision="1"}}}
 local d=H:JSONDecode(H:JSONEncode(fixture))
 d.version=5;d.assets={};local r=d.design;r.width=320;r.height=100
 local function card(id,x)
  return {name="Card",id=id,type="rectangle",children={},importMode="template",template=id,width=60,height=30,x=x,y=0,rotation=0,constraints={horizontal="right"}}
 end
 local a,b=card("Buy",180),card("Sell",250);r.children={a,b}
 a.behavior={panel="Buy",target="",action=""};a.initiallyClosed=true
 local function plan()return I.prepare(d,host,opt)end
 check("Right-anchored closed template retains open state and authored children on reimport",function()
  I.apply(plan());local buy=plan().index.Buy;local scriptRef,child=buy.LocalScript,buy.Frame
  assert(not buy.Visible and buy.Text=="Authored");buy.Visible=true
  host.Size=UDim2.fromOffset(400,100);task.wait(.2)
  assert(math.abs(buy.AbsolutePosition.X-host.AbsolutePosition.X-260)<1,"anchor")
  I.apply(plan());assert(plan().index.Buy==buy and buy.Visible and buy.LocalScript==scriptRef and buy.Frame==child,"reimport")
 end)
 check("Replacement approval tracks template revision and source ID even for identical totals",function()
  plan().index.Buy.Visible=false -- reset the local override before comparing conflict counts
  opt.templates.Buy.revision="2";local before=plan()
  assert(I.sameReplacements(before,plan()))
  local swapped=plan()
  for _,item in swapped.items do if item.kind=="class" then item.existing=swapped.index.Sell end end
  assert(not I.sameReplacements(before,swapped))
  opt.templates.Buy.revision="3";assert(not I.sameReplacements(before,plan()))
  opt.templates.Buy.revision="1";opt.templates.Sell.revision="2"
  local after=plan()
  for k,v in before.stats do assert(after.stats[k]==v,k)end
  assert(before.stats.classChanges==1 and not I.sameReplacements(before,after),"target changed")
 end)
 opt.templates.Buy.revision="1";opt.templates.Sell.revision="1"
 check("Legacy smooth surface stays out of flex layout on resize and reimport",function()
  plan().index.Buy.Visible=true
  r.radius=6;r.radii={6,6,6,6}
  r.smooth={key="corners",slice={4,4,8,8}}
  I.apply(plan());local surface=plan().index[r.id.."::smooth"];assert(surface.Visible)
  r.layout={native=true,dir="row",gap=8,padding={4,4,4,4}};a.layoutChild={horizontalSizing="fill"}
  r.smooth=nil
  I.apply(plan());task.wait(.2);local index=plan().index
  local buy,sell=index.Buy,index.Sell;local width=buy.AbsoluteSize.X;local x=sell.AbsolutePosition.X
  assert(not surface.Visible and buy:FindFirstChildOfClass("UIFlexItem"))
  buy.Text="Local edit"
  r.smooth={key="corners",slice={4,4,8,8}}
  assert(not I.assetFilter(d)({shapeId=r.id,key="corners"}))
  I.apply(plan());task.wait(.2)
  assert(not surface.Visible and width==buy.AbsoluteSize.X and x==sell.AbsolutePosition.X and buy.Text=="Local edit","flex")
  host.Size=UDim2.fromOffset(320,100);task.wait(.2)
  assert(math.abs(width-buy.AbsoluteSize.X-80)<1 and math.abs(x-sell.AbsolutePosition.X-80)<1,"resize "..width.." -> "..buy.AbsoluteSize.X..", second "..x.." -> "..sell.AbsolutePosition.X)
 end)
 check("Template field edits preserve scripts, local titles and a clean second pass",function()
  local title=Instance.new("TextLabel",t);title:SetAttribute("BridgeSlot","Title")
  opt.templates.Buy.revision="4";opt.templates.Sell.revision="4";opt.allowClassChanges=true
  a.fields={{name="Title",value="Molder"}};b.fields={{name="Title",value="Conveyor"}}
  I.apply(plan());opt.allowClassChanges=false
  local index=plan().index;local scriptRef=index.Buy.LocalScript
  assert(index.Buy.TextLabel.Text=="Molder" and index.Sell.TextLabel.Text=="Conveyor")
  b.fields[1].value="Fast conveyor";index.Buy.TextLabel.Text="Local title"
  I.apply(plan());I.apply(plan())
  assert(plan().index.Buy.LocalScript==scriptRef and index.Sell.TextLabel.Text=="Fast conveyor" and index.Buy.TextLabel.Text=="Local title")
  local dup=title:Clone();dup.Parent=t;assert(not pcall(plan));dup:Destroy()
 end)
 check("One-property decisions reject drift and preserve a locked color",function()
  local n={id="caption",name="Price",type="text",x=0,y=0,width=80,height=20,rotation=0,children={},text={value="$50",size=13,family="Arial",weight=400},fills={{fillColor="#ffffff"}}}
  r.children={n};r.layout=nil;r.smooth=nil
  I.apply(plan());local obj=plan().index.caption;obj.Text="$55";obj.TextColor3=Color3.new(1,0,0);obj:SetAttribute("P2R_Locks","TextColor3")
  n.text.value="$60";local reviewed=plan()
  obj.Text="$56";assert(not pcall(I.checkRows,reviewed,plan()))
  reviewed=plan();for _,row in reviewed.rows do row.accept=true end
  local latest=plan();I.checkRows(reviewed,latest);I.apply(latest);I.apply(plan())
  assert(obj.Text=="$60" and obj.TextColor3==Color3.new(1,0,0))
 end)
 -- Drive the packaged Inspector with real Instances, without requiring UI clicks.
 local function inspect(p,query)
  local main=script.Parent.PenpotRoblox
  local renderer=require(main.BoardRenderer).create(host,I)
  local ui=renderer:open("inspect",false,function()end,function(ix)
   return ix~=35 and ix~=37 and (ix<42 or ix>46) and ix~=60
  end)
  local build,close=require(main.Inspector)(ui,{},function()end,function()error("Unexpected refresh")end)
  local filter=ui.page:FindFirstChildWhichIsA("TextBox")
  filter.Text=query
  build(p)
  local canvas=ui.refs[36]
  local note=ui.page:FindFirstChild("TextLabel")
  return ui.refs[34].Text,note.Text,canvas,function()
   close();assert(#canvas:GetChildren()==0);renderer:destroy()
  end
 end
 check("Alternate artwork honors image locks, base restore and slice compatibility",function()
  local function art(id,x)
   return {id=id,name=id,type="image",assetKey=id,x=x,y=0,width=32,height=32,rotation=0,children={},rasterBounds={x=0,y=0,width=32,height=32}}
  end
  local icon,alt=art("coin",0),art("gold",40);icon.alternate="gold";r.children={icon,alt}
  d.assetMap={coin="rbxassetid://1",gold="rbxassetid://2"}
  local wrapper=I.apply(plan())
  local surface=plan().index["coin::surface"];local swap=require(wrapper["Penpot Artwork"])
  assert(swap("coin",true) and surface.Image==d.assetMap.gold)
  surface:SetAttribute("P2R_Locks","Image");assert(not swap("coin",false));surface:SetAttribute("P2R_Locks",nil)
  assert(swap("coin",false) and surface.Image==d.assetMap.coin)
  local title,note,canvas,close=inspect(plan(),"Artwork · ")
  assert(#canvas:GetChildren()==4 and canvas:GetChildren()[3].Image==d.assetMap.gold,title.." "..note);close()
  surface:SetAttribute("P2R_Locks","ImageTransparency")
  assert(swap("coin",true));surface:SetAttribute("P2R_Alternate",nil)
  assert(swap("coin",true) and surface.Image==d.assetMap.coin)
  surface:SetAttribute("P2R_Locks","*");assert(not swap("coin",true))
  surface:SetAttribute("P2R_Locks",nil)
  alt.rasterBounds.x=1;assert(not pcall(plan));alt.rasterBounds.x=0;icon.alternate=nil
 end)
 check("Atlas checks overlap and clears rectangle on return to ordinary art",function()
  local a,b=r.children[1],r.children[2]
  d.assetMap.gold=d.assetMap.coin
  a.atlas={2,2,32,32,72,36};b.atlas={2,2,32,32,72,36};assert(not pcall(plan))
  b.atlas[1]=38;I.apply(plan())
  local i=plan().index["gold::surface"];assert(i.ImageRectOffset.X==38)
  a.atlas=nil;b.atlas=nil;b.sampling={mode="Tile",pixel=true}
  I.apply(plan());assert(i.ImageRectSize==Vector2.zero and i.ScaleType==Enum.ScaleType.Tile and i.ResampleMode==Enum.ResamplerMode.Pixelated)
 end)
 check("Static estimate excludes the logo and counts warm mappings and distinct hashes",function()
  local p=plan()
  p.document.assets={{staticIcon=true,shapeId="coin",key="coin",contentHash="a",width=32,height=32},{key="logo",contentHash="b"}}
  local _,note,_,close=inspect(p,"Sprite sheet")
  assert(note:find("1 mapped") and note:find("Cold 1 / 1") and note:find("Fully cached 0 / 0"),note);close()
  d.assets={}
 end)
 check("Recovery lists locks without changing identities and rejects ambiguous aliases and classes",function()
  local old=plan().index.coin;local surface=plan().index["coin::surface"]
  old:SetAttribute("P2R_Alias","Before");surface:SetAttribute("P2R_Locks","Image")
  local n=r.children[1];n.id="redrawn";n.ref="After"
  local p=plan()
  local title,note,_,close=inspect(p,"Possible replacement")
  assert(note:find("Before") and note:find("After") and note:find("Image"),title.." "..note);close()
  assert(old:GetAttribute("P2R_Id")=="coin" and surface.Parent==old)
  p.index.gold:SetAttribute("P2R_Alias","After")
  local title,_,_,close=inspect(p,"Possible replacement");assert(title=="No matches");close()
  p.index.gold:SetAttribute("P2R_Alias","")
  for _,item in p.items do if item.id=="redrawn"then item.class="TextBox"end end
  local title,_,_,close=inspect(p,"Possible replacement");assert(title=="No matches");close()
  n.id="coin";n.ref=nil
 end)
 check("Two themes on two script-free screens respect named and wildcard locks",function()
  local p=plan();local root={id="flow",name="Flow",width=200,height=100,children={}}
  p.document={design=root,assetMap={},tokens={themes={},palettes={Forest={accent={type="color",value="#58C995"}},Silver={accent={type="color",value="#C6D1E4"}}}}}
  p.items={};p.rows={}
  for _,name in {"Shop","HUD"}do
   table.insert(root.children,{id=name,name=name,type="board",width=100,height=100,children={}})
   table.insert(p.items,{id=name,class="Frame",parent="flow",props={Name=name,Visible=false}})
   for _,key in {"TextColor3","*","Text"}do
    local obj=Instance.new("TextLabel",host);obj.TextColor3=Color3.new(1,0,0);obj:SetAttribute("P2R_Locks",key)
    table.insert(p.items,{id=name..key,parent=name,existing=obj,class="TextLabel",props={Name=key},attributes={P2R_ThemeTargets='[{"property":"TextColor3","token":"accent"}]'}})
   end
   table.insert(p.items,{id=name.."art",class="ImageLabel",parent=name,props={Name="Badge"}})
   table.insert(p.items,{id=name.."script",class="LocalScript",parent=name,props={}})
  end
  for _,name in {"Shop","HUD"}do for theme,palette in p.document.tokens.palettes do
   local title,note,canvas,close=inspect(p,theme.." · "..name)
   local screen=canvas.Frame[name];assert(screen.Visible and #screen:GetChildren()==4,title)
   assert(screen.TextColor3.TextColor3==Color3.new(1,0,0) and screen["*"].TextColor3==Color3.new(1,0,0))
   assert(screen.Text.TextColor3==Color3.fromHex(palette.accent.value) and note:find("painted"),note);close()
  end end
 end)
 check("Manual mapping wins twice without changing another placement or the registry",function()
  local A=require(script.Parent.PenpotRoblox.Assets)
  local registry=setmetatable({},{__index=function()return "rbxassetid://123" end})
  local plugin={GetSetting=function()return registry end,SetSetting=function()error("Unexpected registry write")end}
  local doc={assetMap={},assets={{key="one",contentHash="same"},{key="two",contentHash="same"}}}
  A.override(doc,"one","rbxassetid://50")
  assert(#A.pending(doc,plugin)==0 and A.upload(doc,plugin,nil)==0)
  assert(doc.assetMap.one=="rbxassetid://50" and doc.assetMap.two=="rbxassetid://123")
 end)
 target:Destroy();t:Destroy();return results
end
