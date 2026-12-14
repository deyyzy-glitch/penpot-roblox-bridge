return function(main,cases)
 local I,E,G=require(main.Importer),require(main.Extras),require(main.GameTools)
 local Http=game:GetService("HttpService")
 local results={}
 local function check(name,run)
  local gui=Instance.new("ScreenGui");gui.Parent=game.CoreGui;gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
  local host=Instance.new("Frame",gui);host.Position=UDim2.fromOffset(-4000,0);host.Size=UDim2.fromOffset(320,130)
  local ok,err=pcall(run,host)
  gui:Destroy();table.insert(results,{name=name,passed=ok,error=not ok and tostring(err) or nil})
 end
 local function clone(key)return Http:JSONDecode(Http:JSONEncode(cases[key]))end
 local function import(name,host,flags)
  local original=clone(name);local d=E.adjust(original,flags)
  local options={responsive=false,decorate=function(doc,items,add,warnings,gradient)E.decorate(original,doc,flags,host,items,add,warnings,gradient)end}
  local function plan()return I.prepare(d,host,options)end
  local root=I.apply(plan())
  return plan().index,root,plan,d
 end
 check("Reserve · trimmed artwork retains source placement when resized and reimported",function(host)
  local d=clone("outlined");local n=d.design
  n.trim={12,6,40,30,120,60};n.rasterBounds={x=6,y=3,width=20,height=15}
  local function plan()return I.prepare(d,host,{})end
  I.apply(plan());local index=plan().index
  local layer,surface=index.rare,index["rare::surface"]
  task.wait(.1)
  local function checkBounds(x,y,w,h)
   assert((surface.AbsolutePosition-layer.AbsolutePosition-Vector2.new(x,y)).Magnitude<.1)
   assert((surface.AbsoluteSize-Vector2.new(w,h)).Magnitude<.1)
  end
  checkBounds(6,3,20,15)
  layer.Size=UDim2.fromOffset(180,60);task.wait(.1);checkBounds(18,6,60,30)
  I.apply(plan());task.wait(.1);assert(plan().index["rare::surface"]==surface);checkBounds(18,6,60,30)
  n.trim[1]=119;assert(not pcall(plan))
  n.trim=nil;n.rasterBounds=nil;I.apply(plan());task.wait(.1);checkBounds(0,0,180,60)
 end)
 check("23 · rounded clipping uses a scoped CanvasGroup",function(host)
  local a=import("clip",host,{clip=true})
  assert(a.portrait:IsA("CanvasGroup") and a.portrait:FindFirstChildOfClass("UICorner") and a.art.Parent==a.portrait)
 end)
 check("23 · rounded clipping avoids hidden click areas",function()
  local d=clone("clip");d.design.children[1].button=true
  local adjusted=E.adjust(d,{clip=true})
  assert(not adjusted.design.nativeGroup and table.concat(adjusted.warnings):find("rectangular click target"))
 end)
 check("24 · gradient text remains editable and preserves changes",function(host)
  local a,_,plan=import("labels",host,{labels=true})
  assert(a.score:FindFirstChildOfClass("UIGradient") and a.score.TextColor3==Color3.new(1,1,1))
  for _,w in {60,130}do for _,v in {"9","100","9,999"}do
   a.score.Size=UDim2.fromOffset(w,30);a.score.Text=v;I.apply(plan());assert(a.score.Text==v)
  end end
 end)
 check("25 · gradient stroke identity and locked thickness",function(host)
  local a,_,plan=import("outlined",host,{outlines=true})
  local stroke=a["rare::stroke"];assert(a["rare::strokeGradient"].Parent==stroke)
  stroke.Thickness=4;stroke:SetAttribute("P2R_Locks","Thickness");I.apply(plan());assert(stroke.Thickness==4)
 end)
 local function scan(items)
  local budget={visits=0,cells=0,found=0}
  local hits={}
  local ok=I.scan(items,budget,function(a,b)hits[a.."/"..b]=true end)
  return hits,ok,budget
 end
 check("26 · shifted thousandth card found within shared budget",function()
  local cards={}
  for i=1,1000 do
   local x,y=1+(i-1)%40*48,1+math.floor((i-1)/40)*48
   cards[i]={node={x=x,y=y,width=48,height=48},x=x,y=y,width=48,height=48}
  end
  cards[1000].x-=5
  local hits,complete=scan(cards);assert(complete and hits["999/1000"])
  cards[1000].width=1e8;assert(not select(2,scan(cards)))
 end)
 check("26 · bucket scan agrees with brute force on 300 seeded boards",function()
  local r=Random.new(1213)
  local function hit(a,b,d)
   return a.x+a.width>b.x+d and b.x+b.width>a.x+d and a.y+a.height>b.y+d and b.y+b.height>a.y+d
  end
  for k=1,300 do
   local cards={}
   for i=1,36 do
    local x,y=r:NextNumber(-220,220),r:NextNumber(-220,220)
    local w,h=r:NextNumber(4,70),r:NextNumber(4,70)
    cards[i]={node={x=x,y=y,width=w,height=h},x=x+r:NextNumber(-50,50),y=y,width=w,height=h}
   end
   local found,complete=scan(cards);assert(complete)
   for i,a in cards do for j=i+1,#cards do
    local b=cards[j];assert((found[i.."/"..j]==true)==(hit(a,b,2) and not hit(a.node,b.node,1)))
   end end
   if k%30==0 then task.wait()end
  end
 end)
 check("26 · Verify finds a real collision on the thousandth instance",function(host)
  local d=clone("clip");local parent=d.design;parent.clip=false;parent.radius=0
  parent.width=1920;parent.height=1200
  local base=parent.children[1]
  for i=1,1000 do
   local c=table.clone(base);c.id="card"..i;c.name=c.id;c.x=(i-1)%40*48;c.y=math.floor((i-1)/40)*48
   c.width=48;c.height=48;parent.children[i]=c
  end
  I.apply(I.prepare(d,host,{}))
  local a=I.prepare(d,host,{}).index
  a.card1000.Position-=UDim2.fromOffset(5,0);task.wait(.1)
  local found=0
  for _,issue in I.verify(d,host,{}).issues do
   assert(issue.code~="overlap-limit")
   if issue.code=="new-overlap" then found+=1;assert(issue.message:find("card1000"))end
  end
  assert(found==1,"Expected one new overlap, got "..found)
 end)
 check("28 · decode Node Zstd and reject wrong codec, size or hash",function()
  local d=E.unpack(clone("packed"))
  local w,h,b=require(main.Assets).pixels(d,d.assets[1])
  assert(w==64 and h==64 and buffer.readu8(b,123)==87)
  for _,k in {"width","codec","pixels","hash"}do
   local bad=clone("packed");local assets=bad.document.assetPayloads;local key,p=next(assets)
   if k=="hash"then assets[key]=nil;assets["bad"]=p
   else p[k]=({width=63,codec="other",pixels="AAAA"})[k] end
   assert(not pcall(E.unpack,bad),k)
  end
 end)
 check("31 · zero initial opacity, lock and repeated theme switches",function(host)
  local a,root=import("opacity",host,{})
  local theme=require(root["Penpot Theme"])
  for i=1,2 do
   theme.Apply(root,"Dim");assert(math.abs(a.swatch.BackgroundTransparency-.6)<.001)
   theme.Apply(root,"Default");assert(a.swatch.BackgroundTransparency==1)
  end
  a.swatch:SetAttribute("P2R_Locks","BackgroundTransparency");theme.Apply(root,"Dim");assert(a.swatch.BackgroundTransparency==1)
 end)
 check("31 · runtime fonts match exporter choices",function(host)
  local d=clone("labels");d.design.tokens={fontFamilies="family"}
  d.tokens={sets={},themes={},palettes={Default={family={type="fontFamilies",value="Arial"}}}}
  d.options.runtimeThemes=true
  local names={Nunito=Enum.Font.Nunito,["Fredoka One"]=Enum.Font.FredokaOne,["Roboto Mono"]=Enum.Font.RobotoMono}
  for name in names do d.tokens.palettes[name]={family={type="fontFamilies",value=name}}end
  local doc=E.adjust(d,{labels=true})
  local root=I.apply(I.prepare(doc,host,{}))
  local a=I.prepare(doc,host,{}).index;local theme=require(root["Penpot Theme"])
  for name,enum in names do theme.Apply(root,name);assert(a.score.FontFace.Family==Font.fromEnum(enum).Family,name)end
 end)
 check("32 · two-column spans preserve gap and shrink with parent",function(host)
  local a=import("grid",host,{spans=true});task.wait(.1)
  assert(math.abs(a.item0.AbsoluteSize.X-210)<1 and not a.offers:FindFirstChildOfClass("UIGridLayout"))
  host.Size=UDim2.fromOffset(260,130);task.wait(.1)
  assert(math.abs(a.item0.AbsoluteSize.X-170)<1)
  assert(math.abs(a.item1.AbsolutePosition.X-a.item0.AbsolutePosition.X-a.item0.AbsoluteSize.X-10)<.01)
 end)
 check("32 · protected position cancels a whole grid conversion",function(host)
  local a,_,plan=import("grid",host,{spans=true})
  a.item1.Position=UDim2.fromOffset(99,0);a.item1:SetAttribute("P2R_Locks","Position")
  local nextPlan=plan()
  assert(table.concat(nextPlan.warnings," "):find("Protected grid"))
  I.apply(nextPlan);assert(a.item1.Position.X.Offset==99 and a.item0.Size.X.Scale==0)
 end)
 check("24/25/34 · live Penpot paints and a restored hidden layer",function(host)
  local a,_,plan,d=import("live",host,{labels=true,outlines=true})
  assert(#d.assets==0 and a.LiveScore:IsA("TextLabel") and a.LiveScore:FindFirstChildOfClass("UIGradient"))
  assert(a["LiveOutline::strokeGradient"].Parent==a["LiveOutline::stroke"])
  local draft=table.remove(d.design.children);d.excludedIds={draft.id}
  I.apply(plan());assert(a.Draft:GetAttribute("P2R_Stale") and not a.Draft.Visible)
  d.excludedIds=nil;draft.visible=true;table.insert(d.design.children,draft)
  I.apply(plan());assert(plan().index.Draft==a.Draft and a.Draft.Visible)
 end)
 check("33 · root angle, upright child, local lock and rotated host",function(host)
  local a,_,plan,d=import("clip",host,{})
  d.design.clip=false
  for _,angle in {30,330,90}do
   d.design.rotation=angle;d.design.children[1].rotation=-angle
   I.apply(plan());task.wait(.05)
   assert(math.abs(a.art.AbsoluteRotation%360)<.01 and math.abs(a.portrait.Rotation-angle)<.01)
  end
  a.portrait:SetAttribute("P2R_Locks","Rotation");a.portrait.Rotation=17
  I.apply(plan());assert(a.portrait.Rotation==17)
  host.Rotation=10;task.wait(.05);assert(table.concat(plan().warnings," "):find("already rotated"))
 end)
 check("35 · growing label moves its sibling down and back",function(host)
  local a=import("growth",host,{grow=true});task.wait(.2)
  local y=a.reward.AbsolutePosition.Y
  a.label.Text=string.rep("Find the next reward. ",8);task.wait(.2)
  assert(a.reward.AbsolutePosition.Y>y+8,"Sibling stayed fixed")
  a.label.Text="9";task.wait(.2);assert(math.abs(a.reward.AbsolutePosition.Y-y)<1)
 end)
 check("36 · meter clamps, reverses and preserves fill width",function(host)
  local template=G.meter();template.Parent=host;task.wait()
  local set,stop=require(template.Meter)(template)
  for _,w in {180,320}do
   template.Size=UDim2.fromOffset(w,24);task.wait(.1)
   for _,v in {0,.25,.5,1,2}do
    set(v,1,true);assert(template.Reveal.Size.X.Scale==math.min(v,1) and template.Reveal.Fill.Size.X.Offset==w)
   end
  end
  set(40,0);assert(not template.Reveal.Visible);stop()
 end)
 check("37 · tab mappings survive order changes and refuse missing defaults",function(host)
  local a,_,plan,d=import("tabs",host,{})
  assert(a.page1.Visible and not a.page2.Visible and a.cart.Visible)
  local list=d.design.children;list[2],list[4]=list[4],list[2];list[2].name="Changed"
  I.apply(plan());assert(a.page1.Visible and a.page2.Name=="Changed")
  d.tabs[1].first=false;assert(not pcall(plan))
  d.tabs[1].first=true;list[1].button=false;assert(not pcall(plan))
  list[1].button=true;d.version=6;d.options.behaviors=false;d.tabs=nil
  I.apply(plan());assert(a["tabs::tabs"].Disabled)
 end)
 check("38 · focus audit identifies disabled neighbor without writing selection",function(host)
  local before=game.GuiService.SelectedObject
  local b={}
  for i=1,6 do b[i]=Instance.new("TextButton",host);b[i].Selectable=true;b[i].Active=true end
  b[6].Visible=false;b[1].NextSelectionRight=b[6];b[3]:SetAttribute("BridgeExit",true)
  local count,notes=G.focus(host);assert(count==5 and #notes==1 and game.GuiService.SelectedObject==before)
 end)
 check("38 · hidden ancestors and disabled containers exclude their buttons",function(host)
  local panel=Instance.new("Frame",host);Instance.new("TextButton",panel)
  host.Visible=false;assert(G.focus(panel)==0)
  host.Visible=true;host.Interactable=false;assert(G.focus(panel)==0)
 end)
 check("39 · world UI fit preserves a disabled host and reimports cleanly",function(host)
  local part=Instance.new("Part",host);part.Size=Vector3.new(8,3,4)
  local surface=Instance.new("SurfaceGui",part);surface.Enabled=false;surface.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud;surface.PixelsPerStud=50
  surface.Face=Enum.NormalId.Top;assert(E.canvas(surface)==Vector2.new(400,200))
  surface.Face=Enum.NormalId.Right;assert(E.canvas(surface)==Vector2.new(200,150))
  local a,root,plan=import("clip",surface,{})
  assert(root:IsA("Frame") and a["portrait::surfaceFit"] and plan().stats.updated==0 and not surface.Enabled)
 end)
 check("40 · cloned viewport owns its camera and excludes source scripts",function(host)
  local m=Instance.new("Model",host);local p=Instance.new("Part",m);Instance.new("Script",p)
  for _,size in {Vector3.new(2,2,2),Vector3.new(20,1,1),Vector3.new(1,20,1)}do
   p.Size=size
   for _,viewport in {Vector2.new(100,300),Vector2.new(300,100)}do
    local v=G.viewport(m,viewport,1.1);v.Parent=host;local copy=I.cloneTemplate(v);copy.Parent=host
    assert(copy.CurrentCamera and copy.CurrentCamera.Parent==copy and not copy:FindFirstChildWhichIsA("BaseScript",true))
    assert((copy.CurrentCamera.CFrame.Position-p.Position).Magnitude>size.Magnitude*.5)
   end
  end
 end)
 return results
end
