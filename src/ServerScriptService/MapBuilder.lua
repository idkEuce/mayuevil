-- MapBuilder.lua
-- Builds the Slime Ranch continent: flat organic noise-blended biomes
-- (Forest/Swamp/Aqua/Tundra/Desert) around a central garden with the
-- Slime Exchange building (buy/sell/synthesize), PvP arena, and six
-- player dungeon-garden towers. One hedge-ring entrance per biome.
-- Returns references other systems need.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Config"))

local MapBuilder = {}

local PartCount = 0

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
	PartCount = PartCount + 1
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

-- Deterministic decor RNG (local, does not seed the global math.random).
local rng = Random.new(20261219)
local function rnd(a, b)
	if a == nil then
		return rng:NextNumber()
	elseif b == nil then
		return rng:NextInteger(1, a)
	end
	return rng:NextInteger(a, b)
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
	local rot = CFrame.Angles(0, math.rad(rnd(0, 3) * 15), 0)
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
	local rot = CFrame.Angles(0, math.rad(rnd(0, 360)), 0)
	makePart(parent, Vector3.new(3, 2, 2.6) * scale,
		CFrame.new(basePos + Vector3.new(0, scale, 0)) * rot,
		color or ROCK, Enum.Material.Slate)
	makePart(parent, Vector3.new(1.8, 1.4, 1.6) * scale,
		CFrame.new(basePos + Vector3.new(1.4 * scale, 0.7 * scale, 0.6 * scale)) * rot,
		color or ROCK, Enum.Material.Slate)
end

----------------------------------------------------------------------
-- Continent ground: flat, organic noise-blended biomes (Ant Evolution style)
-- Tile grid with horizontal run merging so part count stays sane.
----------------------------------------------------------------------

local SAND_SHORE = Color3.fromRGB(232, 214, 170)

local function buildContinent(mapFolder)
	local folder = Instance.new("Folder")
	folder.Name = "Continent"
	folder.Parent = mapFolder

	-- Ocean disc (walkable, so nobody soft-locks) + dark safety baseplate
	makeDisc(folder, 1900, 2, CFrame.new(0, -3.2, 0),
		Color3.fromRGB(35, 95, 165), Enum.Material.SmoothPlastic,
		{ Name = "Ocean", Transparency = 0.25 })
	makePart(folder, Vector3.new(2000, 1, 2000), CFrame.new(0, -8.5, 0),
		Color3.fromRGB(25, 45, 70), Enum.Material.SmoothPlastic, { Name = "Baseplate" })

	local tile = 16
	for z = -640, 640, tile do
		local runKey, runColor, runMaterial, runStartX, runEndX = nil, nil, nil, nil, nil
		local function flushRun()
			if runKey then
				local length = runEndX - runStartX + tile
				makePart(folder, Vector3.new(length, 3, tile),
					CFrame.new((runStartX + runEndX) / 2, -1.5, z),
					runColor, runMaterial, { Name = "GroundTile" })
				runKey = nil
			end
		end
		for x = -640, 640, tile do
			local best, second, blend = Config.BiomeBlend(x, z)
			local key, color, material = nil, nil, nil
			if best and best ~= "Hub" then
				local biome = Config.BiomeById[best]
				color = biome.GroundColor
				material = biome.GroundMaterial
				if second and blend > 0 then
					local q = math.floor(blend * 8 + 0.5) / 8 -- quantize for merging
					if q > 0 then
						color = color:Lerp(Config.BiomeById[second].GroundColor, q)
					end
				end
				local distOrigin = math.sqrt(x * x + z * z)
				if distOrigin > Config.ContinentRadiusAt(math.atan2(z, x)) - 30 then
					color = color:Lerp(SAND_SHORE, 0.6)
				end
				key = string.format("%.4f,%.4f,%.4f|%s",
					color.R, color.G, color.B, tostring(material))
			end
			if key ~= runKey then
				flushRun()
				if key then
					runKey, runColor, runMaterial = key, color, material
					runStartX = x
				end
			end
			runEndX = x
		end
		flushRun()
	end
	return folder
end

----------------------------------------------------------------------
-- Garden area: ground discs, hedge ring with one entrance per biome
----------------------------------------------------------------------

-- Distance from point to the entrance path ray of each biome.
local function nearEntrancePath(x, z, clearance)
	for _, biome in ipairs(Config.Biomes) do
		local a = math.rad(biome.Angle)
		local dx, dz = math.cos(a), math.sin(a)
		local proj = x * dx + z * dz
		if proj > 40 then
			local perp = math.abs(-dz * x + dx * z)
			if perp < clearance then
				return true
			end
		end
	end
	return false
end

