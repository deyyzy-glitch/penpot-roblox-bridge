-- Optional Studio Play comparison. Supply two existing Roblox Image IDs.
-- No uploads or settings changes are performed by this module.
local function setup(ids)
 assert(type(ids)=="table" and #ids==2,"Pass original and compact image IDs")
 local f=script.Parent
 assert(not game.StarterGui:FindFirstChild("BridgeLiveQA"),"Clean up the previous QA run first")
 local main=f.PenpotRoblox
 local I,E=require(main.Importer),require(main.Extras)
 local http=game.HttpService
 local cases=require(f.Captures).cases
 local gui=Instance.new("ScreenGui")
 gui.Name="BridgeLiveQA";gui:SetAttribute("QA",true);gui.IgnoreGuiInset=true;gui.ResetOnSpawn=false
 gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;gui.Parent=game.StarterGui
 local function frame(x,y,w,h)
  local v=Instance.new("Frame",gui);v.Size=UDim2.fromOffset(w,h);v.Position=UDim2.fromOffset(x,y);v.BackgroundColor3=Color3.fromRGB(28,27,32);v.BorderSizePixel=0;return v
 end
 local function doc(k)return http:JSONDecode(http:JSONEncode(cases[k]))end
 local function import(d,host)
  local flags={clip=true}
  local adjusted=E.adjust(d,flags)
  local opt={decorate=function(t,items,add,warnings,grad)E.decorate(d,t,flags,host,items,add,warnings,grad)end}
  local function plan()return I.prepare(adjusted,host,opt)end
  I.apply(plan())
  return plan().index
 end
 local cards=doc("clip")
 local parent=cards.design
 local proto=http:JSONEncode(parent)
 parent.width=720;parent.height=460;parent.radius=0;parent.radii={0,0,0,0};parent.clip=false;parent.children={}
 for i=1,240 do
  local n=http:JSONDecode(proto)
  n.id="portrait"..i;n.name=n.id;n.width=32;n.height=32;n.x=(i-1)%20*36;n.y=math.floor((i-1)/20)*36
  n.radius=9;n.radii={9,9,9,9};n.fills={{fillColor="#ff0000"}}
  local child=n.children[1];child.id="art"..i;child.width=32;child.height=32;child.fills={{fillColor=i%2==0 and "#59cf94" or "#2f7bbc"}}
  table.insert(parent.children,n)
 end
 local all=import(cards,frame(695,85,720,460))
 assert(all.portrait240:IsA("CanvasGroup"))
 for k,id in ids do
  for i,s in {Vector2.new(320,80),Vector2.new(116,50),Vector2.new(42,32),Vector2.new(20,18)}do
   local d=doc("outlined");local n=d.design
   n.width=s.X;n.height=s.Y;n.strokes={};n.livePaint=nil
   n.slice={scale=.5,rect=k==1 and {24,24,616,136} or {24,24,28,28}}
   d.assetMap[n.assetKey]="rbxassetid://"..id
   local a=import(d,frame(20+(k-1)*330,80+({0,90,150,192})[i],s.X,s.Y))
   local img=assert(a["rare::surface"]);img.Name="Panel"..k.."_"..i
   assert(img.ScaleType==Enum.ScaleType.Slice and img.SliceScale==.5)
  end
 end
 return "ready"
end
return setup
