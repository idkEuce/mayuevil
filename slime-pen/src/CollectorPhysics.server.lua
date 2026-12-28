-- Collector v2: simple robust hop loop, no blocking attach
local function collect(slime)
 local root=slime:FindFirstChild("OuterSlime",true) or slime:FindFirstChildWhichIsA("BasePart",true)
 if not root then warn("no root",slime.Name); return end
 print("COLLECTOR v2",slime.Name,root.Name)
 local filled=0; local cap=slime:GetAttribute("Capacity") or 30
 local base=root.Size
 while slime.Parent and root.Parent do
  local target=nil; local bestScore=-math.huge
  local lootFolder=workspace:FindFirstChild("Loot")
  if filled<cap and lootFolder then
   for _,l in ipairs(lootFolder:GetChildren()) do
    if l:GetAttribute("LootType")=="Drop" then
     local d=(l.Position-root.Position).Magnitude
     local score=(l:GetAttribute("Value") or 1)*10-d
     if score>bestScore then bestScore=score; target=l end
    end
   end
  end
  local dir
  if target then
   dir=target.Position-root.Position; dir=Vector3.new(dir.X,0,dir.Z)
   if dir.Magnitude<2.4 then
    filled+=target:GetAttribute("Value") or 1; target:Destroy()
    local bag=slime:FindFirstChild("GoblinLootBag",true); if bag then bag.Size=bag.Size*1.03 end
    task.wait(0.2); continue
   end
  else
   local ang=math.random()*math.pi*2; dir=Vector3.new(math.cos(ang),0,math.sin(ang))*8
  end
  local cf=CFrame.lookAt(root.Position,root.Position+dir)
  for i=0,1,0.2 do root.CFrame=root.CFrame:Lerp(cf,i); task.wait(0.016) end
  root.CFrame=cf
  for i=0,1,0.25 do root.Size=Vector3.new(base.X*(1+0.18*i),base.Y*(1-0.25*i),base.Z*(1+0.18*i)); task.wait(0.016) end
  root.Size=Vector3.new(base.X*0.88,base.Y*1.25,base.Z*0.88)
  root.AssemblyLinearVelocity=root.CFrame.LookVector*10+Vector3.new(0,24,0)
  task.wait(0.45); root.Size=base
  task.wait(0.35)
 end
end
local function watch(m) if m:IsA("Model") and m.Name:find("Slime") then task.spawn(collect,m) end end
workspace.ChildAdded:Connect(watch)
for _,m in ipairs(workspace:GetChildren()) do watch(m) end
print("CollectorPhysics v2 ready")
