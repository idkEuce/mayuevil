-- TreeSway: put in ReplicatedStorage, RunContext=Client. Models named *Tree* sway leaves.
-- Leaf parts sharing a LeafGroup attribute sway together on that group's SwayPhase.
local CONFIG={WindSpeed=1.2, -- low=calm, high=stormy sway
 SwayAmount=0.06, -- low=subtle, high=big leaf movement (studs/rad)
 GustStrength=0.5} -- low=steady, high=gusty bursts
local RunService=game:GetService("RunService");local trees={}
local function add(m) if m:IsA("Model") and m.Name:find("Tree") then local leaves={} for _,p in ipairs(m:GetDescendants()) do if p:IsA("BasePart") and (p.Name:find("Leaf") or p.Name:find("Leaves") or p.Name:find("Canopy")) then table.insert(leaves,{p=p,cf=p.CFrame,phase=p:GetAttribute("SwayPhase") or math.random()*6}) end end trees[m]=leaves end end
workspace.ChildAdded:Connect(add);for _,m in ipairs(workspace:GetChildren()) do add(m) end
RunService.PreRender:Connect(function() local t=os.clock()*CONFIG.WindSpeed;local gust=1+math.sin(t*0.3)*CONFIG.GustStrength
 for m,leaves in pairs(trees) do if not m.Parent then trees[m]=nil continue end
  for _,l in ipairs(leaves) do local a=math.sin(t+l.phase)*CONFIG.SwayAmount*gust;l.p.CFrame=l.cf*CFrame.Angles(a,0,a*0.7)*CFrame.new(a,0,0) end end end)
