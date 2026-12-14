-- Run only in the generated StudioUI QA place, from Edit mode.
local f=script.Parent
local function clean()
 for _,i in {game.StarterGui:FindFirstChild("BridgeLiveQA"),game.StarterGui:FindFirstChild("BridgeLiveKiosk"),workspace:FindFirstChild("BridgeLiveSign")} do if i then assert(i:GetAttribute("QA"));i:Destroy()end end
end
local function setup()
 clean()
local main=f.PenpotRoblox:Clone();main.Parent=f;main.Name="PlayPackage"
local I,E,G=require(main.Importer),require(main.Extras),require(main.GameTools)
local cases=game.HttpService:JSONDecode(game.HttpService:JSONEncode(require(f.Captures).cases))
local gui=Instance.new("ScreenGui")
gui.Name="BridgeLiveQA"
gui:SetAttribute("QA",true)
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=true
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
gui.Parent=game.StarterGui
local function host(x,y,w,h)
 local p=Instance.new("Frame",gui)
 p.BackgroundColor3=Color3.fromRGB(28,28,30)
 p.Size=UDim2.fromOffset(w,h)
 p.Position=UDim2.fromOffset(x,y)
 return p
end
local function import(key,target,flags)
 local src=cases[key]
 local d=E.adjust(src,flags)
 local opts={decorate=function(doc,items,add,warnings,gradient)E.decorate(src,doc,flags,target,items,add,warnings,gradient)end}
 local function plan()return I.prepare(d,target,opts)end
 I.apply(plan())
 I.apply(plan())
 return plan().index
end
local tabs=cases.tabs.design
tabs.width=300;tabs.height=140
for i=1,3 do
 local b,p=tabs.children[2*i-1],tabs.children[2*i]
 b.x=(i-1)*100;b.width=95;b.height=42;b.name="Tab"..i
 p.y=48;p.width=295;p.height=90;p.name="Page"..i
 b.fills[1].fillColor=({"#ffc750","#41d395","#9775ef"})[i]
 p.fills=b.fills
end
tabs.children[7].visible=false
local a=import("tabs",host(20,90,300,140),{})
local q=import("growth",host(340,90,180,240),{grow=true})
local h=host(20,240,300,140)
local meter=G.meter();meter.Parent=h
local m=Instance.new("Model")
local p=Instance.new("Part",m);p.Size=Vector3.new(4,2,2);p.Color=Color3.fromRGB(246,180,52)
local v=I.cloneTemplate(G.previewTemplate(G.viewport(m,Vector2.new(125,110),1.1)));v.Parent=h;v.Position=UDim2.fromOffset(0,30)
local l=import("labels",host(20,390,150,44),{labels=true})
local o=import("outlined",host(180,390,140,44),{outlines=true})
local c=import("clip",host(340,350,120,70),{clip=true})
local grid=import("grid",host(540,90,320,130),{spans=true})
local sign=Instance.new("Part")
sign.Name="BridgeLiveSign";sign.Anchored=true;sign.Size=Vector3.new(9,4.2,1);sign.CFrame=CFrame.new(0,40,0)*CFrame.Angles(0,math.rad(15),0)
sign:SetAttribute("QA",true);sign.Parent=workspace
local surface=Instance.new("SurfaceGui")
surface.Name="BridgeLiveKiosk";surface:SetAttribute("QA",true)
surface.Face=Enum.NormalId.Front;surface.Adornee=sign;surface.SizingMode=Enum.SurfaceGuiSizingMode.PixelsPerStud
surface.PixelsPerStud=50;surface.Active=true;surface.Parent=game.StarterGui
import("tabs",surface,{})
local back=Instance.new("SurfaceGui",sign);back.Face=Enum.NormalId.Back;back.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize;back.CanvasSize=Vector2.new(600,280)
import("outlined",back,{outlines=true})
local ctrl=Instance.new("LocalScript")
ctrl.Name="ControllerProbe"
-- Test only. Substitute the input preference while keeping real instances,
-- GuiService, visibility, selection and deferred layout.
local focus=E.focus:gsub("input.PreferredInput","Enum.PreferredInput.Gamepad")
ctrl.Source=focus..[=[
local gui=game:GetService("GuiService")
local root=script.Parent
local function run()
 local function button(parent)
  local b=Instance.new("TextButton",parent)
  b.Size=UDim2.fromOffset(40,40);b.Active=true;b.Selectable=true
  return b
 end
 local function owned(i)return i:IsDescendantOf(root)end
 local open=button(root)
 local panel=Instance.new("Frame",root);panel.Size=UDim2.fromOffset(220,100);panel.Visible=false
 local unavailable=button(panel);unavailable.Visible=false
 local close=button(panel);local preferred=button(panel)
 preferred:SetAttribute("P2R_Id","entry");panel:SetAttribute("BridgeEntry","entry")
 local function change(b,show)
  gui.SelectedObject=b
  toggle(root,panel,b,show,owned)
  task.wait(.2)
 end
 change(open,true);assert(gui.SelectedObject==preferred,"entry")
 change(close,false);assert(gui.SelectedObject==open,"restore")
 preferred.Visible=false;change(open,true);assert(gui.SelectedObject==close,"fallback")
 open:Destroy();change(close,false);assert(not gui.SelectedObject,"removed opener")
 panel:Destroy()
end
task.wait(1)
local success,message=pcall(function()for i=1,6 do run()end end)
script:SetAttribute("Result",success and "pass" or tostring(message))
]=]
ctrl.Parent=gui
main:Destroy()
return "Installed"
end
return {setup=setup,clean=clean}
