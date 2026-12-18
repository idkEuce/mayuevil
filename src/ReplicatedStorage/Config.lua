-- Config.lua
-- Shared game configuration for Slime Ranch: Goop Gardens (Continent update).
-- Plain Lua only (no Luau type annotations) so files can be syntax-checked anywhere.

local Config = {}

Config.GameName = "Slime Ranch: Goop Gardens"
Config.DataStoreName = "SlimeRanchGoopGardens_v3"
Config.MaxPlayers = 6 -- set this in Studio Game Settings too (place files cannot store it)

-- Economy / ranch
Config.StartGoop = 50
Config.StartCarryCapacity = 5
Config.GoopInterval = 20 -- seconds between goop orbs per tower slime
Config.MaxGoopOrbsPerPlayer = 60
Config.WildSlimesPerBiome = 9
Config.WildRespawnDelay = 8
Config.GoldenSpawnChance = 0.02

Config.Upgrades = {
	Carry = { Name = "Vacuum Tank +2", Costs = { 100, 200, 400, 800 } },
}

-- Dungeon garden tower: floors 1-5 freezone (any slime), floors above are
-- biome-locked (only that biome's slime, double goop). Unlock + upgrade with goop.
Config.Tower = {
	Count = 6,
	RingRadius = 118,
	Footprint = 38,
	FloorHeight = 13,
	FreeFloors = 5,
	FloorCapacity = 10,
	CapacityUpgradeAmount = 5,
	CapacityUpgradeCosts = { 300, 700, 1500 },
	BiomeFloorOrder = { "Forest", "Swamp", "Aqua", "Desert", "Tundra" },
	BiomeGoopMultiplier = 2,
	UnlockCosts = {
		[2] = 100, [3] = 250, [4] = 500, [5] = 900,
		[6] = 1500, [7] = 2200, [8] = 3200, [9] = 4500, [10] = 6500,
	},
}
Config.TotalFloors = Config.Tower.FreeFloors + #Config.Tower.BiomeFloorOrder

function Config.FloorKind(floorIndex)
	if floorIndex <= Config.Tower.FreeFloors then
		return "Free"
	end
	return Config.Tower.BiomeFloorOrder[floorIndex - Config.Tower.FreeFloors]
end

function Config.FloorName(floorIndex)
	local kind = Config.FloorKind(floorIndex)
	if kind == "Free" then
		return "Floor " .. floorIndex .. " - Freezone Garden"
	end
	return "Floor " .. floorIndex .. " - " .. kind .. " Biome"
end

-- Tiny jelly voxel slimes. BuyPrice nil = not sold in shop (wild/synthesis only).
Config.SlimeTypes = {
	Forest = {
		Name = "Forest Slime", Element = "Nature",
		Color = Color3.fromRGB(94, 204, 92), AccentColor = Color3.fromRGB(46, 139, 62),
		HP = 60, Attack = 12, Defense = 8, Speed = 10,
		GoopValue = 5, SellPrice = 20, BuyPrice = 50, Size = 2.0,
	},
	Swamp = {
		Name = "Swamp Slime", Element = "Poison",
		Color = Color3.fromRGB(120, 170, 80), AccentColor = Color3.fromRGB(110, 70, 150),
		HP = 72, Attack = 17, Defense = 10, Speed = 9,
		GoopValue = 11, SellPrice = 50, BuyPrice = 130, Size = 2.1,
	},
	Aqua = {
		Name = "Aqua Slime", Element = "Water",
		Color = Color3.fromRGB(80, 180, 245), AccentColor = Color3.fromRGB(35, 110, 200),
		HP = 65, Attack = 15, Defense = 9, Speed = 12,
		GoopValue = 9, SellPrice = 45, BuyPrice = 115, Size = 1.9,
	},
	Desert = {
		Name = "Desert Slime", Element = "Earth",
		Color = Color3.fromRGB(245, 178, 92), AccentColor = Color3.fromRGB(176, 110, 54),
		HP = 80, Attack = 14, Defense = 12, Speed = 7,
		GoopValue = 8, SellPrice = 35, BuyPrice = 90, Size = 2.1,
	},
	Tundra = {
		Name = "Tundra Slime", Element = "Frost",
		Color = Color3.fromRGB(170, 225, 248), AccentColor = Color3.fromRGB(90, 160, 215),
		HP = 70, Attack = 16, Defense = 10, Speed = 11,
		GoopValue = 12, SellPrice = 55, BuyPrice = 140, Size = 2.0,
	},
	-- Synthesis-only hybrids
	Magma = {
		Name = "Magma Slime", Element = "Fire",
		Color = Color3.fromRGB(245, 110, 60), AccentColor = Color3.fromRGB(150, 40, 25),
		HP = 85, Attack = 23, Defense = 11, Speed = 12,
		GoopValue = 32, SellPrice = 180, BuyPrice = nil, Size = 2.1,
	},
	Crystal = {
		Name = "Crystal Slime", Element = "Crystal",
		Color = Color3.fromRGB(196, 140, 240), AccentColor = Color3.fromRGB(120, 70, 190),
		HP = 95, Attack = 24, Defense = 17, Speed = 13,
		GoopValue = 34, SellPrice = 220, BuyPrice = nil, Size = 2.3,
	},
	Toxic = {
		Name = "Toxic Slime", Element = "Poison",
		Color = Color3.fromRGB(150, 230, 70), AccentColor = Color3.fromRGB(80, 40, 130),
		HP = 88, Attack = 26, Defense = 12, Speed = 14,
		GoopValue = 42, SellPrice = 300, BuyPrice = nil, Size = 2.0,
	},
	Golden = {
		Name = "Golden Slime", Element = "Crystal",
		Color = Color3.fromRGB(255, 205, 60), AccentColor = Color3.fromRGB(200, 145, 20),
		HP = 100, Attack = 25, Defense = 18, Speed = 16,
		GoopValue = 60, SellPrice = 500, BuyPrice = nil, Size = 1.7,
	},
}

Config.ShopOrder = { "Forest", "Swamp", "Aqua", "Desert", "Tundra", "Magma", "Crystal", "Toxic", "Golden" }

-- Synthesis: combine two carried slimes at the central building.
-- Same-type pairs roll GoldenChance for a Golden Slime; fee is charged per attempt.
Config.Synthesis = {
	GoldenChance = 0.15,
	SameTypeFee = 50,
	Recipes = {
		{ A = "Forest", B = "Desert", Result = "Magma", Fee = 150 },
		{ A = "Aqua", B = "Tundra", Result = "Crystal", Fee = 200 },
		{ A = "Swamp", B = "Aqua", Result = "Toxic", Fee = 250 },
		{ A = "Swamp", B = "Desert", Result = "Magma", Fee = 180 },
	},
}

function Config.FindRecipe(typeA, typeB)
	for _, recipe in ipairs(Config.Synthesis.Recipes) do
		if (recipe.A == typeA and recipe.B == typeB) or (recipe.A == typeB and recipe.B == typeA) then
			return recipe
		end
	end
	return nil
end

-- Type chart
Config.TypeChart = {
	Fire = { Nature = 1.5, Frost = 1.5, Earth = 0.75, Water = 0.75, Fire = 0.75 },
	Nature = { Earth = 1.5, Water = 1.25, Fire = 0.75, Frost = 0.75, Poison = 0.75 },
	Poison = { Nature = 1.5, Water = 1.25, Earth = 0.75, Poison = 0.75 },
	Earth = { Fire = 1.5, Poison = 1.25, Crystal = 1.5, Nature = 0.75, Frost = 0.75, Water = 0.75 },
	Frost = { Nature = 1.5, Earth = 1.25, Water = 1.25, Fire = 0.75, Frost = 0.75 },
	Water = { Fire = 1.5, Earth = 1.25, Nature = 0.75, Frost = 0.75, Water = 0.75 },
	Crystal = { Nature = 1.25, Poison = 1.25, Earth = 1.25, Fire = 1.25, Frost = 1.25, Water = 1.25, Crystal = 0.75 },
}

function Config.TypeMultiplier(attackerElement, defenderElement)
	local row = Config.TypeChart[attackerElement]
	if row and row[defenderElement] then
		return row[defenderElement]
	end
	return 1
end

-- Continent map: flat land, organic noise-blended biome borders (Ant Evolution style).
Config.GardenRadius = 178 -- central garden area: hub building, towers, arena
Config.ContinentBaseRadius = 545
Config.BiomeCenterRadius = 345

local function biomeCenter(angleDegrees)
	local a = math.rad(angleDegrees)
	return Vector3.new(math.cos(a) * Config.BiomeCenterRadius, 0, math.sin(a) * Config.BiomeCenterRadius), angleDegrees
end

local forestCenter, forestAngle = biomeCenter(90)
local swampCenter, swampAngle = biomeCenter(162)
local aquaCenter, aquaAngle = biomeCenter(234)
local tundraCenter, tundraAngle = biomeCenter(306)
local desertCenter, desertAngle = biomeCenter(18)

Config.Biomes = {
	{
		Id = "Forest", Name = "Verdant Forest", SlimeType = "Forest",
		Center = forestCenter, Angle = forestAngle, SizeBonus = 30,
		GroundColor = Color3.fromRGB(84, 164, 78), GroundMaterial = Enum.Material.Grass,
		DecorColor = Color3.fromRGB(46, 110, 52), AccentColor = Color3.fromRGB(240, 120, 160),
	},
	{
		Id = "Swamp", Name = "Murkmire Swamp", SlimeType = "Swamp",
		Center = swampCenter, Angle = swampAngle, SizeBonus = 10,
		GroundColor = Color3.fromRGB(96, 128, 84), GroundMaterial = Enum.Material.Mud,
		DecorColor = Color3.fromRGB(70, 90, 60), AccentColor = Color3.fromRGB(150, 110, 190),
	},
	{
		Id = "Aqua", Name = "Bubble Reef Lagoon", SlimeType = "Aqua",
		Center = aquaCenter, Angle = aquaAngle, SizeBonus = 25,
		GroundColor = Color3.fromRGB(130, 205, 215), GroundMaterial = Enum.Material.Sand,
		DecorColor = Color3.fromRGB(60, 170, 200), AccentColor = Color3.fromRGB(255, 150, 170),
	},
	{
		Id = "Tundra", Name = "Frostfall Tundra", SlimeType = "Tundra",
		Center = tundraCenter, Angle = tundraAngle, SizeBonus = 15,
		GroundColor = Color3.fromRGB(228, 242, 250), GroundMaterial = Enum.Material.Snow,
		DecorColor = Color3.fromRGB(140, 200, 235), AccentColor = Color3.fromRGB(90, 150, 200),
	},
	{
		Id = "Desert", Name = "Sunbaked Desert", SlimeType = "Desert",
		Center = desertCenter, Angle = desertAngle, SizeBonus = 20,
		GroundColor = Color3.fromRGB(230, 198, 140), GroundMaterial = Enum.Material.Sand,
		DecorColor = Color3.fromRGB(70, 160, 90), AccentColor = Color3.fromRGB(190, 120, 70),
	},
}

Config.BiomeById = {}
for _, biome in ipairs(Config.Biomes) do
	Config.BiomeById[biome.Id] = biome
end

-- Deterministic value noise, shared by map generation, slime spawning and client.
local function hash2(ix, iz)
	local n = math.sin(ix * 127.1 + iz * 311.7) * 43758.5453
	return n - math.floor(n)
end

local function valueNoise(x, z, scale)
	local gx, gz = x / scale, z / scale
	local ix, iz = math.floor(gx), math.floor(gz)
	local fx, fz = gx - ix, gz - iz
	local sx = fx * fx * (3 - 2 * fx)
	local sz = fz * fz * (3 - 2 * fz)
	local a = hash2(ix, iz)
	local b = hash2(ix + 1, iz)
	local c = hash2(ix, iz + 1)
	local d = hash2(ix + 1, iz + 1)
	return a + (b - a) * sx + (c - a) * sz + (a - b - c + d) * sx * sz
end

function Config.Noise(x, z)
	return valueNoise(x, z, 95) * 0.65 + valueNoise(x, z, 40) * 0.35
end

function Config.ContinentRadiusAt(angle)
	local n = valueNoise(math.cos(angle) * 3 + 10, math.sin(angle) * 3 + 10, 1.6)
	return Config.ContinentBaseRadius + (n - 0.5) * 140
end

-- Returns bestBiomeId, secondBiomeId, blend (0 = pure best, 0.5 = border midpoint).
-- Returns "Hub" inside the garden, nil in the ocean.
function Config.BiomeBlend(x, z)
	local distOrigin = math.sqrt(x * x + z * z)
	if distOrigin < Config.GardenRadius then
		return "Hub", nil, 0
	end
	if distOrigin > Config.ContinentRadiusAt(math.atan2(z, x)) then
		return nil, nil, 0
	end
	local wobble = (Config.Noise(x, z) - 0.5) * 170
	local best, second = nil, nil
	local bestScore, secondScore = math.huge, math.huge
	for _, biome in ipairs(Config.Biomes) do
		local dx = x - biome.Center.X
		local dz = z - biome.Center.Z
		local score = math.sqrt(dx * dx + dz * dz) + wobble - (biome.SizeBonus or 0)
		if score < bestScore then
			second, secondScore = best, bestScore
			best, bestScore = biome.Id, score
		elseif score < secondScore then
			second, secondScore = biome.Id, score
		end
	end
	local diff = secondScore - bestScore
	local blend = 0
	if diff < 90 then
		blend = 0.5 * (1 - diff / 90)
	end
	return best, second, blend
end

function Config.BiomeAt(x, z)
	local best = Config.BiomeBlend(x, z)
	return best
end

-- Hub / arena layout (inside garden)
Config.HubRadius = 52
Config.ArenaCenter = Vector3.new(0, 0, -82)
Config.ArenaSize = Vector3.new(56, 0, 38)
Config.BuildingCenter = Vector3.new(0, 0, 8)
Config.HubSpawn = Vector3.new(0, 4, 44)

-- Battle (Final Fantasy style turn-based PvP)
Config.Battle = {
	PrizeGoop = 150,
	Potions = 3,
	PotionHealFraction = 0.4,
	StartMP = 30,
	SkillMPCost = 10,
	MPRegenPerTurn = 5,
	SkillPowerMultiplier = 1.6,
	CritChance = 0.12,
	CritMultiplier = 1.5,
	TurnTimeLimit = 30,
	Skills = {
		Nature = "Vine Lash",
		Poison = "Venom Splash",
		Water = "Aqua Jet",
		Earth = "Rock Slam",
		Frost = "Blizzard Bite",
		Fire = "Flame Burst",
		Crystal = "Prism Beam",
	},
}

Config.Audio = {
	MusicVolume = 0.35,
	MusicPlaylist = {
		1843403987, -- Happy Song (APMOfficial)
		1846088038, -- Morning Mood (APMOfficial)
		1837879082, -- Paradise Falls (Craig McConnell)
		1848354536, -- Relaxed Scene (Themes International)
		1841647093, -- Life in an Elevator (Jeremy Peter Godfrey)
		1845341094, -- Chill Jazz (John Graham Donaldson)
		1840511219, -- Funky Fanfare (APMOfficial)
		5410086218, -- Crab Rave (Noisestorm, Monstercat)
	},
	Sfx = {
		Boing = "rbxasset://sounds/bass.wav",
		Collect = "rbxasset://sounds/electronicpingshort.wav",
		Catch = "rbxasset://sounds/snap.mp3",
		Sell = "rbxasset://sounds/electronicpingshort.wav",
		Hit = "rbxasset://sounds/swordslash.wav",
		Heal = "rbxasset://sounds/electronicpingshort.wav",
		Click = "rbxasset://sounds/switch3.wav",
		Unlock = "rbxasset://sounds/electronicpingshort.wav",
		Synthesize = "rbxasset://sounds/electronicpingshort.wav",
	},
}

return Config
