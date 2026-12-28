-- Physics collector: gravity hop impulse, collision, friction, smart Drop targeting
local Lattice=require(game.ServerScriptService:WaitForChild("SlimeLattice"))
local function collect(slime)
 local meshes=Lattice.attach(slime)
 local cap=slime:GetAttribute("Capacity") or 30; local filled=0
 local root=slime:FindFirstChild("OuterSlime",true) or slime:FindFirstChildWhichIsA("BasePart",true)
 print("COLLECTOR attach",slime.Name,root and root.Name)
 if not root then return end
 local baseSize=root.Size
 task.spawn(function() local t=0 while slime.Parent do t+=0.15
  Lattice.deform(meshes,1+math.sin(t)*0.06,1-math.sin(t)*0.04,0.03,t); task.wait(0.05) end end)
 while slime.Parent do
  -- player stepping on slime: squash by proximity/weight
  for _,plr in ipairs(game.Players:GetPlayers()) do
   local char=plr.Character; local hrp=char and char:FindFirstChild("HumanoidRootPart")
   if hrp and (hrp.Position-root.Position).Magnitude<4 and hrp.Position.Y>root.Position.Y then
    Lattice.deform(meshes,0.6,1.3,0.06,3); task.wait(0.1); Lattice.deform(meshes,1,1,0,0)
   end
  end
  local best,bestScore=nil,-math.huge
  if filled<cap and workspace:FindFirstChild("Loot") then
   for _,l in ipairs(workspace.Loot:GetChildren()) do
    if l:GetAttribute("LootType")=="Drop" then
     local d=(l.Position-root.Position).Magnitude
     local cluster=0; for _,o in ipairs(workspace.Loot:GetChildren()) do
      if o~=l and (o.Position-l.Position).Magnitude<12 then cluster+=1 end end
     local score=(l:GetAttribute("Value") or 1)*10-d+cluster*3
     if score>bestScore then bestScore=score; best=l end
    end end end
  if not best then
   -- idle random hop forward after rotating random direction
   local ang=math.random()*math.pi*2
   local idleDir=Vector3.new(math.cos(ang),0,math.sin(ang))
   local cf=CFrame.lookAt(root.Position,root.Position+idleDir)
   for t=0,1,0.1 do root.CFrame=root.CFrame:Lerp(cf,t); task.wait(0.016) end
   root.AssemblyLinearVelocity=root.CFrame.LookVector*8+Vector3.new(0,22,0)
   task.wait(0.8); continue end
  local dir=best.Position-root.Position; dir=Vector3.new(dir.X,0,dir.Z)
  -- stuck detection: barely moved toward loot
  if root:GetAttribute("LastDist") and math.abs(root:GetAttribute("LastDist")-dir.Magnitude)<0.1 then
   root:SetAttribute("Stuck",(root:GetAttribute("Stuck") or 0)+1)
  else root:SetAttribute("Stuck",0) end
  root:SetAttribute("LastDist",dir.Magnitude)
  if (root:GetAttribute("Stuck") or 0)>3 then
   local PathfindingService=game:GetService("PathfindingService")
   local path=PathfindingService:CreatePath({AgentRadius=2,AgentHeight=3,AgentCanJump=true})
   local ok=pcall(function() path:ComputeAsync(root.Position,best.Position) end)
   if ok and path.Status==Enum.PathStatus.Success then
    local wps=path:GetWaypoints()
    if wps[2] then dir=Vector3.new(wps[2].Position.X-root.Position.X,0,wps[2].Position.Z-root.Position.Z) end
   end
   root:SetAttribute("Stuck",0)
  end
  if dir.Magnitude<2.4 then
   filled=math.min(cap,filled+(best:GetAttribute("Value") or 1)); best:Destroy()
   local bag=slime:FindFirstChild("GoblinLootBag",true)
   if bag then bag.Size=bag.Size*1.03 end
   continue end
  -- grounded? raycast down, collision with terrain/objects
  if math.abs(root.AssemblyLinearVelocity.Y)<3 then
   -- crouch squash
   -- lattice: whole body squash, inner/core lag, bag pendulum swing
   local parts={}; for _,d in ipairs(slime:GetDescendants()) do if d:IsA("BasePart") then parts[d]=d.Size end end
   local function deform(sx,sy,sz) for d,sz0 in pairs(parts) do d.Size=Vector3.new(sz0.X*sx,sz0.Y*sy,sz0.Z*sz) end end
   for t=0,1,0.15 do local sy=1-0.25*t; deform(1+0.18*t,sy,1+0.18*t); Lattice.deform(meshes,sy,1+0.18*t,0.04*t,t*2); task.wait(0.016) end
   for t=0,1,0.2 do local sy=0.75+0.5*t; deform(1.18-0.3*t,sy,1.18-0.3*t); Lattice.deform(meshes,sy,1.18-0.3*t,0.08*t,2+t*2); task.wait(0.016) end
   -- rotate body to face target first, hop only forward
   local targetCF=CFrame.lookAt(root.Position,root.Position+dir)
   for t=0,1,0.2 do root.CFrame=root.CFrame:Lerp(targetCF,t); task.wait(0.03) end
   root.CFrame=targetCF
   local step=math.min(dir.Magnitude,8)
   root.AssemblyLinearVelocity=root.CFrame.LookVector*(step*1.4)+Vector3.new(0,26,0)
   task.wait(0.35); deform(1,1,1)
   for ph=0,6,1.5 do Lattice.deform(meshes,1,1,0.05*(1-ph/8),ph); task.wait(0.05) end -- landing ripple settle
   Lattice.deform(meshes,1,1,0,0)
   -- landing ripple settle when grounded again handled next loop crouch
  end
  task.wait(0.2)
 end
end
local function watch(m) if m:IsA("Model") and m.Name:find("Slime") then task.wait(0.2); task.spawn(collect,m) end end
workspace.ChildAdded:Connect(watch)
for _,m in ipairs(workspace:GetChildren()) do watch(m) end
print("CollectorPhysics ready")
