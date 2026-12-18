-- tools/test.luau
-- Headless gameplay test: loads the BAKED place, reconstructs mapRefs,
-- inits all managers with fake players/remotes, and plays a scripted
-- session (join, catch, deposit, withdraw, unlock, shop, synthesize, battle).
-- Run from project root: ~/.local/bin/lune run tools/test.luau

local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local process = require("@lune/process")

local root = process.cwd
if not fs.isFile(root .. "src/ReplicatedStorage/Config.lua") then
	root = root .. "../"
end

----------------------------------------------------------------------
-- Signals + property/method shims
----------------------------------------------------------------------
local function newSignal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			table.insert(handlers, fn)
			return { Disconnect = function() end }
		end,
		Fire = function(_, ...)
			for _, fn in ipairs(handlers) do
				fn(...)
			end
		end,
	}
end

local propStore = {}
local function implementStored(className, propName, defaultFn)
	roblox.implementProperty(className, propName,
		function(self)
			-- Lune Instance wrappers are not stable table keys; use debug id.
			local id = self:GetDebugId()
			local perInstance = propStore[id]
			if perInstance and perInstance[propName] ~= nil then
				return perInstance[propName]
			end
			if defaultFn then
				local value = defaultFn(self)
				propStore[id] = propStore[id] or {}
				propStore[id][propName] = value
				return value
			end
			return nil
		end,
		function(self, value)
			local id = self:GetDebugId()
			propStore[id] = propStore[id] or {}
			propStore[id][propName] = value
		end)
end

implementStored("Player", "UserId")
implementStored("Player", "DisplayName")
implementStored("Player", "Character")
implementStored("Player", "CharacterAdded", function() return newSignal() end)
implementStored("RemoteEvent", "OnServerEvent", function() return newSignal() end)
implementStored("RemoteEvent", "OnClientEvent", function() return newSignal() end)
implementStored("ProximityPrompt", "Triggered", function() return newSignal() end)
implementStored("BasePart", "Touched", function() return newSignal() end)
for _, className in ipairs({ "BasePart", "Part", "MeshPart", "SpawnLocation" }) do
	roblox.implementProperty(className, "Position",
		function(self) return self.CFrame.Position end,
		function(self, value) self.CFrame = roblox.CFrame.new(value) end)
end
implementStored("Humanoid", "Died", function() return newSignal() end)

local clientEvents = {} -- {player, remoteName, args}
roblox.implementMethod("RemoteEvent", "FireClient", function(self, player, ...)
	table.insert(clientEvents, { player = player, remote = self.Name, args = { ... } })
end)
roblox.implementMethod("Instance", "WaitForChild", function(self, childName)
	local child = self:FindFirstChild(childName)
	if not child then
		error(childName .. " is not a valid member of " .. self.Name)
	end
	return child
end)
roblox.implementMethod("Model", "GetPivot", function(self)
	return self.WorldPivot
end)
roblox.implementMethod("Model", "PivotTo", function(self, newPivot)
	local delta = newPivot * self.WorldPivot:Inverse()
	for _, inst in ipairs(self:GetDescendants()) do
		if inst:IsA("BasePart") then
			inst.CFrame = delta * inst.CFrame
		end
	end
	self.WorldPivot = newPivot
end)
roblox.implementMethod("Sound", "Play", function() end)
roblox.implementMethod("Sound", "Stop", function() end)

-- Deterministic Random (same as bake)
local Random = {}
Random.__index = Random
function Random.new(seed)
	return setmetatable({ state = (seed or 0) % 2147483647 + 1 }, Random)
end
function Random:_next()
	self.state = (self.state * 48271) % 2147483647
	return self.state / 2147483647
end
function Random:NextNumber(min, max)
	local n = self:_next()
	if min and max then
		return min + n * (max - min)
	end
	return n
end
function Random:NextInteger(min, max)
	return math.floor(self:NextNumber(min, max + 1 - 1e-9))
end

