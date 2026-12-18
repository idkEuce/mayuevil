-- MapBuilder.lua
-- Builds the Slime Ranch continent: flat organic noise-blended biomes
-- (Forest/Swamp/Aqua/Tundra/Desert) around a central garden with the
-- Slime Exchange building (buy/sell/synthesize), PvP arena, and six
-- player round Tower-of-Babel dungeon-garden towers with external
-- circular staircases. One hedge-ring entrance per biome.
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

-- Attribute tagging for editor bake / runtime reconstruction.
local function tag(inst, role, attrs)
	inst:SetAttribute("Role", role)
	if attrs then
		for k, v in pairs(attrs) do
			inst:SetAttribute(k, v)
		end
	end
	return inst
end

-- Invisible marker part carrying a Role + attributes at a CFrame.
local function makeMarker(parent, role, cframe, attrs)
	local part = makePart(parent, Vector3.new(1, 1, 1), cframe, WHITE,
		Enum.Material.SmoothPlastic,
		{ Name = role, Transparency = 1, CanCollide = false })
	part.CanQuery = false
	tag(part, role, attrs)
	return part
end

-- Shared prop builders (garden polish, landmarks, Library prefabs).
local function makeLampPost(parent, pos, scale)
	scale = scale or 1
	makePart(parent, Vector3.new(1.6, 0.7, 1.6) * scale,
		CFrame.new(pos + Vector3.new(0, 0.35 * scale, 0)), STONE_DARK, Enum.Material.Slate)
	makePart(parent, Vector3.new(0.45, 6.4, 0.45) * scale,
		CFrame.new(pos + Vector3.new(0, 3.5 * scale, 0)), WOOD_DARK, Enum.Material.Wood)
	makePart(parent, Vector3.new(1.25, 1.5, 1.25) * scale,
		CFrame.new(pos + Vector3.new(0, 7.3 * scale, 0)), FLAME, Enum.Material.Neon,
		{ CanCollide = false })
	makePart(parent, Vector3.new(1.9, 0.45, 1.9) * scale,
		CFrame.new(pos + Vector3.new(0, 8.3 * scale, 0)), STONE_DARK, Enum.Material.Slate)
	makePart(parent, Vector3.new(0.7, 0.7, 0.7) * scale,
		CFrame.new(pos + Vector3.new(0, 8.85 * scale, 0)), FLAME, Enum.Material.Neon,
		{ CanCollide = false })
end

local function makeCrate(parent, pos, scale, yaw)
	scale = scale or 1
	local rot = CFrame.Angles(0, math.rad(yaw or 0), 0)
	makePart(parent, Vector3.new(2.4, 2.4, 2.4) * scale,
		CFrame.new(pos + Vector3.new(0, 1.2 * scale, 0)) * rot, WOOD, Enum.Material.Wood)
	makePart(parent, Vector3.new(2.55, 0.4, 2.55) * scale,
		CFrame.new(pos + Vector3.new(0, 2.35 * scale, 0)) * rot, WOOD_DARK, Enum.Material.Wood)
end

local function makeBarrel(parent, pos, scale)
	scale = scale or 1
	makeDisc(parent, 2.3 * scale, 3.2 * scale,
		CFrame.new(pos + Vector3.new(0, 1.6 * scale, 0)),
		Color3.fromRGB(150, 105, 65), Enum.Material.Wood)
	makeDisc(parent, 2.45 * scale, 0.35 * scale,
		CFrame.new(pos + Vector3.new(0, 2.6 * scale, 0)), STONE_DARK, Enum.Material.Metal)
end

-- Fence segment along local X of cframe (ground at cframe Y).
local function makeFenceSegment(parent, cframe, length)
	for _, dx in ipairs({ -length / 2 + 0.4, length / 2 - 0.4 }) do
		makePart(parent, Vector3.new(0.55, 3.4, 0.55),
			cframe * CFrame.new(dx, 1.7, 0), WOOD_DARK, Enum.Material.Wood)
		makePart(parent, Vector3.new(0.8, 0.5, 0.8),
			cframe * CFrame.new(dx, 3.6, 0), WOOD, Enum.Material.Wood)
	end
	for _, y in ipairs({ 1.3, 2.6 }) do
		makePart(parent, Vector3.new(length, 0.45, 0.3),
			cframe * CFrame.new(0, y, 0), WOOD, Enum.Material.Wood)
	end
end

local function makeSignpost(parent, pos, text, lookTarget)
	local cf = CFrame.lookAt(pos, Vector3.new(lookTarget.X, pos.Y, lookTarget.Z))
	makePart(parent, Vector3.new(0.55, 5.4, 0.55), cf * CFrame.new(0, 2.7, 0),
		WOOD_DARK, Enum.Material.Wood)
	makePart(parent, Vector3.new(1.1, 0.6, 1.1), cf * CFrame.new(0, 5.6, 0),
		FLAME, Enum.Material.Neon, { CanCollide = false })
	makeSign(parent, cf * CFrame.new(0, 4.3, -0.35), Vector3.new(6.4, 1.7, 0.35),
		WOOD_DARK, text, CREAM, Enum.NormalId.Front)
end

local function makeTorchStand(parent, pos, scale)
	scale = scale or 1
	makePart(parent, Vector3.new(0.5, 4.2, 0.5) * scale,
		CFrame.new(pos + Vector3.new(0, 2.1 * scale, 0)), WOOD_DARK, Enum.Material.Wood)
	makePart(parent, Vector3.new(1.1, 0.8, 1.1) * scale,
		CFrame.new(pos + Vector3.new(0, 4.5 * scale, 0)), STONE_DARK, Enum.Material.Slate)
	makePart(parent, Vector3.new(0.95, 1.3, 0.95) * scale,
		CFrame.new(pos + Vector3.new(0, 5.5 * scale, 0)), FLAME, Enum.Material.Neon,
		{ CanCollide = false })
end

local function makeCrystalClusterAt(parent, pos, color, scale)
	scale = scale or 1
	for j = 1, 4 do
		local h = (2.4 + j * 1.1) * scale
		makePart(parent, Vector3.new(1, h, 1) * scale,
			CFrame.new(pos + Vector3.new((j - 2.5) * 1.05 * scale, h / 2 - 0.3,
				((j % 2) * 1.1 - 0.55) * scale))
				* CFrame.Angles(math.rad((j - 2.5) * 11), 0, math.rad((2.5 - j) * 9)),
			color, Enum.Material.Neon, { Transparency = 0.25, CanCollide = false })
	end
	makePart(parent, Vector3.new(4.4, 1, 3.6) * scale,
		CFrame.new(pos + Vector3.new(0, 0.4 * scale, 0)), ROCK, Enum.Material.Slate)
end

