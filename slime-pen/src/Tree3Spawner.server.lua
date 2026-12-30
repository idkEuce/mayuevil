-- Places tree_3 outside the pen (old placeholder-tree spots). Edit SPOTS/scale freely.
local Tree3=require(script.Parent:WaitForChild("Tree3"))
local SPOTS={{30,-40,1},{55,20,1.2},{20,45,0.9},{60,-15,1.1},{-5,-55,1}}
for _,s in ipairs(SPOTS) do
 local m=Tree3.build(CFrame.new(s[1],0,s[2])*CFrame.Angles(0,math.rad(s[1]*7%360),0),s[3])
 m.Parent=workspace
end
