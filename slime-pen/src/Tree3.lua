-- Tree3: tree_3 asset from 3D Tree Drawer. Wood no-sway; 4 leaf groups sway separately via TreeSway (LeafGroup+SwayPhase attributes).
local WOOD={
{name="Trunk",pos={0.072,-0.116,0.085},scale=1.17,thick=0.55,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.150,1.600,0.050},{0.050,3.100,-0.050},{0.300,4.400,0.100}}},
{name="Branch 1",pos={0.298,4.379,0.101},scale=1.25,thick=0.22,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.393,1.183,0.125},{0.714,1.996,0.227}}},
{name="Branch 2",pos={0.300,4.400,0.100},scale=1,thick=0.231,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.302,0.724,-0.487},{0.604,1.277,-0.974}}},
{name="Branch 3",pos={1.014,6.396,0.327},scale=0.94,thick=0.18,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.125,1.004,0.189},{0.228,1.699,0.344}}},
{name="Branch 4",pos={1.014,6.396,0.327},scale=0.77,thick=0.18018,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.343,0.470,0.466},{0.687,0.800,0.932}}},
{name="Branch 5",pos={1.242,8.095,0.671},scale=1,thick=0.19931184000000005,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.190,0.821,-0.046},{0.345,1.389,-0.084}}},
{name="Branch 6",pos={1.242,8.095,0.671},scale=1,thick=0.14054040000000004,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{-0.276,0.561,-0.058},{-0.551,1.007,-0.116}}},
{name="Branch 7",pos={1.701,7.196,1.258},scale=1,thick=0.1405404,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.414,0.436,0.281},{0.753,0.709,0.511}}},
{name="Branch 8",pos={1.701,7.196,1.258},scale=1,thick=0.099099,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.005,0.483,0.158},{0.011,0.873,0.317}}},
{name="Branch 9",pos={0.904,5.677,-0.874},scale=1,thick=0.18018,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.371,0.667,-0.298},{0.674,1.110,-0.542}}},
{name="Branch 10",pos={0.904,5.677,-0.874},scale=1,thick=0.12705000000000002,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.413,0.159,-0.374},{0.826,0.205,-0.748}}},
{name="Branch 11",pos={1.578,6.787,-1.416},scale=1,thick=0.1405404,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.155,0.560,-0.339},{0.282,0.934,-0.617}}},
{name="Branch 12",pos={1.578,6.787,-1.416},scale=1,thick=0.099099,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.052,0.502,0.074},{0.103,0.911,0.147}}},
{name="Branch 13",pos={1.730,5.882,-1.621},scale=1,thick=0.09909900000000002,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.422,0.006,-0.287},{0.767,-0.056,-0.521}}},
{name="Branch 14",pos={1.730,5.882,-1.621},scale=1,thick=0.06987750000000002,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.085,-0.029,-0.358},{0.171,-0.133,-0.716}}},
{name="Branch 15",pos={0.156,4.527,0.150},scale=0.7,thick=0.29,color={109.000,76.000,65.000},points={{0.000,0.000,0.000},{0.060,0.443,-0.060},{0.158,0.929,-0.095},{0.270,1.283,-0.080},{0.414,1.637,-0.033},{0.372,2.036,-0.183},{0.304,2.478,-0.370},{0.288,2.832,-0.482}}},
}
local LEAF_GROUPS={
{name="Top Part",phase=4.77,parts={
{pos={1.587,9.956,0.587},size=1.222,color={46.000,125.000,50.000}},
{pos={1.464,10.950,0.490},size=1.131,color={46.000,125.000,50.000}},
{pos={0.691,9.574,0.555},size=1.700,color={46.000,125.000,50.000}},
{pos={1.567,9.491,-0.290},size=1.422,color={102.000,187.000,106.000}},
}},
{name="Inner Part",phase=1.27,parts={
{pos={2.006,9.018,1.227},size=1.306,color={46.000,125.000,50.000}},
{pos={1.712,8.541,1.575},size=1.537,color={102.000,187.000,106.000}},
{pos={1.205,8.937,1.175},size=1.307,color={102.000,187.000,106.000}},
{pos={1.812,6.507,1.318},size=1.915,color={67.000,160.000,71.000}},
{pos={0.815,9.252,0.208},size=1.709,color={67.000,160.000,71.000}},
}},
{name="Outer Part",phase=3.16,parts={
{pos={1.846,8.193,-2.044},size=1.447,color={46.000,125.000,50.000}},
{pos={1.616,8.873,-1.488},size=1.360,color={46.000,125.000,50.000}},
{pos={1.681,8.171,-1.269},size=1.243,color={102.000,187.000,106.000}},
{pos={1.548,9.139,-0.782},size=1.526,color={67.000,160.000,71.000}},
{pos={2.483,6.299,-2.153},size=1.730,color={67.000,160.000,71.000}},
{pos={3.186,7.084,-2.247},size=1.455,color={67.000,160.000,71.000}},
{pos={1.887,6.222,-2.348},size=1.574,color={102.000,187.000,106.000}},
{pos={1.918,6.799,-2.741},size=1.215,color={67.000,160.000,71.000}},
{pos={2.039,8.214,0.142},size=1.766,color={67.000,160.000,71.000}},
}},
{name="Canopy Bottom",phase=5.36,parts={
{pos={-0.886,6.169,0.809},size=1.262,color={67.000,160.000,71.000}},
{pos={-0.932,6.628,-0.692},size=1.871,color={67.000,160.000,71.000}},
{pos={-1.279,8.605,0.395},size=1.896,color={46.000,125.000,50.000}},
}},
}

