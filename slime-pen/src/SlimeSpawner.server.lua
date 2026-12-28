-- Hold E at spawner gate to spawn your uploaded model (Goblin 72692218439346 / Bee 122635416231033)
local InsertService=game:GetService("InsertService")
local ASSETS={Goblin=72692218439346,Bee=122635416231033}
local TEXTURES={Goblin="rbxassetid://76750419066521",Bee="rbxassetid://131345633521521"}
local function spawnSlime(kind,pad)
 local ok,model=pcall(function() return InsertService:LoadAsset(ASSETS[kind]) end)
 if not ok or not model then warn("LoadAsset failed",kind,model); return end
 local inner=model:FindFirstChildWhichIsA("Model",true) or model
 for _,d in ipairs(inner:GetDescendants()) do if d:IsA("BasePart") then print("SLIME PART",d.Name,d.ClassName) end end
 inner.Name=kind.."Slime"
 for _,d in ipairs(inner:GetDescendants()) do if d:IsA("BasePart") then d.Anchored=true; d.CanCollide=false; d.CanTouch=false end end
 -- scale to ~3.4 studs wide, sit on pad
 local cf,size=inner:GetBoundingBox()
 local s=3.4/math.max(size.X,size.Z); inner:ScaleTo(s)
 cf,size=inner:GetBoundingBox()
 inner:PivotTo(CFrame.new(pad.Position+Vector3.new(0,size.Y/2,0)))
 for _,d in ipairs(inner:GetDescendants()) do if d:IsA("BasePart") then
  local KNOWN={OuterSlime=1,InnerSlime=1,SlimeCore=1,CoreShine=1,GoblinEars=1,GoblinLootBag=1,LootBagTie=1,LootBagGold=1,SlimeEyes=1,Beeswax=1,HoneyCellsDark=1,HoneyCellsGold=1,Antennae=1,AntennaTips=1}
  if not KNOWN[d.Name] then d:Destroy(); continue end
  if d.Name:find("Checker") or d.Name:find("Upgrade") or d.Name:find("Cube") or d.Name=="Part" then d:Destroy(); continue end
  d.Anchored=true; d.CanCollide=false
  if d:IsA("MeshPart") then d.TextureID="" end; d.Material=Enum.Material.SmoothPlastic
  local cols={SlimeCore={134,224,90},CoreShine={255,255,255},InnerSlime={10,74,36},OuterSlime={47,158,79},
   GoblinEars={47,158,79},GoblinLootBag={194,155,97},LootBagTie={110,74,41},LootBagGold={245,198,66},SlimeEyes={22,36,27},
   Beeswax={228,169,60},HoneyCellsDark={107,53,10},HoneyCellsGold={255,201,40},Antennae={140,95,50},AntennaTips={255,210,80}}
  if kind=="Bee" then cols.SlimeCore={255,241,135}; cols.InnerSlime={238,148,28}; cols.OuterSlime={255,206,75} end
  local c=cols[d.Name]; if c then d.Color=Color3.fromRGB(c[1],c[2],c[3]) end
  d.Transparency=(d.Name=="OuterSlime" or d.Name=="GoblinEars") and 0.34 or (d.Name=="InnerSlime" and 0.5 or 0)
  if d.Name:find("Outer") then d.Transparency=0.35 end
  if d.Name:find("Inner") then d.Transparency=0.45 end
  if d.Name:find("Eye") then d.Color=Color3.fromRGB(22,36,27); d.Transparency=0 end
 end end
 local root=inner:FindFirstChild("OuterSlime",true)
 for _,d in ipairs(inner:GetDescendants()) do if d:IsA("BasePart") and d~=root then
  local w=Instance.new("WeldConstraint"); w.Part0=root; w.Part1=d; w.Parent=root end end
 for _,d in ipairs(inner:GetDescendants()) do if d:IsA("BasePart") then
  d.Anchored=false; d.CanCollide=(d==root); d.CanTouch=true end end
 if root then root.CustomPhysicalProperties=PhysicalProperties.new(0.7,0.8,0.2) end -- density, friction, elasticity
 inner:SetAttribute("LootType","Drop"); inner:SetAttribute("Capacity",30); inner:SetAttribute("Kind",kind)
 inner.Parent=workspace
 if model~=inner then model:Destroy() end
end
-- self-create spawner pads if map missing
local map=workspace:FindFirstChild("Map") or Instance.new("Folder",workspace); map.Name="Map"
local found=false; for _,p in ipairs(map:GetChildren()) do if p:GetAttribute("SpawnKind") then found=true end end
if not found then
 for i,kind in ipairs({"Goblin","Bee"}) do
  local pad=Instance.new("Part"); pad.Name=kind.."SpawnerPad"; pad.Size=Vector3.new(6,0.5,6)
  pad.Position=Vector3.new(-10+i*14,0.25,20); pad.Anchored=true; pad.Material=Enum.Material.Neon
  pad.Color=kind=="Goblin" and Color3.fromRGB(47,158,79) or Color3.fromRGB(255,206,75)
  pad:SetAttribute("SpawnKind",kind); pad.Parent=map
 end
end
for _,pad in ipairs(map:GetChildren()) do
 local kind=pad:GetAttribute("SpawnKind")
 if kind then
  local prompt=Instance.new("ProximityPrompt")
  prompt.ActionText="Spawn "..kind.." Slime"; prompt.ObjectText=kind.." Spawner"
  prompt.KeyboardKeyCode=Enum.KeyCode.E; prompt.HoldDuration=0.6; prompt.MaxActivationDistance=16; prompt.RequiresLineOfSight=false; prompt.Enabled=true
  prompt.Parent=pad
  prompt.Triggered:Connect(function() spawnSlime(kind,pad) end)
 end
end

-- Chat commands: /goblin  /bee  /loot
game.Players.PlayerAdded:Connect(function(plr)
 plr.Chatted:Connect(function(msg)
  msg=msg:lower()
  local char=plr.Character; if not char then return end
  local root=char:FindFirstChild("HumanoidRootPart"); if not root then return end
  local fakePad={Position=root.Position+root.CFrame.LookVector*6}
  if msg=="/goblin" then spawnSlime("Goblin",fakePad)
  elseif msg=="/bee" then spawnSlime("Bee",fakePad) end
 end)
end)
print("SlimeSpawner ready: /goblin /bee")
