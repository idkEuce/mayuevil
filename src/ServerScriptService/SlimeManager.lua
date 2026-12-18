-- SlimeManager.lua
-- Tiny jelly slimes matching Euce's reference image (smooth dome body,
-- scalloped melted skirt, white round eyes, floating droplet; per-type
-- flair), extra-squishy squash-and-stretch hop wander with jelly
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
-- Model construction: reference dome slime (see CreateSlimeModel)
----------------------------------------------------------------------

-- Builds a slime matching Euce's reference image
-- (workspace/user/media_library/image/slime.jpeg): smooth glossy dome body,
-- scalloped melted skirt at the base, big round white eyes, small black
-- open mouth, single floating droplet above the head. Origin at bottom
-- center (ground y=0). Front faces -Z. No catch prompt; Init adds it.
function SlimeManager.CreateSlimeModel(typeId)
	local slimeType = Config.SlimeTypes[typeId]
	local s = slimeType.Size -- about 2 studs: tiny!

	local model = Instance.new("Model")
	model.Name = slimeType.Name
	model:SetAttribute("SlimeType", typeId)

	-- shape: nil = box, "Ball" = sphere part, "Cylinder" = cylinder part.
	local function addPart(name, size, offset, color, material, transparency, rotation, shape)
		local part = Instance.new("Part")
		part.Name = name
		if shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif shape == "Cylinder" then
			part.Shape = Enum.PartType.Cylinder
		end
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

	local black = Color3.fromRGB(25, 25, 30)
	local white = Color3.fromRGB(255, 255, 255)
	local skirtColor = slimeType.Color:Lerp(slimeType.AccentColor, 0.35)
	local topY = s * 0.8 -- visible dome top (body bottom is clipped by ground)

	-- Smooth dome body: squashed ball, near-solid glossy jelly.
	-- Diameter 1.25*Size, ball height 0.95*Size centered at 0.32*Size, so
	-- the bottom sinks below ground and the visible dome is 0.8*Size tall:
	-- semi-squished flat circle like the reference.
	local body = addPart("Body", Vector3.new(s * 1.25, s * 0.95, s * 1.25),
		Vector3.new(0, s * 0.32, 0), slimeType.Color,
		Enum.Material.SmoothPlastic, 0.12, nil, "Ball")
	body.CanQuery = true -- so the catch prompt can detect players
	model.PrimaryPart = body

	-- Scalloped melted skirt: ring of flattened points flaring outward at
	-- ground level, alternating length for the wavy puddle edge.
	local skirtCount = 11
	for i = 1, skirtCount do
		local a = (i - 1) / skirtCount * math.pi * 2
		local long = (i % 2 == 1)
		local len = long and s * 0.46 or s * 0.36
		local r = s * 0.58
		local pos = Vector3.new(math.cos(a) * r, s * 0.1, math.sin(a) * r)
		-- Local +Z points outward; pitch tips the outer end down to ground.
		local rot = CFrame.Angles(0, math.pi / 2 - a, 0) * CFrame.Angles(0.3, 0, 0)
		addPart("Skirt", Vector3.new(s * 0.42, s * 0.07, len), pos,
			skirtColor, Enum.Material.SmoothPlastic, 0.1, rot)
	end

	-- Gloss highlight on the upper front-left of the dome
	addPart("Gloss", Vector3.new(s * 0.24, s * 0.13, s * 0.08),
		Vector3.new(-s * 0.27, s * 0.62, -s * 0.4), white,
		Enum.Material.SmoothPlastic, 0.55, CFrame.Angles(0, 0, 0.5), "Ball")

	-- Big round white eyes, low on the front, bulging (no pupils, per ref)
	for _, side in ipairs({ -1, 1 }) do
		addPart("Eye", Vector3.new(s * 0.3, s * 0.3, s * 0.2),
			Vector3.new(side * s * 0.26, s * 0.34, -s * 0.53), white,
			Enum.Material.SmoothPlastic, 0, nil, "Ball")
	end

	-- Small black open mouth: two angled boxes forming a wavy open shape
	addPart("MouthL", Vector3.new(s * 0.17, s * 0.1, s * 0.06),
		Vector3.new(-s * 0.07, s * 0.19, -s * 0.6), black,
		Enum.Material.SmoothPlastic, 0, CFrame.Angles(0, 0, 0.4))
	addPart("MouthR", Vector3.new(s * 0.17, s * 0.1, s * 0.06),
		Vector3.new(s * 0.07, s * 0.19, -s * 0.6), black,
		Enum.Material.SmoothPlastic, 0, CFrame.Angles(0, 0, -0.4))

	-- Floating droplet above the head (species trait, all variants):
	-- teardrop stack of shrinking balls, round bottom, pointed top.
	local dropScale = (typeId == "Aqua") and 1.35 or 1
	local dropColor = (typeId == "Aqua") and slimeType.AccentColor
		or slimeType.Color:Lerp(slimeType.AccentColor, 0.25)
	local dropY = topY + s * 0.34
	addPart("Droplet", Vector3.new(s * 0.26, s * 0.28, s * 0.26) * dropScale,
		Vector3.new(0, dropY, 0), dropColor,
		Enum.Material.SmoothPlastic, 0.08, nil, "Ball")
	addPart("DropletMid", Vector3.new(s * 0.16, s * 0.2, s * 0.16) * dropScale,
		Vector3.new(0, dropY + s * 0.17 * dropScale, 0), dropColor,
		Enum.Material.SmoothPlastic, 0.08, nil, "Ball")
	addPart("DropletTip", Vector3.new(s * 0.08, s * 0.16, s * 0.08) * dropScale,
		Vector3.new(0, dropY + s * 0.3 * dropScale, 0), dropColor,
		Enum.Material.SmoothPlastic, 0.08, nil, "Ball")

	-- Per-type flair, offset to the side so it never fights the droplet.
	if typeId == "Forest" then
		local leafGreen = Color3.fromRGB(80, 190, 85)
		addPart("SproutStem", Vector3.new(0.1, 0.32, 0.1),
			Vector3.new(s * 0.34, topY - s * 0.08, 0), slimeType.AccentColor,
			nil, 0, CFrame.Angles(0, 0, -0.35))
		addPart("LeafL", Vector3.new(0.42, 0.11, 0.26),
			Vector3.new(s * 0.34 - 0.16, topY + s * 0.08, 0), leafGreen, nil, 0,
			CFrame.Angles(0, 0, 0.55))
		addPart("LeafR", Vector3.new(0.42, 0.11, 0.26),
			Vector3.new(s * 0.34 + 0.2, topY + s * 0.12, 0), leafGreen, nil, 0,
			CFrame.Angles(0, 0, -0.35))
	elseif typeId == "Swamp" then
		addPart("MushroomStem", Vector3.new(0.26, 0.3, 0.26),
			Vector3.new(-s * 0.36, topY - s * 0.1, 0), Color3.fromRGB(240, 232, 210))
		addPart("MushroomCap", Vector3.new(s * 0.52, s * 0.26, s * 0.52),
			Vector3.new(-s * 0.36, topY + s * 0.06, 0), slimeType.AccentColor,
			nil, 0, nil, "Ball")
		for _, dot in ipairs({ { -0.14, -0.1 }, { 0.12, 0.12 } }) do
			addPart("MushroomDot", Vector3.new(0.13, 0.06, 0.13),
				Vector3.new(-s * 0.36 + dot[1], topY + s * 0.15, dot[2]),
				Color3.fromRGB(250, 248, 240), nil, 0, nil, "Ball")
		end
		for _, side in ipairs({ -1, 1 }) do
			addPart("Drip", Vector3.new(0.13, 0.38, 0.13),
				Vector3.new(side * s * 0.52, s * 0.42, -s * 0.3),
				slimeType.AccentColor, Enum.Material.SmoothPlastic, 0.2, nil, "Ball")
		end
	elseif typeId == "Aqua" then
		-- Surface bubbles (droplet already bigger/bluer as main flair)
		for _, spot in ipairs({ { -0.4, 0.5, -0.42, 0.15 }, { 0.44, 0.36, -0.4, 0.11 }, { 0.18, 0.66, -0.42, 0.09 } }) do
			addPart("Bubble", Vector3.new(s * spot[4], s * spot[4], s * spot[4]),
				Vector3.new(s * spot[1], s * spot[2], s * spot[3]), white,
				Enum.Material.SmoothPlastic, 0.45, nil, "Ball")
		end
	elseif typeId == "Desert" then
		addPart("FlowerStem", Vector3.new(0.09, 0.3, 0.09),
			Vector3.new(s * 0.36, topY - s * 0.08, 0), Color3.fromRGB(70, 160, 90),
			nil, 0, CFrame.Angles(0, 0, -0.3))
		addPart("FlowerPetals", Vector3.new(0.4, 0.13, 0.38),
			Vector3.new(s * 0.42, topY + s * 0.08, 0), Color3.fromRGB(245, 130, 170),
			nil, 0, nil, "Ball")
		addPart("FlowerCenter", Vector3.new(0.17, 0.15, 0.17),
			Vector3.new(s * 0.42, topY + s * 0.15, 0), Color3.fromRGB(255, 215, 80),
			nil, 0, nil, "Ball")
	elseif typeId == "Tundra" then
		local snow = Color3.fromRGB(245, 250, 255)
		addPart("SnowCap", Vector3.new(s * 0.95, s * 0.5, s * 0.95),
			Vector3.new(0, s * 0.66, 0), snow,
			Enum.Material.SmoothPlastic, 0.05, nil, "Ball")
		addPart("Snowball", Vector3.new(s * 0.2, s * 0.2, s * 0.2),
			Vector3.new(s * 0.38, topY + s * 0.02, -s * 0.1), snow,
			nil, 0, nil, "Ball")
	elseif typeId == "Magma" then
		local ember = Color3.fromRGB(255, 140, 40)
		addPart("Ember", Vector3.new(0.08, 0.3, 0.18),
			Vector3.new(s * 0.6, s * 0.3, s * 0.12), ember,
			Enum.Material.Neon, 0, CFrame.Angles(0.4, 0, 0))
		addPart("Ember", Vector3.new(0.08, 0.24, 0.16),
			Vector3.new(-s * 0.6, s * 0.24, -s * 0.08), ember,
			Enum.Material.Neon, 0, CFrame.Angles(-0.3, 0, 0))
		addPart("Ember", Vector3.new(0.18, 0.28, 0.08),
			Vector3.new(s * 0.18, s * 0.4, s * 0.56), ember,
			Enum.Material.Neon, 0, CFrame.Angles(0, 0, 0.35))
	elseif typeId == "Crystal" then
		addPart("Shard", Vector3.new(s * 0.24, s * 0.7, s * 0.24),
			Vector3.new(s * 0.4, topY + s * 0.12, 0), slimeType.AccentColor,
			Enum.Material.Neon, 0.1, CFrame.Angles(-0.15, 0, 0.4))
		addPart("ShardSmall", Vector3.new(s * 0.16, s * 0.42, s * 0.16),
			Vector3.new(-s * 0.42, topY - s * 0.02, s * 0.1), slimeType.Color,
			Enum.Material.Neon, 0.1, CFrame.Angles(0.1, 0, -0.55))
	elseif typeId == "Toxic" then
		local gas = Color3.fromRGB(170, 245, 110)
		for _, spot in ipairs({ { -0.42, 0.5, 0.26 }, { 0.44, 0.78, 0.2 }, { -0.3, 1.05, 0.15 } }) do
			addPart("GasBubble", Vector3.new(s * spot[3], s * spot[3], s * spot[3]),
				Vector3.new(s * spot[1], topY + s * spot[2] * 0.6, 0), gas,
				Enum.Material.Neon, 0.45, nil, "Ball")
		end
	elseif typeId == "Golden" then
		local gold = Color3.fromRGB(255, 200, 40)
		addPart("CrownBand", Vector3.new(s * 0.15, s * 0.46, s * 0.46),
			Vector3.new(s * 0.36, topY - s * 0.04, 0), gold,
			Enum.Material.Neon, 0, CFrame.Angles(0, 0, math.pi / 2 - 0.35), "Cylinder")
		for _, dx in ipairs({ -0.16, 0, 0.16 }) do
			addPart("CrownPoint", Vector3.new(s * 0.13, s * 0.22, s * 0.13),
				Vector3.new(s * 0.36 + dx * s, topY + s * 0.12, 0), gold,
				Enum.Material.Neon, 0, CFrame.Angles(0, 0, -0.35))
		end
	end

	-- Name label above the droplet (small, for a tiny slime)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameLabel"
	billboard.Size = UDim2.new(3, 0, 0.75, 0)
	-- StudsOffset is relative to body center (0.32*Size); label world
	-- height ~1.8*Size clears the droplet tip (~1.55*Size).
	billboard.StudsOffset = Vector3.new(0, s * (typeId == "Aqua" and 1.62 or 1.48), 0)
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
			-- Tag parts that get extra life in applyTransform (droplet bob,
			-- skirt ripple, eye blink) by name.
			local kind = nil
			if desc.Name == "Droplet" or desc.Name == "DropletMid"
				or desc.Name == "DropletTip" then
				kind = "Droplet"
			elseif desc.Name == "Skirt" then
				kind = "Skirt"
			elseif desc.Name == "Eye" then
				kind = "Eye"
			end
			table.insert(entries, {
				Part = desc,
				BaseSize = desc.Size,
				BaseOffset = localCF.Position,
				BaseRotation = localCF - localCF.Position,
				Kind = kind,
				RingAngle = math.atan2(localCF.Position.Z, localCF.Position.X),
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
	-- Life details, computed once per frame (no extra loops):
	-- droplet bobs and lags the squash, skirt ripples, eyes blink.
	local now = os.clock()
	if not state.Phase then -- lazy init for safety
		state.Phase = math.random() * math.pi * 2
		state.BirthTime = now
		state.DropletSy = 1
		state.NextBlink = now + 1 + math.random() * 4
		state.BlinkUntil = 0
	end
	local t = now - state.BirthTime
	local s = state.SlimeSize or 2
	-- Droplet follows squash with lag (jelly inertia) + gentle bob/sway.
	state.DropletSy = state.DropletSy + (sy - state.DropletSy) * 0.18
	local dropletBob = math.sin(t * 2.6 + state.Phase) * 0.05 * s
	local dropletSway = math.sin(t * 1.7 + state.Phase) * 0.02 * s
	-- Blink schedule: brief eye squash every 2.5-5s, random per slime.
	if now >= state.NextBlink then
		state.BlinkUntil = now + 0.13
		state.NextBlink = now + 2.5 + math.random() * 2.5
	end
	local eyeScaleY = 1
	if now < state.BlinkUntil then
		local phase = 1 - (state.BlinkUntil - now) / 0.13
		eyeScaleY = 1 - 0.9 * math.sin(phase * math.pi)
	end
	for _, entry in ipairs(state.Parts) do
		if entry.Part.Parent then
			local sizeY = sy
			local localPos = Vector3.new(
				entry.BaseOffset.X * sxz,
				entry.BaseOffset.Y * sy,
				entry.BaseOffset.Z * sxz)
			if entry.Kind == "Droplet" then
				localPos = Vector3.new(
					entry.BaseOffset.X * sxz + dropletSway,
					entry.BaseOffset.Y * state.DropletSy + dropletBob,
					entry.BaseOffset.Z * sxz)
			elseif entry.Kind == "Skirt" then
				-- Melted ripple travelling around the skirt ring.
				local wave = math.sin(t * 7 - entry.RingAngle * 3 + state.Phase)
				local radial = 1 + wave * 0.03
				localPos = Vector3.new(
					localPos.X * radial,
					localPos.Y + wave * 0.02 * s,
					localPos.Z * radial)
			elseif entry.Kind == "Eye" then
				sizeY = sy * eyeScaleY
			end
			entry.Part.Size = entry.BaseSize * Vector3.new(sxz, sizeY, sxz)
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
	-- Circular clamp: round tower floors must not sample square corners
	-- that lie outside the curved wall.
	local margin = state.SlimeSize
	local maxR = math.max(math.min(state.BoundsSize.X, state.BoundsSize.Z) / 2 - margin, 0.5)
	local angle = math.random() * math.pi * 2
	local radius = math.sqrt(math.random()) * maxR
	return Vector3.new(
		state.BoundsCenter.X + math.cos(angle) * radius,
		state.GroundY,
		state.BoundsCenter.Z + math.sin(angle) * radius)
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
	local maxR = math.max(math.min(state.BoundsSize.X, state.BoundsSize.Z) / 2 - 1.2, 0.5)
	local offset = Vector3.new(pos.X - state.BoundsCenter.X, 0, pos.Z - state.BoundsCenter.Z)
	if offset.Magnitude > maxR then
		offset = offset.Unit * maxR
	end
	pos = Vector3.new(state.BoundsCenter.X + offset.X, state.GroundY + 0.9,
		state.BoundsCenter.Z + offset.Z)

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
		-- Life-detail timing (droplet bob, skirt ripple, blink)
		Phase = math.random() * math.pi * 2,
		BirthTime = os.clock(),
		DropletSy = 1,
		NextBlink = os.clock() + 1 + math.random() * 4,
		BlinkUntil = 0,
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
