-- MapBuilder.lua
-- Builds the whole Slime Ranch map: hub, shop, PvP arena, player plots,
-- and the five slime biomes. Returns references other systems need.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))

local MapBuilder = {}

-- Palette
local CREAM = Color3.fromRGB(252, 248, 237)
local GRASS = Color3.fromRGB(96, 176, 84)
local DIRT = Color3.fromRGB(160, 120, 80)
local WOOD = Color3.fromRGB(140, 100, 64)
local WOOD_DARK = Color3.fromRGB(105, 72, 44)
local LEAF = Color3.fromRGB(64, 150, 70)
local ROCK = Color3.fromRGB(130, 130, 138)
local RED = Color3.fromRGB(215, 60, 55)
local BLUE = Color3.fromRGB(60, 110, 220)
local WHITE = Color3.fromRGB(245, 245, 245)
local BLACK = Color3.fromRGB(35, 35, 40)

-- Generic anchored part. opts: { Name, Transparency, CanCollide, Shape, Material }
local function makePart(parent, size, cframe, color, material, opts)
	opts = opts or {}
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = opts.CanCollide ~= false
	part.Transparency = opts.Transparency or 0
	if opts.Shape then
		part.Shape = opts.Shape
	end
	if opts.Name then
		part.Name = opts.Name
	end
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Flat cylinder (disc) centered at cframe position.
local function makeDisc(parent, diameter, height, cframe, color, material, opts)
	return makePart(parent, Vector3.new(height, diameter, diameter),
		cframe * CFrame.Angles(0, 0, math.rad(90)), color, material, opts)
end

-- Sign board with a SurfaceGui. face = Enum.NormalId the text shows on.
-- Returns board part, TextLabel.
local function makeSign(parent, cframe, size, bgColor, text, textColor, face)
	local board = makePart(parent, size, cframe, bgColor, Enum.Material.Wood, { Name = "Sign" })
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.PixelsPerStud = 40
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = textColor or WHITE
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.Parent = gui
	return board, label
end

local function makePrompt(parent, actionText, objectText, maxDistance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = maxDistance or 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = parent
	return prompt
end

-- Flat dirt path strip between two XZ points.
local function makePath(parent, fromPos, toPos, width)
	local mid = (fromPos + toPos) / 2
	local length = (toPos - fromPos).Magnitude
	local cf = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(toPos.X, 0, toPos.Z))
	makePart(parent, Vector3.new(width, 0.3, length), cf, DIRT, Enum.Material.Ground,
		{ Name = "Path", CanCollide = false })
end

-- Blocky voxel tree. basePos is ground point, scale ~0.8-1.5.
local function makeTree(parent, basePos, scale, leafColor, trunkColor)
	local rot = CFrame.Angles(0, math.rad(math.random(0, 3) * 15), 0)
	local function at(offset)
		return CFrame.new(basePos) * rot * CFrame.new(offset * scale)
	end
	makePart(parent, Vector3.new(1.6, 5, 1.6) * scale, at(Vector3.new(0, 2.5, 0)),
		trunkColor or WOOD_DARK, Enum.Material.Wood)
	makePart(parent, Vector3.new(5.2, 3, 5.2) * scale, at(Vector3.new(0, 6, 0)),
		leafColor or LEAF, Enum.Material.Grass)
	makePart(parent, Vector3.new(3.8, 2.6, 3.8) * scale, at(Vector3.new(0, 8.4, 0)),
		leafColor or LEAF, Enum.Material.Grass)
	makePart(parent, Vector3.new(2.2, 2, 2.2) * scale, at(Vector3.new(0, 10.4, 0)),
		leafColor or LEAF, Enum.Material.Grass)
end

local function makeRock(parent, basePos, scale, color)
	local rot = CFrame.Angles(0, math.rad(math.random(0, 360)), 0)
	makePart(parent, Vector3.new(3, 2, 2.6) * scale,
		CFrame.new(basePos + Vector3.new(0, scale, 0)) * rot,
		color or ROCK, Enum.Material.Slate)
	makePart(parent, Vector3.new(1.8, 1.4, 1.6) * scale,
		CFrame.new(basePos + Vector3.new(1.4 * scale, 0.7 * scale, 0.6 * scale)) * rot,
		color or ROCK, Enum.Material.Slate)
end

----------------------------------------------------------------------
-- Hub + shop
----------------------------------------------------------------------

