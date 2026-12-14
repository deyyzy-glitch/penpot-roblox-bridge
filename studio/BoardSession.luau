-- State belongs to the plugin, never to a particular board instance.
local Http=game:GetService("HttpService")
local Selection=game:GetService("Selection")
local Extra=require(script.Parent.Extras)
local Session={}
Session.__index=Session
function Session.new(plugin,Importer,Assets)
 local s=setmetatable({plugin=plugin,importer=Importer,assets=Assets,target=game.StarterGui,flags={},boards={},options={fonts={}}},Session)
 s.options.decorate=function(d,items,add,warnings,gradient,destination)
  Extra.decorate(s.original,d,s.flags,destination,items,add,warnings,gradient)
 end
 return s
end
function Session:reset()
 self.plan=nil;self.report=nil;self.options.allowClassChanges=false
end
function Session:load(raw,revision)
 local src=Extra.unpack(type(raw)=="string" and Http:JSONDecode(raw) or raw)
 self.importer.validate(src)
 local doc=Extra.adjust(src,self.flags)
 self.importer.validate(doc)
 self.assets.pending(doc,self.plugin,self.importer)
 self.original=src;self.doc=doc;self.revision=revision
 self:reset();self.last=nil;self.options.fonts={};self.unknown=false
 local count=0
 local function visit(n)
  count+=1
  for _,c in n.children do visit(c)end
 end
 visit(doc.design)
 self.count=count
end
function Session:toggle(k,experimental)
 if experimental then
  local flags=table.clone(self.flags)
  flags[k]=not flags[k]
  if self.original then
   local d=Extra.adjust(self.original,flags)
   self.importer.validate(d)
   self.doc=d
  end
  self.flags=flags
 else self.options[k]=not self.options[k] end
 self:reset()
end
function Session:connect()
 self.token=self.assets.connect()
 return self.token
end
function Session:ping()
 self.token=nil;self.uploads=false;self.boards={}
 self:connect()
 local checked,status=pcall(self.assets.status,self.token)
 self.uploads=checked and status.configured
 local ok,list=pcall(self.assets.inbox,self.token,"")
 if ok then self.boards=list.items end
end
function Session:open(route)
 local r=Http:RequestAsync({Url="http://127.0.0.1:43129/open-"..route,Method="POST",Headers={Authorization="Bearer "..self:connect()}})
 assert(r.Success,"Update and restart the helper to open this page.")
end
function Session:review()
 assert(self.doc,"Receive a design first.")
 self.plan=nil;self.options.allowClassChanges=false
 self.pending=#self.assets.pending(self.doc,self.plugin,self.importer)
 self.plan=self.importer.prepare(self.doc,self.target,table.clone(self.options))
 self.warnings=table.clone(self.plan.warnings)
 if self.options.force then table.insert(self.warnings,"Design values overwrite unlocked local changes.") end
 if self.options.hideRemoved then table.insert(self.warnings,"Removed layers will be hidden and retained.") end
end
function Session:apply(progress)
 local plan=assert(self.plan,"Review this design first.")
 assert(not self.unknown,"Check the previous upload in Creator Dashboard before receiving this design again.")
 assert(plan.stats.classChanges==0 or self.options.allowClassChanges,"Review and approve replacements first.")
 local function prepare()
  local latest=self.importer.prepare(self.doc,self.target,table.clone(self.options))
  self.importer.checkRows(plan,latest)
  assert(self.importer.sameReplacements(plan,latest),"Replacement targets changed. Review again.")
  return latest
 end
 progress(1,"Checking the reviewed destination.")
 local current=prepare()
 for k,v in current.stats do assert(v==plan.stats[k],"The scene changed. Review this design again.")end
 progress(2,"Checking existing image mappings.")
 local ok,err=pcall(self.assets.upload,self.doc,self.plugin,self.token,function(i,total,name)
  progress(2,tostring(name),(i-1)/total,"Image "..i.." of "..total)
 end,self.importer)
 if not ok then
  self.unknown=tostring(err):lower():find("unknown",1,true)~=nil
  error(err)
 end
 progress(3,"Applying reviewed changes.")
 current=prepare()
 local root=self.importer.apply(current,function(done,total)
  progress(3,done.." of "..total.." objects",done/math.max(1,total))
 end)
 self.last=root;self.result=current.stats;self:reset()
 Selection:Set({root})
 progress(4,"Studio undo operation complete.",1)
end
function Session:verify()
 assert(self.doc,"Receive the matching design before verifying.")
 local key=self.doc.source.fileId.."/"..self.doc.source.rootId
 local obj=Selection:Get()[1]
 while obj and obj:GetAttribute("P2R_Design")~=key do obj=obj.Parent end
 self.report=self.importer.verify(self.doc,obj or (self.last and self.last.Parent and self.last) or self.target,table.clone(self.options))
end
function Session:send()
 assert(self.report and self.revision,"Receive a board from the inbox and verify first.")
 local issues={}
 for _,v in self.report.issues do
  local id=v.instance and v.instance:GetAttribute("P2R_Id")
  if id and #issues<100 then table.insert(issues,{id=id:match("^(.-)::") or id,code=v.code})end
 end
 self.assets.inbox(self:connect(),self.revision.."/report",{issues=issues})
end
return Session
