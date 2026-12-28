local roblox=require("@lune/roblox"); local fs=require("@lune/fs")
local Enum=roblox.Enum; local Vector3=roblox.Vector3; local Color3=roblox.Color3
local game=roblox.Instance.new("DataModel")
local WS=game:GetService("Workspace"); local SSS=game:GetService("ServerScriptService"); local RS=game:GetService("ReplicatedStorage")
local function part(parent,name,size,pos,color,mat,trans,shape)
 local p=roblox.Instance.new("Part"); p.Name=name; p.Size=size; p.CFrame=roblox.CFrame.new(pos); p.Color=color
 p.Material=mat or Enum.Material.SmoothPlastic; p.Transparency=trans or 0; p.Anchored=true
 if shape then p.Shape=shape end; p.Parent=parent; return p end
local V3=roblox.Vector3.new; local C3=roblox.Color3.fromRGB; local Enum=roblox.Enum
-- baked map: ground, pen fence, outside field
local map=roblox.Instance.new("Folder"); map.Name="Map"; map.Parent=WS
part(map,"Ground",V3(160,2,160),V3(0,-1,0),C3(106,190,84),Enum.Material.Grass)
part(map,"PenFloor",V3(44,0.4,44),V3(-35,0.2,0),C3(194,178,128),Enum.Material.Sand)
for x=-56,-14,6 do
 part(map,"FencePost",V3(0.6,3,0.6),V3(x,1.5,-22),C3(140,100,60),Enum.Material.Wood)
 part(map,"FencePost",V3(0.6,3,0.6),V3(x,1.5,22),C3(140,100,60),Enum.Material.Wood)
end
for z=-22,22,6 do
 part(map,"FencePost",V3(0.6,3,0.6),V3(-57,1.5,z),C3(140,100,60),Enum.Material.Wood)
 if math.abs(z)>4 then part(map,"FencePost",V3(0.6,3,0.6),V3(-13,1.5,z),C3(140,100,60),Enum.Material.Wood) end
end
part(map,"FenceRail",V3(45,0.4,0.3),V3(-35,2.4,-22),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(45,0.4,0.3),V3(-35,1.2,-22),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(45,0.4,0.3),V3(-35,2.4,22),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(45,0.4,0.3),V3(-35,1.2,22),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,45),V3(-57,2.4,0),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,45),V3(-57,1.2,0),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,18),V3(-13,2.4,-13),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,18),V3(-13,1.2,-13),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,18),V3(-13,2.4,13),C3(160,115,70),Enum.Material.Wood)
part(map,"FenceRail",V3(0.3,0.4,18),V3(-13,1.2,13),C3(160,115,70),Enum.Material.Wood)
for _,t in ipairs({{30,-40},{55,20},{20,45},{60,-15},{-5,-55}}) do
 part(map,"TreeTrunk",V3(1.5,6,1.5),V3(t[1],3,t[2]),C3(120,85,50),Enum.Material.Wood)
 part(map,"TreeLeaves",V3(7,7,7),V3(t[1],9,t[2]),C3(60,160,70),Enum.Material.Grass,0,Enum.PartType.Ball)
end
local spawn=roblox.Instance.new("SpawnLocation"); spawn.Name="Spawn"; spawn.Size=V3(6,1,6); spawn.CFrame=roblox.CFrame.new(V3(0,0.5,0)); spawn.Anchored=true; spawn.Parent=WS
-- spawner pads (baked, visible)
local function spawner(name,x,z,color,label)
 local pad=part(map,name,V3(6,0.6,6),V3(x,0.3,z),color,Enum.Material.Neon,0)
 part(map,name.."PillarL",V3(0.7,6,0.7),V3(x-3,3,z),C3(90,70,50),Enum.Material.Wood)
 part(map,name.."PillarR",V3(0.7,6,0.7),V3(x+3,3,z),C3(90,70,50),Enum.Material.Wood)
 local beam=part(map,name.."Beam",V3(7.5,1,0.8),V3(x,6.2,z),color,Enum.Material.Wood)
 local gui=roblox.Instance.new("BillboardGui"); gui.Name="Sign"; gui.Size=roblox.UDim2.new(0,120,0,28)
 gui.StudsOffset=V3(0,2,0); gui.AlwaysOnTop=true; gui.Parent=beam
 local txt=roblox.Instance.new("TextLabel"); txt.Size=roblox.UDim2.new(1,0,1,0)
 txt.BackgroundTransparency=0.25; txt.BackgroundColor3=C3(30,30,30); txt.TextColor3=C3(255,255,255)
 txt.TextScaled=true; txt.Font=Enum.Font.GothamBold; txt.Text=label; txt.Parent=gui
 return pad end
