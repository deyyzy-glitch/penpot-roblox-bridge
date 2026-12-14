-- Exercises the packaged importer against reduced real designs. No asset uploads.
return function(I,Archive,fixtures)
 local results={}
 local Http=game:GetService("HttpService")
 local function check(name,run)
  local gui=Instance.new("ScreenGui")
  gui.Name="Bridge replay";gui.Parent=game.CoreGui
  local host=Instance.new("Frame");host.Position=UDim2.fromOffset(-4000,0);host.Size=UDim2.fromOffset(800,312);host.Parent=gui
  local ok,err=pcall(run,host)
  gui:Destroy()
  table.insert(results,{name=name,passed=ok,error=not ok and tostring(err) or nil})
 end
 local function clone(name)return Http:JSONDecode(Http:JSONEncode(fixtures[name]))end
 local function has(report,code)
  for _,issue in report.issues do if issue.code==code then return true end end
  return false
 end
 local function near(x,y)assert(math.abs(x-y)<.02,tostring(x).." vs "..tostring(y))end
 for _,name in {"mine-panel","machine-icon","svg-chart","progress","setup-help","verify-actions","store-flow"}do
  check("Real design reimport · "..name,function(host)
   local d=clone(name)
   local function plan()return I.prepare(d,host,{})end
   local wrapper=I.apply(plan())
   local second=plan();local s=second.stats
   assert(s.unchanged==#second.items and s.added+s.removed+s.conflicts+s.updated+s.classChanges+s.reparented==0,Http:JSONEncode(s))
   assert(I.apply(second)==wrapper)
   local current=plan()
   for id,obj in second.index do assert(current.index[id]==obj,"Replaced "..id)end
   local function verify(n,parent)
    local obj=current.index[n.id]
    if obj then
     assert(obj.Parent==parent,n.name.." parent")
     if n.text and not n.assetKey and not n.visualSuppressed then assert(obj.Text==n.text.value,n.name)end
     for _,child in n.children do verify(child,obj)end
    else assert(n.visualSuppressed or n.covered,n.name.." absent")end
   end
   verify(d.design,wrapper)
  end)
 end
 local function shop(label,run)
  check(label,function(host)
   local d=clone("store-flow")
   local function plan(opts)return I.prepare(d,host,opts or {})end
   local wrapper=I.apply(plan())
   run(d,plan,plan().index,host,wrapper)
  end)
 end
 shop("Renaming one of two same-name cards preserves identities",function(d,plan,index)
  d.design.children[1].children[2].name="New card"
  I.apply(plan())
  assert(index["shop-3"].Name=="New card" and index["shop-6"].Name=="Upgrade card")
 end)
 shop("Local title survives two conflicting design updates",function(d,plan,index)
  local label=index["shop-4"];label.Text="Custom"
  for _,value in {"Molder II","Molder III"}do
   d.design.children[1].children[2].children[1].text.value=value
   local p=plan();assert(p.stats.conflicts==1);I.apply(p);assert(label.Text=="Custom")
  end
 end)
 shop("Force restores unlocked labels while retaining a named lock",function(d,plan,index)
  local title,price=index["shop-4"],index["shop-5"]
  title.Text="Local";price.Text="Free";price:SetAttribute("P2R_Locks","Visible, Text")
  I.apply(plan({force=true}));assert(title.Text=="Molder" and price.Text=="Free")
 end)
 shop("Wildcard lock protects both appearance and content",function(d,plan,index)
  local label=index["shop-4"];label.Text="Local";label.TextSize=33;label:SetAttribute("P2R_Locks","*")
  I.apply(plan({force=true}));assert(label.Text=="Local" and label.TextSize==33)
 end)
 shop("Changed lock invalidates property review",function(d,plan,index)
  local title=index["shop-4"];title.Text="Local";local p=plan()
  title:SetAttribute("P2R_Locks","Text")
  assert(not pcall(I.checkRows,p,plan()));assert(title.Text=="Local")
 end)
 shop("Moving a nested label restores its intended parent without cloning",function(d,plan,index)
  local title=index["shop-4"];title.Parent=index["shop-6"]
  local p=plan();assert(p.stats.reparented==1);I.apply(p)
  assert(title.Parent==index["shop-3"] and title==plan().index["shop-4"])
 end)
 shop("Authored child script and object reference survive a second import",function(d,plan,index)
  local owner=index["shop-3"];local code=Instance.new("LocalScript",owner);code.Disabled=true
  local ref=Instance.new("ObjectValue",owner);ref.Value=index["shop-4"]
  I.apply(plan());assert(code.Parent==owner and code.Disabled and ref.Value==plan().index["shop-4"])
 end)
 shop("Hide removed layers restores visibility and the original ID on return",function(d,plan,index)
  local children=d.design.children[1].children;local first=table.remove(children,2)
  local obj=index["shop-3"];I.apply(plan({hideRemoved=true}))
  assert(not obj.Visible and obj:GetAttribute("P2R_Stale"))
  table.insert(children,2,first);I.apply(plan())
  assert(obj.Visible and not obj:GetAttribute("P2R_Stale") and plan().index["shop-3"]==obj)
 end)
 shop("Explicit skip hides retained content even with Hide removed off",function(d,plan,index)
  table.remove(d.design.children[1].children,2);d.version=5;d.excludedIds={"shop-3","shop-4","shop-5"}
  I.apply(plan());assert(not index["shop-3"].Visible and not index["shop-4"].Visible)
 end)
 shop("Duplicate IDs block reimport and appear in verification",function(d,plan,index,host)
  local duplicate=index["shop-4"]:Clone();duplicate.Parent=index["shop-3"]
  assert(not pcall(plan));assert(has(I.verify(d,host,{}),"duplicate-id"))
 end)
 shop("Verifier flags missing labels without recreating them",function(d,plan,index,host)
  index["shop-4"]:Destroy();assert(has(I.verify(d,host,{}),"missing-object"))
  assert(plan().stats.added==1)
 end)
 shop("Foreign source ID never claims a local layer",function(d,plan,index)
  local old=index["shop-4"];old:SetAttribute("P2R_Source","other/file")
  I.apply(plan());assert(old.Parent and old~=plan().index["shop-4"])
 end)
 shop("Same root from a second file receives its own wrapper",function(d,plan,index,host,wrapper)
  d.source.fileId="another-file";local p=plan();assert(not p.wrapper)
  local second=I.apply(p);assert(second~=wrapper and second.Parent==host and wrapper.Parent==host)
 end)
 local function navigation(d)
  local a,b=d.design.children[1],d.design.children[2];a.start=true
  local forward,back=a.children[4],b.children[2]
  forward.button=true;forward.route=b.id;back.button=true;back.route="@back"
 end
 shop("Navigation class conversion requires approval before any changes",function(d,plan,index)
  navigation(d);local p=plan();assert(p.stats.classChanges==2 and not pcall(I.apply,p))
  assert(index["shop-9"].Visible and not index["shop-9"]:GetAttribute("P2R_Retired"))
 end)
 shop("Approved navigation retains replaced objects and does not duplicate its controller",function(d,plan,index)
  navigation(d);local old=index["shop-9"];local child=Instance.new("Folder",old)
  I.apply(plan({allowClassChanges=true}));local current=plan().index
  assert(old:GetAttribute("P2R_Retired") and child.Parent==old and not old.Visible)
  assert(current["shop-9"]:IsA("GuiButton") and current["shop-1"].Visible and not current["shop-11"].Visible)
  local controller=current["shop-0::controller"];I.apply(plan())
  assert(controller and controller==plan().index["shop-0::controller"])
 end)
 check("Progress fill stays a quarter of its track and text stays semibold",function(host)
  local d=clone("progress");I.apply(I.prepare(d,host,{}));task.wait()
  local a=I.prepare(d,host,{}).index
  near(a["progress-5"].AbsoluteSize.X/a["progress-4"].AbsoluteSize.X,.25)
  assert(a["progress-3"].FontFace.Weight==Enum.FontWeight.SemiBold)
 end)
 check("Setup instructions stay inside the captured card with room for the action",function(host)
  local d=clone("setup-help");I.apply(I.prepare(d,host,{}));task.wait()
  local a=I.prepare(d,host,{}).index;local label=a["help-6"]
  near(label.AbsolutePosition.X-a["help-0"].AbsolutePosition.X,12)
  near(a["help-0"].AbsoluteSize.X-label.AbsoluteSize.X,24)
  assert(label.AbsolutePosition.Y+label.AbsoluteSize.Y<=a["help-7"].AbsolutePosition.Y)
 end)
 local function bytes()
  return buffer.tostring(game:GetService("EncodingService"):Base64Decode(buffer.fromstring(fixtures.zip)))
 end
 local function board()return Archive.read(bytes())[1]end
 check("Direct archive lists nested frames and ranks Store flow first",function()
  local list=Archive.read(bytes());assert(#list==8 and list[1].name=="Store flow")
 end)
 check("Native ZIP reader matches live IDs, classes and property values",function(host)
  local d=Archive.convert(board());local live=clone("store-flow")
  local expected=I.prepare(live,host,{});local actual=I.prepare(d,host,{})
  assert(#actual.items==#expected.items and #actual.items==26)
  for i,item in actual.items do
   local other=expected.items[i];assert(item.id==other.id and item.class==other.class)
   for k,v in other.props do assert(v==item.props[k],item.id.."."..k)end
   for k in item.props do assert(other.props[k]~=nil,k)end
  end
 end)
 check("Direct ZIP navigation preserves the two-way route",function(host)
  local d=Archive.convert(board(),"shop-1");local p=I.prepare(d,host,{})
  assert(d.design.children[1].children[4].route=="shop-11" and d.design.children[2].children[2].route=="@back")
  assert(p.items[#p.items].class=="LocalScript")
 end)
 check("Direct ZIP reader rejects damaged checksums",function()
  local b=buffer.fromstring(bytes());local p=buffer.readu32(b,buffer.len(b)-6)
  buffer.writeu32(b,p+16,bit32.bxor(buffer.readu32(b,p+16),1))
  local ok,msg=pcall(Archive.read,buffer.tostring(b));assert(not ok and tostring(msg):find("checksum"))
 end)
 check("Direct ZIP reader rejects truncated files",function()
  assert(not pcall(Archive.read,bytes():sub(1,-12)))
 end)
 check("Direct archive refuses a cycle instead of duplicating UI",function()
  local b=board();table.insert(b.map["shop-1"].shapes,b.id)
  assert(not pcall(Archive.convert,b))
 end)
 check("Direct archive sends masked content back to the helper",function()
  local b=board();b.map["shop-3"].maskedGroup=true
  local ok,msg=pcall(Archive.convert,b);assert(not ok and tostring(msg):find("rendered artwork"))
 end)
 return results
end
