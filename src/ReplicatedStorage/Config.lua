-- Config.lua
-- Shared game configuration for Slime Ranch: Goop Gardens (Dungeon Tower update).
-- Plain Lua only (no Luau type annotations) so files can be syntax-checked anywhere.

local Config = {}

Config.GameName = "Slime Ranch: Goop Gardens"
Config.DataStoreName = "SlimeRanchGoopGardens_v2"
Config.MaxPlayers = 6 -- set this in Studio Game Settings too (place files cannot store it)

-- Economy / ranch
Config.StartGoop = 50
Config.StartCarryCapacity = 5
Config.GoopInterval = 20 -- seconds between goop orbs per tower slime
Config.MaxGoopOrbsPerPlayer = 60
Config.WildSlimesPerBiome = 8
Config.WildRespawnDelay = 8
Config.GoldenSpawnChance = 0.02

Config.Upgrades = {
	Carry = { Name = "Vacuum Tank +2", Costs = { 100, 200, 400, 800 } },
}

-- Dungeon garden tower: floors 1-5 are freezone (any slime), floors above are
-- biome-locked (only that biome's slime, double goop). Unlock + upgrade with goop.
Config.Tower = {
	Count = 6,
	RingRadius = 118,
	Footprint = 38, -- studs, square
	FloorHeight = 13,
	FreeFloors = 5,
	FloorCapacity = 10, -- slimes per floor, base
	CapacityUpgradeAmount = 5,
	CapacityUpgradeCosts = { 300, 700, 1500 },
	BiomeFloorOrder = { "Forest", "Aqua", "Desert", "Frost", "Magma", "Crystal" },
	BiomeGoopMultiplier = 2,
	-- Unlock cost by floor index. Floor 1 starts unlocked.
	UnlockCosts = {
		[2] = 100, [3] = 250, [4] = 500, [5] = 900,
		[6] = 1500, [7] = 2200, [8] = 3200, [9] = 4500, [10] = 6500, [11] = 9000,
	},
}
Config.TotalFloors = Config.Tower.FreeFloors + #Config.Tower.BiomeFloorOrder

-- Floor kind for an index: "Free" or a biome/slime type id.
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

-- Tiny jelly voxel slimes. Element drives the PvP type chart.
-- GoopValue = goop per orb dropped in the tower (before floor multiplier).
Config.SlimeTypes = {
	Forest = {
		Name = "Forest Slime", Element = "Nature",
		Color = Color3.fromRGB(94, 204, 92), AccentColor = Color3.fromRGB(46, 139, 62),
		HP = 60, Attack = 12, Defense = 8, Speed = 10,
		GoopValue = 5, SellPrice = 20, BuyPrice = 50, Size = 2.0,
	},
	Aqua = {
		Name = "Aqua Slime", Element = "Water",
		Color = Color3.fromRGB(80, 180, 245), AccentColor = Color3.fromRGB(35, 110, 200),
		HP = 65, Attack = 15, Defense = 9, Speed = 12,
		GoopValue = 9, SellPrice = 45, BuyPrice = 115, Size = 1.9,
	},
	Desert = {
		Name = "Desert Slime", Element = "Earth",
		Color = Color3.fromRGB(232, 197, 130), AccentColor = Color3.fromRGB(176, 132, 74),
		HP = 80, Attack = 14, Defense = 12, Speed = 7,
		GoopValue = 8, SellPrice = 35, BuyPrice = 90, Size = 2.1,
	},
	Frost = {
		Name = "Frost Slime", Element = "Frost",
		Color = Color3.fromRGB(150, 220, 245), AccentColor = Color3.fromRGB(84, 160, 210),
		HP = 70, Attack = 16, Defense = 10, Speed = 11,
		GoopValue = 12, SellPrice = 55, BuyPrice = 140, Size = 2.0,
	},
	Magma = {
		Name = "Magma Slime", Element = "Fire",
		Color = Color3.fromRGB(245, 110, 60), AccentColor = Color3.fromRGB(150, 40, 25),
		HP = 75, Attack = 20, Defense = 9, Speed = 12,
		GoopValue = 18, SellPrice = 85, BuyPrice = 220, Size = 2.1,
	},
	Crystal = {
		Name = "Crystal Slime", Element = "Crystal",
		Color = Color3.fromRGB(196, 140, 240), AccentColor = Color3.fromRGB(120, 70, 190),
		HP = 90, Attack = 22, Defense = 16, Speed = 13,
		GoopValue = 30, SellPrice = 150, BuyPrice = 400, Size = 2.3,
	},
	Golden = {
		Name = "Golden Slime", Element = "Crystal",
		Color = Color3.fromRGB(255, 205, 60), AccentColor = Color3.fromRGB(200, 145, 20),
		HP = 100, Attack = 25, Defense = 18, Speed = 16,
		GoopValue = 60, SellPrice = 500, BuyPrice = nil, Size = 1.7,
	},
}

Config.ShopOrder = { "Forest", "Aqua", "Desert", "Frost", "Magma", "Crystal", "Golden" }

-- Type chart: Config.TypeChart[AttackerElement][DefenderElement] = damage multiplier.
Config.TypeChart = {
	Fire = { Nature = 1.5, Frost = 1.5, Earth = 0.75, Water = 0.75, Fire = 0.75 },
	Nature = { Earth = 1.5, Water = 1.25, Fire = 0.75, Frost = 0.75 },
	Earth = { Fire = 1.5, Nature = 0.75, Frost = 0.75, Water = 0.75 },
	Frost = { Nature = 1.5, Earth = 1.25, Water = 1.25, Fire = 0.75, Frost = 0.75 },
	Water = { Fire = 1.5, Earth = 1.25, Nature = 0.75, Frost = 0.75, Water = 0.75 },
	Crystal = { Nature = 1.25, Earth = 1.25, Fire = 1.25, Frost = 1.25, Water = 1.25, Crystal = 0.75 },
}

function Config.TypeMultiplier(attackerElement, defenderElement)
	local row = Config.TypeChart[attackerElement]
	if row and row[defenderElement] then
		return row[defenderElement]
	end
	return 1
end

-- Six biomes in a hexagon around the hub.
local function biomeCenter(angleDegrees, radius)
	local a = math.rad(angleDegrees)
	return Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
end

Config.BiomeRadius = 315
Config.BiomeSize = 180
Config.Biomes = {
	{
		Id = "Forest", Name = "Verdant Forest", SlimeType = "Forest",
		Center = biomeCenter(90, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(80, 160, 76), GroundMaterial = Enum.Material.Grass,
		DecorColor = Color3.fromRGB(46, 110, 52), AccentColor = Color3.fromRGB(240, 120, 160),
	},
	{
		Id = "Aqua", Name = "Bubble Reef Lagoon", SlimeType = "Aqua",
		Center = biomeCenter(150, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(120, 200, 215), GroundMaterial = Enum.Material.Sand,
		DecorColor = Color3.fromRGB(60, 170, 200), AccentColor = Color3.fromRGB(255, 150, 170),
	},
	{
		Id = "Desert", Name = "Sunbaked Desert", SlimeType = "Desert",
		Center = biomeCenter(210, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(228, 196, 138), GroundMaterial = Enum.Material.Sand,
		DecorColor = Color3.fromRGB(70, 160, 90), AccentColor = Color3.fromRGB(190, 120, 70),
	},
	{
		Id = "Frost", Name = "Frostpeak Tundra", SlimeType = "Frost",
		Center = biomeCenter(270, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(225, 240, 250), GroundMaterial = Enum.Material.Snow,
		DecorColor = Color3.fromRGB(140, 200, 235), AccentColor = Color3.fromRGB(90, 150, 200),
	},
	{
		Id = "Magma", Name = "Magma Fields", SlimeType = "Magma",
		Center = biomeCenter(330, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(70, 58, 58), GroundMaterial = Enum.Material.Basalt,
		DecorColor = Color3.fromRGB(240, 100, 40), AccentColor = Color3.fromRGB(255, 170, 40),
	},
	{
		Id = "Crystal", Name = "Crystal Hollow", SlimeType = "Crystal",
		Center = biomeCenter(30, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(105, 90, 140), GroundMaterial = Enum.Material.Slate,
		DecorColor = Color3.fromRGB(190, 130, 245), AccentColor = Color3.fromRGB(140, 220, 255),
	},
}

-- Hub / arena layout
Config.HubRadius = 48
Config.ArenaCenter = Vector3.new(0, 0, -78)
Config.ArenaSize = Vector3.new(56, 0, 38)
Config.ShopPosition = Vector3.new(0, 0, 16)
Config.HubSpawn = Vector3.new(0, 4, 36)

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
		Water = "Aqua Jet",
		Earth = "Rock Slam",
		Frost = "Blizzard Bite",
		Fire = "Flame Burst",
		Crystal = "Prism Beam",
	},
}

-- Audio. SFX use sounds built into the Roblox client (rbxasset://) so they
-- always work without uploading assets. Music cycles in random order.
Config.Audio = {
	MusicVolume = 0.35,
	MusicPlaylist = {
		-- Public Creator Store tracks (APM licensed catalog etc.), checked Dec 2026.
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
	},
}

return Config
