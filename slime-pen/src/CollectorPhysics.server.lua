-- Physics collector: gravity hop impulse, collision, friction, smart Drop targeting
local Lattice=require(game.ServerScriptService:WaitForChild("SlimeLattice"))
local function collect(slime)
 local meshes=Lattice.attach(slime)
 local cap=slime:GetAttribute("Capacity") or 30; local filled=0
 local root=slime:FindFirstChild("OuterSlime",true); if not root then return end
 local baseSize=root.Size
 while slime.Parent do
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
  if not best then task.wait(0.5); continue end
  local dir=best.Position-root.Position; dir=Vector3.new(dir.X,0,dir.Z)
  if dir.Magnitude<2.4 then
   filled=math.min(cap,filled+(best:GetAttribute("Value") or 1)); best:Destroy()
   local bag=slime:FindFirstChild("GoblinLootBag",true)
   if bag then bag.Size=bag.Size*1.03 end
   continue end
  -- grounded? raycast down, collision with terrain/objects
  local hit=workspace:Raycast(root.Position,Vector3.new(0,-(baseSize.Y/2+0.6),0))
  if hit and math.abs(root.AssemblyLinearVelocity.Y)<2 then
   -- crouch squash
   -- lattice: whole body squash, inner/core lag, bag pendulum swing
   local parts={}; for _,d in ipairs(slime:GetDescendants()) do if d:IsA("BasePart") then parts[d]=d.Size end end
   local function deform(sx,sy,sz) for d,sz0 in pairs(parts) do d.Size=Vector3.new(sz0.X*sx,sz0.Y*sy,sz0.Z*sz) end end
   deform(1.18,0.75,1.18); Lattice.deform(meshes,0.75,1.18,0.04,0); task.wait(0.18) -- crouch
   deform(0.88,1.25,0.88); Lattice.deform(meshes,1.25,0.88,0.08,2) -- launch stretch ripple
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
workspace.ChildAdded:Connect(function(m)
 if m:IsA("Model") and m.Name:find("Slime") then task.wait(0.2); task.spawn(collect,m) end end)
