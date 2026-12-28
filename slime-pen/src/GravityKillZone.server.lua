workspace.Gravity=196.2
local kz=workspace.Map:WaitForChild("KillZone")
kz.Touched:Connect(function(hit)
 local m=hit:FindFirstAncestorWhichIsA("Model")
 if m and (m.Name:find("Slime")) then m:Destroy() end
 local hum=hit.Parent and hit.Parent:FindFirstChildWhichIsA("Humanoid")
 if hum then hum.Health=0 end
end)
