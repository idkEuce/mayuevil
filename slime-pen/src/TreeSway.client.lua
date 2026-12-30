-- TreeSway (CLIENT only). Put ONE copy in ONE of these places:
--   A) StarterPlayer > StarterPlayerScripts, as a LocalScript  (Rojo: default.project.json does this)
--   B) ReplicatedStorage, as a Script (NOT LocalScript) with RunContext = Client
-- A LocalScript in ServerScriptService/ReplicatedStorage NEVER runs -- that was the bug:
-- Rojo mapped all of src/ into ServerScriptService, so sway silently never started.
-- Also: old sway moved ball leaves only 0.06 studs + rotated them in place (invisible on balls).
-- Now each leaf group translates visibly on its own SwayPhase; wood/trunk never moves.
-- STRICT TARGETING (fix for "wrong tree swaying"): ONLY parts inside a LeafGroup_*
-- sub-Model that is a direct child of a model named exactly tree_3_Tree (or tree_3).
-- Old code matched ANY model with "Tree" in its name + any part named Leaf/Canopy,
-- so old placeholder trees swayed too. Other trees, Wood, trunk and branches: untouched.
-- tree_3 leaves are forced non-solid here too (walk-through).
local CONFIG = {
	WindSpeed = 1.4,    -- low = calm, high = stormy
	SwayAmount = 0.22,  -- studs of sideways leaf travel; low = subtle, high = big
	TiltAmount = 0.05,  -- radians of leaf tilt
	GustStrength = 0.5, -- low = steady, high = gusty bursts
}
local RunService = game:GetService("RunService")
if not RunService:IsClient() then
	warn("[TreeSway] running on server, doing nothing. Move it: LocalScript in StarterPlayerScripts, or Script in ReplicatedStorage with RunContext=Client.")
	return
end

local leaves = {} -- [part] = {base=CFrame, phase=number}

local function leafPhase(p)
	local phase = p:GetAttribute("SwayPhase")
	if phase then return phase end
	local a = p.Parent
	while a and a ~= workspace do
		phase = a:GetAttribute("SwayPhase")
		if phase then return phase end
		a = a.Parent
	end
	-- No phase set: derive one from the LeafGroup name so the whole group
	-- still moves together (random per part would tear the group apart).
	a = p.Parent
	while a and a ~= workspace do
		if a.Name:find("^LeafGroup_") then
			local h = 0
			for i = 1, #a.Name do h = (h * 31 + a.Name:byte(i)) % 628 end
			return h / 100
		end
		a = a.Parent
	end
	return 0
end

-- A part sways ONLY if its ancestor chain is:
--   tree_3_Tree (or tree_3)  >  LeafGroup_<name>  >  ...  >  part
-- and no ancestor is Wood/Trunk/Branches. Name/attribute lookalikes elsewhere
-- (placeholder trees, other assets) are ignored completely.
local function isTree3Leaf(p)
	if not p:IsA("BasePart") then return false end
	local group = nil
	local a = p.Parent
	while a and a ~= workspace do
		if a.Name == "Wood" or a.Name == "Trunk" or a.Name == "Branches" then
			return false -- wood never sways, even if a part is named Leaf*
		end
		if not group and a:IsA("Model") and a.Name:find("^LeafGroup_") then
			group = a
		elseif group and a:IsA("Model") and (a.Name == "tree_3_Tree" or a.Name == "tree_3") then
			-- LeafGroup must be a DIRECT child of the tree_3 model.
			return group.Parent == a
		end
		a = a.Parent
	end
	return false
end

local function register(p)
	if leaves[p] or not isTree3Leaf(p) then return end
	-- Not solid, whatever the builder/upload set. Anchored stays as-is:
	-- client CFrame moves anchored parts locally, no welds/physics needed.
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	leaves[p] = { base = p.CFrame, phase = leafPhase(p) }
end

for _, d in ipairs(workspace:GetDescendants()) do register(d) end
workspace.DescendantAdded:Connect(register) -- catches trees nested in folders/models too

RunService.RenderStepped:Connect(function()
	local t = os.clock() * CONFIG.WindSpeed
	local gust = 1 + math.sin(t * 0.3) * CONFIG.GustStrength
	for p, l in pairs(leaves) do
		if not p.Parent then
			leaves[p] = nil
		else
			local s = math.sin(t + l.phase)
			local offset = Vector3.new(
				s * CONFIG.SwayAmount * gust,
				math.sin(t * 1.7 + l.phase) * CONFIG.SwayAmount * 0.25,
				math.cos(t * 0.9 + l.phase) * CONFIG.SwayAmount * 0.6 * gust)
			p.CFrame = CFrame.new(l.base.Position + offset)
				* l.base.Rotation
				* CFrame.Angles(s * CONFIG.TiltAmount, 0, s * CONFIG.TiltAmount * 0.7)
		end
	end
end)
