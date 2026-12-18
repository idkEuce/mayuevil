-- SlimeManager.lua
-- Tiny jelly voxel slimes: model construction (egg-shaped jelly dome body,
-- per-type flair), extra-squishy squash-and-stretch hop wander with jelly
-- wobble, wild biome spawning with catch prompts, and goop orb generation
-- for slimes living in a player's dungeon-garden tower.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local SlimeManager = {}

local playerManager = nil
local wanderStates = {} -- [model] = state, guards against double loops

local function getFolder(name)
	local folder = Workspace:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = Workspace
	end
	return folder
end

----------------------------------------------------------------------
-- Model construction: tiny egg-shaped jelly voxel dome
----------------------------------------------------------------------

-- Builds a tiny egg jelly slime, origin at bottom center of the flat base.
-- Front faces -Z. No catch prompt here; Init adds it for wild slimes.
function SlimeManager.CreateSlimeModel(typeId)
	local slimeType = Config.SlimeTypes[typeId]
	local s = slimeType.Size -- about 2 studs: tiny!

	local model = Instance.new("Model")
	model.Name = slimeType.Name
	model:SetAttribute("SlimeType", typeId)

	local function addPart(name, size, offset, color, material, transparency, rotation)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(offset) * (rotation or CFrame.new())
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Transparency = transparency or 0
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		return part
	end

	-- Egg body: semi-squished flat dome, wider than tall, flat bottom,
	-- round footprint. Stacked voxel layers; each layer is depth rows
	-- (back to front) with widths in voxels, consecutive equal-width rows
	-- merged into one box. Diameter 1.15*Size, total height 0.72*Size.
	local diameter = s * 1.15
	local u = diameter / 6 -- voxel unit across
	local rowDepth = diameter / 5
	local topY = s * 0.72 -- dome top surface
	local layers = {
		{ Name = "Belly", Height = 0.30, Widths = { 4, 6, 6, 6, 4 },
			Color = slimeType.Color, Transparency = 0.32 },
		{ Name = "Taper", Height = 0.16, Widths = { 2, 4, 5, 4, 2 },
			Color = slimeType.Color, Transparency = 0.32 },
		{ Name = "Upper", Height = 0.14, Widths = { 2, 4, 4, 4, 2 },
			Color = slimeType.Color, Transparency = 0.32 },
		{ Name = "DomeCap", Height = 0.12, Widths = { 1, 2, 1 },
			Color = slimeType.AccentColor, Transparency = 0.2 },
	}
	local body = nil
	local layerY = 0
	for layerIndex, layer in ipairs(layers) do
		local h = layer.Height * s
		local rows = layer.Widths
		local rowCount = #rows
		local i = 1
		while i <= rowCount do
			local j = i
			while j < rowCount and rows[j + 1] == rows[i] do
				j = j + 1
			end
			local zCenter = ((i - (rowCount + 1) / 2) + (j - (rowCount + 1) / 2)) / 2 * rowDepth
			local part = addPart(layer.Name,
				Vector3.new(rows[i] * u, h, (j - i + 1) * rowDepth),
				Vector3.new(0, layerY + h / 2, zCenter),
				layer.Color, Enum.Material.SmoothPlastic, layer.Transparency)
			if layerIndex == 1 and rows[i] == 6 then
				body = part -- widest belly slab is the primary part
			end
			i = j + 1
		end
		layerY = layerY + h
	end
	body.CanQuery = true -- so the catch prompt can detect players
	model.PrimaryPart = body

	-- Glowing inner core, visible through the jelly
	addPart("Core", Vector3.new(s * 0.34, s * 0.34, s * 0.34),
		Vector3.new(0, s * 0.27, 0), slimeType.AccentColor,
		Enum.Material.Neon, 0)

	-- Gloss highlight on the front slope of the dome
	addPart("Gloss", Vector3.new(s * 0.16, s * 0.06, s * 0.18),
		Vector3.new(-s * 0.08, topY - s * 0.05, -s * 0.3),
		Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic, 0.25,
		CFrame.Angles(-0.45, 0, 0.25))

	-- Cute face on the curved front belly (-Z): big eyes, sparkles, cheeks
	local faceZ = -diameter / 2
	local black = Color3.fromRGB(30, 30, 35)
	local white = Color3.fromRGB(255, 255, 255)
	for _, side in ipairs({ -1, 1 }) do
		addPart("Eye", Vector3.new(s * 0.2, s * 0.2, 0.08),
			Vector3.new(side * s * 0.2, s * 0.18, faceZ - 0.03), black)
		addPart("Sparkle", Vector3.new(s * 0.08, s * 0.08, 0.05),
			Vector3.new(side * s * 0.2 - s * 0.035, s * 0.235, faceZ - 0.08),
			white)
		addPart("Cheek", Vector3.new(s * 0.2, s * 0.12, 0.05),
			Vector3.new(side * s * 0.28, s * 0.11, faceZ - 0.015),
			Color3.fromRGB(250, 150, 170), Enum.Material.SmoothPlastic, 0.3)
	end
	addPart("Mouth", Vector3.new(s * 0.22, s * 0.08, 0.06),
		Vector3.new(0, s * 0.09, faceZ - 0.02), black)

	-- Per-type flair
	if typeId == "Forest" then
		-- Leaf sprout on top
		local leafGreen = Color3.fromRGB(80, 190, 85)
		addPart("SproutStem", Vector3.new(0.12, 0.35, 0.12),
			Vector3.new(0, topY + 0.15, 0), slimeType.AccentColor)
		addPart("LeafL", Vector3.new(0.45, 0.12, 0.28),
			Vector3.new(-0.22, topY + 0.38, 0), leafGreen, nil, 0,
			CFrame.Angles(0, 0, 0.5))
		addPart("LeafR", Vector3.new(0.45, 0.12, 0.28),
			Vector3.new(0.22, topY + 0.38, 0), leafGreen, nil, 0,
			CFrame.Angles(0, 0, -0.5))
	elseif typeId == "Swamp" then
		-- Mushroom cap on head + slime drips
		addPart("MushroomStem", Vector3.new(0.3, 0.35, 0.3),
			Vector3.new(s * 0.12, topY + 0.14, 0), Color3.fromRGB(240, 232, 210))
		addPart("MushroomCap", Vector3.new(s * 0.62, s * 0.2, s * 0.62),
			Vector3.new(s * 0.12, topY + 0.4, 0), slimeType.AccentColor)
		for _, dot in ipairs({ { -0.18, -0.12 }, { 0.14, 0.16 }, { 0.02, -0.24 } }) do
			addPart("MushroomDot", Vector3.new(0.14, 0.06, 0.14),
				Vector3.new(s * 0.12 + dot[1], topY + 0.4 + s * 0.11, dot[2]),
				Color3.fromRGB(250, 248, 240))
		end
		for _, side in ipairs({ -1, 1 }) do
			addPart("Drip", Vector3.new(0.14, 0.4, 0.14),
				Vector3.new(side * s * 0.42, s * 0.5, -s * 0.38),
				slimeType.AccentColor, Enum.Material.SmoothPlastic, 0.25)
		end
	elseif typeId == "Aqua" then
		-- Bubbles floating inside the jelly
		local bubbleSpots = {
			{ s * 0.24, s * 0.42, s * 0.12, 0.2 },
			{ -s * 0.27, s * 0.26, -s * 0.05, 0.26 },
			{ s * 0.05, s * 0.16, s * 0.27, 0.15 },
		}
		for _, spot in ipairs(bubbleSpots) do
			addPart("Bubble", Vector3.new(spot[4], spot[4], spot[4]),
				Vector3.new(spot[1], spot[2], spot[3]), white,
				Enum.Material.SmoothPlastic, 0.35)
		end
		-- Water droplet on head (silhouette flair, per slime designer review)
		addPart("DropletBase", Vector3.new(s * 0.3, s * 0.3, s * 0.3),
			Vector3.new(0, topY + s * 0.12, 0), slimeType.Color,
			Enum.Material.SmoothPlastic, 0.25)
		addPart("DropletTip", Vector3.new(s * 0.16, s * 0.3, s * 0.16),
			Vector3.new(0, topY + s * 0.38, 0), slimeType.AccentColor,
			Enum.Material.SmoothPlastic, 0.2)
	elseif typeId == "Desert" then
		-- Tiny cactus flower
		addPart("FlowerStem", Vector3.new(0.1, 0.3, 0.1),
			Vector3.new(s * 0.15, topY + 0.12, 0), Color3.fromRGB(70, 160, 90))
		addPart("FlowerPetals", Vector3.new(0.42, 0.14, 0.42),
			Vector3.new(s * 0.15, topY + 0.32, 0), Color3.fromRGB(245, 130, 170))
		addPart("FlowerCenter", Vector3.new(0.18, 0.16, 0.18),
			Vector3.new(s * 0.15, topY + 0.4, 0), Color3.fromRGB(255, 215, 80))
	elseif typeId == "Tundra" then
		-- Snow cap layer + snowball
		local snow = Color3.fromRGB(245, 250, 255)
		addPart("SnowCap", Vector3.new(s * 0.62, s * 0.18, s * 0.62),
			Vector3.new(0, topY + s * 0.05, 0), snow)
		addPart("Snowball", Vector3.new(s * 0.2, s * 0.2, s * 0.2),
			Vector3.new(s * 0.16, topY + s * 0.2, -s * 0.08), snow)
	elseif typeId == "Magma" then
		-- Glowing ember cracks on the sides/back
		local ember = Color3.fromRGB(255, 140, 40)
		addPart("Ember", Vector3.new(0.08, 0.3, 0.18),
			Vector3.new(s * 0.575 + 0.01, s * 0.18, s * 0.1), ember,
			Enum.Material.Neon, 0, CFrame.Angles(0.4, 0, 0))
		addPart("Ember", Vector3.new(0.08, 0.24, 0.16),
			Vector3.new(-s * 0.575 - 0.01, s * 0.12, -s * 0.05), ember,
			Enum.Material.Neon, 0, CFrame.Angles(-0.3, 0, 0))
		addPart("Ember", Vector3.new(0.18, 0.28, 0.08),
			Vector3.new(s * 0.15, s * 0.22, s * 0.575 + 0.01), ember,
			Enum.Material.Neon, 0, CFrame.Angles(0, 0, 0.35))
	elseif typeId == "Crystal" then
		-- Crystal shards growing from the cap
		addPart("Shard", Vector3.new(s * 0.28, s * 0.85, s * 0.28),
			Vector3.new(s * 0.08, topY + s * 0.3, 0), slimeType.AccentColor,
			Enum.Material.Neon, 0.1, CFrame.Angles(-0.15, 0, 0.35))
		addPart("ShardSmall", Vector3.new(s * 0.18, s * 0.5, s * 0.18),
			Vector3.new(-s * 0.26, topY + s * 0.16, s * 0.08), slimeType.Color,
			Enum.Material.Neon, 0.1, CFrame.Angles(0.1, 0, -0.5))
	elseif typeId == "Toxic" then
		-- Gas bubbles floating above the head + darker mouth patch
		local gas = Color3.fromRGB(170, 245, 110)
		local gasSpots = {
			{ -s * 0.2, topY + 0.45, 0, 0.3 },
			{ s * 0.18, topY + 0.72, -s * 0.08, 0.22 },
			{ s * 0.02, topY + 1.0, s * 0.1, 0.16 },
		}
		for _, spot in ipairs(gasSpots) do
			addPart("GasBubble", Vector3.new(spot[4], spot[4], spot[4]),
				Vector3.new(spot[1], spot[2], spot[3]), gas,
				Enum.Material.Neon, 0.45)
		end
		addPart("ToxicMouth", Vector3.new(s * 0.34, s * 0.14, 0.05),
			Vector3.new(0, s * 0.085, faceZ - 0.045),
			Color3.fromRGB(60, 25, 90))
	elseif typeId == "Golden" then
		-- Little crown: band + four points
		local gold = Color3.fromRGB(255, 200, 40)
		addPart("CrownBand", Vector3.new(s * 0.44, s * 0.16, s * 0.44),
			Vector3.new(0, topY + s * 0.06, 0), gold, Enum.Material.Neon, 0)
		for _, corner in ipairs({ { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
			addPart("CrownPoint", Vector3.new(s * 0.14, s * 0.26, s * 0.14),
				Vector3.new(corner[1] * s * 0.16, topY + s * 0.24, corner[2] * s * 0.16),
				gold, Enum.Material.Neon, 0)
		end
	end

	-- Name label floating above (small, for a tiny slime)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameLabel"
	billboard.Size = UDim2.new(3, 0, 0.75, 0)
	billboard.StudsOffset = Vector3.new(0, topY - 0.15 * s + 0.85, 0) -- relative to belly slab center
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 70
	billboard.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = slimeType.Name
	label.TextColor3 = white
	label.TextStrokeTransparency = 0.35
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	-- Boing sound played on hop landings
	local boing = Instance.new("Sound")
	boing.Name = "Boing"
	boing.SoundId = Config.Audio.Sfx.Boing
	boing.Volume = 0.22
	boing.RollOffMaxDistance = 35
	boing.Parent = body

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

----------------------------------------------------------------------
-- Extra-squishy jelly hop wander
----------------------------------------------------------------------

local function captureParts(model)
	local pivot = model:GetPivot()
	local entries = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			local localCF = pivot:Inverse() * desc.CFrame
			table.insert(entries, {
				Part = desc,
				BaseSize = desc.Size,
				BaseOffset = localCF.Position,
				BaseRotation = localCF - localCF.Position,
			})
		end
	end
	return entries
end

-- Places every part for a given origin position, facing angle and squash.
-- sy < 1 squashes down (XZ bulges out), sy > 1 stretches up (XZ pulls in).
-- Volume-preserving bulge: sxz = 1 / sqrt(sy).
local function applyTransform(state, originPos, facingAngle, sy)
	local sxz = 1 / math.sqrt(sy)
	local originCF = CFrame.new(originPos) * CFrame.Angles(0, facingAngle, 0)
	for _, entry in ipairs(state.Parts) do
		if entry.Part.Parent then
			entry.Part.Size = entry.BaseSize * Vector3.new(sxz, sy, sxz)
			local localPos = Vector3.new(
				entry.BaseOffset.X * sxz,
				entry.BaseOffset.Y * sy,
				entry.BaseOffset.Z * sxz)
			entry.Part.CFrame = originCF * CFrame.new(localPos) * entry.BaseRotation
		end
	end
	state.Position = originPos
	state.Facing = facingAngle
end

local function lerp(a, b, t)
	return a + (b - a) * t
end

local function lerpAngle(a, b, t)
	local diff = (b - a) % (math.pi * 2)
	if diff > math.pi then
		diff = diff - math.pi * 2
	end
	return a + diff * t
end

-- Runs fn(t) for t = 0..1 over duration seconds, stepping at ~30 Hz.
-- Returns false early if the model was removed.
local function animate(model, duration, fn)
	local elapsed = 0
	while elapsed < duration do
		if not model.Parent then
			return false
		end
		local dt = task.wait(1 / 30)
		elapsed = elapsed + dt
		fn(math.min(elapsed / duration, 1))
	end
	return model.Parent ~= nil
end

local function hopOnce(model, state, targetPos)
	local startPos = state.Position
	local delta = targetPos - startPos
	delta = Vector3.new(delta.X, 0, delta.Z)
	local dist = delta.Magnitude
	if dist < 0.4 then
		return true
	end
	local step = math.min(4.5, dist)
	local dir = delta.Unit
	local endPos = startPos + dir * step
	-- Border guard: a wild slime never hops out of its biome shape.
	if state.BiomeId and Config.BiomeAt(endPos.X, endPos.Z) ~= state.BiomeId then
		local toCenter = Vector3.new(
			state.BiomeCenter.X - startPos.X, 0, state.BiomeCenter.Z - startPos.Z)
		if toCenter.Magnitude > 0.4 then
			dir = toCenter.Unit
			endPos = startPos + dir * step
		end
	end
	endPos = Vector3.new(endPos.X, state.GroundY, endPos.Z)
	-- Front is -Z, so facing angle for direction d:
	local targetFacing = math.atan2(-dir.X, -dir.Z)
	local startFacing = state.Facing

	-- Anticipation: deep squash + turn toward target
	local ok = animate(model, 0.14, function(t)
		applyTransform(state, startPos,
			lerpAngle(startFacing, targetFacing, t), lerp(1, 0.55, t))
	end)
	if not ok then return false end

	-- Launch: big stretch, parabolic arc, settle toward normal
	ok = animate(model, 0.34, function(t)
		local pos = startPos:Lerp(endPos, t)
		pos = pos + Vector3.new(0, math.sin(t * math.pi) * 1.6, 0)
		local sy
		if t < 0.35 then
			sy = lerp(0.55, 1.32, t / 0.35)
		else
			sy = lerp(1.32, 0.95, (t - 0.35) / 0.65)
		end
		applyTransform(state, pos, targetFacing, sy)
	end)
	if not ok then return false end

	-- Land: hard squash + occasional high-pitched boing (tiny slime!)
	if state.Boing and math.random() < 0.4 then
		state.Boing.PlaybackSpeed = 1.0 + math.random() * 0.6
		state.Boing:Play()
	end
	ok = animate(model, 0.07, function(t)
		applyTransform(state, endPos, targetFacing, lerp(0.95, 0.5, t))
	end)
	if not ok then return false end

	-- Jelly wobble: damped oscillation around normal shape
	ok = animate(model, 0.45, function(t)
		local sec = t * 0.45
		local sy = 1 - 0.5 * math.cos(sec * 28) * math.exp(-sec * 7)
		applyTransform(state, endPos, targetFacing, sy)
	end)
	if not ok then return false end

	applyTransform(state, endPos, targetFacing, 1)
	return true
end

local function randomPointInBounds(state)
	local margin = state.SlimeSize
	local halfX = math.max(state.BoundsSize.X / 2 - margin, 0.5)
	local halfZ = math.max(state.BoundsSize.Z / 2 - margin, 0.5)
	return Vector3.new(
		state.BoundsCenter.X + (math.random() * 2 - 1) * halfX,
		state.GroundY,
		state.BoundsCenter.Z + (math.random() * 2 - 1) * halfZ)
end

-- Picks a wander target. Wild slimes (state.BiomeId set) rejection-sample
-- until the point lies inside their organic biome shape; if sampling keeps
-- failing (near a wobbly border), head back toward the biome center.
-- Tower/display slimes keep plain rectangle-bounds behavior.
local function pickWanderTarget(state)
	if not state.BiomeId then
		return randomPointInBounds(state)
	end
	for _ = 1, 14 do
		local point = randomPointInBounds(state)
		if Config.BiomeAt(point.X, point.Z) == state.BiomeId then
			return point
		end
	end
	local center = state.BiomeCenter
	return Vector3.new(center.X, state.GroundY, center.Z)
end

----------------------------------------------------------------------
-- Goop orbs (tower slimes with an owner)
----------------------------------------------------------------------

local function countOrbsFor(owner)
	local count = 0
	for _, orb in ipairs(getFolder("GoopOrbs"):GetChildren()) do
		if orb:GetAttribute("OwnerUserId") == owner.UserId then
			count = count + 1
		end
	end
	return count
end

local function spawnGoopOrb(model, state)
	local owner = state.Owner
	if not owner or not owner.Parent then
		return
	end
	if countOrbsFor(owner) >= Config.MaxGoopOrbsPerPlayer then
		return
	end
	local typeId = model:GetAttribute("SlimeType")
	local slimeType = Config.SlimeTypes[typeId]
	local multiplier = state.GoopMultiplier or 1
	local value = math.max(1, math.floor(slimeType.GoopValue * multiplier))

	local angle = math.rad(math.random(0, 360))
	local radius = math.random(20, 50) / 10
	local pos = state.Position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	-- Keep the orb inside the floor bounds
	local halfX = math.max(state.BoundsSize.X / 2 - 1.2, 0.5)
	local halfZ = math.max(state.BoundsSize.Z / 2 - 1.2, 0.5)
	pos = Vector3.new(
		math.clamp(pos.X, state.BoundsCenter.X - halfX, state.BoundsCenter.X + halfX),
		state.GroundY + 0.9,
		math.clamp(pos.Z, state.BoundsCenter.Z - halfZ, state.BoundsCenter.Z + halfZ))

	local orbSize = multiplier > 1 and 0.9 or 0.7
	local orb = Instance.new("Part")
	orb.Name = "GoopOrb"
	orb.Size = Vector3.new(orbSize, orbSize, orbSize)
	orb.CFrame = CFrame.new(pos)
	orb.Color = slimeType.Color
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = true
	orb:SetAttribute("OwnerUserId", owner.UserId)
	orb:SetAttribute("Value", value)
	if multiplier > 1 then
		-- Biome-floor bonus orb: bigger and glowing brighter
		local light = Instance.new("PointLight")
		light.Color = slimeType.Color
		light.Brightness = 0.7
		light.Range = 7
		light.Parent = orb
	end
	orb.Parent = getFolder("GoopOrbs")

	local collected = false
	orb.Touched:Connect(function(hit)
		if collected or not orb.Parent then
			return
		end
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if player ~= owner then
			return
		end
		collected = true
		playerManager.AddGoop(owner, value)
		-- Play collect sound from a temp part so destroying the orb
		-- does not cut it off.
		local soundPart = Instance.new("Part")
		soundPart.Size = Vector3.new(0.2, 0.2, 0.2)
		soundPart.CFrame = orb.CFrame
		soundPart.Anchored = true
		soundPart.CanCollide = false
		soundPart.CanQuery = false
		soundPart.CanTouch = false
		soundPart.Transparency = 1
		soundPart.Parent = Workspace
		local sound = Instance.new("Sound")
		sound.SoundId = Config.Audio.Sfx.Collect
		sound.Volume = 0.5
		sound.RollOffMaxDistance = 40
		sound.Parent = soundPart
		sound:Play()
		Debris:AddItem(soundPart, 2)
		orb:Destroy()
	end)

	-- Bob + spin animation, 120s lifetime
	task.spawn(function()
		local startTime = os.clock()
		local phase = math.random() * math.pi * 2
		while orb.Parent and os.clock() - startTime < 120 do
			local t = os.clock() - startTime
			orb.CFrame = CFrame.new(pos + Vector3.new(0, math.sin(t * 3 + phase) * 0.25, 0))
				* CFrame.Angles(0, t * 2.2, 0)
			task.wait(1 / 30)
		end
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

local function startGoopLoop(model, state)
	task.spawn(function()
		-- Random offset so tower slimes do not all drop goop at once
		task.wait(math.random() * Config.GoopInterval)
		while model.Parent do
			spawnGoopOrb(model, state)
			task.wait(Config.GoopInterval)
		end
	end)
end

----------------------------------------------------------------------
-- Wander entry point
----------------------------------------------------------------------

-- boundsCenter.Y is the ground height the slime hops on.
-- opts nil = display slime. opts = { Owner = player, GoopMultiplier = n }
-- = tower slime that drops goop orbs. opts = { BiomeId = "Forest" } = wild
-- slime that stays inside its organic biome shape.
function SlimeManager.StartWander(model, boundsCenter, boundsSize, opts)
	if wanderStates[model] then
		return
	end
	if typeof(opts) == "Instance" then
		opts = { Owner = opts } -- tolerate the old signature
	end
	opts = opts or {}
	local typeId = model:GetAttribute("SlimeType")
	local slimeType = Config.SlimeTypes[typeId]
	local pivot = model:GetPivot()
	local state = {
		Parts = captureParts(model),
		Position = Vector3.new(pivot.Position.X, boundsCenter.Y, pivot.Position.Z),
		Facing = math.atan2(-pivot.LookVector.X, -pivot.LookVector.Z),
		GroundY = boundsCenter.Y,
		BoundsCenter = boundsCenter,
		BoundsSize = boundsSize,
		SlimeSize = slimeType and slimeType.Size or 2,
		Owner = opts.Owner,
		GoopMultiplier = opts.GoopMultiplier or 1,
		BiomeId = opts.BiomeId,
		BiomeCenter = opts.BiomeId and Config.BiomeById[opts.BiomeId]
			and Config.BiomeById[opts.BiomeId].Center or boundsCenter,
		Boing = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Boing"),
	}
	wanderStates[model] = state
	applyTransform(state, state.Position, state.Facing, 1)

	if state.Owner then
		startGoopLoop(model, state)
	end

	task.spawn(function()
		while model.Parent do
			local target = pickWanderTarget(state)
			-- Hop chain toward the target
			while model.Parent do
				local delta = target - state.Position
				if Vector3.new(delta.X, 0, delta.Z).Magnitude < 1.5 then
					break
				end
				if not hopOnce(model, state, target) then
					break
				end
			end
			-- Idle pause with jelly breathing wobble
			local idleTime = 0.5 + math.random() * 1.4
			local idlePos = state.Position
			local idleFacing = state.Facing
			local idleStart = os.clock()
			animate(model, idleTime, function()
				local sy = 1 + 0.05 * math.sin((os.clock() - idleStart) * 6)
				applyTransform(state, idlePos, idleFacing, sy)
			end)
			if model.Parent then
				applyTransform(state, idlePos, idleFacing, 1)
			end
		end
		wanderStates[model] = nil
	end)
end

function SlimeManager.RemoveSlime(model)
	if model then
		wanderStates[model] = nil
		model:Destroy()
	end
end

----------------------------------------------------------------------
-- Wild slime spawning
----------------------------------------------------------------------

-- Rejection-samples a spawn point inside the biome's organic shape:
-- random point in a disc around the biome center, kept only if BiomeAt
-- agrees and it is clear of the central garden.
local function sampleBiomePoint(biome)
	for _ = 1, 60 do
		local angle = math.random() * math.pi * 2
		local radius = math.sqrt(math.random()) * 230
		local x = biome.Center.X + math.cos(angle) * radius
		local z = biome.Center.Z + math.sin(angle) * radius
		if math.sqrt(x * x + z * z) > Config.GardenRadius + 12
			and Config.BiomeAt(x, z) == biome.Id then
			return Vector3.new(x, biome.Center.Y, z)
		end
	end
	return biome.Center -- center is always inside its own biome
end

local function spawnWildSlime(biome)
	local typeId = biome.SlimeType
	if math.random() < Config.GoldenSpawnChance then
		typeId = "Golden"
	end
	local slimeType = Config.SlimeTypes[typeId]
	local model = SlimeManager.CreateSlimeModel(typeId)

	local pos = sampleBiomePoint(biome)
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(math.random(0, 360)), 0))
	model.Parent = getFolder("Slimes")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Catch"
	prompt.ObjectText = slimeType.Name
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = model.PrimaryPart
	prompt.Triggered:Connect(function(player)
		if not model.Parent then
			return
		end
		if playerManager.TryCatch(player, typeId) then
			SlimeManager.RemoveSlime(model)
			task.delay(Config.WildRespawnDelay, function()
				spawnWildSlime(biome)
			end)
		end
	end)

	SlimeManager.StartWander(model, biome.Center,
		Vector3.new(460, 0, 460), { BiomeId = biome.Id })
end

function SlimeManager.Init(mapRefs, manager)
	playerManager = manager
	getFolder("Slimes")
	getFolder("GoopOrbs")
	for _, biome in ipairs(Config.Biomes) do
		for _ = 1, Config.WildSlimesPerBiome do
			spawnWildSlime(biome)
		end
	end
end

return SlimeManager
