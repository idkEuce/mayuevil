-- SlimeManager.lua
-- Creates blocky voxel slime models, runs their squash-and-stretch hop
-- wander animation, spawns wild slimes in biomes with catch prompts, and
-- generates collectible goop orbs for slimes living in player pens.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))
local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local SlimeManager = {}

local mapRefs = nil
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
-- Model construction
----------------------------------------------------------------------

-- Builds a voxel slime with its origin at the bottom center of the body.
-- Front of the slime faces -Z. No catch prompt here; Init adds it for wild.
function SlimeManager.CreateSlimeModel(typeId)
	local slimeType = Config.SlimeTypes[typeId]
	local s = slimeType.Size
	local bodyH = s * 0.85

	local model = Instance.new("Model")
	model.Name = slimeType.Name
	model:SetAttribute("SlimeType", typeId)

	local function addPart(name, size, offset, color, material, transparency)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(offset)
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

	-- Main body cube
	local body = addPart("Body", Vector3.new(s, bodyH, s),
		Vector3.new(0, bodyH / 2, 0), slimeType.Color, Enum.Material.SmoothPlastic, 0.12)
	body.CanQuery = true -- so the catch prompt can detect players
	model.PrimaryPart = body

	-- Smaller top cube (the classic slime "cap")
	local topSize = s * 0.62
	addPart("Top", Vector3.new(topSize, s * 0.5, topSize),
		Vector3.new(0, bodyH + s * 0.5 / 2 - 0.12, 0),
		slimeType.AccentColor, Enum.Material.SmoothPlastic, 0.05)

	-- Glowing inner core, visible through the translucent body
	addPart("Core", Vector3.new(s * 0.34, s * 0.34, s * 0.34),
		Vector3.new(0, bodyH * 0.5, 0), slimeType.AccentColor, Enum.Material.Neon, 0)

	-- Face on the -Z side: eyes, sparkles, mouth, cheeks
	local faceZ = -s / 2
	local black = Color3.fromRGB(30, 30, 35)
	for _, side in ipairs({ -1, 1 }) do
		addPart("Eye", Vector3.new(0.34, 0.5, 0.12),
			Vector3.new(side * s * 0.22, bodyH * 0.62, faceZ - 0.04), black)
		addPart("Sparkle", Vector3.new(0.13, 0.13, 0.06),
			Vector3.new(side * s * 0.22 - 0.07, bodyH * 0.62 + 0.13, faceZ - 0.11),
			Color3.fromRGB(255, 255, 255))
		addPart("Cheek", Vector3.new(0.5, 0.28, 0.08),
			Vector3.new(side * s * 0.37, bodyH * 0.38, faceZ - 0.02),
			Color3.fromRGB(250, 150, 170), Enum.Material.SmoothPlastic, 0.25)
	end
	addPart("Mouth", Vector3.new(0.55, 0.2, 0.1),
		Vector3.new(0, bodyH * 0.4, faceZ - 0.03), black)

	-- Name label floating above
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "NameLabel"
	billboard.Size = UDim2.new(4.5, 0, 1, 0)
	billboard.StudsOffset = Vector3.new(0, bodyH + s * 0.5 + 1.1, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 90
	billboard.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = slimeType.Name
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.35
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = billboard

	-- Boing sound played on hop landings
	local boing = Instance.new("Sound")
	boing.Name = "Boing"
	boing.SoundId = Config.Audio.Sfx.Boing
	boing.Volume = 0.25
	boing.RollOffMaxDistance = 40
	boing.Parent = body

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

----------------------------------------------------------------------
-- Squash-and-stretch hop wander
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
	if dist < 0.5 then
		return true
	end
	local step = math.min(6, dist)
	local dir = delta.Unit
	local endPos = startPos + dir * step
	endPos = Vector3.new(endPos.X, state.GroundY, endPos.Z)
	-- Front is -Z, so facing angle for direction d:
	local targetFacing = math.atan2(-dir.X, -dir.Z)
	local startFacing = state.Facing

	-- Squash down + turn toward target
	local ok = animate(model, 0.12, function(t)
		local sy = lerp(1, 0.72, t)
		applyTransform(state, startPos, lerpAngle(startFacing, targetFacing, t), sy)
	end)
	if not ok then return false end

	-- Stretch up and arc through the air
	ok = animate(model, 0.32, function(t)
		local pos = startPos:Lerp(endPos, t)
		pos = pos + Vector3.new(0, math.sin(t * math.pi) * 2.2, 0)
		local sy = lerp(1.18, 1.0, t)
		applyTransform(state, pos, targetFacing, sy)
	end)
	if not ok then return false end

	-- Land squash + occasional boing
	if state.Boing and math.random() < 0.4 then
		state.Boing.PlaybackSpeed = 0.9 + math.random() * 0.5
		state.Boing:Play()
	end
	ok = animate(model, 0.1, function(t)
		applyTransform(state, endPos, targetFacing, lerp(1, 0.7, t))
	end)
	if not ok then return false end

	-- Recover to normal shape
	ok = animate(model, 0.12, function(t)
		applyTransform(state, endPos, targetFacing, lerp(0.7, 1, t))
	end)
	return ok
end

local function randomPointInBounds(center, size)
	local margin = 6
	local halfX = math.max(size.X / 2 - margin, 1)
	local halfZ = math.max(size.Z / 2 - margin, 1)
	return Vector3.new(
		center.X + math.random(-halfX * 10, halfX * 10) / 10,
		center.Y,
		center.Z + math.random(-halfZ * 10, halfZ * 10) / 10)
end

----------------------------------------------------------------------
-- Goop orbs (pen slimes only)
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

local function spawnGoopOrb(model, state, owner)
	if countOrbsFor(owner) >= Config.MaxGoopOrbsPerPen then
		return
	end
	local typeId = model:GetAttribute("SlimeType")
	local slimeType = Config.SlimeTypes[typeId]

	local angle = math.rad(math.random(0, 360))
	local radius = math.random(30, 70) / 10
	local pos = state.Position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	-- Keep the orb inside the pen bounds
	local halfX = state.BoundsSize.X / 2 - 1.5
	local halfZ = state.BoundsSize.Z / 2 - 1.5
	pos = Vector3.new(
		math.clamp(pos.X, state.BoundsCenter.X - halfX, state.BoundsCenter.X + halfX),
		state.GroundY + 1.2,
		math.clamp(pos.Z, state.BoundsCenter.Z - halfZ, state.BoundsCenter.Z + halfZ))

	local orb = Instance.new("Part")
	orb.Name = "GoopOrb"
	orb.Size = Vector3.new(0.9, 0.9, 0.9)
	orb.CFrame = CFrame.new(pos)
	orb.Color = slimeType.Color
	orb.Material = Enum.Material.Neon
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanQuery = false
	orb.CanTouch = true
	orb:SetAttribute("OwnerUserId", owner.UserId)
	orb:SetAttribute("Value", slimeType.GoopValue)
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
		playerManager.AddGoop(owner, slimeType.GoopValue)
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
			orb.CFrame = CFrame.new(pos + Vector3.new(0, math.sin(t * 3 + phase) * 0.35, 0))
				* CFrame.Angles(0, t * 2.2, 0)
			task.wait(1 / 30)
		end
		if orb.Parent then
			orb:Destroy()
		end
	end)
