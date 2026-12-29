-- ===== EDITABLE PER-SLIME CONFIG (Bee GLB values) =====
local CONFIG={
 Bee={Capacity=14, -- low=full fast/stops, high=collects longer
  CrouchTime=0.55, -- low=snappy hop, high=slow squash charge
  HopHeight=0.75, -- low=short hops, high=big jumps
  SearchRadius=21.5, -- low=ignores far loot, high=sees far
  PickupRadius=0.95, -- low=must touch loot, high=grabs from afar
  MoveSpeed=2.4, -- low=slow travel, high=fast
  FrictionMu=0.96, -- low=slides, high=grips/stops
  LandingBounce=0.06, -- low=dead landing, high=bouncy
  SettleTime=0.75, -- low=hops again fast, high=long wobble pause
  SoftnessBase=0.12, SoftnessTop=1.5, -- low=stiff, high=jelly wobble (top>base)
  Stiffness=270, Damping=7.4, Ripple=9.5}, -- stiff low=floppy, high=tight; damping low=long wobble
 Goblin={Capacity=20,CrouchTime=0.4,HopHeight=0.9,SearchRadius=25,PickupRadius=1,MoveSpeed=2.8,FrictionMu=0.9,LandingBounce=0.08,SettleTime=0.6,SoftnessBase=0.2,SoftnessTop=1.2,Stiffness=300,Damping=8,Ripple=8},
 Default={Capacity=14,CrouchTime=0.55,HopHeight=0.75,SearchRadius=21.5,PickupRadius=0.95,MoveSpeed=2.4,FrictionMu=0.96,LandingBounce=0.06,SettleTime=0.75,SoftnessBase=0.12,SoftnessTop=1.5,Stiffness=270,Damping=7.4,Ripple=9.5},
}
local function cfgFor(slime) for k,v in pairs(CONFIG) do if slime.Name:find(k) then return v end end return CONFIG.Default end
-- GLB Bee: Capacity14 Crouch0.55 Hop0.75 Search21.5 Pickup0.95 Move2.4 Friction0.96 Bounce0.06 TopLag0.71
-- Claude old: Capacity30 Crouch0.22/0.35 Hop32 Pickup2.6
-- Collector v3: server-owned physics hop. Visual jiggle is in ReplicatedStorage.SlimeJelly
local function rig(slime)
 local parts={}
 for _,d in ipairs(slime:GetDescendants()) do if d:IsA("BasePart") then table.insert(parts,d) end end
 if #parts==0 then return end
 local cf,size=slime:GetBoundingBox()
 local box=Instance.new("Part"); box.Name="Hitbox"; box.Transparency=1
 box.Size=Vector3.new(math.max(size.X*0.85,1),math.max(size.Y,1),math.max(size.Z*0.85,1))
 box.CFrame=CFrame.new(cf.Position)
 box.CustomPhysicalProperties=PhysicalProperties.new(0.7,0.96,0.06,1,1) -- Bee FrictionMu/LandingBounce
 box.Anchored=true
 for _,d in ipairs(slime:GetDescendants()) do
  if d:IsA("WeldConstraint") or d:IsA("Weld") then d:Destroy() end
 end
 for _,p in ipairs(parts) do
  p.Anchored=false; p.CanCollide=false; p.Massless=true
  local w=Instance.new("Weld"); w.Name="Jelly"; w.Part0=box; w.Part1=p
  w.C0=box.CFrame:ToObjectSpace(p.CFrame); w:SetAttribute("BaseC0",w.C0)
  p:SetAttribute("BaseSize",p.Size); w.Parent=p
 end
 box.Parent=slime; slime.PrimaryPart=box; box.Anchored=false
 box:SetNetworkOwner(nil) -- stops a nearby player taking over the physics
 local att=Instance.new("Attachment",box)
 local align=Instance.new("AlignOrientation")
 align.Mode=Enum.OrientationAlignmentMode.OneAttachment; align.Attachment0=att
 align.Responsiveness=25; align.MaxTorque=1e6; align.CFrame=box.CFrame.Rotation; align.Parent=box
 slime:SetAttribute("JellyReady",true)
 return box,align
end