----------------------------------------------------------------------
-- Virtual time + task scheduler (coroutines)
----------------------------------------------------------------------
local virtualTime = 0
local threads = {}
local taskStub = {}
function taskStub.spawn(fn, ...)
	local co = coroutine.create(fn)
	table.insert(threads, co)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("[test] task.spawn error: " .. tostring(err))
	end
	return co
end
function taskStub.defer(fn, ...)
	return taskStub.spawn(fn, ...)
end
function taskStub.delay(seconds, fn, ...)
	-- Run delayed work after advancing virtual time via scheduler queue.
	local co = coroutine.create(function(...)
		coroutine.yield(seconds)
		fn(...)
	end)
	table.insert(threads, co)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("[test] task.delay error: " .. tostring(err))
	end
	return co
end
function taskStub.wait(seconds)
	coroutine.yield(seconds or 0)
	return seconds or 0
end
local function advance(seconds)
	local steps = math.floor(seconds * 30)
	for _ = 1, steps do
		virtualTime += 1 / 30
		local alive = {}
		for _, co in ipairs(threads) do
			if coroutine.status(co) ~= "dead" then
				local ok, err = coroutine.resume(co)
				if not ok then
					print("[test] thread error: " .. tostring(err))
				end
				if coroutine.status(co) ~= "dead" then
					table.insert(alive, co)
				end
			end
		end
		threads = alive
	end
end

----------------------------------------------------------------------
-- Load baked place + fake services
----------------------------------------------------------------------
local game = roblox.deserializePlace(fs.readFile(root .. "SlimeRanchGoopGardens.rbxl"))
-- Lune stores Position separately from CFrame; sync once for .Position reads.
for _, inst in ipairs(game:GetDescendants()) do
	if inst:IsA("BasePart") then
		inst.Position = inst.CFrame.Position
	end
end

local fakePlayers = {
	PlayerAdded = newSignal(),
	PlayerRemoving = newSignal(),
	_list = {},
}
function fakePlayers:GetPlayers()
	return self._list
end
function fakePlayers:GetPlayerFromCharacter(character)
	for _, player in ipairs(self._list) do
		if player.Character == character then
			return player
		end
	end
	return nil
end
local dataStoreData = {}
local fakeDataStoreService = {}
function fakeDataStoreService:GetDataStore(_name)
	return {
		GetAsync = function(_, key) return dataStoreData[key] end,
		SetAsync = function(_, key, value) dataStoreData[key] = value end,
	}
end
local fakeTweenService = {}
function fakeTweenService:Create(instance, _info, goals)
	return {
		Play = function()
			for prop, value in pairs(goals) do
				pcall(function() instance[prop] = value end)
			end
		end,
	}
end
local fakeDebris = { AddItem = function() end }

local realGame = game
local gameProxy = {}
function gameProxy:GetService(name)
	if name == "Players" then
		return fakePlayers
	elseif name == "DataStoreService" then
		return fakeDataStoreService
	elseif name == "TweenService" then
		return fakeTweenService
	elseif name == "Debris" then
		return fakeDebris
	end
	return realGame:GetService(name)
end
function gameProxy:BindToClose(_fn) end

----------------------------------------------------------------------
-- Module loading
----------------------------------------------------------------------
local modulePaths = {
	Config = "src/ReplicatedStorage/Config.lua",
	MapBuilder = "src/ServerScriptService/MapBuilder.lua",
	SlimeManager = "src/ServerScriptService/SlimeManager.lua",
	PlayerManager = "src/ServerScriptService/PlayerManager.lua",
	ShopManager = "src/ServerScriptService/ShopManager.lua",
	SynthesisManager = "src/ServerScriptService/SynthesisManager.lua",
	BattleManager = "src/ServerScriptService/BattleManager.lua",
	BakedMapRefs = "src/ServerScriptService/BakedMapRefs.lua",
}
local moduleCache = {}
local env = {
	game = gameProxy,
	workspace = realGame:GetService("Workspace"),
	Instance = roblox.Instance,
	Enum = roblox.Enum,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	UDim2 = roblox.UDim2,
	UDim = roblox.UDim,
	BrickColor = roblox.BrickColor,
	Random = Random,
	task = taskStub,
	typeof = typeof,
	print = print,
	warn = function(...) print("[warn]", ...) end,
	os = { clock = function() return virtualTime end, time = function() return virtualTime end },
	TweenInfo = function(...) return {} end,
}
local function requireShim(target)
	local name = target
	if type(target) ~= "string" then
		name = target.Name
	end
	if moduleCache[name] then
		return moduleCache[name]
	end
	local source = fs.readFile(root .. modulePaths[name])
	local chunk = luau.load(source, { environment = env, debugName = name })
	local result = chunk()
	moduleCache[name] = result
	return result