local function buildHub(mapFolder)
	local hub = Instance.new("Folder")
	hub.Name = "Hub"
	hub.Parent = mapFolder

	local r = Config.HubRadius
	-- Grass rim disc, top at y = 1
	makeDisc(hub, r * 2, 2, CFrame.new(0, 0, 0), GRASS, Enum.Material.Grass, { Name = "HubRim" })
	-- Cream center disc, top just above rim
	makeDisc(hub, (r - 8) * 2, 2.1, CFrame.new(0, 0, 0), CREAM, Enum.Material.SmoothPlastic,
		{ Name = "HubCenter" })

	-- A few rim trees (diagonals, clear of shop / spawn / arena path)
	for _, deg in ipairs({ 45, 135, 225, 315 }) do
		local a = math.rad(deg)
		local pos = Vector3.new(math.cos(a) * (r - 5), 1, math.sin(a) * (r - 5))
		makeTree(hub, pos, 0.9, LEAF)
	end
	-- Flowers around the rim
	for i = 1, 24 do
		local a = math.rad(math.random(0, 360))
		local dist = r - math.random(2, 7)
		local pos = Vector3.new(math.cos(a) * dist, 1, math.sin(a) * dist)
		local petalColors = { Color3.fromRGB(240, 120, 160), Color3.fromRGB(250, 210, 80),
			Color3.fromRGB(170, 130, 240), WHITE }
		makePart(hub, Vector3.new(0.25, 1, 0.25), CFrame.new(pos + Vector3.new(0, 0.5, 0)),
			LEAF, Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(hub, Vector3.new(0.8, 0.5, 0.8), CFrame.new(pos + Vector3.new(0, 1.2, 0)),
			petalColors[math.random(1, #petalColors)], Enum.Material.SmoothPlastic,
			{ CanCollide = false })
	end
	return hub
end

local function buildShop(mapFolder)
	local shop = Instance.new("Folder")
	shop.Name = "Shop"
	shop.Parent = mapFolder

	local base = Config.ShopPosition -- (0, 0, 16), hub top is y = 1
	local groundY = 1

	-- Counter (prompt lives here). Shop faces +Z toward spawn.
	local counter = makePart(shop, Vector3.new(11, 3, 3),
		CFrame.new(base.X, groundY + 1.5, base.Z), WOOD, Enum.Material.Wood, { Name = "Counter" })
	makePart(shop, Vector3.new(11.8, 0.4, 3.8),
		CFrame.new(base.X, groundY + 3.2, base.Z), WOOD_DARK, Enum.Material.Wood)
	local prompt = makePrompt(counter, "Open Shop", "Slime Seller", 14)

	-- Four posts
	for _, dx in ipairs({ -6.5, 6.5 }) do
		for _, dz in ipairs({ -4, 4 }) do
			makePart(shop, Vector3.new(0.7, 9, 0.7),
				CFrame.new(base.X + dx, groundY + 4.5, base.Z + dz), WOOD_DARK, Enum.Material.Wood)
		end
	end

	-- Striped gable roof: two slanted slabs of alternating red/white stripes.
	-- Ridge runs along X at y = groundY + 11.5.
	for side = -1, 1, 2 do
		for i = 0, 6 do
			local x = base.X - 7.2 + i * 2.4
			local color = (i % 2 == 0) and RED or WHITE
			local cf = CFrame.new(x, groundY + 10.2, base.Z + side * 2.6)
				* CFrame.Angles(math.rad(side * 32), 0, 0)
			makePart(shop, Vector3.new(2.4, 0.4, 6.4), cf, color, Enum.Material.SmoothPlastic)
		end
	end

	-- Sign board on the front (+Z face)
	makeSign(shop, CFrame.new(base.X, groundY + 8.2, base.Z + 4.2),
		Vector3.new(10, 2.2, 0.4), WOOD_DARK, "SLIME SHOP",
		Color3.fromRGB(255, 225, 130), Enum.NormalId.Back)

	-- Blocky shopkeeper behind the counter, facing +Z
	local keeper = Instance.new("Model")
	keeper.Name = "Shopkeeper"
	keeper.Parent = shop
	local kx, kz = base.X, base.Z - 3.6
	local skin = Color3.fromRGB(240, 195, 150)
	local shirt = Color3.fromRGB(70, 140, 200)
	local pants = Color3.fromRGB(80, 70, 90)
	for _, dx in ipairs({ -0.55, 0.55 }) do
		makePart(keeper, Vector3.new(0.9, 2, 0.9),
			CFrame.new(kx + dx, groundY + 1, kz), pants, Enum.Material.SmoothPlastic)
		makePart(keeper, Vector3.new(0.7, 2.4, 0.7),
			CFrame.new(kx + dx * 2.6, groundY + 3.4, kz), shirt, Enum.Material.SmoothPlastic)
	end
	makePart(keeper, Vector3.new(2.2, 2.6, 1.1),
		CFrame.new(kx, groundY + 3.3, kz), shirt, Enum.Material.SmoothPlastic)
	makePart(keeper, Vector3.new(1.7, 1.7, 1.7),
		CFrame.new(kx, groundY + 5.5, kz), skin, Enum.Material.SmoothPlastic)
	-- Eyes + smile on +Z face
	for _, dx in ipairs({ -0.4, 0.4 }) do
		makePart(keeper, Vector3.new(0.28, 0.4, 0.1),
			CFrame.new(kx + dx, groundY + 5.7, kz + 0.88), BLACK,
			Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	makePart(keeper, Vector3.new(0.7, 0.16, 0.1),
		CFrame.new(kx, groundY + 5.1, kz + 0.88), BLACK,
		Enum.Material.SmoothPlastic, { CanCollide = false })
	-- Straw hat: brim + top
	makePart(keeper, Vector3.new(2.8, 0.25, 2.8),
		CFrame.new(kx, groundY + 6.45, kz), Color3.fromRGB(235, 205, 120),
		Enum.Material.SmoothPlastic)
	makePart(keeper, Vector3.new(1.6, 0.8, 1.6),
		CFrame.new(kx, groundY + 6.95, kz), Color3.fromRGB(235, 205, 120),
		Enum.Material.SmoothPlastic)

	-- Display slimes in jars on the counter
	local jarColors = { Config.SlimeTypes.Meadow.Color, Config.SlimeTypes.Frost.Color,
		Config.SlimeTypes.Crystal.Color }
	for i, color in ipairs(jarColors) do
		local jx = base.X - 3.6 + (i - 1) * 3.6
		local jy = groundY + 3.4
		makePart(shop, Vector3.new(1.1, 0.95, 1.1), CFrame.new(jx, jy + 0.55, base.Z),
			color, Enum.Material.SmoothPlastic, { Transparency = 0.12, CanCollide = false })
		makePart(shop, Vector3.new(1.7, 1.7, 1.7), CFrame.new(jx, jy + 0.85, base.Z),
			Color3.fromRGB(200, 230, 245), Enum.Material.Glass,
			{ Transparency = 0.65, CanCollide = false })
	end

	return prompt
end

----------------------------------------------------------------------
-- PvP arena
----------------------------------------------------------------------

local function buildArena(mapFolder)
	local arena = Instance.new("Folder")
	arena.Name = "Arena"
	arena.Parent = mapFolder

	local center = Config.ArenaCenter -- (0, 0, -78)
	local sizeX, sizeZ = Config.ArenaSize.X, Config.ArenaSize.Z
	local topY = 2

	-- Raised platform, top at y = 2
	makePart(arena, Vector3.new(sizeX, 2, sizeZ),
		CFrame.new(center.X, topY - 1, center.Z),
		Color3.fromRGB(150, 145, 175), Enum.Material.Slate, { Name = "ArenaPlatform" })
	-- Border trim around the top edge
	local trim = Color3.fromRGB(90, 70, 140)
	makePart(arena, Vector3.new(sizeX + 1, 0.6, 1),
		CFrame.new(center.X, topY + 0.3, center.Z - sizeZ / 2), trim, Enum.Material.SmoothPlastic)
	makePart(arena, Vector3.new(sizeX + 1, 0.6, 1),
		CFrame.new(center.X, topY + 0.3, center.Z + sizeZ / 2), trim, Enum.Material.SmoothPlastic)
	for _, dx in ipairs({ -sizeX / 2, sizeX / 2 }) do
		makePart(arena, Vector3.new(1, 0.6, sizeZ + 1),
			CFrame.new(center.X + dx, topY + 0.3, center.Z), trim, Enum.Material.SmoothPlastic)
	end
	-- Center emblem disc
	makeDisc(arena, 12, 0.25, CFrame.new(center.X, topY + 0.12, center.Z),
		Color3.fromRGB(240, 210, 110), Enum.Material.SmoothPlastic, { CanCollide = false })

	-- Ramp on the hub side (+Z edge): wedge sloping down toward hub
	local ramp = Instance.new("WedgePart")
	ramp.Size = Vector3.new(14, topY, 9)
	ramp.CFrame = CFrame.new(center.X, topY / 2, center.Z + sizeZ / 2 + 4.5)
	ramp.Color = Color3.fromRGB(150, 145, 175)
	ramp.Material = Enum.Material.Slate
	ramp.Anchored = true
	ramp.Parent = arena
	makePath(arena, Vector3.new(0, 0, -Config.HubRadius + 2),
		Vector3.new(0, 0, center.Z + sizeZ / 2 + 9), 10)

	-- Battle pads (red left, blue right), 18 studs apart
	local pads = {}
	local padDefs = {
		{ Offset = -9, Color = RED, Name = "RedPad" },
		{ Offset = 9, Color = BLUE, Name = "BluePad" },
	}
	for i, def in ipairs(padDefs) do
		local padPos = Vector3.new(center.X + def.Offset, topY + 0.2, center.Z)
		local pad = makeDisc(arena, 8, 0.4, CFrame.new(padPos), def.Color,
			Enum.Material.SmoothPlastic, { Name = def.Name })
		local prompt = makePrompt(pad, "Ready for Battle", "PvP Arena", 12)
		pads[i] = { Part = pad, Prompt = prompt }
	end

	-- Banners on posts at the back corners
	for i, dx in ipairs({ -sizeX / 2 + 3, sizeX / 2 - 3 }) do
		local px, pz = center.X + dx, center.Z - sizeZ / 2 + 2
		makePart(arena, Vector3.new(0.6, 13, 0.6),
			CFrame.new(px, topY + 6.5, pz), WOOD_DARK, Enum.Material.Wood)
		makePart(arena, Vector3.new(3.4, 6, 0.3),
			CFrame.new(px, topY + 9.5, pz), padDefs[i].Color, Enum.Material.Fabric)
	end

	-- Sign facing the hub (+Z face)
	for _, dx in ipairs({ -8, 8 }) do
		makePart(arena, Vector3.new(0.6, 6, 0.6),
			CFrame.new(center.X + dx, topY + 3, center.Z + sizeZ / 2 - 1.5),
			WOOD_DARK, Enum.Material.Wood)
	end
	makeSign(arena, CFrame.new(center.X, topY + 6.8, center.Z + sizeZ / 2 - 1.5),
		Vector3.new(20, 2.6, 0.4), Color3.fromRGB(60, 50, 95),
		"PVP ARENA - Final Fantasy Style", Color3.fromRGB(255, 225, 130), Enum.NormalId.Back)

	-- Spawn CFrames on the pads, facing each other
	local leftPos = Vector3.new(center.X - 9, topY + 3.5, center.Z)
	local rightPos = Vector3.new(center.X + 9, topY + 3.5, center.Z)
	local spawns = {
		CFrame.lookAt(leftPos, Vector3.new(rightPos.X, leftPos.Y, rightPos.Z)),
		CFrame.lookAt(rightPos, Vector3.new(leftPos.X, rightPos.Y, leftPos.Z)),
	}

	return pads, Vector3.new(center.X, topY, center.Z), spawns
end

----------------------------------------------------------------------
-- Player plots
----------------------------------------------------------------------

local PLOT_GROUND_TOP = 0.5

local function buildPlot(mapFolder, index)
	local angle = math.rad(22.5 + (index - 1) * 45)
	local pos = Vector3.new(math.cos(angle) * Config.PlotRingRadius, 0,
		math.sin(angle) * Config.PlotRingRadius)
	-- Plot local -Z faces the hub (front), +Z is the back where the pen sits.
	local plotCF = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
	local size = Config.PlotSize
	local penSize = Config.PenSize
	local penCenterLocal = Vector3.new(0, PLOT_GROUND_TOP, size / 2 - penSize.Z / 2 - 2)

	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	model.Parent = mapFolder

	local function localPart(partSize, localOffset, color, material, opts)
		return makePart(model, partSize, plotCF * CFrame.new(localOffset), color, material, opts)
	end

	-- Ground plate, top at PLOT_GROUND_TOP
	local ground = localPart(Vector3.new(size, 1, size),
		Vector3.new(0, PLOT_GROUND_TOP - 0.5, 0),
		Color3.fromRGB(125, 190, 105), Enum.Material.Grass, { Name = "PlotGround" })
	model.PrimaryPart = ground
	-- Dirt pen floor
	localPart(Vector3.new(penSize.X, 0.3, penSize.Z),
		Vector3.new(penCenterLocal.X, PLOT_GROUND_TOP + 0.05, penCenterLocal.Z),
		Color3.fromRGB(185, 150, 105), Enum.Material.Ground, { CanCollide = false })

	-- Fence around the pen, gate gap (6 wide) at front center.
	local fenceColor = WOOD
	local halfX, halfZ = penSize.X / 2, penSize.Z / 2
	local cz = penCenterLocal.Z
	local function fencePost(lx, lz, height)
		return localPart(Vector3.new(0.5, height or 3.2, 0.5),
			Vector3.new(lx, PLOT_GROUND_TOP + (height or 3.2) / 2, lz),
			fenceColor, Enum.Material.Wood)
	end
	local function fenceRail(fromX, fromZ, toX, toZ)
		local length = math.sqrt((toX - fromX) ^ 2 + (toZ - fromZ) ^ 2)
		local midX, midZ = (fromX + toX) / 2, (fromZ + toZ) / 2
		local yaw = math.atan2(-(toZ - fromZ), toX - fromX)
		for _, railY in ipairs({ 1.5, 2.6 }) do
			makePart(model, Vector3.new(length, 0.35, 0.25),
				plotCF * CFrame.new(midX, PLOT_GROUND_TOP + railY, midZ)
					* CFrame.Angles(0, yaw, 0),
				fenceColor, Enum.Material.Wood)
		end
	end
	-- Back and side fences (full), front fence split for the gate.
	fenceRail(-halfX, cz + halfZ, halfX, cz + halfZ)
	fenceRail(-halfX, cz - halfZ, -halfX, cz + halfZ)
	fenceRail(halfX, cz - halfZ, halfX, cz + halfZ)
	fenceRail(-halfX, cz - halfZ, -3, cz - halfZ)
	fenceRail(3, cz - halfZ, halfX, cz - halfZ)
	for x = -halfX, halfX, 4 do
		fencePost(x, cz + halfZ)
		if math.abs(x) >= 4 then
			fencePost(x, cz - halfZ)
		end
	end
	for z = cz - halfZ, cz + halfZ, 4 do
		fencePost(-halfX, z)
		fencePost(halfX, z)
	end
	-- Gate posts (taller); deposit prompt on the right one.
	fencePost(-3, cz - halfZ, 4.2)
	local gatePost = fencePost(3, cz - halfZ, 4.2)
	local depositPrompt = makePrompt(gatePost, "Deposit Slimes", "Slime Pen", 12)

	-- Sign board at the front, facing the hub (local -Z)
	for _, dx in ipairs({ -4.5, 4.5 }) do
		localPart(Vector3.new(0.5, 5, 0.5),
			Vector3.new(dx, PLOT_GROUND_TOP + 2.5, -size / 2 + 2.5),
			WOOD_DARK, Enum.Material.Wood)
	end
	local _, signLabel = makeSign(model,
		plotCF * CFrame.new(0, PLOT_GROUND_TOP + 5.6, -size / 2 + 2.5),
		Vector3.new(11, 2.4, 0.4), WOOD_DARK, "Empty Plot", CREAM, Enum.NormalId.Front)

	-- Trees and rocks outside the pen (front corners)
	local function worldPoint(localOffset)
		return (plotCF * CFrame.new(localOffset)).Position
	end
	makeTree(model, worldPoint(Vector3.new(-size / 2 + 4, PLOT_GROUND_TOP, -size / 2 + 6)), 1.0, LEAF)
	makeTree(model, worldPoint(Vector3.new(size / 2 - 4, PLOT_GROUND_TOP, -size / 2 + 6)), 0.85, LEAF)
	makeRock(model, worldPoint(Vector3.new(size / 2 - 5, PLOT_GROUND_TOP, -4)), 0.9)

	-- Path strip from plot front toward the hub
	local dirToHub = Vector3.new(-pos.X, 0, -pos.Z).Unit
	local pathFrom = pos + dirToHub * (size / 2 - 2)
	local pathTo = dirToHub * (Config.HubRadius - 2)
	makePath(model, pathFrom, pathTo, 6)

	local penCenter = worldPoint(penCenterLocal)
	local spawnCF = plotCF * CFrame.new(0, PLOT_GROUND_TOP + 3, -size / 2 + 8)
		* CFrame.Angles(0, math.rad(180), 0) -- face the pen

	return {
		Index = index,
		Model = model,
		PenCenter = penCenter,
		PenSize = penSize,
		DepositPrompt = depositPrompt,
		SignLabel = signLabel,
		SpawnCFrame = spawnCF,
	}
end

----------------------------------------------------------------------
-- Biomes
----------------------------------------------------------------------

local function scatterPos(biome, margin)
	local half = Config.BiomeSize / 2 - margin
	for _ = 1, 10 do
		local offset = Vector3.new(math.random(-half, half), 0, math.random(-half, half))
		if offset.Magnitude > 16 then -- keep the center clearing open
			return biome.Center + offset
		end
	end
	return biome.Center + Vector3.new(half, 0, half)
end

local decorBuilders = {}

decorBuilders.Meadow = function(parent, biome)
	for _ = 1, 12 do
		makeTree(parent, scatterPos(biome, 12), math.random(80, 140) / 100, LEAF)
	end
	for _ = 1, 22 do
		local pos = scatterPos(biome, 8)
		if math.random() < 0.5 then -- flower
			makePart(parent, Vector3.new(0.25, 1.1, 0.25), CFrame.new(pos + Vector3.new(0, 0.55, 0)),
				LEAF, Enum.Material.SmoothPlastic, { CanCollide = false })
			makePart(parent, Vector3.new(0.9, 0.55, 0.9), CFrame.new(pos + Vector3.new(0, 1.35, 0)),
				biome.AccentColor, Enum.Material.SmoothPlastic, { CanCollide = false })
		else -- grass tuft
			makePart(parent, Vector3.new(1.1, 0.9, 1.1), CFrame.new(pos + Vector3.new(0, 0.45, 0)),
				biome.DecorColor, Enum.Material.Grass, { CanCollide = false })
		end
	end
end

decorBuilders.Desert = function(parent, biome)
	local cactus = biome.DecorColor
	for _ = 1, 10 do
		local pos = scatterPos(biome, 12)
		local h = math.random(5, 8)
		makePart(parent, Vector3.new(1.8, h, 1.8), CFrame.new(pos + Vector3.new(0, h / 2, 0)),
			cactus, Enum.Material.SmoothPlastic)
		for _, side in ipairs({ -1, 1 }) do
			if math.random() < 0.8 then
				makePart(parent, Vector3.new(1.8, 1, 1),
					CFrame.new(pos + Vector3.new(side * 1.4, h * 0.55, 0)),
					cactus, Enum.Material.SmoothPlastic)
				makePart(parent, Vector3.new(1, 2.2, 1),
					CFrame.new(pos + Vector3.new(side * 2.1, h * 0.55 + 1.2, 0)),
					cactus, Enum.Material.SmoothPlastic)
			end
		end
	end
	for _ = 1, 8 do
		makeRock(parent, scatterPos(biome, 10), math.random(80, 150) / 100, biome.AccentColor)
	end
	for _ = 1, 6 do -- bones: white cubes in a small pile
		local pos = scatterPos(biome, 10)
		for j = 1, 3 do
			makePart(parent, Vector3.new(2.2, 0.5, 0.5),
				CFrame.new(pos + Vector3.new(math.random(-1, 1), 0.3 + j * 0.3, math.random(-1, 1)))
					* CFrame.Angles(0, math.rad(math.random(0, 180)), 0),
				WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
	-- Oasis pond
	local pondPos = scatterPos(biome, 30)
	makeDisc(parent, 20, 0.3, CFrame.new(pondPos + Vector3.new(0, 0.15, 0)),
		Color3.fromRGB(70, 170, 230), Enum.Material.Glass,
		{ Transparency = 0.35, CanCollide = false, Name = "Oasis" })
	makeTree(parent, pondPos + Vector3.new(13, 0, 4), 1.1, Color3.fromRGB(80, 175, 95))
end

decorBuilders.Frost = function(parent, biome)
	local pine = Color3.fromRGB(45, 110, 80)
	for _ = 1, 12 do
		local pos = scatterPos(biome, 12)
		local scale = math.random(90, 140) / 100
		makePart(parent, Vector3.new(1.4, 3.5, 1.4) * scale,
			CFrame.new(pos + Vector3.new(0, 1.75 * scale, 0)), WOOD_DARK, Enum.Material.Wood)
		local widths = { 5.4, 4.2, 3, 1.8 }
		for i, w in ipairs(widths) do
			makePart(parent, Vector3.new(w, 2.2, w) * scale,
				CFrame.new(pos + Vector3.new(0, (3.5 + i * 1.9) * scale, 0)),
				pine, Enum.Material.Grass)
		end
		makePart(parent, Vector3.new(1.9, 0.6, 1.9) * scale,
			CFrame.new(pos + Vector3.new(0, 11.6 * scale, 0)), WHITE, Enum.Material.Snow,
			{ CanCollide = false })
	end
	for _ = 1, 12 do -- ice spikes
		local pos = scatterPos(biome, 10)
		local h = math.random(4, 8)
		local spike = Instance.new("WedgePart")
		spike.Size = Vector3.new(2, h, 2)
		spike.CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0))
			* CFrame.Angles(math.rad(math.random(-14, 14)), math.rad(math.random(0, 360)), 0)
		spike.Color = biome.DecorColor
		spike.Material = Enum.Material.Ice
		spike.Transparency = 0.25
		spike.Anchored = true
		spike.Parent = parent
	end
	-- Snowman near (but not on) the center clearing
	local sm = biome.Center + Vector3.new(20, 0, 8)
	makePart(parent, Vector3.new(3.4, 3, 3.4), CFrame.new(sm + Vector3.new(0, 1.5, 0)),
		WHITE, Enum.Material.Snow)
	makePart(parent, Vector3.new(2.3, 2.2, 2.3), CFrame.new(sm + Vector3.new(0, 4.1, 0)),
		WHITE, Enum.Material.Snow)
	local dirToHub = Vector3.new(-biome.Center.X, 0, -biome.Center.Z).Unit
	makePart(parent, Vector3.new(0.4, 0.4, 1.4),
		CFrame.lookAt(sm + Vector3.new(0, 4.1, 0) + dirToHub * 1.4, sm + Vector3.new(0, 4.1, 0)),
		Color3.fromRGB(240, 130, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
end

decorBuilders.Magma = function(parent, biome)
	local darkRock = Color3.fromRGB(45, 40, 42)
	for _ = 1, 10 do -- rock spires: stacked shrinking cubes
		local pos = scatterPos(biome, 12)
		local levels = math.random(3, 5)
		local w = math.random(40, 55) / 10
		for i = 1, levels do
			makePart(parent, Vector3.new(w, 2.6, w),
				CFrame.new(pos + Vector3.new(0, 1.3 + (i - 1) * 2.5, 0))
					* CFrame.Angles(0, math.rad(i * 12), 0),
				darkRock, Enum.Material.Basalt)
			w = w * 0.78
		end
	end
	for _ = 1, 7 do -- lava pools (visual only, no damage)
		local pos = scatterPos(biome, 16)
		makeDisc(parent, math.random(10, 18), 0.3, CFrame.new(pos + Vector3.new(0, 0.15, 0)),
			biome.DecorColor, Enum.Material.Neon, { CanCollide = false, Name = "LavaPool" })
		makeDisc(parent, math.random(5, 9), 0.35, CFrame.new(pos + Vector3.new(0, 0.18, 0)),
			biome.AccentColor, Enum.Material.Neon, { CanCollide = false })
	end
	for _ = 1, 12 do -- ember crystals
		local pos = scatterPos(biome, 10)
		local h = math.random(2, 4)
		makePart(parent, Vector3.new(1, h, 1),
			CFrame.new(pos + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(math.rad(math.random(-18, 18)), 0, math.rad(math.random(-18, 18))),
			biome.AccentColor, Enum.Material.Neon, { CanCollide = false })
	end
	for _ = 1, 6 do -- dead trees
		local pos = scatterPos(biome, 12)
		makePart(parent, Vector3.new(1.3, 6.5, 1.3), CFrame.new(pos + Vector3.new(0, 3.25, 0)),
			Color3.fromRGB(60, 48, 40), Enum.Material.Wood)
		for j = 1, 3 do
			makePart(parent, Vector3.new(3.2, 0.6, 0.6),
				CFrame.new(pos + Vector3.new(0, 4.5 + j, 0))
					* CFrame.Angles(0, math.rad(j * 55), math.rad(28)),
				Color3.fromRGB(60, 48, 40), Enum.Material.Wood)
		end
	end
end

decorBuilders.Crystal = function(parent, biome)
	local crystalColors = { biome.DecorColor, biome.AccentColor, Color3.fromRGB(150, 120, 250) }
	for _ = 1, 12 do -- crystal clusters
		local pos = scatterPos(biome, 12)
		for j = 1, math.random(3, 5) do
			local h = math.random(4, 9)
			local offset = Vector3.new(math.random(-25, 25) / 10, 0, math.random(-25, 25) / 10)
			makePart(parent, Vector3.new(1.3, h, 1.3),
				CFrame.new(pos + offset + Vector3.new(0, h / 2 - 0.4, 0))
					* CFrame.Angles(math.rad(math.random(-16, 16)), math.rad(math.random(0, 360)),
						math.rad(math.random(-16, 16))),
				crystalColors[math.random(1, #crystalColors)], Enum.Material.Neon,
				{ Transparency = 0.25 })
		end
	end
	for _ = 1, 7 do -- stone pillars
		local pos = scatterPos(biome, 12)
		local h = math.random(6, 11)
		makePart(parent, Vector3.new(2.6, h, 2.6), CFrame.new(pos + Vector3.new(0, h / 2, 0)),
			Color3.fromRGB(110, 100, 135), Enum.Material.Slate)
		makePart(parent, Vector3.new(3.4, 0.8, 3.4), CFrame.new(pos + Vector3.new(0, h + 0.4, 0)),
			Color3.fromRGB(130, 118, 160), Enum.Material.Slate)
	end
	for _ = 1, 14 do -- glowing mushrooms
		local pos = scatterPos(biome, 9)
		local s = math.random(70, 130) / 100
		makePart(parent, Vector3.new(0.7, 1.6, 0.7) * s,
			CFrame.new(pos + Vector3.new(0, 0.8 * s, 0)), CREAM,
			Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(parent, Vector3.new(1.9, 0.8, 1.9) * s,
			CFrame.new(pos + Vector3.new(0, 1.9 * s, 0)),
			crystalColors[math.random(1, #crystalColors)], Enum.Material.Neon,
			{ CanCollide = false })
	end
end

local function buildBiome(mapFolder, biome)
	local folder = Instance.new("Folder")
	folder.Name = biome.Id .. "Biome"
	folder.Parent = mapFolder

	local center = biome.Center
	local size = Config.BiomeSize
	local dirToHub = Vector3.new(-center.X, 0, -center.Z).Unit

	-- Ground plate: thickness 4, top at y = 0
	makePart(folder, Vector3.new(size, 4, size), CFrame.new(center.X, -2, center.Z),
		biome.GroundColor, biome.GroundMaterial, { Name = biome.Id .. "Ground" })

	-- Low border ring of blocks, gap on the hub-facing side
	local half = size / 2
	local borderColor = biome.AccentColor
	local function borderBlock(offset, rotated)
		local dir = Vector3.new(offset.X, 0, offset.Z)
		if dir.Magnitude > 0 and dir.Unit:Dot(dirToHub) > 0.90 then
			return -- entrance gap
		end
		local cf = CFrame.new(center + offset + Vector3.new(0, 1.25, 0))
		if rotated then
			cf = cf * CFrame.Angles(0, math.rad(90), 0)
		end
		makePart(folder, Vector3.new(7.5, 2.5, 3), cf, borderColor, Enum.Material.Slate)
	end
	for t = -half + 4, half - 4, 8 do
		borderBlock(Vector3.new(t, 0, -half), false)
		borderBlock(Vector3.new(t, 0, half), false)
		borderBlock(Vector3.new(-half, 0, t), true)
		borderBlock(Vector3.new(half, 0, t), true)
	end

	-- Entrance sign facing the hub
	local signPos = center + dirToHub * (half + 5)
	local signCF = CFrame.lookAt(Vector3.new(signPos.X, 6.5, signPos.Z),
		Vector3.new(0, 6.5, 0))
	for _, dx in ipairs({ -5.5, 5.5 }) do
		local postPos = (signCF * CFrame.new(dx, -3.25, 0)).Position
		makePart(folder, Vector3.new(0.6, 6.5, 0.6), CFrame.new(postPos),
			WOOD_DARK, Enum.Material.Wood)
	end
	makeSign(folder, signCF, Vector3.new(14, 3, 0.4), WOOD_DARK,
		biome.Name, CREAM, Enum.NormalId.Front)

	-- Path from hub edge to biome entrance
	local pathFrom = -dirToHub * (Config.HubRadius - 2)
	local pathTo = center + dirToHub * (half - 8)
	makePath(folder, pathFrom, pathTo, 9)

	-- Biome-specific voxel decorations
	local builder = decorBuilders[biome.Id]
	if builder then
		builder(folder, biome)
	end
end

----------------------------------------------------------------------
-- Build everything
----------------------------------------------------------------------

function MapBuilder.Build()
	local workspace = game:GetService("Workspace")

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	mapFolder.Parent = workspace

	local slimesFolder = Instance.new("Folder")
	slimesFolder.Name = "Slimes"
	slimesFolder.Parent = workspace

	local goopFolder = Instance.new("Folder")
	goopFolder.Name = "GoopOrbs"
	goopFolder.Parent = workspace

	-- Safety baseplate so nobody falls into the void between areas
	makePart(mapFolder, Vector3.new(1100, 1, 1100), CFrame.new(0, -1, 0),
		Color3.fromRGB(110, 165, 100), Enum.Material.Grass, { Name = "Baseplate" })

	buildHub(mapFolder)
	local shopPrompt = buildShop(mapFolder)
	local battlePads, arenaCenter, arenaSpawns = buildArena(mapFolder)

	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = mapFolder
	local plots = {}
	for i = 1, Config.PlotCount do
		plots[i] = buildPlot(plotsFolder, i)
	end

	local biomesFolder = Instance.new("Folder")
	biomesFolder.Name = "Biomes"
	biomesFolder.Parent = mapFolder
	for _, biome in ipairs(Config.Biomes) do
		buildBiome(biomesFolder, biome)
	end

	return {
		ShopPrompt = shopPrompt,
		BattlePads = battlePads,
		ArenaCenter = arenaCenter,
		ArenaSpawns = arenaSpawns,
		Plots = plots,
		HubSpawn = Config.HubSpawn,
	}
end

return MapBuilder
