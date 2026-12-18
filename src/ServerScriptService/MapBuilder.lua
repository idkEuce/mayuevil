-- MapBuilder.lua
-- Builds the whole Slime Ranch map: hub, shop, PvP arena, six player
-- dungeon-garden towers (11 floors each), and the six wild slime biomes.
-- Returns references other systems need.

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
local STONE = Color3.fromRGB(168, 162, 158)
local STONE_DARK = Color3.fromRGB(120, 114, 112)
local RED = Color3.fromRGB(215, 60, 55)
local BLUE = Color3.fromRGB(60, 110, 220)
local WHITE = Color3.fromRGB(245, 245, 245)
local BLACK = Color3.fromRGB(35, 35, 40)
local FLAME = Color3.fromRGB(255, 170, 50)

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
	for _, dx in ipairs({ -0.4, 0.4 }) do
		makePart(keeper, Vector3.new(0.28, 0.4, 0.1),
			CFrame.new(kx + dx, groundY + 5.7, kz + 0.88), BLACK,
			Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	makePart(keeper, Vector3.new(0.7, 0.16, 0.1),
		CFrame.new(kx, groundY + 5.1, kz + 0.88), BLACK,
		Enum.Material.SmoothPlastic, { CanCollide = false })
	makePart(keeper, Vector3.new(2.8, 0.25, 2.8),
		CFrame.new(kx, groundY + 6.45, kz), Color3.fromRGB(235, 205, 120),
		Enum.Material.SmoothPlastic)
	makePart(keeper, Vector3.new(1.6, 0.8, 1.6),
		CFrame.new(kx, groundY + 6.95, kz), Color3.fromRGB(235, 205, 120),
		Enum.Material.SmoothPlastic)

	-- Display slimes in jars on the counter
	local jarColors = { Config.SlimeTypes.Forest.Color, Config.SlimeTypes.Aqua.Color,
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

	makePart(arena, Vector3.new(sizeX, 2, sizeZ),
		CFrame.new(center.X, topY - 1, center.Z),
		Color3.fromRGB(150, 145, 175), Enum.Material.Slate, { Name = "ArenaPlatform" })
	local trim = Color3.fromRGB(90, 70, 140)
	makePart(arena, Vector3.new(sizeX + 1, 0.6, 1),
		CFrame.new(center.X, topY + 0.3, center.Z - sizeZ / 2), trim, Enum.Material.SmoothPlastic)
	makePart(arena, Vector3.new(sizeX + 1, 0.6, 1),
		CFrame.new(center.X, topY + 0.3, center.Z + sizeZ / 2), trim, Enum.Material.SmoothPlastic)
	for _, dx in ipairs({ -sizeX / 2, sizeX / 2 }) do
		makePart(arena, Vector3.new(1, 0.6, sizeZ + 1),
			CFrame.new(center.X + dx, topY + 0.3, center.Z), trim, Enum.Material.SmoothPlastic)
	end
	makeDisc(arena, 12, 0.25, CFrame.new(center.X, topY + 0.12, center.Z),
		Color3.fromRGB(240, 210, 110), Enum.Material.SmoothPlastic, { CanCollide = false })

	local ramp = Instance.new("WedgePart")
	ramp.Size = Vector3.new(14, topY, 9)
	ramp.CFrame = CFrame.new(center.X, topY / 2, center.Z + sizeZ / 2 + 4.5)
	ramp.Color = Color3.fromRGB(150, 145, 175)
	ramp.Material = Enum.Material.Slate
	ramp.Anchored = true
	ramp.Parent = arena
	makePath(arena, Vector3.new(0, 0, -Config.HubRadius + 2),
		Vector3.new(0, 0, center.Z + sizeZ / 2 + 9), 10)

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

	for i, dx in ipairs({ -sizeX / 2 + 3, sizeX / 2 - 3 }) do
		local px, pz = center.X + dx, center.Z - sizeZ / 2 + 2
		makePart(arena, Vector3.new(0.6, 13, 0.6),
			CFrame.new(px, topY + 6.5, pz), WOOD_DARK, Enum.Material.Wood)
		makePart(arena, Vector3.new(3.4, 6, 0.3),
			CFrame.new(px, topY + 9.5, pz), padDefs[i].Color, Enum.Material.Fabric)
	end

	for _, dx in ipairs({ -8, 8 }) do
		makePart(arena, Vector3.new(0.6, 6, 0.6),
			CFrame.new(center.X + dx, topY + 3, center.Z + sizeZ / 2 - 1.5),
			WOOD_DARK, Enum.Material.Wood)
	end
	makeSign(arena, CFrame.new(center.X, topY + 6.8, center.Z + sizeZ / 2 - 1.5),
		Vector3.new(20, 2.6, 0.4), Color3.fromRGB(60, 50, 95),
		"PVP ARENA - Final Fantasy Style", Color3.fromRGB(255, 225, 130), Enum.NormalId.Back)

	local leftPos = Vector3.new(center.X - 9, topY + 3.5, center.Z)
	local rightPos = Vector3.new(center.X + 9, topY + 3.5, center.Z)
	local spawns = {
		CFrame.lookAt(leftPos, Vector3.new(rightPos.X, leftPos.Y, rightPos.Z)),
		CFrame.lookAt(rightPos, Vector3.new(leftPos.X, rightPos.Y, leftPos.Z)),
	}

	return pads, Vector3.new(center.X, topY, center.Z), spawns
end

----------------------------------------------------------------------
-- Dungeon garden towers
-- Local space per tower: -Z faces the hub (entrance), +Z is the back.
-- Floor i surface top Y = (i - 1) * FloorHeight + 1.
----------------------------------------------------------------------

local TOWER_COLORS = {
	Color3.fromRGB(94, 204, 92), Color3.fromRGB(80, 180, 245),
	Color3.fromRGB(240, 180, 80), Color3.fromRGB(150, 220, 245),
	Color3.fromRGB(245, 110, 60), Color3.fromRGB(196, 140, 240),
}

local function floorTheme(kind)
	if kind == "Free" then
		return {
			Wall = STONE, Trim = WOOD, Gate = Color3.fromRGB(140, 175, 140),
			Surface = GRASS, SurfaceMaterial = Enum.Material.Grass,
		}
	end
	local slime = Config.SlimeTypes[kind]
	local theme = {
		Wall = STONE:Lerp(slime.Color, 0.16),
		Trim = slime.AccentColor,
		Gate = slime.Color,
	}
	if kind == "Forest" then
		theme.Surface = Color3.fromRGB(80, 160, 76)
		theme.SurfaceMaterial = Enum.Material.Grass
	elseif kind == "Aqua" then
		theme.Surface = Color3.fromRGB(225, 205, 160)
		theme.SurfaceMaterial = Enum.Material.Sand
	elseif kind == "Desert" then
		theme.Surface = Color3.fromRGB(228, 196, 138)
		theme.SurfaceMaterial = Enum.Material.Sand
	elseif kind == "Frost" then
		theme.Surface = Color3.fromRGB(230, 243, 252)
		theme.SurfaceMaterial = Enum.Material.Snow
	elseif kind == "Magma" then
		theme.Surface = Color3.fromRGB(72, 60, 60)
		theme.SurfaceMaterial = Enum.Material.Basalt
	elseif kind == "Crystal" then
		theme.Surface = Color3.fromRGB(105, 90, 140)
		theme.SurfaceMaterial = Enum.Material.Slate
	end
	return theme
end

local function buildTower(mapFolder, index)
	local T = Config.Tower
	local F = T.Footprint
	local half = F / 2
	local H = T.FloorHeight
	local wallH = H - 2 -- wall height between slab top and next slab bottom
	local towerColor = TOWER_COLORS[((index - 1) % #TOWER_COLORS) + 1]

	local angle = math.rad((index - 1) * 60)
	local pos = Vector3.new(math.cos(angle) * T.RingRadius, 0, math.sin(angle) * T.RingRadius)
	local towerCF = CFrame.lookAt(pos, Vector3.new(0, 0, 0))

	local model = Instance.new("Model")
	model.Name = "Tower" .. index
	model.Parent = mapFolder

	-- Local-space part helpers (offset is in tower local coordinates).
	local function LP(size, offset, color, material, opts)
		return makePart(model, size, towerCF * CFrame.new(offset), color, material, opts)
	end
	local function LPcf(size, localCF, color, material, opts)
		return makePart(model, size, towerCF * localCF, color, material, opts)
	end
	local function worldPoint(offset)
		return (towerCF * CFrame.new(offset)).Position
	end

	-- Foundation platform + entrance steps + path to hub
	LP(Vector3.new(F + 10, 2, F + 10), Vector3.new(0, -1, 0),
		STONE_DARK, Enum.Material.Slate, { Name = "Foundation" })
	LP(Vector3.new(F + 12, 0.6, F + 12), Vector3.new(0, -0.3, 0),
		STONE, Enum.Material.Slate)
	LP(Vector3.new(11, 0.5, 3), Vector3.new(0, 0.25, -half - 2.5),
		STONE, Enum.Material.Slate, { Name = "EntranceStep" })
	local dirToHub = Vector3.new(-pos.X, 0, -pos.Z).Unit
	makePath(model, worldPoint(Vector3.new(0, 0, -half - 5)),
		dirToHub * (Config.HubRadius - 2), 7)

	-- Banner poles flanking the entrance
	for _, dx in ipairs({ -7.5, 7.5 }) do
		LP(Vector3.new(0.6, 11, 0.6), Vector3.new(dx, 5.5, -half - 4), WOOD_DARK, Enum.Material.Wood)
		LP(Vector3.new(2.8, 5.5, 0.3), Vector3.new(dx, 7.6, -half - 4), towerColor, Enum.Material.Fabric)
		LP(Vector3.new(0.9, 0.9, 0.9), Vector3.new(dx, 11.3, -half - 4), FLAME,
			Enum.Material.Neon, { CanCollide = false })
	end

	-- Owner sign beside the entrance, facing the hub
	for _, dx in ipairs({ 6.5, 13.5 }) do
		LP(Vector3.new(0.5, 5, 0.5), Vector3.new(dx, 2.5, -half - 5.5), WOOD_DARK, Enum.Material.Wood)
	end
	local _, ownerSignLabel = makeSign(model,
		towerCF * CFrame.new(10, 5.4, -half - 5.5),
		Vector3.new(10.5, 2.4, 0.4), WOOD_DARK, "Empty Tower", CREAM, Enum.NormalId.Front)

	-- Window wall run: bottom strip, sill trim, pillars with window gaps, top strip.
	-- (cx, cz) is wall center in local XZ, yaw rotates the run (0 = along X, 90 = along Z).
	local function wallRun(cx, cz, length, yaw, floorY, theme)
		local rot = CFrame.Angles(0, math.rad(yaw), 0)
		local function seg(size, y)
			LPcf(size, CFrame.new(cx, y, cz) * rot, theme.Wall, Enum.Material.Slate)
		end
		seg(Vector3.new(length, 3, 2), floorY + 1.5)
		LPcf(Vector3.new(length, 0.5, 2.5), CFrame.new(cx, floorY + 3.25, cz) * rot,
			theme.Trim, Enum.Material.SmoothPlastic)
		seg(Vector3.new(length, 2.5, 2), floorY + wallH - 1.25)
		local pillars = math.max(1, math.floor(length / 8.5))
		for i = 1, pillars do
			local t = -length / 2 + (length / (pillars + 1)) * i
			local off = Vector3.new(t, 0, 0)
			if yaw ~= 0 then
				off = Vector3.new(0, 0, t)
			end
			LP(Vector3.new(2.2, wallH - 5.5, 2.2),
				Vector3.new(cx + off.X, floorY + 3 + (wallH - 5.5) / 2, cz + off.Z),
				theme.Wall, Enum.Material.Slate)
		end
	end

	-- Torch: bracket + neon flame cube.
	local function torch(offset)
		LP(Vector3.new(0.45, 1.4, 0.45), offset, WOOD_DARK, Enum.Material.Wood,
			{ CanCollide = false })
		LP(Vector3.new(0.8, 0.95, 0.8), offset + Vector3.new(0, 1.1, 0), FLAME,
			Enum.Material.Neon, { CanCollide = false })
	end

	-- Small themed decor helpers (local coords, baseY = floor surface).
	local function pottedPlant(x, z, floorY, leafColor)
		LP(Vector3.new(1.5, 1.2, 1.5), Vector3.new(x, floorY + 0.6, z),
			Color3.fromRGB(180, 100, 70), Enum.Material.SmoothPlastic)
		LP(Vector3.new(1.9, 1.5, 1.9), Vector3.new(x, floorY + 1.9, z),
			leafColor or LEAF, Enum.Material.Grass, { CanCollide = false })
		LP(Vector3.new(1.2, 1.1, 1.2), Vector3.new(x, floorY + 3, z),
			leafColor or LEAF, Enum.Material.Grass, { CanCollide = false })
	end
	local function miniTree(x, z, floorY, leafColor)
		LP(Vector3.new(1, 3, 1), Vector3.new(x, floorY + 1.5, z), WOOD_DARK, Enum.Material.Wood)
		LP(Vector3.new(3.4, 2.2, 3.4), Vector3.new(x, floorY + 4, z),
			leafColor or LEAF, Enum.Material.Grass)
		LP(Vector3.new(2.3, 1.8, 2.3), Vector3.new(x, floorY + 5.8, z),
			leafColor or LEAF, Enum.Material.Grass)
	end
	local function crystalCluster(x, z, floorY, color)
		for j = 1, 3 do
			local h = 2.2 + j * 0.9
			LPcf(Vector3.new(0.9, h, 0.9),
				CFrame.new(x + (j - 2) * 0.9, floorY + h / 2 - 0.3, z + ((j % 2) * 0.8 - 0.4))
					* CFrame.Angles(math.rad((j - 2) * 12), 0, math.rad((2 - j) * 10)),
				color, Enum.Material.Neon, { Transparency = 0.25, CanCollide = false })
		end
	end
	local function mushroom(x, z, floorY, capColor)
		LP(Vector3.new(0.6, 1.3, 0.6), Vector3.new(x, floorY + 0.65, z), CREAM,
			Enum.Material.SmoothPlastic, { CanCollide = false })
		LP(Vector3.new(1.7, 0.7, 1.7), Vector3.new(x, floorY + 1.6, z), capColor,
			Enum.Material.Neon, { CanCollide = false })
	end

	-- Garden surface + themed edge decor for one floor.
	local function buildFloorGarden(kind, floorY, theme)
		-- Surface plate, top exactly at floorY
		LP(Vector3.new(F - 4, 0.3, F - 4), Vector3.new(0, floorY - 0.15, 0),
			theme.Surface, theme.SurfaceMaterial, { Name = "GardenSurface" })

		if kind == "Free" then
			-- Dirt path cross
			LP(Vector3.new(5, 0.12, F - 6), Vector3.new(0, floorY + 0.06, 0),
				DIRT, Enum.Material.Ground, { CanCollide = false })
			LP(Vector3.new(F - 6, 0.12, 5), Vector3.new(0, floorY + 0.06, 0),
				DIRT, Enum.Material.Ground, { CanCollide = false })
			miniTree(-13.5, 13.5, floorY, LEAF)
			miniTree(13.5, 13.5, floorY, LEAF)
			pottedPlant(-14, -14, floorY)
			pottedPlant(14, -14, floorY)
			for i = 1, 8 do -- flowers near edges
				local fx = math.random(-15, 15)
				local fz = (i % 2 == 0) and math.random(10, 15) or math.random(-15, -10)
				LP(Vector3.new(0.7, 0.5, 0.7), Vector3.new(fx, floorY + 0.55, fz),
					Color3.fromRGB(240, 120, 160), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
				LP(Vector3.new(0.22, 0.7, 0.22), Vector3.new(fx, floorY + 0.35, fz),
					LEAF, Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		elseif kind == "Forest" then
			miniTree(-13.5, 13.5, floorY, Color3.fromRGB(46, 110, 52))
			miniTree(13.5, 13.5, floorY, Color3.fromRGB(64, 150, 70))
			miniTree(-14, -6, floorY, Color3.fromRGB(80, 170, 80))
			pottedPlant(14, -14, floorY)
			mushroom(14, 6, floorY, Color3.fromRGB(220, 80, 80))
			mushroom(-14, 6, floorY, Color3.fromRGB(240, 160, 80))
		elseif kind == "Aqua" then
			-- Shallow pond in the middle, sand rim from surface plate
			LP(Vector3.new(24, 0.5, 24), Vector3.new(0, floorY + 0.05, 1),
				Color3.fromRGB(70, 175, 235), Enum.Material.Glass,
				{ Transparency = 0.4, CanCollide = false, Name = "Pond" })
			for i = 1, 6 do -- lily pads
				LP(Vector3.new(1.8, 0.18, 1.8),
					Vector3.new(math.random(-9, 9), floorY + 0.38, 1 + math.random(-9, 9)),
					Color3.fromRGB(70, 175, 95), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
			for _, rx in ipairs({ -14.5, 14.5 }) do -- reeds at back corners
				for j = 1, 4 do
					local h = 3 + math.random(0, 15) / 10
					LP(Vector3.new(0.3, h, 0.3),
						Vector3.new(rx + math.random(-10, 10) / 10, floorY + h / 2, 14.5),
						Color3.fromRGB(70, 170, 110), Enum.Material.SmoothPlastic,
						{ CanCollide = false })
					LP(Vector3.new(0.45, 0.9, 0.45),
						Vector3.new(rx, floorY + h + 0.3, 14.5),
						Color3.fromRGB(120, 85, 50), Enum.Material.SmoothPlastic,
						{ CanCollide = false })
				end
			end
			LP(Vector3.new(2.2, 1.6, 2.2), Vector3.new(-14, floorY + 0.8, -14),
				Color3.fromRGB(255, 150, 170), Enum.Material.SmoothPlastic) -- coral
			LP(Vector3.new(1.6, 2.4, 1.6), Vector3.new(14, floorY + 1.2, -14),
				Color3.fromRGB(255, 170, 110), Enum.Material.SmoothPlastic)
		elseif kind == "Desert" then
			for _, spot in ipairs({ { -14, 13 }, { 14, 13 }, { -14, -13 } }) do
				local cx, cz = spot[1], spot[2]
				LP(Vector3.new(1.5, 4.6, 1.5), Vector3.new(cx, floorY + 2.3, cz),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
				LP(Vector3.new(1.4, 0.9, 0.9), Vector3.new(cx + 1.1, floorY + 2.9, cz),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
				LP(Vector3.new(0.9, 1.8, 0.9), Vector3.new(cx + 1.7, floorY + 3.8, cz),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
			end
			pottedPlant(14, -14, floorY, Color3.fromRGB(120, 190, 110))
			LP(Vector3.new(2.6, 1.6, 2.2), Vector3.new(0, floorY + 0.8, 14.5),
				Color3.fromRGB(190, 120, 70), Enum.Material.Slate)
		elseif kind == "Frost" then
			for _, spot in ipairs({ { -14, 13 }, { 14, 13 } }) do
				local cx, cz = spot[1], spot[2]
				LP(Vector3.new(1, 2.4, 1), Vector3.new(cx, floorY + 1.2, cz),
					WOOD_DARK, Enum.Material.Wood)
				LP(Vector3.new(3.6, 1.8, 3.6), Vector3.new(cx, floorY + 3.2, cz),
					Color3.fromRGB(45, 110, 80), Enum.Material.Grass)
				LP(Vector3.new(2.5, 1.6, 2.5), Vector3.new(cx, floorY + 4.8, cz),
					Color3.fromRGB(45, 110, 80), Enum.Material.Grass)
				LP(Vector3.new(1.6, 0.5, 1.6), Vector3.new(cx, floorY + 5.8, cz),
					WHITE, Enum.Material.Snow, { CanCollide = false })
			end
			crystalCluster(-14, -13, floorY, Color3.fromRGB(160, 220, 250))
			crystalCluster(14, -13, floorY, Color3.fromRGB(190, 235, 255))
		elseif kind == "Magma" then
			-- Neon lava crack strips
			for i = 1, 5 do
				LPcf(Vector3.new(math.random(7, 13), 0.14, 0.9),
					CFrame.new(math.random(-10, 10), floorY + 0.07, math.random(-11, 12))
						* CFrame.Angles(0, math.rad(math.random(0, 180)), 0),
					Color3.fromRGB(240, 100, 40), Enum.Material.Neon, { CanCollide = false })
			end
			crystalCluster(-14, 13, floorY, Color3.fromRGB(255, 170, 40))
			crystalCluster(14, 13, floorY, Color3.fromRGB(240, 110, 50))
			LP(Vector3.new(2.8, 2.2, 2.8), Vector3.new(-14, floorY + 1.1, -13),
				Color3.fromRGB(45, 40, 42), Enum.Material.Basalt)
			LP(Vector3.new(2.2, 1.6, 2.2), Vector3.new(14, floorY + 0.8, -13),
				Color3.fromRGB(45, 40, 42), Enum.Material.Basalt)
		elseif kind == "Crystal" then
			crystalCluster(-14, 13, floorY, Color3.fromRGB(190, 130, 245))
			crystalCluster(14, 13, floorY, Color3.fromRGB(140, 220, 255))
			crystalCluster(-14, -13, floorY, Color3.fromRGB(150, 120, 250))
			mushroom(14, -13, floorY, Color3.fromRGB(190, 130, 245))
			mushroom(13, 4, floorY, Color3.fromRGB(140, 220, 255))
		end

		-- Vines hanging on the back wall (all floors, dungeon-garden feel)
		for i = 1, 6 do
			local vx = -14 + i * 4.6 + math.random(-10, 10) / 10
			local vlen = math.random(25, 50) / 10
			LP(Vector3.new(0.55, vlen, 0.55),
				Vector3.new(vx, floorY + wallH - vlen / 2, half - 2.3),
				Color3.fromRGB(60, 140, 70), Enum.Material.Grass, { CanCollide = false })
			LP(Vector3.new(0.9, 0.7, 0.9),
				Vector3.new(vx, floorY + wallH - vlen - 0.2, half - 2.3),
				LEAF, Enum.Material.Grass, { CanCollide = false })
		end
	end

	local floors = {}
	for i = 1, Config.TotalFloors do
		local kind = Config.FloorKind(i)
		local name = Config.FloorName(i)
		local theme = floorTheme(kind)
		local floorY = (i - 1) * H + 1

		-- Floor slab (top at floorY) with trim edge
		LP(Vector3.new(F, 2, F), Vector3.new(0, floorY - 1, 0),
			STONE_DARK, Enum.Material.Slate, { Name = "Floor" .. i .. "Slab" })
		LP(Vector3.new(F + 1.2, 0.7, F + 1.2), Vector3.new(0, floorY - 1.65, 0),
			theme.Trim, Enum.Material.SmoothPlastic)

		buildFloorGarden(kind, floorY, theme)

		-- Corner pillars: base, shaft, capital
		for _, sx in ipairs({ -1, 1 }) do
			for _, sz in ipairs({ -1, 1 }) do
				local px, pz = sx * (half - 1.5), sz * (half - 1.5)
				LP(Vector3.new(3.8, 1.5, 3.8), Vector3.new(px, floorY + 0.75, pz),
					STONE_DARK, Enum.Material.Slate)
				LP(Vector3.new(3, wallH - 2.7, 3),
					Vector3.new(px, floorY + 1.5 + (wallH - 2.7) / 2, pz),
					theme.Wall, Enum.Material.Slate)
				LP(Vector3.new(3.8, 1.2, 3.8), Vector3.new(px, floorY + wallH - 0.6, pz),
					theme.Trim, Enum.Material.SmoothPlastic)
			end
		end

		-- Walls: back + sides full window runs, front split around the arch
		wallRun(0, half - 1, F - 5, 0, floorY, theme)
		wallRun(-(half - 1), 0, F - 5, 90, floorY, theme)
		wallRun(half - 1, 0, F - 5, 90, floorY, theme)
		local frontRunLen = (F - 5) / 2 - 4
		local frontRunCenter = 4 + frontRunLen / 2
		wallRun(-frontRunCenter, -(half - 1), frontRunLen, 0, floorY, theme)
		wallRun(frontRunCenter, -(half - 1), frontRunLen, 0, floorY, theme)

		-- Arch: pillars, lintel, fill above, floor-name plaque
		for _, dx in ipairs({ -4.75, 4.75 }) do
			LP(Vector3.new(1.5, 8, 2.6), Vector3.new(dx, floorY + 4, -(half - 1)),
				theme.Trim, Enum.Material.SmoothPlastic)
		end
		LP(Vector3.new(11, 1.5, 2.8), Vector3.new(0, floorY + 8.75, -(half - 1)),
			theme.Trim, Enum.Material.SmoothPlastic)
		LP(Vector3.new(8, wallH - 9.5, 2), Vector3.new(0, floorY + 9.5 + (wallH - 9.5) / 2, -(half - 1)),
			theme.Wall, Enum.Material.Slate)
		makeSign(model, towerCF * CFrame.new(0, floorY + 8.75, -(half + 0.55)),
			Vector3.new(10.6, 1.45, 0.3), WOOD_DARK, name,
			Color3.fromRGB(255, 225, 130), Enum.NormalId.Front)

		-- Gate barrier filling the arch (PlayerManager hides it on unlock)
		local gate = LP(Vector3.new(8, 8, 0.6), Vector3.new(0, floorY + 4, -(half - 1)),
			theme.Gate, Enum.Material.Neon,
			{ Name = "Gate" .. i, Transparency = 0.45, CanCollide = true })

		-- Lock sign beside the arch
		local _, lockLabel = makeSign(model,
			towerCF * CFrame.new(10.25, floorY + 5.6, -(half + 0.25)),
			Vector3.new(8.6, 2.3, 0.35), Color3.fromRGB(60, 50, 55), "LOCKED",
			Color3.fromRGB(255, 200, 90), Enum.NormalId.Front)

		-- Deposit pedestal just inside the arch
		local pedestal = LP(Vector3.new(1.7, 1.5, 1.7),
			Vector3.new(5.5, floorY + 0.75, -half + 4.5), STONE_DARK, Enum.Material.Slate,
			{ Name = "DepositPedestal" })
		LP(Vector3.new(1.2, 0.8, 1.2), Vector3.new(5.5, floorY + 1.9, -half + 4.5),
			theme.Gate, Enum.Material.Neon, { Transparency = 0.15, CanCollide = false })
		local depositPrompt = makePrompt(pedestal, "Deposit Slimes", name, 12)

		-- Torches: arch pillars + back wall
		torch(Vector3.new(-4.75, floorY + 6.2, -(half + 0.6)))
		torch(Vector3.new(4.75, floorY + 6.2, -(half + 0.6)))
		torch(Vector3.new(-10, floorY + 6.2, half - 2.4))
		torch(Vector3.new(10, floorY + 6.2, half - 2.4))

		floors[i] = {
			Index = i,
			Kind = kind,
			Name = name,
			Center = worldPoint(Vector3.new(0, floorY, 0)),
			Size = Vector3.new(30, 0, 30),
			DepositPrompt = depositPrompt,
			Gate = gate,
			LockLabel = lockLabel,
			TeleportCFrame = towerCF * CFrame.new(0, floorY + 3, -half + 7)
				* CFrame.Angles(0, math.rad(180), 0),
		}
	end

	-- Roof: stacked shrinking slabs, flag pole, banner flag, glowing orb
	local roofBaseY = Config.TotalFloors * H -- first roof slab sits flush on wall tops
	local roofSizes = { F + 3, F - 5, F - 13, F - 21, F - 29 }
	for i, s in ipairs(roofSizes) do
		local color = (i % 2 == 1) and Color3.fromRGB(90, 70, 120) or STONE_DARK
		LP(Vector3.new(s, 2, s), Vector3.new(0, roofBaseY + (i - 1) * 2, 0),
			color, Enum.Material.Slate)
	end
	local roofTopY = roofBaseY + #roofSizes * 2
	LP(Vector3.new(0.55, 9, 0.55), Vector3.new(0, roofTopY + 4, 0), WOOD_DARK, Enum.Material.Wood)
	LP(Vector3.new(4.6, 2.6, 0.3), Vector3.new(2.55, roofTopY + 7, 0), towerColor, Enum.Material.Fabric)
	LP(Vector3.new(1.7, 1.7, 1.7), Vector3.new(0, roofTopY + 9.2, 0), towerColor,
		Enum.Material.Neon, { CanCollide = false, Name = "RoofOrb" })

	local spawnCF = towerCF * CFrame.new(0, 3, -half - 11)
		* CFrame.Angles(0, math.rad(180), 0) -- in front of entrance, facing tower

	return {
		Index = index,
		Model = model,
		OwnerSignLabel = ownerSignLabel,
		SpawnCFrame = spawnCF,
		Floors = floors,
	}
end

----------------------------------------------------------------------
-- Wild biomes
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

decorBuilders.Forest = function(parent, biome)
	for _ = 1, 14 do
		makeTree(parent, scatterPos(biome, 12), math.random(80, 140) / 100, biome.DecorColor)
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
	for _ = 1, 6 do -- mushrooms
		local pos = scatterPos(biome, 9)
		makePart(parent, Vector3.new(0.7, 1.4, 0.7), CFrame.new(pos + Vector3.new(0, 0.7, 0)),
			CREAM, Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(parent, Vector3.new(1.9, 0.8, 1.9), CFrame.new(pos + Vector3.new(0, 1.7, 0)),
			Color3.fromRGB(220, 80, 80), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

decorBuilders.Aqua = function(parent, biome)
	-- Big shallow lagoon in the middle (visual; slimes hop around it)
	makeDisc(parent, 95, 0.5, CFrame.new(biome.Center + Vector3.new(0, 0.1, 0)),
		Color3.fromRGB(70, 175, 235), Enum.Material.Glass,
		{ Transparency = 0.4, CanCollide = false, Name = "Lagoon" })
	makeDisc(parent, 70, 0.55, CFrame.new(biome.Center + Vector3.new(6, 0.12, -4)),
		Color3.fromRGB(110, 205, 245), Enum.Material.Glass,
		{ Transparency = 0.45, CanCollide = false })
	-- Lily pads on the water
	for _ = 1, 16 do
		local a = math.rad(math.random(0, 360))
		local d = math.random(8, 42)
		local pos = biome.Center + Vector3.new(math.cos(a) * d, 0.45, math.sin(a) * d)
		makePart(parent, Vector3.new(2.4, 0.25, 2.4), CFrame.new(pos),
			Color3.fromRGB(70, 175, 95), Enum.Material.SmoothPlastic, { CanCollide = false })
		if math.random() < 0.4 then
			makePart(parent, Vector3.new(0.9, 0.6, 0.9), CFrame.new(pos + Vector3.new(0, 0.45, 0)),
				biome.AccentColor, Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
	-- Reeds around the shore
	for _ = 1, 18 do
		local a = math.rad(math.random(0, 360))
		local d = math.random(46, 56)
		local pos = biome.Center + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local h = math.random(35, 55) / 10
		makePart(parent, Vector3.new(0.35, h, 0.35), CFrame.new(pos + Vector3.new(0, h / 2, 0)),
			Color3.fromRGB(70, 170, 110), Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(parent, Vector3.new(0.55, 1.1, 0.55), CFrame.new(pos + Vector3.new(0, h + 0.4, 0)),
			Color3.fromRGB(120, 85, 50), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	-- Coral cubes on the sand rim
	local coralColors = { Color3.fromRGB(255, 150, 170), Color3.fromRGB(255, 170, 110),
		Color3.fromRGB(200, 140, 240) }
	for _ = 1, 12 do
		local pos = scatterPos(biome, 14)
		local s = math.random(12, 26) / 10
		makePart(parent, Vector3.new(s, s * 0.9, s),
			CFrame.new(pos + Vector3.new(0, s * 0.45, 0))
				* CFrame.Angles(0, math.rad(math.random(0, 360)), 0),
			coralColors[math.random(1, #coralColors)], Enum.Material.SmoothPlastic)
		makePart(parent, Vector3.new(s * 0.6, s * 1.1, s * 0.6),
			CFrame.new(pos + Vector3.new(s * 0.7, s * 0.55, 0.4)),
			coralColors[math.random(1, #coralColors)], Enum.Material.SmoothPlastic)
	end
	-- Floating bubble cubes
	for _ = 1, 14 do
		local pos = scatterPos(biome, 16)
		local s = math.random(6, 14) / 10
		makePart(parent, Vector3.new(s, s, s),
			CFrame.new(pos + Vector3.new(0, math.random(30, 80) / 10, 0)),
			Color3.fromRGB(190, 230, 255), Enum.Material.Glass,
			{ Transparency = 0.55, CanCollide = false })
	end
	-- Palm-ish trees: leaning trunk segments + leaf cubes
	for _ = 1, 8 do
		local pos = scatterPos(biome, 16)
		local lean = math.rad(math.random(-16, 16))
		local topPos = pos
		for seg = 1, 4 do
			topPos = pos + Vector3.new(math.sin(lean) * seg * 2.2, seg * 2.2, 0)
			makePart(parent, Vector3.new(1.3, 2.6, 1.3),
				CFrame.new(topPos) * CFrame.Angles(0, 0, lean),
				Color3.fromRGB(170, 135, 90), Enum.Material.Wood)
		end
		local crown = topPos + Vector3.new(0, 2, 0)
		makePart(parent, Vector3.new(6, 1.2, 6), CFrame.new(crown),
			Color3.fromRGB(70, 185, 100), Enum.Material.Grass)
		makePart(parent, Vector3.new(4, 1.1, 4), CFrame.new(crown + Vector3.new(0, 1.1, 0)),
			Color3.fromRGB(85, 200, 115), Enum.Material.Grass)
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

	local function subFolder(name)
		local folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = mapFolder
		return folder
	end

	-- Safety baseplate (top at y = -0.5) so nobody falls into the void
	makePart(mapFolder, Vector3.new(1000, 1, 1000), CFrame.new(0, -1, 0),
		Color3.fromRGB(110, 165, 100), Enum.Material.Grass, { Name = "Baseplate" })

	buildHub(mapFolder)
	local shopPrompt = buildShop(mapFolder)
	local battlePads, arenaCenter, arenaSpawns = buildArena(mapFolder)

	local towersFolder = subFolder("Towers")
	local towers = {}
	for i = 1, Config.Tower.Count do
		towers[i] = buildTower(towersFolder, i)
	end

	local biomesFolder = subFolder("Biomes")
	for _, biome in ipairs(Config.Biomes) do
		buildBiome(biomesFolder, biome)
	end

	return {
		ShopPrompt = shopPrompt,
		BattlePads = battlePads,
		ArenaCenter = arenaCenter,
		ArenaSpawns = arenaSpawns,
		HubSpawn = Config.HubSpawn,
		Towers = towers,
	}
end

return MapBuilder
