-- Outside fence: random loot every 5s, despawn 30s. Types: Drop/Gel/Mineral/Tree
local TYPES={{Name="Drop",Color=Color3.fromRGB(120,220,255)},{Name="Gel",Color=Color3.fromRGB(90,255,170)},
 {Name="Mineral",Color=Color3.fromRGB(180,140,255)},{Name="Tree",Color=Color3.fromRGB(90,200,90)}}
local folder=Instance.new("Folder"); folder.Name="Loot"; folder.Parent=workspace
while true do
 local t=TYPES[math.random(#TYPES)]
 local p=Instance.new("Part"); p.Name=t.Name.."Loot"; p.Shape=Enum.PartType.Ball
 p.Size=Vector3.new(1,1,1); p.Color=t.Color; p.Material=Enum.Material.Neon; p.Anchored=true; p.CanCollide=false
 local x,z
 repeat x=math.random(-70,70); z=math.random(-70,70) until not (x>-58 and x<-12 and z>-23 and z<23)
 p.Position=Vector3.new(x,1.2,z); p:SetAttribute("LootType",t.Name); p:SetAttribute("Value",math.random(1,5))
 p.Parent=folder
 task.delay(30,function() if p.Parent then p:Destroy() end end)
 task.wait(5)
end