end

local function startGoopLoop(model, state, owner)
	task.spawn(function()
		-- Random offset so pen slimes do not all drop goop at once
		task.wait(math.random() * Config.GoopInterval)
		while model.Parent do
			spawnGoopOrb(model, state, owner)
			task.wait(Config.GoopInterval)
		end
	end)
end

----------------------------------------------------------------------
-- Wander entry point
----------------------------------------------------------------------

-- boundsCenter.Y is the ground height the slime hops on.
-- ownerPlayerOrNil set = pen slime (produces goop), nil = wild slime.
function SlimeManager.StartWander(model, boundsCenter, boundsSize, ownerPlayerOrNil)
	if wanderStates[model] then
		return
	end
	local pivot = model:GetPivot()
	local state = {
		Parts = captureParts(model),
		Position = Vector3.new(pivot.Position.X, boundsCenter.Y, pivot.Position.Z),
		Facing = math.atan2(-pivot.LookVector.X, -pivot.LookVector.Z),
		GroundY = boundsCenter.Y,
		BoundsCenter = boundsCenter,
		BoundsSize = boundsSize,
		Boing = model.PrimaryPart and model.PrimaryPart:FindFirstChild("Boing"),
	}
	wanderStates[model] = state
	applyTransform(state, state.Position, state.Facing, 1)

	if ownerPlayerOrNil then
		startGoopLoop(model, state, ownerPlayerOrNil)
	end

	task.spawn(function()
		while model.Parent do
			local target = randomPointInBounds(boundsCenter, boundsSize)
			-- Hop chain toward the target
			while model.Parent do
				local delta = target - state.Position
				if Vector3.new(delta.X, 0, delta.Z).Magnitude < 2 then
					break
				end
				if not hopOnce(model, state, target) then
					break
				end
			end
			-- Idle pause with a gentle breathing squash
			local idleTime = 0.4 + math.random() * 1.2
			local idlePos = state.Position
			local idleFacing = state.Facing
			animate(model, idleTime, function(t)
				local sy = 1 + math.sin(t * idleTime * 7) * 0.045
				applyTransform(state, idlePos, idleFacing, sy)
			end)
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

local function spawnWildSlime(biome)
	local typeId = biome.SlimeType
	if math.random() < Config.GoldenSpawnChance then
		typeId = "Golden"
	end
	local slimeType = Config.SlimeTypes[typeId]
	local model = SlimeManager.CreateSlimeModel(typeId)

	local half = Config.BiomeSize / 2 - 15
	local pos = Vector3.new(
		biome.Center.X + math.random(-half, half),
		0, -- biome ground top
		biome.Center.Z + math.random(-half, half))
	model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, math.rad(math.random(0, 360)), 0))
	model.Parent = getFolder("Slimes")

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Catch"
	prompt.ObjectText = slimeType.Name
	prompt.HoldDuration = 0.25
	prompt.MaxActivationDistance = 11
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
		Vector3.new(Config.BiomeSize, 0, Config.BiomeSize), nil)
end

function SlimeManager.Init(refs, manager)
	mapRefs = refs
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