spawner("PenSpawner",-48,-14,C3(80,200,120),"Goblin"):SetAttribute("SpawnKind","Goblin")
spawner("PenSpawner2",-48,2,C3(255,205,75),"Bee"):SetAttribute("SpawnKind","Bee")
spawner("OutsideSpawner",28,-14,C3(80,200,120),"Goblin"):SetAttribute("SpawnKind","Goblin")
spawner("OutsideSpawner2",28,2,C3(255,205,75),"Bee"):SetAttribute("SpawnKind","Bee")
-- slime templates in ServerStorage (see-through body, colors)
local SS=game:GetService("ServerStorage")
local function slime(name,outer,inner,core,extra)
 local m=roblox.Instance.new("Model"); m.Name=name
 local o=part(m,"OuterSlime",V3(3.4,2.6,3.4),V3(0,1.3,0),outer,Enum.Material.Glass,0.66,Enum.PartType.Ball); o.CanCollide=false
 local inn=part(m,"InnerSlime",V3(2.3,1.7,2.3),V3(0,1.0,0),inner,Enum.Material.Glass,0.5,Enum.PartType.Ball); inn.CanCollide=false
 part(m,"SlimeCore",V3(0.9,0.9,0.9),V3(0,1.1,0),core,Enum.Material.Neon,0,Enum.PartType.Ball).CanCollide=false
 part(m,"EyeL",V3(0.35,0.35,0.1),V3(-0.55,1.45,1.62),C3(22,36,27)).CanCollide=false
 part(m,"EyeR",V3(0.35,0.35,0.1),V3(0.55,1.45,1.62),C3(22,36,27)).CanCollide=false
 extra(m); m.Parent=SS; return m end
slime("GoblinSlime",C3(47,158,79),C3(10,74,36),C3(134,224,90),function(m)
 local e1=part(m,"EarL",V3(1.6,0.5,0.4),V3(-2.1,2.0,-0.2),C3(47,158,79),Enum.Material.Glass,0.66); e1.CanCollide=false
 local e2=part(m,"EarR",V3(1.6,0.5,0.4),V3(2.1,2.0,-0.2),C3(47,158,79),Enum.Material.Glass,0.66); e2.CanCollide=false
 part(m,"LootBag",V3(1.6,1.5,0.9),V3(0,1.2,-1.9),C3(194,155,97),Enum.Material.Fabric).CanCollide=false
 part(m,"BagTie",V3(0.7,0.4,0.5),V3(0,2.1,-1.9),C3(110,74,41),Enum.Material.Fabric).CanCollide=false
 m:SetAttribute("LootType","Drop"); m:SetAttribute("Capacity",30)
end)
slime("BeeSlime",C3(255,206,75),C3(238,148,28),C3(255,241,135),function(m)
 for i=1,7 do local a=(i-1)/7*math.pi*2
  part(m,"HoneyCell"..i,V3(0.65,0.65,0.25),V3(math.cos(a)*0.75,1.5+math.sin(a)*0.55,-1.65),C3(107,53,10),Enum.Material.SmoothPlastic).CanCollide=false end
 part(m,"AntennaL",V3(0.12,1.0,0.12),V3(-0.5,3.0,0.3),C3(60,40,20)).CanCollide=false
 part(m,"AntennaR",V3(0.12,1.0,0.12),V3(0.5,3.0,0.3),C3(60,40,20)).CanCollide=false
 m:SetAttribute("LootType","Drop"); m:SetAttribute("Capacity",30)
end)
part(map,"KillZone",V3(400,2,400),V3(0,-25,0),C3(255,60,60),Enum.Material.Neon,0.7)
-- scripts
local function script(parent,name,src) local s=roblox.Instance.new("Script"); s.Name=name; s.Source=src; s.Parent=parent end
script(SSS,"LootSpawner",fs.readFile("src/LootSpawner.lua"))
script(SSS,"SlimeSpawner",fs.readFile("src/SlimeSpawner.lua"))
script(SSS,"CollectorPhysics",fs.readFile("src/CollectorPhysics.lua"))
script(SSS,"GravityKillZone",fs.readFile("src/GravityKillZone.lua"))
local lattice=roblox.Instance.new("ModuleScript"); lattice.Name="SlimeLattice"; lattice.Source=fs.readFile("src/SlimeLattice.lua"); lattice.Parent=SSS
fs.writeFile("SlimePen.rbxl", roblox.serializePlace(game))
print("baked SlimePen.rbxl")
