-- Main.server.lua
-- Bootstrap: creates remotes, builds the map, starts every manager.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

-- Remotes ---------------------------------------------------------------
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local function makeRemote(name)
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

makeRemote("ShopAction")   -- client -> server: ("SellAll") / ("Buy", typeId) / ("BuyUpgrade", upgradeId)
makeRemote("BattleAction") -- client -> server: ("Attack") / ("Skill") / ("Heal") / ("Flee")
makeRemote("BattleUpdate") -- server -> client: battle state table, or nil when battle ends
makeRemote("Notify")       -- server -> client: (message, kind) kind = "info" | "good" | "bad"
makeRemote("OpenShop")     -- server -> client: open the shop GUI
makeRemote("TowerAction")  -- client -> server: ("Unlock", floor) / ("UpgradeCapacity", floor) / ("Teleport", floor) / ("RequestState")
makeRemote("TowerUpdate")  -- server -> client: tower floors state table
makeRemote("SynthesisAction") -- client -> server: ("Synthesize", carryIndexA, carryIndexB) / ("RequestState")
makeRemote("SynthesisUpdate") -- server -> client: { Open=bool, Carry={typeIds} }

-- Managers --------------------------------------------------------------
local MapBuilder = require(ServerScriptService:WaitForChild("MapBuilder"))
local BakedMapRefs = require(ServerScriptService:WaitForChild("BakedMapRefs"))
local SlimeManager = require(ServerScriptService:WaitForChild("SlimeManager"))
local PlayerManager = require(ServerScriptService:WaitForChild("PlayerManager"))
local ShopManager = require(ServerScriptService:WaitForChild("ShopManager"))
local BattleManager = require(ServerScriptService:WaitForChild("BattleManager"))
local SynthesisManager = require(ServerScriptService:WaitForChild("SynthesisManager"))

-- Prefer the baked editor map (Workspace/Map) so Studio edits persist;
-- fall back to building the map at runtime when no baked map is present.
local mapRefs = BakedMapRefs.Collect() or MapBuilder.Build()

PlayerManager.Init(mapRefs, remotes, SlimeManager)
SlimeManager.Init(mapRefs, PlayerManager)
ShopManager.Init(mapRefs, remotes, PlayerManager)
BattleManager.Init(mapRefs, remotes, PlayerManager)
SynthesisManager.Init(mapRefs, remotes, PlayerManager)

print("[SlimeRanch] " .. Config.GameName .. " is running. Catch slimes, grow goop, battle!")
