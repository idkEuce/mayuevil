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
-- GLB Bee: Stiffness270 Damping7.4 Ripple9.5 SoftBase0.12 SoftTop1.5 Restitution0.26
-- Claude old: Stiffness220 Damping9 Ripple4
-- Spring-based squash, stretch and wobble (client only, so it stays smooth)
local RunService=game:GetService("RunService")
local slimes={}
local function add(m)
 if m:IsA("Model") and m.Name:find("Slime") then slimes[m]={s=1,v=0,vy=0,t=math.random()*6} end
end
workspace.ChildAdded:Connect(add)
for _,m in ipairs(workspace:GetChildren()) do add(m) end

RunService.PreRender:Connect(function(dt)
 dt=math.min(dt,1/30)
 for m,d in pairs(slimes) do
  if not m.Parent then slimes[m]=nil continue end
  local box=m:FindFirstChild("Hitbox")
  if not box then continue end
  d.t+=dt
  local vy=box.AssemblyLinearVelocity.Y
  if d.vy<-8 and vy>-3 then d.v-=math.min(-d.vy*0.16,5) end -- landing splat
  d.vy=vy
  local goal
  if m:GetAttribute("Crouch") then goal=m:GetAttribute("CrouchDepth") or 0.7
  elseif math.abs(vy)>3 then goal=1+math.min(math.abs(vy)*0.009,0.35)
  else goal=1+math.sin(d.t*9.5)*0.04 -- Bee RippleFrequency end -- idle breathing
  d.v+=((goal-d.s)*270-d.v*7.4)*dt -- Bee OuterStiffness/SpringDamping
  d.s=math.clamp(d.s+d.v*dt,0.45,1.6)
  local sy=d.s
  local sx=1/math.sqrt(sy)
  local bottom=-box.Size.Y/2
  for _,p in ipairs(m:GetDescendants()) do
   local w=p:IsA("BasePart") and p:FindFirstChild("Jelly")
   local c0=w and w:GetAttribute("BaseC0")
   local size=c0 and p:GetAttribute("BaseSize")
   if size then
    local pos=c0.Position
    local h=math.clamp((pos.Y-bottom)/box.Size.Y,0,1);local soft=0.12+(1.5-0.12)*h^0.7;local sy2=1+(sy-1)*soft;local sx2=1/math.sqrt(sy2);w.C0=CFrame.new(pos.X*sx2,bottom+(pos.Y-bottom)*sy2,pos.Z*sx2)*c0.Rotation
    local function f(axis) return math.abs(axis.Y)>0.7 and sy2 or sx2 end
    p.Size=Vector3.new(size.X*f(c0.XVector),size.Y*f(c0.YVector),size.Z*f(c0.ZVector))
   end
  end
 end
end)