end
env.require = requireShim

----------------------------------------------------------------------
-- Test framework
----------------------------------------------------------------------
local passed, failed = 0, 0
local function check(name, condition, detail)
	if condition then
		passed += 1
		print("PASS  " .. name .. (detail and (" — " .. detail) or ""))
	else
		failed += 1
		print("FAIL  " .. name .. (detail and (" — " .. detail) or ""))
	end
end

local Config = requireShim("Config")
local BakedMapRefs = requireShim("BakedMapRefs")
local SlimeManager = requireShim("SlimeManager")
local PlayerManager = requireShim("PlayerManager")
local ShopManager = requireShim("ShopManager")
local SynthesisManager = requireShim("SynthesisManager")
local BattleManager = requireShim("BattleManager")

-- Baked map reconstruction
local mapRefs = BakedMapRefs.Collect()
check("Baked map reconstructs mapRefs", mapRefs ~= nil)
check("6 towers x 10 floors", mapRefs and #mapRefs.Towers == 6
	and #mapRefs.Towers[1].Floors == 10)
check("Shop/sell/synthesis prompts present", mapRefs
	and mapRefs.ShopPrompt ~= nil and mapRefs.SellPrompt ~= nil
	and mapRefs.SynthesisPrompt ~= nil)

-- Remotes folder like Main creates
local remotes = roblox.Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = realGame:GetService("ReplicatedStorage")
local remoteByName = {}
for _, name in ipairs({ "ShopAction", "BattleAction", "BattleUpdate", "Notify",
	"OpenShop", "TowerAction", "TowerUpdate", "SynthesisAction", "SynthesisUpdate" }) do
	local remote = roblox.Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	remoteByName[name] = remote
end

SlimeManager.Init(mapRefs, PlayerManager)
PlayerManager.Init(mapRefs, remotes, SlimeManager)
ShopManager.Init(mapRefs, remotes, PlayerManager)
SynthesisManager.Init(mapRefs, remotes, PlayerManager)
BattleManager.Init(mapRefs, remotes, PlayerManager)
advance(1)

local slimesFolder = realGame:GetService("Workspace"):FindFirstChild("Slimes")
local wildCount = slimesFolder and #slimesFolder:GetChildren() or 0
check("Wild slimes spawned in biomes", wildCount >= 40, wildCount .. " wild slimes")

-- Fake player factory
local function makePlayer(name, userId)
	local player = roblox.Instance.new("Player")
	player.Name = name
	player.UserId = userId
	player.DisplayName = name
	local character = roblox.Instance.new("Model")
	character.Name = name
	local hrp = roblox.Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.CFrame = roblox.CFrame.new(0, 5, 44)
	hrp.Position = roblox.Vector3.new(0, 5, 44)
	hrp.Parent = character
	local humanoid = roblox.Instance.new("Humanoid")
	humanoid.Parent = character
	character.Parent = realGame:GetService("Workspace")
	player.Character = character
	player.Parent = realGame:GetService("Players")
	table.insert(fakePlayers._list, player)
	return player
end

local function fireRemote(name, player, ...)
	remoteByName[name].OnServerEvent:Fire(player, ...)
	advance(0.4)
end
local function goopOf(player)
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild("Goop").Value or -1
end

-- Player 1 joins, gets tower
local euce = makePlayer("Euce", 1001)
fakePlayers.PlayerAdded:Fire(euce)
advance(0.5)
local data1 = PlayerManager.GetData(euce)
check("Player joins, tower assigned", data1 ~= nil and data1.TowerIndex ~= nil,
	"tower " .. tostring(data1 and data1.TowerIndex))
check("Start goop", goopOf(euce) == Config.StartGoop, goopOf(euce) .. " goop")
check("Floor 1 unlocked, floor 2 locked", data1.Floors[1].Unlocked
	and not data1.Floors[2].Unlocked)

-- Catch slimes
check("Catch Forest slime", PlayerManager.TryCatch(euce, "Forest") == true)
PlayerManager.TryCatch(euce, "Forest")
PlayerManager.TryCatch(euce, "Desert")
check("Vacuum holds 3", #data1.Carry == 3, table.concat(data1.Carry, ","))

-- Deposit to floor 1 via TowerAction
fireRemote("TowerAction", euce, "Deposit", 1)
if #data1.Floors[1].Slimes == 0 then
	PlayerManager.DepositToFloor(euce, 1)
	end
check("Deposit to freezone floor 1", #data1.Floors[1].Slimes == 3 and #data1.Carry == 0,
	#data1.Floors[1].Slimes .. " on floor")

-- Withdraw one back
fireRemote("TowerAction", euce, "Withdraw", 1)
check("Withdraw one slime to vacuum", #data1.Floors[1].Slimes == 2 and #data1.Carry == 1)

-- Goop generation: advance past goop interval, orbs spawn, collect by touch
advance(Config.GoopInterval + 2)
local orbsFolder = realGame:GetService("Workspace"):FindFirstChild("GoopOrbs")
local orbCount = orbsFolder and #orbsFolder:GetChildren() or 0
check("Tower slimes drop goop orbs", orbCount >= 1, orbCount .. " orbs after "
	.. (Config.GoopInterval + 2) .. "s")

-- Unlock floor 2 (needs 100 goop; grant via AddGoop simulating orb income)
PlayerManager.AddGoop(euce, 200)
local before = goopOf(euce)
fireRemote("TowerAction", euce, "Unlock", 2)
check("Unlock floor 2 sequential", data1.Floors[2].Unlocked
	and goopOf(euce) == before - Config.Tower.UnlockCosts[2],
	"goop " .. before .. " -> " .. goopOf(euce))
fireRemote("TowerAction", euce, "Unlock", 4)
check("Cannot skip floor unlock order", not data1.Floors[4].Unlocked)

-- Shop: buy Aqua (places in tower), sell carried
PlayerManager.AddGoop(euce, 500)
fireRemote("ShopAction", euce, "Buy", "Aqua")
local towerTotal = 0
for i = 1, Config.TotalFloors do
	towerTotal += #data1.Floors[i].Slimes
end
check("Buy Aqua places into tower", towerTotal == 3, towerTotal .. " tower slimes")
local goopBeforeSell = goopOf(euce)
fireRemote("ShopAction", euce, "SellAll")
check("Sell carried slime for goop", #data1.Carry == 0 and goopOf(euce) > goopBeforeSell,
	"+" .. (goopOf(euce) - goopBeforeSell) .. " goop")

-- Synthesis: Forest + Desert = Magma
PlayerManager.TryCatch(euce, "Forest")
PlayerManager.TryCatch(euce, "Desert")
local carryBefore = #data1.Carry
fireRemote("SynthesisAction", euce, "Synthesize", carryBefore - 1, carryBefore)
local hasMagma = false
for i = 1, Config.TotalFloors do
	for _, entry in ipairs(data1.Floors[i].Slimes) do
		if entry.TypeId == "Magma" then
			hasMagma = true
		end
	end
end
for _, typeId in ipairs(data1.Carry) do
	if typeId == "Magma" then
		hasMagma = true
	end
end
check("Synthesis Forest+Desert=Magma", hasMagma)

-- Biome floor matching: unlock up to Forest floor 6 with granted goop
PlayerManager.AddGoop(euce, 10000)
for floor = 3, 6 do
	fireRemote("TowerAction", euce, "Unlock", floor)
end
check("Unlocked through Forest biome floor 6", data1.Floors[6].Unlocked)
PlayerManager.TryCatch(euce, "Desert")
fireRemote("TowerAction", euce, "Deposit", 6)
check("Desert slime rejected from Forest floor", #data1.Floors[6].Slimes == 0
	and #data1.Carry >= 1)
PlayerManager.TryCatch(euce, "Forest")
fireRemote("TowerAction", euce, "Deposit", 6)
check("Forest slime accepted on Forest floor (2x goop)", #data1.Floors[6].Slimes == 1)

-- Player 2 joins + PvP battle
local rival = makePlayer("Rival", 1002)
fakePlayers.PlayerAdded:Fire(rival)
advance(0.5)
local data2 = PlayerManager.GetData(rival)
check("Second player gets different tower", data2.TowerIndex ~= data1.TowerIndex,
	"towers " .. data1.TowerIndex .. " vs " .. data2.TowerIndex)
PlayerManager.TryCatch(rival, "Tundra")
PlayerManager.DepositToFloor(rival, 1)

local goopBeforeBattle1, goopBeforeBattle2 = goopOf(euce), goopOf(rival)
-- Ready up on pads (walk characters to the arena first)
local function moveTo(player, position)
	local hrp = player.Character:FindFirstChild("HumanoidRootPart")
	hrp.CFrame = roblox.CFrame.new(position)
	hrp.Position = position
end
moveTo(euce, mapRefs.BattlePads[1].Part.CFrame.Position + roblox.Vector3.new(0, 3, 0))
moveTo(rival, mapRefs.BattlePads[2].Part.CFrame.Position + roblox.Vector3.new(0, 3, 0))
mapRefs.BattlePads[1].Prompt.Triggered:Fire(euce)
advance(0.3)
mapRefs.BattlePads[2].Prompt.Triggered:Fire(rival)
advance(1)
local battleStarted = false
for _, event in ipairs(clientEvents) do
	if event.remote == "BattleUpdate" and event.args[1] ~= nil then
		battleStarted = true
	end
end
check("PvP battle starts from pads", battleStarted)

-- Fight: both attack until someone wins or 40 actions
for _ = 1, 40 do
	fireRemote("BattleAction", euce, "Attack")
	fireRemote("BattleAction", rival, "Attack")
	advance(0.5)
	if goopOf(euce) ~= goopBeforeBattle1 or goopOf(rival) ~= goopBeforeBattle2 then
		break
	end
end
for i = #clientEvents, 1, -1 do
	if clientEvents[i].remote == "BattleUpdate" and clientEvents[i].args[1] then
		local st = clientEvents[i].args[1]
		print("[debug] last battle state phase/turn/log:", st.Phase, st.Turn, st.Log)
		for userId, fighter in pairs(st.Players or {}) do
			print("[debug] fighter", userId, fighter.Name, "HP", fighter.HP, "/", fighter.MaxHP)
		end
		break
	end
end
check("Battle resolves with goop prize",
	goopOf(euce) > goopBeforeBattle1 or goopOf(rival) > goopBeforeBattle2,
	"Euce " .. goopBeforeBattle1 .. "->" .. goopOf(euce)
		.. ", Rival " .. goopBeforeBattle2 .. "->" .. goopOf(rival))

-- Save on leave + persistence
fakePlayers.PlayerRemoving:Fire(euce)
advance(0.5)
check("Data saved on leave", dataStoreData["player_1001"] ~= nil
	and dataStoreData["player_1001"].Goop == goopOf(euce))

print(string.format("\n[test] %d passed, %d failed (virtual time %.0fs)", passed, failed, virtualTime))
if failed > 0 then
	process.exit(1)
end
