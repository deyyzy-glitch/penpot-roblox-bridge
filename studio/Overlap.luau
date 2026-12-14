-- Use one budget across all parents. Count repeated bucket visits before deduplication.
return function(list,budget,onPair)
 local buckets={}
 for i,a in list do
  local near={}
  local function visit(j)
   budget.visits+=1
   if budget.visits>10000 then return false end
   near[j]=true;return true
  end
  if #list<=24 then
   for j=1,i-1 do if not visit(j)then return false end end
  else
   local l,t,r,b=math.floor(a.x/48),math.floor(a.y/48),math.floor((a.x+a.width)/48),math.floor((a.y+a.height)/48)
   local count=(r-l+1)*(b-t+1)
   if count>50000-budget.cells then return false end
   budget.cells+=count
   for x=l,r do
    local col=buckets[x] or {};buckets[x]=col
    for y=t,b do
     local cell=col[y] or {};col[y]=cell
     for _,j in cell do if not visit(j)then return false end end
     table.insert(cell,i)
    end
   end
  end
  local function hit(u,v,d)
   return math.min(u.x+u.width,v.x+v.width)-math.max(u.x,v.x)>d and math.min(u.y+u.height,v.y+v.height)-math.max(u.y,v.y)>d
  end
  for j in near do
   local p=list[j]
   if hit(a,p,2) and not hit(a.node,p.node,1)then
    if budget.found>=500 then return false end
    budget.found+=1;onPair(j,i)
   end
  end
 end
 return true
end