local function buildGarden(mapFolder)
	local folder = Instance.new("Folder")
	folder.Name = "Garden"
	folder.Parent = mapFolder
	local R = Config.GardenRadius

	-- Garden ground disc (top y=0.05) + inner plaza disc
	makeDisc(folder, (R + 6) * 2, 1, CFrame.new(0, -0.45, 0),
		Color3.fromRGB(112, 178, 96), Enum.Material.Grass, { Name = "GardenGround" })
	makeDisc(folder, 116, 0.4, CFrame.new(0, 0, 0),
		CREAM, Enum.Material.SmoothPlastic, { Name = "Plaza" })

	-- Biome entrance paths: plaza edge -> (bend around tower if needed) -> gate -> biome center
	for _, biome in ipairs(Config.Biomes) do
		local a = math.rad(biome.Angle)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local points = { dir * 46 }
		-- Towers sit at ring 118, angles 0/60/.../300; bend if path would clip one.
		local nearestTowerAngle = math.floor(biome.Angle / 60 + 0.5) * 60
		local offset = biome.Angle - nearestTowerAngle
		if math.abs(offset) < 10 then
			local bendAngle = math.rad(biome.Angle + (offset >= 0 and 14 or -14))
			table.insert(points, Vector3.new(math.cos(bendAngle), 0, math.sin(bendAngle)) * 118)
		end
		table.insert(points, dir * R)
		table.insert(points, biome.Center)
		for i = 1, #points - 1 do
			local fromPos, toPos = points[i], points[i + 1]
			local mid = (fromPos + toPos) / 2
			local length = (toPos - fromPos).Magnitude
			local cf = CFrame.lookAt(Vector3.new(mid.X, -0.03, mid.Z),
				Vector3.new(toPos.X, -0.03, toPos.Z))
			makePart(folder, Vector3.new(11, 0.3, length), cf, DIRT, Enum.Material.Ground,
				{ Name = biome.Id .. "Path", CanCollide = false })
		end
	end

	-- Hedge ring with gaps at biome entrances
	local hedgeDark = Color3.fromRGB(42, 105, 52)
	local hedgeLight = Color3.fromRGB(70, 150, 72)
	local gapHalfAngle = math.atan(13 / R)
	local step = 7 / R
	local segIndex = 0
	local angle = 0
	while angle < math.pi * 2 do
		segIndex = segIndex + 1
		local inGap = false
		for _, biome in ipairs(Config.Biomes) do
			local diff = math.abs(angle - math.rad(biome.Angle)) % (math.pi * 2)
			if diff > math.pi then
				diff = math.pi * 2 - diff
			end
			if diff < gapHalfAngle then
				inGap = true
				break
			end
		end
		if not inGap then
			local pos = Vector3.new(math.cos(angle) * R, 0, math.sin(angle) * R)
			local cf = CFrame.lookAt(Vector3.new(pos.X, 2.5, pos.Z), Vector3.new(0, 2.5, 0))
			makePart(folder, Vector3.new(7.4, 5, 3.4), cf, hedgeDark, Enum.Material.Grass,
				{ Name = "Hedge" })
			-- Invisible wall so the hedge cannot be jumped (one entrance per biome).
			makePart(folder, Vector3.new(7.4, 14, 3.4),
				CFrame.lookAt(Vector3.new(pos.X, 7, pos.Z), Vector3.new(0, 7, 0)),
				hedgeDark, Enum.Material.SmoothPlastic,
				{ Name = "GardenWall", Transparency = 1 })
			if segIndex % 2 == 0 then
				makePart(folder, Vector3.new(7.4, 1, 3.7),
					CFrame.lookAt(Vector3.new(pos.X, 5.4, pos.Z), Vector3.new(0, 5.4, 0)),
					hedgeLight, Enum.Material.Grass, { CanCollide = false })
			end
			if rnd() < 0.14 then
				makePart(folder, Vector3.new(0.85, 0.6, 0.85),
					CFrame.new(pos + Vector3.new(0, 5.6, 0)),
					Color3.fromRGB(240, 120, 160), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
		end
		angle = angle + step
	end

	-- Entrance gates: pillars, lintel, biome sign, banners, torches
	for _, biome in ipairs(Config.Biomes) do
		local a = math.rad(biome.Angle)
		local gatePos = Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)
		local gateCF = CFrame.lookAt(gatePos, Vector3.new(0, 0, 0)) -- -Z faces garden
		local function GP(size, offset, color, material, opts)
			return makePart(folder, size, gateCF * CFrame.new(offset), color, material, opts)
		end
		for _, dx in ipairs({ -7, 7 }) do
			GP(Vector3.new(2.6, 11, 2.6), Vector3.new(dx, 5.5, 0), STONE, Enum.Material.Slate)
			GP(Vector3.new(3.4, 1.2, 3.4), Vector3.new(dx, 11.4, 0), STONE_DARK, Enum.Material.Slate)
			GP(Vector3.new(3.4, 1.4, 3.4), Vector3.new(dx, 0.7, 0), STONE_DARK, Enum.Material.Slate)
			-- banner + torch on garden side
			GP(Vector3.new(2.4, 4.6, 0.3), Vector3.new(dx, 7.4, -1.55),
				biome.AccentColor, Enum.Material.Fabric)
			GP(Vector3.new(0.45, 1.4, 0.45), Vector3.new(dx, 5.6, -1.7),
				WOOD_DARK, Enum.Material.Wood, { CanCollide = false })
			GP(Vector3.new(0.85, 1, 0.85), Vector3.new(dx, 6.8, -1.7),
				FLAME, Enum.Material.Neon, { CanCollide = false })
		end
		GP(Vector3.new(17.5, 2, 3.2), Vector3.new(0, 11.8, 0), WOOD_DARK, Enum.Material.Wood)
		GP(Vector3.new(3, 1.6, 3), Vector3.new(0, 13.5, 0),
			biome.AccentColor, Enum.Material.Neon, { CanCollide = false })
		makeSign(folder, gateCF * CFrame.new(0, 9.6, -1.75),
			Vector3.new(15, 2.8, 0.4), WOOD_DARK, biome.Name, CREAM, Enum.NormalId.Front)
	end

	-- Garden trees + flowers between towers (clear of paths and arena)
	for i = 0, 11 do
		local a = math.rad(i * 30 + 15)
		local pos = Vector3.new(math.cos(a) * 152, 0, math.sin(a) * 152)
		if not nearEntrancePath(pos.X, pos.Z, 16) then
			makeTree(folder, pos, rnd(90, 125) / 100, LEAF)
		end
	end
	local placed = 0
	local tries = 0
	while placed < 26 and tries < 160 do
		tries = tries + 1
		local a = math.rad(rnd(0, 360))
		local d = rnd(64, 166)
		local pos = Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local nearTower = false
		for t = 0, 5 do
			local ta = math.rad(t * 60)
			local tp = Vector3.new(math.cos(ta) * Config.Tower.RingRadius, 0,
				math.sin(ta) * Config.Tower.RingRadius)
			if (pos - tp).Magnitude < 34 then
				nearTower = true
				break
			end
		end
		if not nearTower and not nearEntrancePath(pos.X, pos.Z, 9)
			and (pos - Config.ArenaCenter).Magnitude > 42 then
			placed = placed + 1
			makePart(folder, Vector3.new(0.25, 1, 0.25), CFrame.new(pos + Vector3.new(0, 0.55, 0)),
				LEAF, Enum.Material.SmoothPlastic, { CanCollide = false })
			local petalColors = { Color3.fromRGB(240, 120, 160), Color3.fromRGB(250, 210, 80),
				Color3.fromRGB(170, 130, 240), WHITE }
			makePart(folder, Vector3.new(0.85, 0.55, 0.85),
				CFrame.new(pos + Vector3.new(0, 1.3, 0)),
				petalColors[rnd(1, #petalColors)], Enum.Material.SmoothPlastic,
				{ CanCollide = false })
		end
	end
	return folder
end

----------------------------------------------------------------------
-- Central building: Slime Exchange (buy / sell / synthesize)
----------------------------------------------------------------------

-- Blocky NPC facing lookTarget (XZ). baseY = floor surface.
local function makeNPC(parent, name, pos, lookTarget, shirt, pants, hatColor, pointyHat)
	local npc = Instance.new("Model")
	npc.Name = name
	npc.Parent = parent
	local cf = CFrame.lookAt(pos, Vector3.new(lookTarget.X, pos.Y, lookTarget.Z))
	local skin = Color3.fromRGB(240, 195, 150)
	local function NP(size, offset, color, material, opts)
		return makePart(npc, size, cf * CFrame.new(offset), color, material, opts)
	end
	for _, dx in ipairs({ -0.55, 0.55 }) do
		NP(Vector3.new(0.9, 2, 0.9), Vector3.new(dx, 1, 0), pants, Enum.Material.SmoothPlastic)
		NP(Vector3.new(0.7, 2.4, 0.7), Vector3.new(dx * 2.6, 3.4, 0), shirt,
			Enum.Material.SmoothPlastic)
	end
	NP(Vector3.new(2.2, 2.6, 1.1), Vector3.new(0, 3.3, 0), shirt, Enum.Material.SmoothPlastic)
	NP(Vector3.new(1.7, 1.7, 1.7), Vector3.new(0, 5.5, 0), skin, Enum.Material.SmoothPlastic)
	for _, dx in ipairs({ -0.4, 0.4 }) do
		NP(Vector3.new(0.28, 0.4, 0.1), Vector3.new(dx, 5.7, -0.88), BLACK,
			Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	NP(Vector3.new(0.7, 0.16, 0.1), Vector3.new(0, 5.1, -0.88), BLACK,
		Enum.Material.SmoothPlastic, { CanCollide = false })
	if pointyHat then
		NP(Vector3.new(2.9, 0.25, 2.9), Vector3.new(0, 6.45, 0), hatColor,
			Enum.Material.SmoothPlastic)
		NP(Vector3.new(1.7, 1.4, 1.7), Vector3.new(0, 7.2, 0), hatColor,
			Enum.Material.SmoothPlastic)
		NP(Vector3.new(1.05, 1.3, 1.05), Vector3.new(0, 8.4, 0), hatColor,
			Enum.Material.SmoothPlastic)
		NP(Vector3.new(0.5, 1, 0.5), Vector3.new(0, 9.5, 0), hatColor,
			Enum.Material.SmoothPlastic)
	else
		NP(Vector3.new(2.8, 0.25, 2.8), Vector3.new(0, 6.45, 0), hatColor,
			Enum.Material.SmoothPlastic)
		NP(Vector3.new(1.6, 0.8, 1.6), Vector3.new(0, 6.95, 0), hatColor,
			Enum.Material.SmoothPlastic)
	end
	return npc
end

local function buildExchange(mapFolder)
	local folder = Instance.new("Folder")
	folder.Name = "Exchange"
	folder.Parent = mapFolder
	local center = Config.BuildingCenter -- (0, 0, 8)
	local topY = 1 -- platform top

	-- Circular platform + south steps + rug
	makeDisc(folder, 68, 2, CFrame.new(center.X, 0, center.Z),
		Color3.fromRGB(196, 182, 160), Enum.Material.Slate, { Name = "ExchangePlatform" })
	makeDisc(folder, 70, 0.7, CFrame.new(center.X, -0.65, center.Z),
		STONE_DARK, Enum.Material.Slate)
	for i = 1, 3 do
		makePart(folder, Vector3.new(15, 0.5, 2.6),
			CFrame.new(center.X, topY - i * 0.28, center.Z + 34 + i * 2.2),
			STONE, Enum.Material.Slate)
	end
	makeDisc(folder, 30, 0.16, CFrame.new(center.X, topY + 0.08, center.Z),
		Color3.fromRGB(150, 70, 90), Enum.Material.Fabric, { CanCollide = false })

	-- 8 pillars + stacked-disc cone roof + finial
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local px = center.X + math.cos(a) * 28
		local pz = center.Z + math.sin(a) * 28
		makePart(folder, Vector3.new(2.6, 14, 2.6), CFrame.new(px, topY + 7, pz),
			STONE, Enum.Material.Slate)
		makePart(folder, Vector3.new(3.6, 1.2, 3.6), CFrame.new(px, topY + 0.6, pz),
			STONE_DARK, Enum.Material.Slate)
		makePart(folder, Vector3.new(3.6, 1.2, 3.6), CFrame.new(px, topY + 13.6, pz),
			Color3.fromRGB(150, 70, 90), Enum.Material.SmoothPlastic)
	end
	local roofDiameters = { 66, 54, 42, 30, 18 }
	for i, d in ipairs(roofDiameters) do
		local color = (i % 2 == 1) and Color3.fromRGB(165, 75, 80) or Color3.fromRGB(120, 60, 95)
		makeDisc(folder, d, 2.1, CFrame.new(center.X, topY + 14.6 + (i - 1) * 2.1, center.Z),
			color, Enum.Material.Slate)
	end
	makePart(folder, Vector3.new(0.6, 5, 0.6), CFrame.new(center.X, topY + 27.5, center.Z),
		WOOD_DARK, Enum.Material.Wood)
	makePart(folder, Vector3.new(2.4, 2.4, 2.4), CFrame.new(center.X, topY + 30.6, center.Z),
		Color3.fromRGB(120, 255, 170), Enum.Material.Neon, { CanCollide = false })

	-- Big sign on south roof edge, facing spawn (+Z)
	makeSign(folder, CFrame.new(center.X, topY + 17.5, center.Z + 34.5),
		Vector3.new(26, 3.6, 0.5), WOOD_DARK, "SLIME EXCHANGE",
		Color3.fromRGB(255, 225, 130), Enum.NormalId.Back)

	-- Hanging lanterns under roof
	for i = 0, 7 do
		local a = math.rad(i * 45)
		local px = center.X + math.cos(a) * 20
		local pz = center.Z + math.sin(a) * 20
		makePart(folder, Vector3.new(0.22, 2.4, 0.22), CFrame.new(px, topY + 13.2, pz),
			BLACK, Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(folder, Vector3.new(1.15, 1.4, 1.15), CFrame.new(px, topY + 11.4, pz),
			FLAME, Enum.Material.Neon, { CanCollide = false })
	end

	-- BUY counter (west) + SELL counter (east)
	local function counterStation(sideX, signText, signFace, jarTypeIds)
		local counter = makePart(folder, Vector3.new(3, 3, 12),
			CFrame.new(center.X + sideX, topY + 1.5, center.Z), WOOD, Enum.Material.Wood,
			{ Name = signText .. "Counter" })
		makePart(folder, Vector3.new(3.9, 0.4, 12.8),
			CFrame.new(center.X + sideX, topY + 3.2, center.Z), WOOD_DARK, Enum.Material.Wood)
		makeSign(folder, CFrame.new(center.X + sideX, topY + 7.6, center.Z),
			Vector3.new(0.4, 2.4, 9), WOOD_DARK, signText,
			Color3.fromRGB(255, 225, 130), signFace)
		for _, dz in ipairs({ -5.2, 5.2 }) do
			makePart(folder, Vector3.new(0.55, 6.4, 0.55),
				CFrame.new(center.X + sideX, topY + 4.6, center.Z + dz),
				WOOD_DARK, Enum.Material.Wood)
		end
		for i, typeId in ipairs(jarTypeIds) do
			local jz = center.Z - 3.6 + (i - 1) * 3.6
			local jy = topY + 3.4
			makePart(folder, Vector3.new(1.1, 0.95, 1.1),
				CFrame.new(center.X + sideX, jy + 0.55, jz),
				Config.SlimeTypes[typeId].Color, Enum.Material.SmoothPlastic,
				{ Transparency = 0.12, CanCollide = false })
			makePart(folder, Vector3.new(1.7, 1.7, 1.7),
				CFrame.new(center.X + sideX, jy + 0.85, jz),
				Color3.fromRGB(200, 230, 245), Enum.Material.Glass,
				{ Transparency = 0.65, CanCollide = false })
		end
		return counter
	end

	local buyCounter = counterStation(-17, "BUY", Enum.NormalId.Right,
		{ "Forest", "Aqua", "Tundra" })
	local shopPrompt = makePrompt(buyCounter, "Buy Slimes", "Slime Seller", 14)
	makeNPC(folder, "SellerNPC", Vector3.new(center.X - 21.5, topY, center.Z),
		Vector3.new(center.X, topY, center.Z),
		Color3.fromRGB(70, 140, 200), Color3.fromRGB(80, 70, 90),
		Color3.fromRGB(235, 205, 120), false)

	local sellCounter = counterStation(17, "SELL", Enum.NormalId.Left,
		{ "Swamp", "Desert", "Golden" })
	local sellPrompt = makePrompt(sellCounter, "Sell Slimes", "Slime Buyer", 14)
	makeNPC(folder, "BuyerNPC", Vector3.new(center.X + 21.5, topY, center.Z),
		Vector3.new(center.X, topY, center.Z),
		Color3.fromRGB(200, 110, 70), Color3.fromRGB(70, 60, 80),
		Color3.fromRGB(120, 90, 60), false)

	-- SYNTHESIS station (north): cauldron + arch machine + alchemist
	local synthZ = center.Z - 19
	local cauldron = makeDisc(folder, 7.5, 4, CFrame.new(center.X, topY + 2, synthZ),
		Color3.fromRGB(45, 45, 55), Enum.Material.Metal, { Name = "Cauldron" })
	makeDisc(folder, 8.3, 0.7, CFrame.new(center.X, topY + 4.1, synthZ),
		Color3.fromRGB(70, 70, 85), Enum.Material.Metal)
	makeDisc(folder, 6.6, 0.5, CFrame.new(center.X, topY + 4.35, synthZ),
		Color3.fromRGB(110, 255, 140), Enum.Material.Neon, { CanCollide = false })
	for i = 1, 7 do -- bubbles
		local a = math.rad(rnd(0, 360))
		local d = rnd(0, 26) / 10
		local s = rnd(5, 11) / 10
		makePart(folder, Vector3.new(s, s, s),
			CFrame.new(center.X + math.cos(a) * d, topY + 4.9 + rnd(0, 14) / 10,
				synthZ + math.sin(a) * d),
			Color3.fromRGB(170, 255, 190), Enum.Material.Glass,
			{ Transparency = 0.4, CanCollide = false })
	end
	for _, dx in ipairs({ -6, 6 }) do -- machine arch
		makePart(folder, Vector3.new(1.6, 11, 1.6),
			CFrame.new(center.X + dx, topY + 5.5, synthZ - 2.5),
			Color3.fromRGB(90, 70, 130), Enum.Material.Metal)
		local pipe = makePart(folder, Vector3.new(5.5, 0.9, 0.9),
			CFrame.new(center.X + dx * 0.62, topY + 8.6, synthZ - 1.2),
			Color3.fromRGB(120, 120, 135), Enum.Material.Metal)
		pipe.Shape = Enum.PartType.Cylinder
		pipe.CFrame = pipe.CFrame * CFrame.Angles(0, 0, math.rad(90))
	end
	makePart(folder, Vector3.new(14, 1.8, 2), CFrame.new(center.X, topY + 11.4, synthZ - 2.5),
		Color3.fromRGB(90, 70, 130), Enum.Material.Metal)
	makePart(folder, Vector3.new(1.8, 3.4, 1.8),
		CFrame.new(center.X, topY + 9.2, synthZ - 2.5)
			* CFrame.Angles(math.rad(18), 0, math.rad(12)),
		Color3.fromRGB(190, 130, 245), Enum.Material.Neon, { Transparency = 0.2 })
	makeSign(folder, CFrame.new(center.X, topY + 13.4, synthZ - 2.5),
		Vector3.new(13, 2.5, 0.4), Color3.fromRGB(60, 45, 95), "SYNTHESIZE",
		Color3.fromRGB(190, 255, 200), Enum.NormalId.Back)
	local synthesisPrompt = makePrompt(cauldron, "Synthesize Slimes", "Slime Synthesis", 14)
	makeNPC(folder, "AlchemistNPC", Vector3.new(center.X + 7.5, topY, synthZ + 2),
		Vector3.new(center.X, topY, center.Z),
		Color3.fromRGB(110, 70, 170), Color3.fromRGB(60, 45, 95),
		Color3.fromRGB(90, 55, 150), true)

	-- Crates + barrels
	for _, spot in ipairs({ { -24, 16 }, { -22.5, 19 }, { 24, 15 }, { 23, -14 }, { -23, -13 } }) do
		local px, pz = center.X + spot[1], center.Z + spot[2]
		if rnd() < 0.5 then
			makePart(folder, Vector3.new(2.4, 2.4, 2.4), CFrame.new(px, topY + 1.2, pz),
				WOOD, Enum.Material.Wood)
			makePart(folder, Vector3.new(1.8, 1.8, 1.8),
				CFrame.new(px + 0.4, topY + 3.3, pz) * CFrame.Angles(0, math.rad(20), 0),
				WOOD_DARK, Enum.Material.Wood)
		else
			makeDisc(folder, 2.3, 3.2, CFrame.new(px, topY + 1.6, pz),
				Color3.fromRGB(150, 105, 65), Enum.Material.Wood)
			makeDisc(folder, 2.45, 0.35, CFrame.new(px, topY + 2.6, pz),
				STONE_DARK, Enum.Material.Metal)
		end
	end

	return shopPrompt, sellPrompt, synthesisPrompt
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
	elseif kind == "Tundra" then
		theme.Surface = Color3.fromRGB(230, 243, 252)
		theme.SurfaceMaterial = Enum.Material.Snow
	elseif kind == "Swamp" then
		theme.Surface = Color3.fromRGB(96, 128, 84)
		theme.SurfaceMaterial = Enum.Material.Mud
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
		-- Glass pane in the window gap (locked floors stay locked).
		LPcf(Vector3.new(length, wallH - 5.5, 0.4),
			CFrame.new(cx, floorY + 3 + (wallH - 5.5) / 2, cz) * rot,
			Color3.fromRGB(190, 225, 245), Enum.Material.Glass, { Transparency = 0.85 })
		local pillars = math.max(1, math.floor(length / 12))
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
			for i = 1, 5 do -- flowers near edges
				local fx = rnd(-15, 15)
				local fz = (i % 2 == 0) and rnd(10, 15) or rnd(-15, -10)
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
					Vector3.new(rnd(-9, 9), floorY + 0.38, 1 + rnd(-9, 9)),
					Color3.fromRGB(70, 175, 95), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
			for _, rx in ipairs({ -14.5, 14.5 }) do -- reeds at back corners
				for j = 1, 4 do
					local h = 3 + rnd(0, 15) / 10
					LP(Vector3.new(0.3, h, 0.3),
						Vector3.new(rx + rnd(-10, 10) / 10, floorY + h / 2, 14.5),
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
		elseif kind == "Tundra" then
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
		elseif kind == "Swamp" then
			-- Murky pond in the middle, mushrooms + reeds at edges
			LP(Vector3.new(23, 0.5, 23), Vector3.new(0, floorY + 0.05, 1),
				Color3.fromRGB(70, 110, 70), Enum.Material.Glass,
				{ Transparency = 0.35, CanCollide = false, Name = "MurkyPond" })
			for i = 1, 5 do
				LP(Vector3.new(1.9, 0.18, 1.9),
					Vector3.new(rnd(-9, 9), floorY + 0.38, 1 + rnd(-9, 9)),
					Color3.fromRGB(80, 145, 80), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
			mushroom(-14, 13, floorY, Color3.fromRGB(150, 110, 190))
			mushroom(14, 13, floorY, Color3.fromRGB(170, 130, 210))
			mushroom(-14, -13, floorY, Color3.fromRGB(150, 110, 190))
			for _, rx in ipairs({ -14.5, 14.5 }) do
				for j = 1, 3 do
					local h = 3 + rnd(0, 12) / 10
					LP(Vector3.new(0.3, h, 0.3),
						Vector3.new(rx + rnd(-8, 8) / 10, floorY + h / 2, 14.5),
						Color3.fromRGB(90, 150, 90), Enum.Material.SmoothPlastic,
						{ CanCollide = false })
				end
			end
			LP(Vector3.new(2.6, 1.8, 2.6), Vector3.new(14, floorY + 0.9, -13),
				Color3.fromRGB(95, 115, 90), Enum.Material.Slate)
		end

		-- Vines hanging on the back wall (all floors, dungeon-garden feel)
		for i = 1, 3 do
			local vx = -10 + i * 6.5 + rnd(-10, 10) / 10
			local vlen = rnd(25, 50) / 10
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
				LP(Vector3.new(3.4, wallH, 3.4),
					Vector3.new(px, floorY + wallH / 2, pz),
					theme.Wall, Enum.Material.Slate)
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
		depositPrompt.RequiresLineOfSight = true

		-- Torches: arch pillars + back wall
		torch(Vector3.new(-4.75, floorY + 6.2, -(half + 0.6)))
		torch(Vector3.new(4.75, floorY + 6.2, -(half + 0.6)))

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
-- Biome decor: organic scatter via rejection sampling on BiomeAt,
-- plus border features where biomes blend into each other.
----------------------------------------------------------------------

local function sampleBiomePoint(biomeId)
	for _ = 1, 70 do
		local x = rnd(-580, 580)
		local z = rnd(-580, 580)
		local dist = math.sqrt(x * x + z * z)
		if dist > Config.GardenRadius + 14
			and Config.BiomeAt(x, z) == biomeId
			and not nearEntrancePath(x, z, 10) then
			return Vector3.new(x, 0, z)
		end
	end
	return nil
end

local function sampleBorderPoint()
	for _ = 1, 90 do
		local x = rnd(-580, 580)
		local z = rnd(-580, 580)
		local dist = math.sqrt(x * x + z * z)
		if dist > Config.GardenRadius + 22 and not nearEntrancePath(x, z, 17) then
			local best, second, blend = Config.BiomeBlend(x, z)
			if best and best ~= "Hub" and second and blend >= 0.18 and blend <= 0.5 then
				return Vector3.new(x, 0, z), best, second
			end
		end
	end
	return nil
end

local function makePine(parent, pos, scale, snowTip)
	local pine = Color3.fromRGB(45, 110, 80)
	makePart(parent, Vector3.new(1.4, 3.5, 1.4) * scale,
		CFrame.new(pos + Vector3.new(0, 1.75 * scale, 0)), WOOD_DARK, Enum.Material.Wood)
	local widths = { 5.6, 4.4, 3.1, 1.9 }
	for i, w in ipairs(widths) do
		makePart(parent, Vector3.new(w, 2.3, w) * scale,
			CFrame.new(pos + Vector3.new(0, (3.6 + i * 2) * scale, 0)),
			pine, Enum.Material.Grass)
	end
	if snowTip then
		makePart(parent, Vector3.new(2, 0.6, 2) * scale,
			CFrame.new(pos + Vector3.new(0, 12.1 * scale, 0)), WHITE, Enum.Material.Snow,
			{ CanCollide = false })
	end
end

local function makeCactus(parent, pos, scale)
	local cactus = Color3.fromRGB(70, 160, 90)
	local h = 6 * scale
	makePart(parent, Vector3.new(1.8, h, 1.8), CFrame.new(pos + Vector3.new(0, h / 2, 0)),
		cactus, Enum.Material.SmoothPlastic)
	for _, side in ipairs({ -1, 1 }) do
		if rnd() < 0.85 then
			makePart(parent, Vector3.new(1.9, 1, 1),
				CFrame.new(pos + Vector3.new(side * 1.5 * scale, h * 0.55, 0)),
				cactus, Enum.Material.SmoothPlastic)
			makePart(parent, Vector3.new(1, 2.4 * scale, 1),
				CFrame.new(pos + Vector3.new(side * 2.2 * scale, h * 0.55 + 1.3 * scale, 0)),
				cactus, Enum.Material.SmoothPlastic)
		end
	end
	if rnd() < 0.4 then
		makePart(parent, Vector3.new(0.9, 0.6, 0.9), CFrame.new(pos + Vector3.new(0, h + 0.3, 0)),
			Color3.fromRGB(240, 120, 160), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

local function makePalm(parent, pos, scale)
	local lean = math.rad(rnd(-16, 16))
	local topPos = pos
	for seg = 1, 4 do
		topPos = pos + Vector3.new(math.sin(lean) * seg * 2.3 * scale, seg * 2.3 * scale, 0)
		makePart(parent, Vector3.new(1.3, 2.7, 1.3) * scale,
			CFrame.new(topPos) * CFrame.Angles(0, 0, lean),
			Color3.fromRGB(170, 135, 90), Enum.Material.Wood)
	end
	local crown = topPos + Vector3.new(0, 2 * scale, 0)
	makePart(parent, Vector3.new(6.4, 1.2, 6.4) * scale, CFrame.new(crown),
		Color3.fromRGB(70, 185, 100), Enum.Material.Grass)
	makePart(parent, Vector3.new(4.2, 1.1, 4.2) * scale,
		CFrame.new(crown + Vector3.new(0, 1.15 * scale, 0)),
		Color3.fromRGB(85, 200, 115), Enum.Material.Grass)
end

local function makeDeadTree(parent, pos, scale, tint)
	makePart(parent, Vector3.new(1.4, 7, 1.4) * scale,
		CFrame.new(pos + Vector3.new(0, 3.5 * scale, 0)), tint, Enum.Material.Wood)
	for j = 1, 3 do
		makePart(parent, Vector3.new(3.6, 0.6, 0.6) * scale,
			CFrame.new(pos + Vector3.new(0, (4.6 + j * 1.1) * scale, 0))
				* CFrame.Angles(0, math.rad(j * 55 + rnd(0, 40)), math.rad(30)),
			tint, Enum.Material.Wood)
	end
end

local function makeMushroom(parent, pos, scale, capColor, glow)
	makePart(parent, Vector3.new(0.7, 1.5, 0.7) * scale,
		CFrame.new(pos + Vector3.new(0, 0.75 * scale, 0)), CREAM,
		Enum.Material.SmoothPlastic, { CanCollide = false })
	makePart(parent, Vector3.new(2, 0.85, 2) * scale,
		CFrame.new(pos + Vector3.new(0, 1.85 * scale, 0)), capColor,
		glow and Enum.Material.Neon or Enum.Material.SmoothPlastic, { CanCollide = false })
end

local function makeReeds(parent, pos, count)
	for _ = 1, count do
		local offset = Vector3.new(rnd(-22, 22) / 10, 0, rnd(-22, 22) / 10)
		local h = rnd(32, 56) / 10
		makePart(parent, Vector3.new(0.32, h, 0.32),
			CFrame.new(pos + offset + Vector3.new(0, h / 2, 0)),
			Color3.fromRGB(70, 170, 110), Enum.Material.SmoothPlastic, { CanCollide = false })
		makePart(parent, Vector3.new(0.55, 1.1, 0.55),
			CFrame.new(pos + offset + Vector3.new(0, h + 0.4, 0)),
			Color3.fromRGB(120, 85, 50), Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

local function makePond(parent, pos, diameter, color, transparency)
	makeDisc(parent, diameter, 0.35, CFrame.new(pos + Vector3.new(0, 0.14, 0)),
		color, Enum.Material.Glass, { Transparency = transparency, CanCollide = false })
end

local function makeMountain(parent, pos, height, rockColor, capColor)
	local levels = math.max(3, math.floor(height / 4))
	local w = height * 0.95
	for i = 1, levels do
		local segH = height / levels
		makePart(parent, Vector3.new(w, segH + 0.4, w),
			CFrame.new(pos + Vector3.new(0, segH * (i - 0.5), 0))
				* CFrame.Angles(0, math.rad(i * 14 + rnd(0, 20)), 0),
			rockColor, Enum.Material.Slate)
		w = w * 0.74
	end
	if capColor then
		makePart(parent, Vector3.new(w * 1.5, 1.6, w * 1.5),
			CFrame.new(pos + Vector3.new(0, height + 0.5, 0)),
			capColor, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
end

-- One signature feature for a biome, used in interiors and on borders.
local function placeFeature(parent, biomeId, pos, scale)
	local biome = Config.BiomeById[biomeId]
	if biomeId == "Forest" then
		makeTree(parent, pos, scale * 1.15, biome.DecorColor)
	elseif biomeId == "Swamp" then
		if rnd() < 0.55 then
			makeDeadTree(parent, pos, scale, Color3.fromRGB(85, 80, 65))
		else
			makeMushroom(parent, pos, scale * 1.5, biome.AccentColor, true)
		end
	elseif biomeId == "Aqua" then
		if rnd() < 0.5 then
			makePalm(parent, pos, scale)
		else
			local s = 2 * scale
			makePart(parent, Vector3.new(s, s * 0.9, s),
				CFrame.new(pos + Vector3.new(0, s * 0.45, 0))
					* CFrame.Angles(0, math.rad(rnd(0, 360)), 0),
				biome.AccentColor, Enum.Material.SmoothPlastic)
			makePart(parent, Vector3.new(s * 0.6, s * 1.15, s * 0.6),
				CFrame.new(pos + Vector3.new(s * 0.7, s * 0.55, 0.4)),
				Color3.fromRGB(255, 170, 110), Enum.Material.SmoothPlastic)
		end
	elseif biomeId == "Tundra" then
		if rnd() < 0.6 then
			makePine(parent, pos, scale, true)
		else
			local h = 6 * scale
			local spike = Instance.new("WedgePart")
			spike.Size = Vector3.new(2.2, h, 2.2) * scale
			spike.CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0))
				* CFrame.Angles(math.rad(rnd(-14, 14)), math.rad(rnd(0, 360)), 0)
			spike.Color = biome.DecorColor
			spike.Material = Enum.Material.Ice
			spike.Transparency = 0.25
			spike.Anchored = true
			spike.Parent = parent
			PartCount = PartCount + 1
		end
	elseif biomeId == "Desert" then
		if rnd() < 0.6 then
			makeCactus(parent, pos, scale)
		else
			makeRock(parent, pos, scale * 1.2, biome.AccentColor)
		end
	end
end

local decorBuilders = {}

decorBuilders.Forest = function(parent, biome)
	for _ = 1, 30 do
		local pos = sampleBiomePoint("Forest")
		if pos then
			makeTree(parent, pos, rnd(95, 165) / 100, biome.DecorColor)
		end
	end
	for _ = 1, 16 do
		local pos = sampleBiomePoint("Forest")
		if pos then
			local s = rnd(16, 28) / 10
			makePart(parent, Vector3.new(s, s * 0.8, s), CFrame.new(pos + Vector3.new(0, s * 0.4, 0)),
				Color3.fromRGB(70, 150, 72), Enum.Material.Grass)
		end
	end
	for _ = 1, 26 do
		local pos = sampleBiomePoint("Forest")
		if pos then
			if rnd() < 0.55 then
				makePart(parent, Vector3.new(0.25, 1.1, 0.25),
					CFrame.new(pos + Vector3.new(0, 0.55, 0)), LEAF,
					Enum.Material.SmoothPlastic, { CanCollide = false })
				makePart(parent, Vector3.new(0.9, 0.55, 0.9),
					CFrame.new(pos + Vector3.new(0, 1.35, 0)), biome.AccentColor,
					Enum.Material.SmoothPlastic, { CanCollide = false })
			else
				makePart(parent, Vector3.new(1.2, 0.95, 1.2),
					CFrame.new(pos + Vector3.new(0, 0.48, 0)), biome.DecorColor,
					Enum.Material.Grass, { CanCollide = false })
			end
		end
	end
	for _ = 1, 10 do
		local pos = sampleBiomePoint("Forest")
		if pos then
			makeMushroom(parent, pos, rnd(80, 140) / 100,
				Color3.fromRGB(220, 80, 80), false)
		end
	end
	for _ = 1, 9 do
		local pos = sampleBiomePoint("Forest")
		if pos then
			makeRock(parent, pos, rnd(80, 160) / 100)
		end
	end
	for _ = 1, 6 do -- fallen logs
		local pos = sampleBiomePoint("Forest")
		if pos then
			makePart(parent, Vector3.new(7, 1.6, 1.6),
				CFrame.new(pos + Vector3.new(0, 0.8, 0))
					* CFrame.Angles(0, math.rad(rnd(0, 180)), 0),
				WOOD_DARK, Enum.Material.Wood)
			makePart(parent, Vector3.new(1.7, 1.7, 0.3),
				CFrame.new(pos + Vector3.new(0, 0.8, 0))
					* CFrame.Angles(0, math.rad(rnd(0, 180)), 0),
				Color3.fromRGB(210, 180, 140), Enum.Material.Wood, { CanCollide = false })
		end
	end
end

decorBuilders.Swamp = function(parent, biome)
	for _ = 1, 14 do -- murky ponds with lily pads + reeds
		local pos = sampleBiomePoint("Swamp")
		if pos then
			makePond(parent, pos, rnd(18, 34), Color3.fromRGB(70, 110, 70), 0.35)
			for _ = 1, 3 do
				local a = math.rad(rnd(0, 360))
				local d = rnd(2, 11)
				makePart(parent, Vector3.new(2.2, 0.22, 2.2),
					CFrame.new(pos + Vector3.new(math.cos(a) * d, 0.4, math.sin(a) * d)),
					Color3.fromRGB(80, 145, 80), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
			makeReeds(parent, pos + Vector3.new(rnd(-12, 12), 0, rnd(-12, 12)), 4)
		end
	end
	for _ = 1, 20 do
		local pos = sampleBiomePoint("Swamp")
		if pos then
			makeDeadTree(parent, pos, rnd(85, 140) / 100, Color3.fromRGB(85, 80, 65))
		end
	end
	for _ = 1, 16 do
		local pos = sampleBiomePoint("Swamp")
		if pos then
			makeMushroom(parent, pos, rnd(90, 160) / 100, biome.AccentColor, true)
		end
	end
	for _ = 1, 12 do -- mossy rocks
		local pos = sampleBiomePoint("Swamp")
		if pos then
			makeRock(parent, pos, rnd(80, 150) / 100, Color3.fromRGB(95, 115, 90))
		end
	end
	for _ = 1, 14 do -- swamp grass tufts
		local pos = sampleBiomePoint("Swamp")
		if pos then
			makePart(parent, Vector3.new(1.3, 1.1, 1.3), CFrame.new(pos + Vector3.new(0, 0.55, 0)),
				Color3.fromRGB(105, 140, 80), Enum.Material.Grass, { CanCollide = false })
		end
	end
end

decorBuilders.Aqua = function(parent, biome)
	for _ = 1, 12 do -- lagoon pools
		local pos = sampleBiomePoint("Aqua")
		if pos then
			makePond(parent, pos, rnd(26, 48), Color3.fromRGB(70, 175, 235), 0.38)
			for _ = 1, 4 do
				local a = math.rad(rnd(0, 360))
				local d = rnd(3, 16)
				local padPos = pos + Vector3.new(math.cos(a) * d, 0.42, math.sin(a) * d)
				makePart(parent, Vector3.new(2.4, 0.25, 2.4), CFrame.new(padPos),
					Color3.fromRGB(70, 175, 95), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
				if rnd() < 0.4 then
					makePart(parent, Vector3.new(0.9, 0.6, 0.9),
						CFrame.new(padPos + Vector3.new(0, 0.45, 0)), biome.AccentColor,
						Enum.Material.SmoothPlastic, { CanCollide = false })
				end
			end
		end
	end
	for _ = 1, 16 do
		local pos = sampleBiomePoint("Aqua")
		if pos then
			placeFeature(parent, "Aqua", pos, rnd(85, 135) / 100)
		end
	end
	for _ = 1, 12 do
		local pos = sampleBiomePoint("Aqua")
		if pos then
			makeReeds(parent, pos, 5)
		end
	end
	for _ = 1, 18 do -- floating bubbles
		local pos = sampleBiomePoint("Aqua")
		if pos then
			local s = rnd(6, 15) / 10
			makePart(parent, Vector3.new(s, s, s),
				CFrame.new(pos + Vector3.new(0, rnd(30, 90) / 10, 0)),
				Color3.fromRGB(190, 230, 255), Enum.Material.Glass,
				{ Transparency = 0.55, CanCollide = false })
		end
	end
	for _ = 1, 14 do -- shells
		local pos = sampleBiomePoint("Aqua")
		if pos then
			makePart(parent, Vector3.new(1.1, 0.45, 0.9),
				CFrame.new(pos + Vector3.new(0, 0.22, 0))
					* CFrame.Angles(0, math.rad(rnd(0, 360)), 0),
				rnd() < 0.5 and WHITE or biome.AccentColor,
				Enum.Material.SmoothPlastic, { CanCollide = false })
		end
	end
end

decorBuilders.Tundra = function(parent, biome)
	for _ = 1, 26 do
		local pos = sampleBiomePoint("Tundra")
		if pos then
			makePine(parent, pos, rnd(90, 150) / 100, true)
		end
	end
	for _ = 1, 16 do -- ice spikes
		local pos = sampleBiomePoint("Tundra")
		if pos then
			placeFeature(parent, "Tundra", pos, rnd(90, 150) / 100)
		end
	end
	for _ = 1, 14 do -- snow mounds
		local pos = sampleBiomePoint("Tundra")
		if pos then
			local d = rnd(7, 14)
			makeDisc(parent, d, rnd(12, 22) / 10,
				CFrame.new(pos + Vector3.new(0, 0.4, 0)), WHITE, Enum.Material.Snow)
		end
	end
	for _ = 1, 6 do -- frozen ponds
		local pos = sampleBiomePoint("Tundra")
		if pos then
			makeDisc(parent, rnd(20, 36), 0.3, CFrame.new(pos + Vector3.new(0, 0.14, 0)),
				Color3.fromRGB(180, 225, 248), Enum.Material.Ice,
				{ Transparency = 0.15, CanCollide = false })
		end
	end
	for _ = 1, 10 do
		local pos = sampleBiomePoint("Tundra")
		if pos then
			makeRock(parent, pos, rnd(80, 150) / 100, Color3.fromRGB(150, 165, 180))
		end
	end
	-- Snowman near biome center (offset off the entrance path)
	local sm = biome.Center + Vector3.new(24, 0, 10)
	if nearEntrancePath(sm.X, sm.Z, 14) then
		sm = biome.Center + Vector3.new(-24, 0, -10)
	end
	makePart(parent, Vector3.new(3.6, 3.2, 3.6), CFrame.new(sm + Vector3.new(0, 1.6, 0)),
		WHITE, Enum.Material.Snow)
	makePart(parent, Vector3.new(2.4, 2.3, 2.4), CFrame.new(sm + Vector3.new(0, 4.35, 0)),
		WHITE, Enum.Material.Snow)
	local dirToHub = Vector3.new(-biome.Center.X, 0, -biome.Center.Z).Unit
	makePart(parent, Vector3.new(0.45, 0.45, 1.5),
		CFrame.lookAt(sm + Vector3.new(0, 4.35, 0) + dirToHub * 1.5,
			sm + Vector3.new(0, 4.35, 0)),
		Color3.fromRGB(240, 130, 40), Enum.Material.SmoothPlastic, { CanCollide = false })
end

decorBuilders.Desert = function(parent, biome)
	for _ = 1, 20 do
		local pos = sampleBiomePoint("Desert")
		if pos then
			makeCactus(parent, pos, rnd(85, 145) / 100)
		end
	end
	for _ = 1, 12 do -- dunes: low flattened wide wedges/discs
		local pos = sampleBiomePoint("Desert")
		if pos then
			local d = rnd(26, 46)
			makeDisc(parent, d, rnd(14, 26) / 10,
				CFrame.new(pos + Vector3.new(0, 0.3, 0)),
				Color3.fromRGB(238, 210, 155), Enum.Material.Sand, { CanCollide = false })
		end
	end
	for _ = 1, 12 do -- sandstone rocks / spires
		local pos = sampleBiomePoint("Desert")
		if pos then
			if rnd() < 0.45 then
				makeMountain(parent, pos, rnd(10, 18),
					Color3.fromRGB(205, 155, 105), nil)
			else
				makeRock(parent, pos, rnd(90, 170) / 100, biome.AccentColor)
			end
		end
	end
	for _ = 1, 9 do -- bones
		local pos = sampleBiomePoint("Desert")
		if pos then
			for j = 1, 3 do
				makePart(parent, Vector3.new(2.4, 0.5, 0.5),
					CFrame.new(pos + Vector3.new(rnd(-1, 1), 0.3 + j * 0.3,
						rnd(-1, 1)))
						* CFrame.Angles(0, math.rad(rnd(0, 180)), 0),
					WHITE, Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		end
	end
	for _ = 1, 12 do -- dry bushes
		local pos = sampleBiomePoint("Desert")
		if pos then
			makePart(parent, Vector3.new(1.7, 1.1, 1.7), CFrame.new(pos + Vector3.new(0, 0.55, 0)),
				Color3.fromRGB(170, 150, 95), Enum.Material.Grass, { CanCollide = false })
		end
	end
	for _ = 1, 3 do -- rare oasis
		local pos = sampleBiomePoint("Desert")
		if pos then
			makePond(parent, pos, rnd(18, 26), Color3.fromRGB(70, 170, 230), 0.32)
			makePalm(parent, pos + Vector3.new(13, 0, 4), 1.05)
			makePalm(parent, pos + Vector3.new(-11, 0, -6), 0.9)
		end
	end
end

-- Border complements: mountains + features from both neighboring biomes.
local function buildBorders(parent)
	local placed = 0
	local tries = 0
	while placed < 70 and tries < 220 do
		tries = tries + 1
		local pos, best, second = sampleBorderPoint()
		if pos then
			placed = placed + 1
			local roll = rnd()
			if roll < 0.42 then
				local rockColor = Color3.fromRGB(130, 130, 138)
				local capColor = nil
				if best == "Tundra" or second == "Tundra" then
					capColor = WHITE
					rockColor = Color3.fromRGB(145, 158, 175)
				elseif best == "Desert" or second == "Desert" then
					rockColor = Color3.fromRGB(200, 158, 110)
				elseif best == "Forest" or second == "Forest"
					or best == "Swamp" or second == "Swamp" then
					capColor = Color3.fromRGB(80, 150, 80)
				end
				makeMountain(parent, pos, rnd(11, 23), rockColor, capColor)
			else
				local id = rnd() < 0.5 and best or second
				placeFeature(parent, id, pos, rnd(100, 155) / 100)
				if rnd() < 0.45 then
					local other = (id == best) and second or best
					local offset = Vector3.new(rnd(-9, 9), 0, rnd(-9, 9))
					placeFeature(parent, other, pos + offset, rnd(80, 120) / 100)
				end
			end
		end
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

	buildContinent(mapFolder)
	buildGarden(mapFolder)
	local shopPrompt, sellPrompt, synthesisPrompt = buildExchange(mapFolder)
	local battlePads, arenaCenter, arenaSpawns = buildArena(mapFolder)

	local towersFolder = subFolder("Towers")
	local towers = {}
	for i = 1, Config.Tower.Count do
		towers[i] = buildTower(towersFolder, i)
	end

	local biomesFolder = subFolder("Biomes")
	for _, biome in ipairs(Config.Biomes) do
		local folder = Instance.new("Folder")
		folder.Name = biome.Id .. "Biome"
		folder.Parent = biomesFolder
		local builder = decorBuilders[biome.Id]
		if builder then
			builder(folder, biome)
		end
	end
	local borderFolder = subFolder("Borders")
	buildBorders(borderFolder)

	print("[MapBuilder] continent built, approx parts: " .. PartCount)

	return {
		ShopPrompt = shopPrompt,
		SellPrompt = sellPrompt,
		SynthesisPrompt = synthesisPrompt,
		BattlePads = battlePads,
		ArenaCenter = arenaCenter,
		ArenaSpawns = arenaSpawns,
		HubSpawn = Config.HubSpawn,
		Towers = towers,
	}
end

return MapBuilder