local M={}
-- Explicit colors for asset upload: never leave a part default white.
-- Trunk/branches #6d4c41; leaves #2e7d32/#43a047/#66bb6a (per-part above).
local WOOD_COLOR={109,76,65}
local LEAF_COLOR={67,160,71}
local function paint(p,color)
 color=color or WOOD_COLOR
 -- BrickColor first (nearest palette), then exact Color so upload keeps it.
 p.BrickColor=BrickColor.new(Color3.fromRGB(color[1],color[2],color[3]))
 p.Color=Color3.fromRGB(color[1],color[2],color[3])
 p.Transparency=0;p.Reflectance=0
 p:SetAttribute("ColorHex",string.format("#%02x%02x%02x",color[1],color[2],color[3]))
end
local function part(parent,name,size,cf,color,mat,shape,isLeaf)
 local p=Instance.new("Part");p.Name=name;p.Size=size;p.CFrame=cf
 paint(p,color);p.Material=mat or Enum.Material.SmoothPlastic
 p.Anchored=true -- anchored: TreeSway moves leaves by CFrame on the client, no physics/welds needed
 if isLeaf then
  -- Leaves are NOT solid: walk/jump through them, no touch/query, no mass/shadow blob.
  p.CanCollide=false;p.CanQuery=false;p.CanTouch=false;p.Massless=true;p.CastShadow=false
  p:SetAttribute("IsLeaf",true)
 else
  p.CanCollide=(name=="Trunk");p.CanQuery=(name=="Trunk");p.CanTouch=false;p.Massless=(name~="Trunk")
 end
 if shape then p.Shape=shape end;p.Parent=parent;return p end
-- build(origin CFrame, scale?) -> Model "tree_3_Tree" (name has Tree so TreeSway finds it)
function M.build(origin,scale)
 scale=scale or 1
 local model=Instance.new("Model");model.Name="tree_3_Tree";model:SetAttribute("TreeSway",true)
 local wood=Instance.new("Model");wood.Name="Wood";wood.Parent=model
 for _,w in ipairs(WOOD) do
  for i=1,#w.points-1 do
   local a=Vector3.new(table.unpack(w.points[i]))*w.scale+Vector3.new(table.unpack(w.pos))
   local b=Vector3.new(table.unpack(w.points[i+1]))*w.scale+Vector3.new(table.unpack(w.pos))
   local mid=(a+b)/2;local len=(b-a).Magnitude
   local cf=origin*CFrame.new(mid*scale)*CFrame.lookAt(Vector3.zero,(b-a))*CFrame.Angles(0,math.rad(90),0)
   part(wood,w.name,Vector3.new(len*scale,w.thick*2*scale,w.thick*2*scale),cf,w.color,Enum.Material.Wood,Enum.PartType.Cylinder)
  end
 end
 for _,g in ipairs(LEAF_GROUPS) do
  local gm=Instance.new("Model");gm.Name="LeafGroup_"..g.name;gm.Parent=model
  gm:SetAttribute("LeafGroup",g.name);gm:SetAttribute("SwayPhase",g.phase)
  for i,lp in ipairs(g.parts) do
   local d=lp.size*2.4*scale
   local p=part(gm,"Leaf_"..g.name.."_"..i,Vector3.new(d,d*0.85,d),
     origin*CFrame.new(Vector3.new(table.unpack(lp.pos))*scale),lp.color,Enum.Material.Grass,Enum.PartType.Ball,true)
   p:SetAttribute("LeafGroup",g.name);p:SetAttribute("SwayPhase",g.phase)
  end
 end
 -- Final sweep: no white/default part can slip into an uploaded asset.
 for _,d in ipairs(model:GetDescendants()) do
  if d:IsA("BasePart") and d.Color==Color3.new(1,1,1) then
   paint(d,string.find(d.Name,"Leaf") and LEAF_COLOR or WOOD_COLOR)
  end
 end
 model.PrimaryPart=wood:FindFirstChild("Trunk")
 return model
end
return M
