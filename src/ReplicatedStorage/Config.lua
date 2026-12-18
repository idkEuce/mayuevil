-- Config.lua
-- Shared game configuration for Slime Rancher x Grow a Garden x FF PvP.
-- Plain Lua only (no Luau type annotations) so files can be syntax-checked anywhere.

local Config = {}

Config.GameName = "Slime Ranch: Goop Gardens"
Config.DataStoreName = "SlimeRanchGoopGardens_v1"

-- Economy / ranch
Config.StartGoop = 50
Config.StartCarryCapacity = 5
Config.StartPenCapacity = 6
Config.GoopInterval = 20 -- seconds between goop orbs per pen slime
Config.MaxGoopOrbsPerPen = 40
Config.WildSlimesPerBiome = 7
Config.WildRespawnDelay = 8
Config.GoldenSpawnChance = 0.02

Config.Upgrades = {
	Carry = { Name = "Vacuum Tank +2", Costs = { 100, 200, 400, 800 } },
	Pen = { Name = "Pen Space +2", Costs = { 150, 300, 600, 1200 } },
}

-- Slime types. Element drives the PvP type chart.
-- GoopValue = goop per orb dropped in a pen. SellPrice/BuyPrice in goop.
Config.SlimeTypes = {
	Meadow = {
		Name = "Meadow Slime", Element = "Nature",
		Color = Color3.fromRGB(94, 204, 92), AccentColor = Color3.fromRGB(46, 139, 62),
		HP = 60, Attack = 12, Defense = 8, Speed = 10,
		GoopValue = 5, SellPrice = 20, BuyPrice = 50, Size = 3.2,
	},
	Desert = {
		Name = "Desert Slime", Element = "Earth",
		Color = Color3.fromRGB(232, 197, 130), AccentColor = Color3.fromRGB(176, 132, 74),
		HP = 80, Attack = 14, Defense = 12, Speed = 7,
		GoopValue = 8, SellPrice = 35, BuyPrice = 90, Size = 3.4,
	},
	Frost = {
		Name = "Frost Slime", Element = "Frost",
		Color = Color3.fromRGB(150, 220, 245), AccentColor = Color3.fromRGB(84, 160, 210),
		HP = 70, Attack = 16, Defense = 10, Speed = 11,
		GoopValue = 12, SellPrice = 55, BuyPrice = 140, Size = 3.2,
	},
	Magma = {
		Name = "Magma Slime", Element = "Fire",
		Color = Color3.fromRGB(245, 110, 60), AccentColor = Color3.fromRGB(150, 40, 25),
		HP = 75, Attack = 20, Defense = 9, Speed = 12,
		GoopValue = 18, SellPrice = 85, BuyPrice = 220, Size = 3.4,
	},
	Crystal = {
		Name = "Crystal Slime", Element = "Crystal",
		Color = Color3.fromRGB(196, 140, 240), AccentColor = Color3.fromRGB(120, 70, 190),
		HP = 90, Attack = 22, Defense = 16, Speed = 13,
		GoopValue = 30, SellPrice = 150, BuyPrice = 400, Size = 3.6,
	},
	Golden = {
		Name = "Golden Slime", Element = "Crystal",
		Color = Color3.fromRGB(255, 205, 60), AccentColor = Color3.fromRGB(200, 145, 20),
		HP = 100, Attack = 25, Defense = 18, Speed = 16,
		GoopValue = 60, SellPrice = 500, BuyPrice = nil, Size = 3.0,
	},
}

-- Order used by the shop GUI.
Config.ShopOrder = { "Meadow", "Desert", "Frost", "Magma", "Crystal", "Golden" }

-- Type chart: Config.TypeChart[AttackerElement][DefenderElement] = damage multiplier.
Config.TypeChart = {
	Fire = { Nature = 1.5, Frost = 1.5, Earth = 0.75, Fire = 0.75 },
	Nature = { Earth = 1.5, Fire = 0.75, Frost = 0.75 },
	Earth = { Fire = 1.5, Nature = 0.75, Frost = 0.75 },
	Frost = { Nature = 1.5, Earth = 1.25, Fire = 0.75, Frost = 0.75 },
	Crystal = { Nature = 1.25, Earth = 1.25, Fire = 1.25, Frost = 1.25, Crystal = 0.75 },
}

function Config.TypeMultiplier(attackerElement, defenderElement)
	local row = Config.TypeChart[attackerElement]
	if row and row[defenderElement] then
		return row[defenderElement]
	end
	return 1
end

-- Biomes arranged in a pentagon around the hub.
local function biomeCenter(angleDegrees, radius)
	local a = math.rad(angleDegrees)
	return Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
end

Config.BiomeRadius = 300
Config.BiomeSize = 180
Config.Biomes = {
	{
		Id = "Meadow", Name = "Meadow Fields", SlimeType = "Meadow",
		Center = biomeCenter(90, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(96, 176, 84), GroundMaterial = Enum.Material.Grass,
		DecorColor = Color3.fromRGB(60, 130, 60), AccentColor = Color3.fromRGB(240, 120, 160),
	},
	{
		Id = "Desert", Name = "Sunbaked Desert", SlimeType = "Desert",
		Center = biomeCenter(162, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(228, 196, 138), GroundMaterial = Enum.Material.Sand,
		DecorColor = Color3.fromRGB(70, 160, 90), AccentColor = Color3.fromRGB(190, 120, 70),
	},
	{
		Id = "Frost", Name = "Frostpeak Tundra", SlimeType = "Frost",
		Center = biomeCenter(234, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(225, 240, 250), GroundMaterial = Enum.Material.Snow,
		DecorColor = Color3.fromRGB(140, 200, 235), AccentColor = Color3.fromRGB(90, 150, 200),
	},
	{
		Id = "Magma", Name = "Magma Fields", SlimeType = "Magma",
		Center = biomeCenter(306, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(70, 58, 58), GroundMaterial = Enum.Material.Basalt,
		DecorColor = Color3.fromRGB(240, 100, 40), AccentColor = Color3.fromRGB(255, 170, 40),
	},
	{
		Id = "Crystal", Name = "Crystal Hollow", SlimeType = "Crystal",
		Center = biomeCenter(18, Config.BiomeRadius),
		GroundColor = Color3.fromRGB(105, 90, 140), GroundMaterial = Enum.Material.Slate,
		DecorColor = Color3.fromRGB(190, 130, 245), AccentColor = Color3.fromRGB(140, 220, 255),
	},
}

-- Hub / plots / arena layout
Config.HubRadius = 48
Config.PlotCount = 8
Config.PlotRingRadius = 125
Config.PlotSize = 44
Config.PenSize = Vector3.new(32, 0, 26)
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
		Earth = "Rock Slam",
		Frost = "Blizzard Bite",
		Fire = "Flame Burst",
		Crystal = "Prism Beam",
	},
}

-- Audio. SFX use sounds built into the Roblox client (rbxasset://) so they
-- always work without uploading assets. Music is a playlist of asset ids
-- cycled in random order on the client; replace with your own ids anytime.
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
	},
}

return Config