local function makeCoralAt(parent, pos, scale)
	scale = scale or 1
	local colors = { Color3.fromRGB(255, 150, 170), Color3.fromRGB(255, 170, 110),
		Color3.fromRGB(240, 120, 200) }
	for j = 1, 4 do
		local h = (1.8 + j * 0.8) * scale
		makePart(parent, Vector3.new(1.1, h, 1.1) * scale,
			CFrame.new(pos + Vector3.new((j - 2.5) * 1.2 * scale, h / 2,
				((j % 2) * 1.4 - 0.7) * scale))
				* CFrame.Angles(math.rad((j - 2.5) * 9), 0, math.rad((2.5 - j) * 12)),
			colors[((j - 1) % #colors) + 1], Enum.Material.SmoothPlastic)
	end
end

local function makeIceSpikeAt(parent, pos, scale)
	scale = scale or 1
	for j = 1, 3 do
		local h = (4.5 + j * 2) * scale
		local spike = Instance.new("WedgePart")
		spike.Size = Vector3.new(2.2, h, 2.2) * scale
		spike.CFrame = CFrame.new(pos + Vector3.new((j - 2) * 1.8 * scale, h / 2,
			((j % 2) * 1.6 - 0.8) * scale))
			* CFrame.Angles(math.rad((j - 2) * 10), math.rad(j * 40), 0)
		spike.Color = Color3.fromRGB(165, 220, 250)
		spike.Material = Enum.Material.Ice
		spike.Transparency = 0.25
		spike.Anchored = true
		spike.Parent = parent
		PartCount = PartCount + 1
	end
end

local function makeHedgeBlock(parent, pos, yaw)
	local cf = CFrame.new(pos) * CFrame.Angles(0, math.rad(yaw or 0), 0)
	makePart(parent, Vector3.new(7.4, 5, 3.4), cf * CFrame.new(0, 2.5, 0),
		Color3.fromRGB(42, 105, 52), Enum.Material.Grass)
	makePart(parent, Vector3.new(7.4, 1, 3.7), cf * CFrame.new(0, 5.4, 0),
		Color3.fromRGB(70, 150, 72), Enum.Material.Grass, { CanCollide = false })
	for i = 1, 3 do
		makePart(parent, Vector3.new(0.85, 0.6, 0.85),
			cf * CFrame.new(-2.4 + i * 1.6, 6.1, 0),
			Color3.fromRGB(240, 120, 160), Enum.Material.SmoothPlastic,
			{ CanCollide = false })
	end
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
	-- Garden polish: lamp posts along entrance paths, flower beds,
	-- plaza fence arcs, market stalls, gate signposts, hub spawn marker.
	for _, biome in ipairs(Config.Biomes) do
		local a = math.rad(biome.Angle)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local perp = Vector3.new(-math.sin(a), 0, math.cos(a))
		for i, dist in ipairs({ 84, 138 }) do
			local side = (i % 2 == 1) and 1 or -1
			makeLampPost(folder, dir * dist + perp * (8.5 * side), 0.95)
		end
		local signPos = dir * (R - 11) + perp * 10
		makeSignpost(folder, signPos, biome.Name, Vector3.new(0, 0, 0))
	end
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22)
		local pos = Vector3.new(math.cos(a) * 66, 0, math.sin(a) * 66)
		if not nearEntrancePath(pos.X, pos.Z, 12)
			and (pos - Config.ArenaCenter).Magnitude > 40 then
			makeDisc(folder, 11, 0.7, CFrame.new(pos + Vector3.new(0, 0.3, 0)),
				Color3.fromRGB(120, 90, 60), Enum.Material.Ground)
			local petalColors = { Color3.fromRGB(240, 120, 160),
				Color3.fromRGB(250, 210, 80), Color3.fromRGB(170, 130, 240), WHITE }
			for j = 1, 6 do
				local fa = math.rad(j * 60 + i * 17)
				local fp = pos + Vector3.new(math.cos(fa) * 3.4, 0, math.sin(fa) * 3.4)
				makePart(folder, Vector3.new(0.25, 1, 0.25),
					CFrame.new(fp + Vector3.new(0, 0.9, 0)), LEAF,
					Enum.Material.SmoothPlastic, { CanCollide = false })
				makePart(folder, Vector3.new(0.95, 0.6, 0.95),
					CFrame.new(fp + Vector3.new(0, 1.65, 0)),
					petalColors[((j + i) % #petalColors) + 1],
					Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		end
	end
	-- Plaza fence arcs (gaps at entrance paths, arena, exchange steps)
	for i = 0, 23 do
		local a = math.rad(i * 15 + 7.5)
		local pos = Vector3.new(math.cos(a) * 62, 0, math.sin(a) * 62)
		local southGap = pos.Z > 34 and math.abs(pos.X) < 16
		if not nearEntrancePath(pos.X, pos.Z, 11)
			and (pos - Config.ArenaCenter).Magnitude > 38 and not southGap then
			local cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0))
				* CFrame.Angles(0, math.rad(90), 0)
			makeFenceSegment(folder, cf, 15.5)
		end
	end
	-- Market stalls flanking the exchange steps
	for _, side in ipairs({ -1, 1 }) do
		local stallPos = Vector3.new(side * 31, 0, 40)
		local cf = CFrame.lookAt(stallPos, Vector3.new(0, 0, 8))
		local function SP(size, offset, color, material, opts)
			return makePart(folder, size, cf * CFrame.new(offset), color, material, opts)
		end
		SP(Vector3.new(10, 2.6, 3.4), Vector3.new(0, 1.3, 0), WOOD, Enum.Material.Wood)
		SP(Vector3.new(10.8, 0.4, 4.2), Vector3.new(0, 2.8, 0), WOOD_DARK, Enum.Material.Wood)
		for _, dx in ipairs({ -4.6, 4.6 }) do
			SP(Vector3.new(0.5, 7.4, 0.5), Vector3.new(dx, 3.7, -1.4), WOOD_DARK, Enum.Material.Wood)
			SP(Vector3.new(0.5, 6.2, 0.5), Vector3.new(dx, 3.1, 1.6), WOOD_DARK, Enum.Material.Wood)
		end
		local awning = SP(Vector3.new(11.4, 0.35, 5.6), Vector3.new(0, 7.2, 0),
			side < 0 and Color3.fromRGB(200, 90, 90) or Color3.fromRGB(90, 150, 200),
			Enum.Material.Fabric)
		awning.CFrame = awning.CFrame * CFrame.Angles(math.rad(13), 0, 0)
		for j = 1, 3 do
			SP(Vector3.new(1.2, 1.2, 1.2), Vector3.new(-3 + j * 2.6, 3.6, 0),
				Color3.fromRGB(120 + j * 40, 200, 130), Enum.Material.SmoothPlastic,
				{ Transparency = 0.15, CanCollide = false })
		end
		makeCrate(folder, stallPos + Vector3.new(side * 7, 0, 2), 1, side * 15)
		makeBarrel(folder, stallPos + Vector3.new(side * 7, 0, -2.4), 0.95)
	end
	makeMarker(folder, "HubSpawn", CFrame.new(Config.HubSpawn))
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

	tag(buyCounter, "ShopCounter")
	tag(sellCounter, "SellCounter")
	tag(cauldron, "SynthesisStation")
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
		tag(pad, "BattlePad", { PadIndex = i })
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

	for i, cf in ipairs(spawns) do
		makeMarker(arena, "ArenaSpawn", cf, { PadIndex = i })
	end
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
	local H = T.FloorHeight
	local wallH = H - 2 -- wall height between slab top and next slab bottom
	local towerColor = TOWER_COLORS[((index - 1) % #TOWER_COLORS) + 1]
	local baseRadius = T.Footprint / 2 -- 19

	local angle = math.rad((index - 1) * 60)
	local pos = Vector3.new(math.cos(angle) * T.RingRadius, 0, math.sin(angle) * T.RingRadius)
	local towerCF = CFrame.lookAt(pos, Vector3.new(0, 0, 0)) -- local -Z faces hub

	local model = Instance.new("Model")
	model.Name = "Tower" .. index
	model:SetAttribute("TowerIndex", index)
	model.Parent = mapFolder

	local function LP(size, offset, color, material, opts)
		return makePart(model, size, towerCF * CFrame.new(offset), color, material, opts)
	end
	local function LPcf(size, localCF, color, material, opts)
		return makePart(model, size, towerCF * localCF, color, material, opts)
	end
	local function LPdisc(diameter, height, offset, color, material, opts)
		return makeDisc(model, diameter, height, towerCF * CFrame.new(offset),
			color, material, opts)
	end
	local function worldPoint(offset)
		return (towerCF * CFrame.new(offset)).Position
	end
	-- Polar helpers: theta 0 = hub side (-Z), increasing toward +X.
	local function polar(theta, radius, y)
		return Vector3.new(math.sin(theta) * radius, y, -math.cos(theta) * radius)
	end
	local function radiusAtFloor(i)
		return baseRadius - (i - 1) * 0.7 -- Babel step-back taper
	end
	-- CFrame at polar position, -Z toward tower center, +Z outward.
	local function polarCF(theta, radius, y)
		local p = polar(theta, radius, y)
		return CFrame.lookAt(p, Vector3.new(0, y, 0))
	end

	-- Foundation discs + entrance step + path to hub
	LPdisc(54, 0.7, Vector3.new(0, -0.65, 0), STONE_DARK, Enum.Material.Slate)
	LPdisc(50, 1, Vector3.new(0, -0.5, 0), STONE, Enum.Material.Slate,
		{ Name = "Foundation" })
	LP(Vector3.new(11, 0.5, 3.4), polar(0, 26.5, 0.25), STONE, Enum.Material.Slate,
		{ Name = "EntranceStep" })
	local dirToHub = Vector3.new(-pos.X, 0, -pos.Z).Unit
	makePath(model, worldPoint(polar(0, 28, 0)), dirToHub * (Config.HubRadius - 2), 7)

	-- Banner poles flanking the ground entrance
	for _, side in ipairs({ -1, 1 }) do
		local theta = side * math.rad(24)
		local bp = polar(theta, 24.5, 0)
		LP(Vector3.new(0.6, 11, 0.6), bp + Vector3.new(0, 5.5, 0), WOOD_DARK, Enum.Material.Wood)
		LPcf(Vector3.new(2.8, 5.5, 0.3), polarCF(theta, 24.5, 7.6), towerColor, Enum.Material.Fabric)
		LP(Vector3.new(0.9, 0.9, 0.9), bp + Vector3.new(0, 11.3, 0), FLAME,
			Enum.Material.Neon, { CanCollide = false })
	end

	-- Owner sign beside the entrance, facing outward toward the hub
	local signTheta = math.rad(34)
	for _, dt in ipairs({ -3.5, 3.5 }) do
		local pp = polar(signTheta, 24, 0)
			+ Vector3.new(math.cos(signTheta), 0, math.sin(signTheta)) * dt
		LP(Vector3.new(0.5, 5, 0.5), pp + Vector3.new(0, 2.5, 0), WOOD_DARK, Enum.Material.Wood)
	end
	local _, ownerSignLabel = makeSign(model,
		towerCF * polarCF(signTheta, 24, 5.4),
		Vector3.new(10.5, 2.4, 0.4), WOOD_DARK, "Empty Tower", CREAM, Enum.NormalId.Back)
	tag(ownerSignLabel, "OwnerSign", { TowerIndex = index })

	-- Torch: bracket + neon flame cube at a polar position.
	local function torch(theta, radius, y)
		LP(Vector3.new(0.45, 1.4, 0.45), polar(theta, radius, y),
			WOOD_DARK, Enum.Material.Wood, { CanCollide = false })
		LP(Vector3.new(0.8, 0.95, 0.8), polar(theta, radius, y + 1.1),
			FLAME, Enum.Material.Neon, { CanCollide = false })
	end

	-- Themed decor helpers (polar placement, baseY = floor surface).
	local function pottedPlant(theta, radius, floorY, leafColor)
		local p = polar(theta, radius, floorY)
		LP(Vector3.new(1.5, 1.2, 1.5), p + Vector3.new(0, 0.6, 0),
			Color3.fromRGB(180, 100, 70), Enum.Material.SmoothPlastic)
		LP(Vector3.new(1.9, 1.5, 1.9), p + Vector3.new(0, 1.9, 0),
			leafColor or LEAF, Enum.Material.Grass, { CanCollide = false })
		LP(Vector3.new(1.2, 1.1, 1.2), p + Vector3.new(0, 3, 0),
			leafColor or LEAF, Enum.Material.Grass, { CanCollide = false })
	end
	local function miniTree(theta, radius, floorY, leafColor)
		local p = polar(theta, radius, floorY)
		LP(Vector3.new(1, 3, 1), p + Vector3.new(0, 1.5, 0), WOOD_DARK, Enum.Material.Wood)
		LP(Vector3.new(3.4, 2.2, 3.4), p + Vector3.new(0, 4, 0),
			leafColor or LEAF, Enum.Material.Grass)
		LP(Vector3.new(2.3, 1.8, 2.3), p + Vector3.new(0, 5.8, 0),
			leafColor or LEAF, Enum.Material.Grass)
	end
	local function crystalCluster(theta, radius, floorY, color)
		local p = polar(theta, radius, floorY)
		for j = 1, 3 do
			local h = 2.2 + j * 0.9
			LPcf(Vector3.new(0.9, h, 0.9),
				CFrame.new(p + Vector3.new((j - 2) * 0.9, h / 2 - 0.3, ((j % 2) * 0.8 - 0.4)))
					* CFrame.Angles(math.rad((j - 2) * 12), 0, math.rad((2 - j) * 10)),
				color, Enum.Material.Neon, { Transparency = 0.25, CanCollide = false })
		end
	end
	local function mushroom(theta, radius, floorY, capColor)
		local p = polar(theta, radius, floorY)
		LP(Vector3.new(0.6, 1.3, 0.6), p + Vector3.new(0, 0.65, 0), CREAM,
			Enum.Material.SmoothPlastic, { CanCollide = false })
		LP(Vector3.new(1.7, 0.7, 1.7), p + Vector3.new(0, 1.6, 0), capColor,
			Enum.Material.Neon, { CanCollide = false })
	end
	local function reeds(theta, radius, floorY, count, color)
		for j = 1, count do
			local h = 3 + rnd(0, 15) / 10
			local p = polar(theta + math.rad((j - (count + 1) / 2) * 5), radius, floorY)
			LP(Vector3.new(0.3, h, 0.3), p + Vector3.new(0, h / 2, 0),
				color, Enum.Material.SmoothPlastic, { CanCollide = false })
			LP(Vector3.new(0.45, 0.9, 0.45), p + Vector3.new(0, h + 0.3, 0),
				Color3.fromRGB(120, 85, 50), Enum.Material.SmoothPlastic,
				{ CanCollide = false })
		end
	end

	-- Round garden surface + themed rim decor for one floor.
	local function buildFloorGarden(kind, floorY, theme, R, archTheta)
		LPdisc((R - 0.7) * 2, 0.3, Vector3.new(0, floorY - 0.15, 0),
			theme.Surface, theme.SurfaceMaterial, { Name = "GardenSurface" })
		local back = archTheta + math.pi
		local rim = R - 4.2

		if kind == "Free" then
			-- Dirt path from arch to center + center rug disc
			LPcf(Vector3.new(5, 0.12, R), polarCF(archTheta, R / 2, floorY + 0.06),
				DIRT, Enum.Material.Ground, { CanCollide = false })
			LPdisc(11, 0.14, Vector3.new(0, floorY + 0.07, 0),
				Color3.fromRGB(150, 70, 90), Enum.Material.Fabric, { CanCollide = false })
			miniTree(back - 0.7, rim, floorY, LEAF)
			miniTree(back + 0.7, rim, floorY, LEAF)
			pottedPlant(archTheta - 0.65, rim, floorY)
			pottedPlant(archTheta + 0.65, rim, floorY)
			for i = 1, 5 do
				local ft = archTheta + math.rad(60 + i * 48)
				local fp = polar(ft, R - 3.2, floorY)
				LP(Vector3.new(0.7, 0.5, 0.7), fp + Vector3.new(0, 0.55, 0),
					Color3.fromRGB(240, 120, 160), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
				LP(Vector3.new(0.22, 0.7, 0.22), fp + Vector3.new(0, 0.35, 0),
					LEAF, Enum.Material.SmoothPlastic, { CanCollide = false })
			end
		elseif kind == "Forest" then
			miniTree(back - 0.7, rim, floorY, Color3.fromRGB(46, 110, 52))
			miniTree(back + 0.7, rim, floorY, Color3.fromRGB(64, 150, 70))
			miniTree(archTheta - 1.7, rim, floorY, Color3.fromRGB(80, 170, 80))
			pottedPlant(archTheta + 0.65, rim, floorY)
			mushroom(archTheta + 1.7, rim, floorY, Color3.fromRGB(220, 80, 80))
			mushroom(back, rim - 1, floorY, Color3.fromRGB(240, 160, 80))
		elseif kind == "Aqua" or kind == "Swamp" then
			local pondColor = kind == "Aqua" and Color3.fromRGB(70, 175, 235)
				or Color3.fromRGB(70, 110, 70)
			LPdisc((R - 4) * 2, 0.5, Vector3.new(0, floorY + 0.05, 0),
				pondColor, Enum.Material.Glass,
				{ Transparency = 0.38, CanCollide = false, Name = "Pond" })
			for i = 1, 6 do
				local la = rnd(0, 360)
				local ld = rnd(2, math.max(3, math.floor(R - 7)))
				LP(Vector3.new(1.8, 0.18, 1.8),
					polar(math.rad(la), ld, floorY + 0.38),
					Color3.fromRGB(70, 175, 95), Enum.Material.SmoothPlastic,
					{ CanCollide = false })
			end
			reeds(back - 0.5, rim, floorY, 4, Color3.fromRGB(70, 170, 110))
			reeds(back + 0.5, rim, floorY, 3, Color3.fromRGB(90, 150, 90))
			if kind == "Aqua" then
				LP(Vector3.new(2.2, 1.6, 2.2), polar(archTheta - 0.65, rim, floorY + 0.8),
					Color3.fromRGB(255, 150, 170), Enum.Material.SmoothPlastic)
				LP(Vector3.new(1.6, 2.4, 1.6), polar(archTheta + 0.65, rim, floorY + 1.2),
					Color3.fromRGB(255, 170, 110), Enum.Material.SmoothPlastic)
			else
				mushroom(archTheta - 0.65, rim, floorY, Color3.fromRGB(150, 110, 190))
				mushroom(archTheta + 0.65, rim, floorY, Color3.fromRGB(170, 130, 210))
				LP(Vector3.new(2.6, 1.8, 2.6), polar(back, rim, floorY + 0.9),
					Color3.fromRGB(95, 115, 90), Enum.Material.Slate)
			end
		elseif kind == "Desert" then
			for _, dt in ipairs({ -0.7, 0.7, 2.4 }) do
				local p = polar(back + dt, rim, floorY)
				LP(Vector3.new(1.5, 4.6, 1.5), p + Vector3.new(0, 2.3, 0),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
				LP(Vector3.new(1.4, 0.9, 0.9), p + Vector3.new(1.1, 2.9, 0),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
				LP(Vector3.new(0.9, 1.8, 0.9), p + Vector3.new(1.7, 3.8, 0),
					Color3.fromRGB(70, 160, 90), Enum.Material.SmoothPlastic)
			end
			pottedPlant(archTheta + 0.65, rim, floorY, Color3.fromRGB(120, 190, 110))
			LP(Vector3.new(2.6, 1.6, 2.2), polar(back, rim, floorY + 0.8),
				Color3.fromRGB(190, 120, 70), Enum.Material.Slate)
		elseif kind == "Tundra" then
			for _, dt in ipairs({ -0.7, 0.7 }) do
				local p = polar(back + dt, rim, floorY)
				LP(Vector3.new(1, 2.4, 1), p + Vector3.new(0, 1.2, 0),
					WOOD_DARK, Enum.Material.Wood)
				LP(Vector3.new(3.6, 1.8, 3.6), p + Vector3.new(0, 3.2, 0),
					Color3.fromRGB(45, 110, 80), Enum.Material.Grass)
				LP(Vector3.new(2.5, 1.6, 2.5), p + Vector3.new(0, 4.8, 0),
					Color3.fromRGB(45, 110, 80), Enum.Material.Grass)
				LP(Vector3.new(1.6, 0.5, 1.6), p + Vector3.new(0, 5.8, 0),
					WHITE, Enum.Material.Snow, { CanCollide = false })
			end
			crystalCluster(archTheta - 0.65, rim, floorY, Color3.fromRGB(160, 220, 250))
			crystalCluster(archTheta + 0.65, rim, floorY, Color3.fromRGB(190, 235, 255))
		end

		-- Vines hanging on the inner back wall (dungeon-garden feel)
		for i = 1, 2 do
			local vt = back + math.rad((i - 1.5) * 34)
			local vlen = rnd(25, 50) / 10
			LP(Vector3.new(0.55, vlen, 0.55),
				polar(vt, R - 1.7, floorY + wallH - vlen / 2),
				Color3.fromRGB(60, 140, 70), Enum.Material.Grass, { CanCollide = false })
			LP(Vector3.new(0.9, 0.7, 0.9),
				polar(vt, R - 1.7, floorY + wallH - vlen - 0.2),
				LEAF, Enum.Material.Grass, { CanCollide = false })
		end
	end

	local floors = {}
	for i = 1, Config.TotalFloors do
		local kind = Config.FloorKind(i)
		local name = Config.FloorName(i)
		local theme = floorTheme(kind)
		local floorY = (i - 1) * H + 1
		local R = radiusAtFloor(i)
		local archTheta = (i - 1) * math.pi -- stair lands here, alternating sides

		-- Circular slab with terrace ledge + trim ring (top at floorY)
		LPdisc((R + 1.7) * 2, 0.7, Vector3.new(0, floorY - 1.65, 0),
			theme.Trim, Enum.Material.SmoothPlastic)
		LPdisc((R + 1.2) * 2, 2, Vector3.new(0, floorY - 1, 0),
			STONE_DARK, Enum.Material.Slate, { Name = "Floor" .. i .. "Slab" })

		buildFloorGarden(kind, floorY, theme, R, archTheta)

		-- Curved wall: arc segments, alternating solid / window panels.
		local segments = 16
		local segAngle = math.pi * 2 / segments
		local chord = 2 * R * math.sin(segAngle / 2) + 0.4
		for k = 0, segments - 1 do
			local theta = archTheta + k * segAngle
			if k == 0 then
				-- Arch opening: fill above the lintel only
				LPcf(Vector3.new(chord, wallH - 9.5, 1.7),
					polarCF(theta, R, floorY + 9.5 + (wallH - 9.5) / 2),
					theme.Wall, Enum.Material.Slate)
			elseif k % 2 == 0 then
				-- Window panel: lower + upper + glass pane
				LPcf(Vector3.new(chord, 3.2, 1.7), polarCF(theta, R, floorY + 1.6),
					theme.Wall, Enum.Material.Slate)
				LPcf(Vector3.new(chord, 2.6, 1.7),
					polarCF(theta, R, floorY + wallH - 1.3), theme.Wall, Enum.Material.Slate)
				local glass = LPcf(Vector3.new(chord, wallH - 5.8, 0.35),
					polarCF(theta, R, floorY + 3.2 + (wallH - 5.8) / 2),
					Color3.fromRGB(190, 225, 245), Enum.Material.Glass,
					{ Transparency = 0.82 })
				glass.CanQuery = false
			else
				-- Solid panel with trim band
				LPcf(Vector3.new(chord, wallH, 1.7), polarCF(theta, R, floorY + wallH / 2),
					theme.Trim, Enum.Material.Slate)
			end
		end
		-- Pillars at every other segment joint
		for k = 0, 7 do
			local theta = archTheta + segAngle / 2 + k * segAngle * 2
			LP(Vector3.new(2.2, wallH, 2.2), polar(theta, R, floorY + wallH / 2),
				theme.Wall, Enum.Material.Slate)
		end

		-- Arch frame: pillars, lintel, floor-name plaque
		for _, side in ipairs({ -1, 1 }) do
			LP(Vector3.new(1.6, 8, 2.6),
				polar(archTheta + side * segAngle / 2, R, floorY + 4),
				theme.Trim, Enum.Material.SmoothPlastic)
		end
		LPcf(Vector3.new(chord + 2.4, 1.5, 2.8), polarCF(archTheta, R, floorY + 8.75),
			theme.Trim, Enum.Material.SmoothPlastic)
		makeSign(model, towerCF * polarCF(archTheta, R + 0.95, floorY + 8.75),
			Vector3.new(9.6, 1.45, 0.3), WOOD_DARK, name,
			Color3.fromRGB(255, 225, 130), Enum.NormalId.Back)

		-- Gate barrier filling the arch (PlayerManager hides it on unlock)
		local gate = LPcf(Vector3.new(chord - 0.3, 8, 0.6),
			polarCF(archTheta, R, floorY + 4), theme.Gate, Enum.Material.Neon,
			{ Name = "Gate" .. i, Transparency = 0.45, CanCollide = true })
		tag(gate, "Gate", { TowerIndex = index, FloorIndex = i })

		-- Lock sign on the stair-approach side of the arch
		local _, lockLabel = makeSign(model,
			towerCF * polarCF(archTheta - math.rad(27), R + 0.9, floorY + 5.6),
			Vector3.new(8.6, 2.3, 0.35), Color3.fromRGB(60, 50, 55), "LOCKED",
			Color3.fromRGB(255, 200, 90), Enum.NormalId.Back)
		tag(lockLabel, "LockSign", { TowerIndex = index, FloorIndex = i })

		-- Deposit pedestal inside, offset from the entry path
		local pedTheta = archTheta - math.rad(22)
		local pedestal = LP(Vector3.new(1.7, 1.5, 1.7),
			polar(pedTheta, R - 4.2, floorY + 0.75), STONE_DARK, Enum.Material.Slate,
			{ Name = "DepositPedestal" })
		tag(pedestal, "DepositPedestal", { TowerIndex = index, FloorIndex = i })
		LP(Vector3.new(1.2, 0.8, 1.2), polar(pedTheta, R - 4.2, floorY + 1.9),
			theme.Gate, Enum.Material.Neon, { Transparency = 0.15, CanCollide = false })
		local depositPrompt = makePrompt(pedestal, "Deposit Slimes", name, 12)
		depositPrompt.RequiresLineOfSight = true

		torch(archTheta - math.rad(16), R + 1.3, floorY + 6.2)
		torch(archTheta + math.rad(16), R + 1.3, floorY + 6.2)

		local center = worldPoint(Vector3.new(0, floorY, 0))
		local wander = Vector3.new((R - 3.5) * 2, 0, (R - 3.5) * 2)
		local teleportLocal = polar(archTheta, R - 6, floorY + 3)
		local teleportCF = towerCF
			* CFrame.lookAt(teleportLocal, Vector3.new(0, floorY + 3, 0))
		floors[i] = {
			Index = i,
			Kind = kind,
			Name = name,
			Center = center,
			Size = wander,
			DepositPrompt = depositPrompt,
			Gate = gate,
			LockLabel = lockLabel,
			TeleportCFrame = teleportCF,
		}
		makeMarker(model, "FloorCenter", CFrame.new(center), {
			TowerIndex = index, FloorIndex = i, Kind = kind,
			FloorName = name, WanderSize = wander,
		})
		makeMarker(model, "TeleportPoint", teleportCF,
			{ TowerIndex = index, FloorIndex = i })
	end

	------------------------------------------------------------------
	-- External circular staircase: spiral steps wrapping the tower,
	-- half a turn per floor, landing at each floor arch. Walkable
	-- ground -> top floor; locked gates block floors, not the stairs.
	------------------------------------------------------------------
	local stepsPerFloor = 12
	local stepAngle = math.pi / stepsPerFloor -- 15 degrees per step
	local function stairRadiusAtY(y)
		local f = (y - 1) / H + 1
		return baseRadius - (f - 1) * 0.7 + 3.6
	end
	local railPoints = {}
	local function railPost(theta, radius, topY)
		LP(Vector3.new(0.4, 3, 0.4), polar(theta, radius, topY + 1.5),
			WOOD_DARK, Enum.Material.Wood)
		table.insert(railPoints, polar(theta, radius, topY + 3))
	end

	for i = 1, Config.TotalFloors do
		local floorY = (i - 1) * H + 1
		local R = radiusAtFloor(i)
		local archTheta = (i - 1) * math.pi
		-- Landing platform at the arch (top at floorY)
		LPcf(Vector3.new(10, 1, 5.8), polarCF(archTheta, R + 3.3, floorY - 0.5),
			STONE, Enum.Material.Slate, { Name = "Landing" .. i })
		if i > 1 then -- support posts down to the landing two floors below
			for _, dt in ipairs({ -5.4, 5.4 }) do
				local pp = polar(archTheta, R + 5.6, 0)
					+ Vector3.new(math.cos(archTheta), 0, math.sin(archTheta)) * dt
				LP(Vector3.new(0.7, H * 2, 0.7),
					Vector3.new(pp.X, floorY - H - 0.5, pp.Z), STONE_DARK, Enum.Material.Slate)
			end
		end
		railPost(archTheta, R + 5.9, floorY)
		if i < Config.TotalFloors then
			for k = 1, stepsPerFloor - 1 do
				local theta = archTheta + k * stepAngle
				local stepTopY = floorY + k * H / stepsPerFloor
				local sr = stairRadiusAtY(stepTopY)
				LPcf(Vector3.new(6.4, 0.55, 4.8), polarCF(theta, sr, stepTopY - 0.28),
					STONE, Enum.Material.Slate, { Name = "StairStep" })
				if k % 4 == 0 then -- bracket strut back to the tower wall
					LPcf(Vector3.new(0.5, 0.5, 5.6), polarCF(theta, sr - 0.6, stepTopY - 0.9),
						STONE_DARK, Enum.Material.Slate)
				end
				railPost(theta, sr + 2.2, stepTopY) -- every step: rail chords stay clear of walkway
			end
		end
	end
	-- Top rail segments between consecutive posts
	for i = 1, #railPoints - 1 do
		local a, b = railPoints[i], railPoints[i + 1]
		local mid = (a + b) / 2
		local len = (b - a).Magnitude
		LPcf(Vector3.new(0.35, 0.35, len), CFrame.lookAt(mid, b),
			WOOD, Enum.Material.Wood)
	end

	-- Roof: stacked cone discs + dome + finial pole, flag, glowing orb
	local topR = radiusAtFloor(Config.TotalFloors)
	local roofBaseY = (Config.TotalFloors - 1) * H + 1 + wallH
	local roofDiameters = { (topR + 2.4) * 2, (topR - 0.6) * 2, (topR - 3.6) * 2, (topR - 6.6) * 2 }
	for i, d in ipairs(roofDiameters) do
		local color = (i % 2 == 1) and Color3.fromRGB(90, 70, 120) or STONE_DARK
		LPdisc(d, 2, Vector3.new(0, roofBaseY + (i - 1) * 2 + 1, 0),
			color, Enum.Material.Slate)
	end
	local roofTopY = roofBaseY + #roofDiameters * 2
	local dome = LP(Vector3.new(7, 4.6, 7), Vector3.new(0, roofTopY + 1.6, 0),
		Color3.fromRGB(90, 70, 120), Enum.Material.Slate, { Name = "RoofDome" })
	dome.Shape = Enum.PartType.Ball
	LP(Vector3.new(0.55, 9, 0.55), Vector3.new(0, roofTopY + 7, 0), WOOD_DARK, Enum.Material.Wood)
	LP(Vector3.new(4.6, 2.6, 0.3), Vector3.new(2.55, roofTopY + 10, 0), towerColor, Enum.Material.Fabric)
	LP(Vector3.new(1.7, 1.7, 1.7), Vector3.new(0, roofTopY + 12.2, 0), towerColor,
		Enum.Material.Neon, { CanCollide = false, Name = "RoofOrb" })

	local spawnLocal = polar(0, baseRadius + 11, 3)
	local spawnCF = towerCF * CFrame.lookAt(spawnLocal, Vector3.new(0, 3, 0))
	makeMarker(model, "TowerSpawn", spawnCF, { TowerIndex = index })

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
-- Biome landmarks: one signature structure per biome, placed beside
-- the entrance path so it is visible on arrival.
----------------------------------------------------------------------

local function landmarkSpot(biome)
	local a = math.rad(biome.Angle)
	local dir = Vector3.new(math.cos(a), 0, math.sin(a))
	local perp = Vector3.new(-math.sin(a), 0, math.cos(a))
	for _, dist in ipairs({ 268, 292, 248, 318 }) do
		for _, off in ipairs({ -44, 44, -60, 60 }) do
			local p = dir * dist + perp * off
			if Config.BiomeAt(p.X, p.Z) == biome.Id
				and not nearEntrancePath(p.X, p.Z, 30) then
				return p
			end
		end
	end
	return biome.Center + perp * 44
end

local function buildLandmark(parent, biome)
	local pos = landmarkSpot(biome)
	local model = Instance.new("Model")
	model.Name = biome.Id .. "Landmark"
	model.Parent = parent
	local cf = CFrame.lookAt(pos, Vector3.new(0, 0, 0)) -- -Z faces garden
	local function MP(size, offset, color, material, opts)
		return makePart(model, size, cf * CFrame.new(offset), color, material, opts)
	end
	local function MPcf(size, localCF, color, material, opts)
		return makePart(model, size, cf * localCF, color, material, opts)
	end
	local function MPdisc(diameter, height, offset, color, material, opts)
		return makeDisc(model, diameter, height, cf * CFrame.new(offset),
			color, material, opts)
	end
	local function world(offset)
		return (cf * CFrame.new(offset)).Position
	end

	if biome.Id == "Forest" then
		-- Giant elder tree with hanging lanterns + mushroom ring
		MPdisc(30, 1.2, Vector3.new(0, 0.4, 0), Color3.fromRGB(90, 150, 80),
			Enum.Material.Grass)
		for i = 1, 4 do
			local w = 9 - i * 1.5
			MP(Vector3.new(w, 7, w), Vector3.new(0, 3.5 + (i - 1) * 6.4, 0),
				WOOD_DARK, Enum.Material.Wood)
		end
		for i = 1, 5 do -- roots
			local ra = math.rad(i * 72)
			MPcf(Vector3.new(2.2, 2.2, 11),
				CFrame.new(math.sin(ra) * 7, 1, -math.cos(ra) * 7)
					* CFrame.Angles(0, -ra, 0), WOOD_DARK, Enum.Material.Wood)
		end
		local canopy = { { 0, 31, 0, 30 }, { -11, 26, 4, 19 }, { 11, 27, -3, 20 },
			{ 0, 37, 0, 20 }, { -6, 22, -9, 15 }, { 8, 23, 9, 16 } }
		for i, c in ipairs(canopy) do
			local shade = i % 2 == 1 and Color3.fromRGB(46, 120, 58)
				or Color3.fromRGB(70, 160, 78)
			MP(Vector3.new(c[4], c[4] * 0.55, c[4]), Vector3.new(c[1], c[2], c[3]),
				shade, Enum.Material.Grass)
		end
		for i = 1, 8 do -- hanging lanterns
			local la = math.rad(i * 45 + 12)
			local lx, lz = math.sin(la) * 13, -math.cos(la) * 13
			MP(Vector3.new(0.22, 4.5, 0.22), Vector3.new(lx, 23.5, lz),
				BLACK, Enum.Material.SmoothPlastic, { CanCollide = false })
			MP(Vector3.new(1.3, 1.6, 1.3), Vector3.new(lx, 20.8, lz),
				FLAME, Enum.Material.Neon, { CanCollide = false })
		end
		for i = 1, 9 do -- mushroom ring
			local ma = math.rad(i * 40)
			makeMushroom(model, world(Vector3.new(math.sin(ma) * 17, 0, -math.cos(ma) * 17)),
				1.5, i % 2 == 1 and Color3.fromRGB(220, 80, 80)
					or Color3.fromRGB(240, 160, 80), false)
		end
	elseif biome.Id == "Swamp" then
		-- Crooked hut on stilts over a murky pond, glowing mushrooms
		MPdisc(44, 0.5, Vector3.new(0, 0.25, 0), Color3.fromRGB(70, 110, 70),
			Enum.Material.Glass, { Transparency = 0.35, CanCollide = false })
		for _, sx in ipairs({ -7, 7 }) do
			for _, sz in ipairs({ -6, 6 }) do
				MP(Vector3.new(1.3, 9, 1.3), Vector3.new(sx, 4.5, sz),
					WOOD_DARK, Enum.Material.Wood)
			end
		end
		MP(Vector3.new(19, 1.2, 16), Vector3.new(0, 9.4, 0), WOOD, Enum.Material.Wood)
		MP(Vector3.new(15, 8.5, 12), Vector3.new(0, 14.2, 0.6),
			Color3.fromRGB(130, 105, 75), Enum.Material.Wood)
		MP(Vector3.new(4.2, 6.4, 0.5), Vector3.new(-2.5, 13.2, -5.6),
			Color3.fromRGB(60, 45, 35), Enum.Material.Wood) -- door
		MP(Vector3.new(3.4, 3, 0.4), Vector3.new(3.8, 15, -5.6),
			Color3.fromRGB(255, 210, 110), Enum.Material.Neon, { CanCollide = false })
		for i = 1, 4 do -- crooked stacked roof
			local w = 19 - i * 3.4
			MPcf(Vector3.new(w, 1.7, 16 - i * 2.6),
				CFrame.new((i % 2 == 0) and 0.7 or -0.7, 19.2 + i * 1.7, 0.6)
					* CFrame.Angles(0, 0, math.rad(i % 2 == 0 and 3 or -3)),
				Color3.fromRGB(85, 95, 60), Enum.Material.Grass)
		end
		MP(Vector3.new(0.5, 3.4, 0.5), Vector3.new(6.5, 11.6, -7.4),
			WOOD_DARK, Enum.Material.Wood)
		MP(Vector3.new(1.4, 1.7, 1.4), Vector3.new(6.5, 14, -7.4),
			Color3.fromRGB(170, 255, 160), Enum.Material.Neon, { CanCollide = false })
		for i = 1, 7 do
			local ma = math.rad(i * 51 + 20)
			makeMushroom(model, world(Vector3.new(math.sin(ma) * 19, 0, -math.cos(ma) * 19)),
				1.7, biome.AccentColor, true)
		end
		makeReeds(model, world(Vector3.new(-16, 0, -10)), 6)
		makeReeds(model, world(Vector3.new(15, 0, 9)), 5)
	elseif biome.Id == "Aqua" then
		-- Waterfall arch rocks pouring into a lagoon pool, coral garden
		MPdisc(48, 0.5, Vector3.new(0, 0.25, 2), Color3.fromRGB(70, 175, 235),
			Enum.Material.Glass, { Transparency = 0.35, CanCollide = false })
		for _, sx in ipairs({ -11, 11 }) do
			for i = 1, 4 do
				local w = 10 - i * 1.4
				MPcf(Vector3.new(w, 6.5, w),
					CFrame.new(sx, 3.2 + (i - 1) * 6, 6)
						* CFrame.Angles(0, math.rad(i * 16), 0),
					Color3.fromRGB(120, 135, 145), Enum.Material.Slate)
			end
		end
		MPcf(Vector3.new(30, 5.5, 9), CFrame.new(0, 27, 6) * CFrame.Angles(0, 0, math.rad(2)),
			Color3.fromRGB(130, 145, 155), Enum.Material.Slate)
		MP(Vector3.new(9, 25, 1.2), Vector3.new(0, 13.5, 2.5),
			Color3.fromRGB(110, 200, 250), Enum.Material.Glass,
			{ Transparency = 0.35, CanCollide = false, Name = "Waterfall" })
		MP(Vector3.new(5, 25, 1), Vector3.new(0, 13.5, 1.6),
			Color3.fromRGB(190, 235, 255), Enum.Material.Glass,
			{ Transparency = 0.45, CanCollide = false })
		MPdisc(17, 0.7, Vector3.new(0, 0.7, 0), WHITE, Enum.Material.SmoothPlastic,
			{ Transparency = 0.35, CanCollide = false }) -- foam
		makeCoralAt(model, world(Vector3.new(-17, 0, -8)), 1.6)
		makeCoralAt(model, world(Vector3.new(17, 0, -6)), 1.3)
		makeCoralAt(model, world(Vector3.new(13, 0, -15)), 1)
		makePalm(model, world(Vector3.new(-19, 0, 6)), 1.25)
		makePalm(model, world(Vector3.new(20, 0, 8)), 1.05)
		for i = 1, 6 do -- bubbles rising by the falls
			MP(Vector3.new(1.1, 1.1, 1.1),
				Vector3.new(-7 + i * 2.6, 3 + i * 3.4, -1),
				Color3.fromRGB(190, 230, 255), Enum.Material.Glass,
				{ Transparency = 0.55, CanCollide = false })
		end
	elseif biome.Id == "Tundra" then
		-- Ice shard castle cluster + frozen arch over a frozen pond
		MPdisc(46, 0.4, Vector3.new(0, 0.2, 0), Color3.fromRGB(180, 225, 248),
			Enum.Material.Ice, { Transparency = 0.15, CanCollide = false })
		local towers = { { -12, 4, 30 }, { 0, 9, 40 }, { 12, 4, 26 } }
		for _, tw in ipairs(towers) do
			local levels = 5
			for i = 1, levels do
				local w = 11 - i * 1.5
				local h = tw[3] / levels
				MPdisc(w, h, Vector3.new(tw[1], h * (i - 0.5), tw[2]),
					i % 2 == 1 and Color3.fromRGB(170, 220, 248)
						or Color3.fromRGB(200, 238, 255),
					Enum.Material.Ice, { Transparency = 0.18 })
			end
			MP(Vector3.new(2.2, 3, 2.2), Vector3.new(tw[1], tw[3] + 1.2, tw[2]),
				Color3.fromRGB(220, 250, 255), Enum.Material.Neon, { CanCollide = false })
		end
		MPcf(Vector3.new(27, 3.4, 4), CFrame.new(0, 17, -4) * CFrame.Angles(0, 0, math.rad(2)),
			Color3.fromRGB(190, 232, 252), Enum.Material.Ice, { Transparency = 0.2 })
		for _, sx in ipairs({ -12, 12 }) do
			MP(Vector3.new(3.4, 16, 3.4), Vector3.new(sx, 8, -4),
				Color3.fromRGB(170, 220, 248), Enum.Material.Ice, { Transparency = 0.18 })
		end
		makeIceSpikeAt(model, world(Vector3.new(-19, 0, -10)), 1.5)
		makeIceSpikeAt(model, world(Vector3.new(19, 0, -9)), 1.2)
		makePine(model, world(Vector3.new(-21, 0, 8)), 1.3, true)
		makePine(model, world(Vector3.new(22, 0, 10)), 1.1, true)
	elseif biome.Id == "Desert" then
		-- Sandstone pyramid + ruin pillars + oasis palms
		for i = 1, 6 do
			local w = 42 - i * 6
			MP(Vector3.new(w, 4.6, w), Vector3.new(0, 2.3 + (i - 1) * 4.6, 8),
				i % 2 == 1 and Color3.fromRGB(222, 190, 140)
					or Color3.fromRGB(205, 168, 118), Enum.Material.Sandstone)
		end
		MP(Vector3.new(3, 3, 3), Vector3.new(0, 29.6, 8),
			Color3.fromRGB(255, 210, 90), Enum.Material.Neon, { CanCollide = false })
		MP(Vector3.new(6, 8.5, 1.2), Vector3.new(0, 4.25, -13.4),
			Color3.fromRGB(70, 52, 38), Enum.Material.Slate) -- entrance
		MP(Vector3.new(9, 1.6, 2), Vector3.new(0, 9.3, -13.4),
			Color3.fromRGB(190, 150, 100), Enum.Material.Sandstone)
		for i, px in ipairs({ -24, -17, 17, 24 }) do -- ruin pillars, broken heights
			local h = ({ 15, 9, 12, 6 })[i]
			MPdisc(4.4, h, Vector3.new(px, h / 2, -12),
				Color3.fromRGB(215, 180, 130), Enum.Material.Sandstone)
			MP(Vector3.new(5.6, 1.4, 5.6), Vector3.new(px, h + 0.7, -12),
				Color3.fromRGB(195, 158, 108), Enum.Material.Sandstone)
		end
		MPcf(Vector3.new(15, 1.8, 4), CFrame.new(-20, 16.4, -12)
			* CFrame.Angles(0, 0, math.rad(-4)),
			Color3.fromRGB(205, 168, 118), Enum.Material.Sandstone)
		makePond(model, world(Vector3.new(20, 0, -22)), 24,
			Color3.fromRGB(70, 170, 230), 0.32)
		makePalm(model, world(Vector3.new(31, 0, -18)), 1.2)
		makePalm(model, world(Vector3.new(10, 0, -27)), 0.95)
		makeCactus(model, world(Vector3.new(-27, 0, -20)), 1.3)
	end
	model.WorldPivot = CFrame.new(pos)
	return model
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
		buildLandmark(folder, biome)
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

----------------------------------------------------------------------
-- Editor Library: self-contained decor prefabs Euce can copy/place.
-- Returns Folder "Library" with Decor subfolder; models sit on a tidy
-- grid (spacing 14), pivot at ground center. Caller parents it
-- (e.g. ServerStorage/Library) during the editor bake.
----------------------------------------------------------------------

function MapBuilder.BuildLibrary()
	local savedCount = PartCount
	local library = Instance.new("Folder")
	library.Name = "Library"
	local decor = Instance.new("Folder")
	decor.Name = "Decor"
	decor.Parent = library

	local prefabs = {
		{ "PineTree", function(m, p) makePine(m, p, 1, true) end },
		{ "LeafTree", function(m, p) makeTree(m, p, 1, LEAF) end },
		{ "Cactus", function(m, p) makeCactus(m, p, 1) end },
		{ "Mushroom", function(m, p)
			makeMushroom(m, p, 1.6, Color3.fromRGB(220, 80, 80), false) end },
		{ "Rock", function(m, p) makeRock(m, p, 1.2) end },
		{ "CrystalCluster", function(m, p)
			makeCrystalClusterAt(m, p, Color3.fromRGB(190, 130, 245), 1) end },
		{ "LampPost", function(m, p) makeLampPost(m, p, 1) end },
		{ "Fence", function(m, p) makeFenceSegment(m, CFrame.new(p), 7) end },
		{ "Crate", function(m, p) makeCrate(m, p, 1, 0) end },
		{ "Barrel", function(m, p) makeBarrel(m, p, 1) end },
		{ "Signpost", function(m, p)
			makeSignpost(m, p, "Sign", p + Vector3.new(0, 0, -10)) end },
		{ "Torch", function(m, p) makeTorchStand(m, p, 1) end },
		{ "IceSpike", function(m, p) makeIceSpikeAt(m, p, 1) end },
		{ "Coral", function(m, p) makeCoralAt(m, p, 1) end },
		{ "PalmTree", function(m, p) makePalm(m, p, 1) end },
		{ "HedgeBlock", function(m, p) makeHedgeBlock(m, p, 0) end },
		{ "GateArch", function(m, p)
			local cf = CFrame.new(p)
			for _, dx in ipairs({ -5, 5 }) do
				makePart(m, Vector3.new(2.4, 10, 2.4), cf * CFrame.new(dx, 5, 0),
					STONE, Enum.Material.Slate)
				makePart(m, Vector3.new(3.2, 1.1, 3.2), cf * CFrame.new(dx, 10.4, 0),
					STONE_DARK, Enum.Material.Slate)
				makePart(m, Vector3.new(0.45, 1.4, 0.45), cf * CFrame.new(dx, 6, -1.6),
					WOOD_DARK, Enum.Material.Wood, { CanCollide = false })
				makePart(m, Vector3.new(0.85, 1, 0.85), cf * CFrame.new(dx, 7.2, -1.6),
					FLAME, Enum.Material.Neon, { CanCollide = false })
			end
			makePart(m, Vector3.new(13.5, 1.8, 3), cf * CFrame.new(0, 11.2, 0),
				WOOD_DARK, Enum.Material.Wood)
			makeSign(m, cf * CFrame.new(0, 9, -1.65), Vector3.new(11, 2.4, 0.4),
				WOOD_DARK, "Gate", CREAM, Enum.NormalId.Front)
		end },
	}

	for i, prefab in ipairs(prefabs) do
		local col = (i - 1) % 6
		local row = math.floor((i - 1) / 6)
		local gridPos = Vector3.new(col * 14, 0, row * 14)
		local model = Instance.new("Model")
		model.Name = prefab[1]
		model.Parent = decor
		prefab[2](model, gridPos)
		model.WorldPivot = CFrame.new(gridPos)
	end

	print("[MapBuilder] library built, prefabs: " .. #prefabs
		.. ", parts: " .. (PartCount - savedCount))
	PartCount = savedCount
	return library
end

return MapBuilder
