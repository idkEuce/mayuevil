-- True lattice deform via EditableMesh: cage squash/stretch/ripple per vertex
local AssetService=game:GetService("AssetService")
local M={}
function M.attach(slime)
 local meshes={}
 for _,d in ipairs(slime:GetDescendants()) do
  if d:IsA("MeshPart") then
   local ok,em=pcall(function() return AssetService:CreateEditableMeshAsync(d.MeshContent) end)
   if ok and em then pcall(function() d:ApplyMesh(Content.fromObject(em)) end) end
   if ok and em then
    local verts={}
    for _,vid in ipairs(em:GetVertices()) do verts[vid]=em:GetPosition(vid) end
    meshes[d]={em=em,verts=verts}
   end
  end
 end
 return meshes
end
-- deform: sy vertical scale, bulge horizontal, ripple amplitude/phase, lag top trails
function M.deform(meshes,sy,bulge,ripple,phase)
 for part,data in pairs(meshes) do
  local em=data.em
  for vid,p in pairs(data.verts) do
   local h=math.clamp((p.Y+1)/2,0,1) -- softness by height: bottom hard, top soft
   local soft=0.35+0.65*h
   local wave=math.sin(phase-h*4)*ripple*soft -- ripple reflection superposition approx
   local sx=bulge+wave; local sz=bulge+wave
   em:SetPosition(vid,Vector3.new(p.X*sx,p.Y*sy,p.Z*sz))
  end
 end
end
return M