local PathfindingService=game:GetService("PathfindingService")
local function findLoot(pos,full,ignore)
 local folder=workspace:FindFirstChild("Loot")
 if full or not folder then return end
 local best,score=nil,-math.huge
 for _,l in ipairs(folder:GetChildren()) do
  if l:GetAttribute("LootType")=="Drop" and (ignore[l] or 0)<os.clock() then
   local dist=(l.Position-pos).Magnitude;if dist>21.5 then continue end;local s=((l:GetAttribute("Value") or 1)^1)/((0.6+dist)^1.5) -- Bee smart score
   if s>score then best,score=l,s end
  end
 end
 return best
end

local function collect(slime)
 task.wait()
 if not slime.Parent or slime:FindFirstChild("Hitbox") then return end
 local box,align=rig(slime); if not box then return end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={slime}
 params.RespectCanCollide=true
 local filled,cap=0,slime:GetAttribute("Capacity") or 14 -- Bee GLB Capacity
 local last,stuck=box.Position,0
 local mod=Instance.new("PathfindingModifier"); mod.PassThrough=true; mod.Parent=box -- slimes don't block paths
 local path=PathfindingService:CreatePath({AgentRadius=math.max(box.Size.X,box.Size.Z)/2,AgentHeight=math.max(box.Size.Y,2),AgentCanJump=true,WaypointSpacing=4})
 local ignore=setmetatable({},{__mode="k"})
 local points,index,goal,planned=nil,1,nil,0
 while slime.Parent and box.Parent do
  task.wait(0.1)
  local grounded=workspace:Blockcast(box.CFrame,Vector3.new(box.Size.X,0.2,box.Size.Z),Vector3.new(0,-(box.Size.Y/2+0.4),0),params) -- also catches ledges
  if not grounded or math.abs(box.AssemblyLinearVelocity.Y)>3 then continue end
  local target=findLoot(box.Position,filled>=cap,ignore)
  local dir,jump
  if target then
   dir=(target.Position-box.Position)*Vector3.new(1,0,1)
   if dir.Magnitude<2.2 then -- Bee PickupRadius 0.95 scaled
    filled+=target:GetAttribute("Value") or 1; target:Destroy(); continue
   end
  end
  stuck=((box.Position-last)*Vector3.new(1,0,1)).Magnitude<0.8 and stuck+1 or 0
  last=box.Position
  if target and (target~=goal or not points or stuck>=3 or os.clock()-planned>3) then
   goal,planned,points,index=target,os.clock(),nil,2
   local ok=pcall(function() path:ComputeAsync(box.Position,target.Position) end)
   if ok and path.Status==Enum.PathStatus.Success then points=path:GetWaypoints()
   else ignore[target]=os.clock()+10; continue end -- unreachable: try other loot
   if not box.Parent then break end
  end
  if target and points then
   while index<#points and ((points[index].Position-box.Position)*Vector3.new(1,0,1)).Magnitude<2.5 do index+=1 end
   local wp=points[index]
   if wp then
    dir=(wp.Position-box.Position)*Vector3.new(1,0,1)
    jump=wp.Action==Enum.PathWaypointAction.Jump
   end
  end
  if not dir or stuck>=3 then
   local a=math.random()*math.pi*2; dir=Vector3.new(math.cos(a),0,math.sin(a))*8
  end
  if dir.Magnitude<0.1 then continue end
  align.CFrame=CFrame.lookAt(Vector3.zero,dir.Unit)
  local high=jump or stuck>=3 or slime:GetAttribute("ForceHighJump")
  local maxUp=math.sqrt(2*workspace.Gravity*box.Size.Y*3) -- limit: rise 3x slime height
  local up=high and maxUp or math.min(math.sqrt(2*workspace.Gravity*box.Size.Y*0.75),maxUp) -- Bee HopHeight 0.75
  slime:SetAttribute("CrouchDepth",high and 0.5 or 0.7)
  slime:SetAttribute("Crouch",true); task.wait(high and 0.55 or 0.55) -- Bee CrouchTime
  if not box.Parent then break end
  slime:SetAttribute("Crouch",false)
  local speed=math.clamp(dir.Magnitude*workspace.Gravity/(2*up),3,14)
  box.AssemblyLinearVelocity=dir.Unit*speed+Vector3.new(0,up,0)
  task.wait(0.75) -- Bee SettleTime
 end
end

local function watch(m) if m:IsA("Model") and m.Name:find("Slime") then task.spawn(collect,m) end end
workspace.ChildAdded:Connect(watch)
for _,m in ipairs(workspace:GetChildren()) do watch(m) end
print("CollectorPhysics v3 ready")
