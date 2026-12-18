-- PlayerManager.lua
-- Owns per-player data for the dungeon garden tower design: goop, carried
-- slimes (vacuum), tower floors (freezone + biome-locked), floor unlocks and
-- capacity upgrades, tower assignment, leaderstats/HUD attributes, the
-- TowerAction remote, and DataStore save/load.
--
-- Each of the 6 players owns a tower. Floors 1-5 are freezone (any slime,
-- including synthesis hybrids and Golden); floors 6-10 are biome-locked
-- (Forest/Swamp/Aqua/Desert/Tundra, only the matching slime type). Biome
-- floor slimes generate goop at Config.Tower.BiomeGoopMultiplier.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local PlayerManager = {}

local mapRefs = nil
local remotes = nil
local slimeManager = nil
local slimesFolder = nil

local playerData = {} -- [player] = data table
local towerOwners = {} -- [towerIndex] = player
local gateOriginals = {} -- [BasePart] = { Transparency, CanCollide }
local lastTowerActionAt = {} -- [player] = os.clock()

local TOWER_RATE_LIMIT = 0.25

local dataStore = nil
local dataStoreWarned = false

local function notify(player, message, kind)
	if remotes and remotes.Notify then
		remotes.Notify:FireClient(player, message, kind or "info")
	end
end

local function playSoundAtPlayer(player, soundId)
	local character = player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.6
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 3)
end

-- Floor helpers ----------------------------------------------------------

local function floorCapacity(data, floorIndex)
	local floor = data.Floors[floorIndex]
	local level = floor and floor.CapacityLevel or 0
	return Config.Tower.FloorCapacity + level * Config.Tower.CapacityUpgradeAmount
end

local function towerSlimeCount(data)
	local count = 0
	for i = 1, Config.TotalFloors do
		count = count + #data.Floors[i].Slimes
	end
	return count
end

local function unlockedCapacity(data)
	local total = 0
	for i = 1, Config.TotalFloors do
		if data.Floors[i].Unlocked then
			total = total + floorCapacity(data, i)
		end
	end
	return total
end

-- Does a slime type belong on a floor of this kind?
-- Free = anything (incl. Magma/Crystal/Toxic hybrids and Golden);
-- biome floor = exact matching type only.
local function matchesFloor(kind, typeId)
	if kind == "Free" then
		return true
	end
	return typeId == kind
end

local function getTowerRefs(data)
	if data and data.TowerIndex and mapRefs then
		return mapRefs.Towers[data.TowerIndex]
	end
	return nil
end

-- Keep leaderstats + HUD attributes in sync with the data table.
local function syncStats(player)
	local data = playerData[player]
	if not data then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats then
		local goop = leaderstats:FindFirstChild("Goop")
		if goop then
			goop.Value = data.Goop
		end
		local slimes = leaderstats:FindFirstChild("Slimes")
		if slimes then
			slimes.Value = #data.Carry + towerSlimeCount(data)
		end
	end
	player:SetAttribute("CarryCount", #data.Carry)
	player:SetAttribute("CarryCapacity", data.CarryCapacity)
	player:SetAttribute("TowerSlimeCount", towerSlimeCount(data))
	player:SetAttribute("TowerCapacity", unlockedCapacity(data))
end

-- Tower visuals ----------------------------------------------------------

local function setGateOpen(gate, open)
	if not gate then
		return
	end
	local parts = {}
	if gate:IsA("BasePart") then
		table.insert(parts, gate)
	elseif gate:IsA("Model") then
		for _, descendant in ipairs(gate:GetDescendants()) do
			if descendant:IsA("BasePart") then
				table.insert(parts, descendant)
			end
		end
	end
	for _, part in ipairs(parts) do
		if gateOriginals[part] == nil then
			gateOriginals[part] = {
				Transparency = part.Transparency,
				CanCollide = part.CanCollide,
			}
		end
		if open then
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false -- don't block deposit prompt line of sight
		else
			part.Transparency = gateOriginals[part].Transparency
			part.CanCollide = gateOriginals[part].CanCollide
			part.CanQuery = true
		end
	end
end

-- Apply gate + lock label for one floor. floorData nil = unowned tower
-- (floor 1 open, everything else locked, counts zero).
local function applyFloorVisual(tower, floorIndex, floorData)
	local floorRefs = tower.Floors[floorIndex]
	if not floorRefs then
		return
	end
	local unlocked
	if floorData then
		unlocked = floorData.Unlocked
	else
		unlocked = floorIndex == 1
	end
	setGateOpen(floorRefs.Gate, unlocked)
	if floorRefs.LockLabel then
		if unlocked then
			local count = floorData and #floorData.Slimes or 0
			local capacity = Config.Tower.FloorCapacity
			if floorData then
				capacity = capacity + floorData.CapacityLevel * Config.Tower.CapacityUpgradeAmount
			end
			floorRefs.LockLabel.Text = Config.FloorName(floorIndex)
				.. " (" .. count .. "/" .. capacity .. ")"
		else
			local cost = Config.Tower.UnlockCosts[floorIndex] or 0
			floorRefs.LockLabel.Text = "LOCKED - " .. cost .. " goop"
		end
	end
end

local function updateFloorSigns(player)
	local data = playerData[player]
	local tower = getTowerRefs(data)
	if not data or not tower then
		return
	end
	for i = 1, Config.TotalFloors do
		applyFloorVisual(tower, i, data.Floors[i])
	end
end

local function resetTowerVisuals(tower)
	if tower.OwnerSignLabel then
		tower.OwnerSignLabel.Text = "Empty Tower"
	end
	for i = 1, Config.TotalFloors do
		applyFloorVisual(tower, i, nil)
	end
end

-- Slime spawning ---------------------------------------------------------

-- Spawn one slime model onto a tower floor. Assumes tower, unlock, match
-- and space were already checked by the caller.
local function spawnTowerSlime(player, data, floorIndex, typeId)
	local tower = getTowerRefs(data)
	if not tower then
		return false
	end
	local floorRefs = tower.Floors[floorIndex]
	if not floorRefs then
		return false
	end
	local center = floorRefs.Center
	local size = floorRefs.Size
	local model = slimeManager.CreateSlimeModel(typeId)
	-- Circular sample inside the round floor (no square corners in walls).
	local spawnAngle = math.random() * math.pi * 2
	local spawnRadius = math.sqrt(math.random())
		* math.max(math.min(size.X, size.Z) / 2 - 2, 0.5)
	local x = center.X + math.cos(spawnAngle) * spawnRadius
	local z = center.Z + math.sin(spawnAngle) * spawnRadius
	model:PivotTo(CFrame.new(x, center.Y, z))
	model.Parent = slimesFolder
	local multiplier = 1
	if floorRefs.Kind ~= "Free" then
		multiplier = Config.Tower.BiomeGoopMultiplier
	end
	slimeManager.StartWander(model, center, size, {
		Owner = player,
		GoopMultiplier = multiplier,
	})
	table.insert(data.Floors[floorIndex].Slimes, { TypeId = typeId, Model = model })
	return true
end

-- Tower assignment -------------------------------------------------------

local function assignTower(player, data)
	for i, tower in ipairs(mapRefs.Towers) do
		if towerOwners[i] == nil then
			towerOwners[i] = player
			data.TowerIndex = i
			if tower.OwnerSignLabel then
				tower.OwnerSignLabel.Text = player.DisplayName .. "'s Tower"
			end
			return true
		end
	end
	data.TowerIndex = nil
	notify(player, "All towers are taken! You can still catch and sell slimes.", "bad")
	return false
end

local function freeTower(player, data)
	local index = data.TowerIndex
	if index and towerOwners[index] == player then
		towerOwners[index] = nil
		local tower = mapRefs.Towers[index]
		if tower then
			resetTowerVisuals(tower)
		end
	end
	data.TowerIndex = nil
end

-- DataStore --------------------------------------------------------------

local function warnDataStoreOnce(err)
	if not dataStoreWarned then
		dataStoreWarned = true
		print("[PlayerManager] DataStore unavailable, playing session-only. (" .. tostring(err) .. ")")
	end
end

local function loadData(player, data)
	if not dataStore then
		return
	end
	local ok, saved = pcall(function()
		return dataStore:GetAsync("player_" .. player.UserId)
	end)
	if not ok then
		warnDataStoreOnce(saved)
		return
	end
	if type(saved) ~= "table" then
		return
	end
	if type(saved.Goop) == "number" then
		data.Goop = saved.Goop
	end
	if type(saved.CarryCapacity) == "number" then
		data.CarryCapacity = saved.CarryCapacity
	end
	if type(saved.CarryLevel) == "number" then
		data.CarryLevel = saved.CarryLevel
	end
	if type(saved.Carry) == "table" then
		for _, typeId in ipairs(saved.Carry) do
			if Config.SlimeTypes[typeId] and #data.Carry < data.CarryCapacity then
				table.insert(data.Carry, typeId)
			end
		end
	end

	if type(saved.Floors) ~= "table" then
		return
	end
	-- First pass: unlocks + capacity levels (floor 1 is always unlocked).
	for i = 1, Config.TotalFloors do
		local savedFloor = saved.Floors[i] or saved.Floors[tostring(i)]
		if type(savedFloor) == "table" then
			if savedFloor.Unlocked == true then
				data.Floors[i].Unlocked = true
			end
			if type(savedFloor.CapacityLevel) == "number" then
				local level = math.floor(savedFloor.CapacityLevel)
				data.Floors[i].CapacityLevel = math.clamp(level, 0, #Config.Tower.CapacityUpgradeCosts)
			end
		end
	end
	data.Floors[1].Unlocked = true

	-- Second pass: respawn saved slimes. Anything that no longer fits
	-- (no tower, locked floor, mismatch, full) squeezes into the vacuum.
	local lost = 0
	for i = 1, Config.TotalFloors do
		local savedFloor = saved.Floors[i] or saved.Floors[tostring(i)]
		if type(savedFloor) == "table" and type(savedFloor.SlimeTypes) == "table" then
			local kind = Config.FloorKind(i)
			for _, typeId in ipairs(savedFloor.SlimeTypes) do
				if type(typeId) == "string" and Config.SlimeTypes[typeId] then
					local placed = false
					if data.TowerIndex and data.Floors[i].Unlocked
						and matchesFloor(kind, typeId)
						and #data.Floors[i].Slimes < floorCapacity(data, i) then
						placed = spawnTowerSlime(player, data, i, typeId)
					end
					if not placed then
						if #data.Carry < data.CarryCapacity then
							table.insert(data.Carry, typeId)
						else
							lost = lost + 1
						end
					end
				end
			end
		end
	end
	if lost > 0 then
		notify(player, lost .. " saved slime(s) had no room and were released.", "bad")
	end
end

local function saveData(player)
	local data = playerData[player]
	if not data or not dataStore then
		return
	end
	local floors = {}
	for i = 1, Config.TotalFloors do
		local floor = data.Floors[i]
		local slimeTypes = {}
		for _, entry in ipairs(floor.Slimes) do
			table.insert(slimeTypes, entry.TypeId)
		end
		floors[i] = {
			Unlocked = floor.Unlocked,
			CapacityLevel = floor.CapacityLevel,
			SlimeTypes = slimeTypes,
		}
	end
	local payload = {
		Goop = data.Goop,
		Carry = data.Carry,
		CarryCapacity = data.CarryCapacity,
		CarryLevel = data.CarryLevel,
		Floors = floors,
	}
	local ok, err = pcall(function()
		dataStore:SetAsync("player_" .. player.UserId, payload)
	end)
	if not ok then
		warnDataStoreOnce(err)
	end
end

-- Player lifecycle -------------------------------------------------------

local function teleportToTower(player, data)
	local tower = getTowerRefs(data)
	if not tower or not tower.SpawnCFrame then
		return
	end
	task.spawn(function()
		task.wait(0.2)
		local character = player.Character
		if character then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				root.CFrame = tower.SpawnCFrame
			end
		end
	end)
end

local function newData()
	local floors = {}
	for i = 1, Config.TotalFloors do
		floors[i] = {
			Unlocked = i == 1,
			CapacityLevel = 0,
			Slimes = {},
		}
	end
	return {
		Goop = Config.StartGoop,
		Carry = {},
		CarryCapacity = Config.StartCarryCapacity,
		CarryLevel = 0,
		TowerIndex = nil,
		Floors = floors,
	}
end

local function onPlayerAdded(player)
	if playerData[player] then
		return
	end
	local data = newData()
	playerData[player] = data

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local goop = Instance.new("IntValue")
	goop.Name = "Goop"
	goop.Value = data.Goop
	goop.Parent = leaderstats
	local slimes = Instance.new("IntValue")
	slimes.Name = "Slimes"
	slimes.Value = 0
	slimes.Parent = leaderstats
	leaderstats.Parent = player

	-- Tower first, then saved data, so slimes have somewhere to spawn.
	assignTower(player, data)
	loadData(player, data)
	updateFloorSigns(player)
	syncStats(player)
	PlayerManager.SendTowerState(player)
	-- Client GUI may not be listening yet; send again shortly after join.
	task.delay(2, function()
		if playerData[player] then
			PlayerManager.SendTowerState(player)
		end
	end)

	player.CharacterAdded:Connect(function()
		teleportToTower(player, data)
	end)
	if player.Character then
		teleportToTower(player, data)
	end
end

local function onPlayerRemoving(player)
	local data = playerData[player]
	if not data then
		return
	end
	saveData(player)
	for i = 1, Config.TotalFloors do
		for _, entry in ipairs(data.Floors[i].Slimes) do
			if entry.Model then
				slimeManager.RemoveSlime(entry.Model)
			end
		end
		data.Floors[i].Slimes = {}
	end
	freeTower(player, data)
	lastTowerActionAt[player] = nil
	playerData[player] = nil
end

-- Tower actions ----------------------------------------------------------

local function isValidFloor(floorIndex)
	return type(floorIndex) == "number"
		and floorIndex == math.floor(floorIndex)
		and floorIndex >= 1
		and floorIndex <= Config.TotalFloors
end

local function onTowerAction(player, action, floorIndex)
	if type(action) ~= "string" then
		return
	end
	local now = os.clock()
	if lastTowerActionAt[player] and now - lastTowerActionAt[player] < TOWER_RATE_LIMIT then
		return
	end
	lastTowerActionAt[player] = now

	if action == "RequestState" then
		PlayerManager.SendTowerState(player)
		return
	end
	if not isValidFloor(floorIndex) then
		return
	end
	if action == "Unlock" then
		PlayerManager.UnlockFloor(player, floorIndex)
	elseif action == "UpgradeCapacity" then
		PlayerManager.UpgradeFloorCapacity(player, floorIndex)
	elseif action == "Teleport" then
		PlayerManager.TeleportToFloor(player, floorIndex)
	elseif action == "Deposit" then
		PlayerManager.DepositToFloor(player, floorIndex)
	elseif action == "Withdraw" then
		PlayerManager.WithdrawFromFloor(player, floorIndex)
	end
end

function PlayerManager.Init(refs, remoteFolder, slimes)
	mapRefs = refs
	remotes = remoteFolder
	slimeManager = slimes

	slimesFolder = workspace:FindFirstChild("Slimes")
	if not slimesFolder then
		slimesFolder = Instance.new("Folder")
		slimesFolder.Name = "Slimes"
		slimesFolder.Parent = workspace
	end

	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		dataStore = store
	else
		warnDataStoreOnce(store)
	end

	-- Deposit prompts on every floor of every tower: owner only.
	for towerIndex, tower in ipairs(mapRefs.Towers) do
		for floorIndex, floorRefs in ipairs(tower.Floors) do
			if floorRefs.DepositPrompt then
				local tIndex = towerIndex
				local fIndex = floorIndex
				floorRefs.DepositPrompt.Triggered:Connect(function(player)
					local owner = towerOwners[tIndex]
					if owner == player then
						PlayerManager.DepositToFloor(player, fIndex)
					elseif owner then
						notify(player, "This is " .. owner.DisplayName .. "'s tower!", "info")
					else
						notify(player, "This tower is empty.", "info")
					end
				end)
			end
		end
	end

	local towerAction = remotes:FindFirstChild("TowerAction")
	if towerAction then
		towerAction.OnServerEvent:Connect(onTowerAction)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		for player in pairs(playerData) do
			saveData(player)
		end
	end)
end

-- Public API -------------------------------------------------------------

function PlayerManager.GetData(player)
	return playerData[player]
end

function PlayerManager.GetTower(player)
	return getTowerRefs(playerData[player])
end

function PlayerManager.AddGoop(player, amount)
	local data = playerData[player]
	if not data or type(amount) ~= "number" or amount <= 0 then
		return
	end
	data.Goop = data.Goop + amount
	syncStats(player)
end

function PlayerManager.SpendGoop(player, amount)
	local data = playerData[player]
	if not data or type(amount) ~= "number" or amount <= 0 or data.Goop < amount then
		return false
	end
	data.Goop = data.Goop - amount
	syncStats(player)
	return true
end

function PlayerManager.TryCatch(player, typeId)
	local data = playerData[player]
	local slimeType = Config.SlimeTypes[typeId]
	if not data or not slimeType then
		return false
	end
	if #data.Carry >= data.CarryCapacity then
		notify(player, "Vacuum full! Deposit or sell slimes first.", "bad")
		return false
	end
	table.insert(data.Carry, typeId)
	playSoundAtPlayer(player, Config.Audio.Sfx.Catch)
	notify(player, "Caught a " .. slimeType.Name .. "! (" .. #data.Carry .. "/" .. data.CarryCapacity .. ")", "good")
	syncStats(player)
	return true
end

function PlayerManager.SellCarried(player)
	local data = playerData[player]
	if not data then
		return 0
	end
	if #data.Carry == 0 then
		notify(player, "No carried slimes to sell. Catch some first!", "info")
		return 0
	end
	local total = 0
	for _, typeId in ipairs(data.Carry) do
		local slimeType = Config.SlimeTypes[typeId]
		if slimeType then
			total = total + slimeType.SellPrice
		end
	end
	local count = #data.Carry
	data.Carry = {}
	data.Goop = data.Goop + total
	playSoundAtPlayer(player, Config.Audio.Sfx.Sell)
	notify(player, "Sold " .. count .. " slime(s) for " .. total .. " goop!", "good")
	syncStats(player)
	return total
end

-- Copy of carried typeIds (for synthesis GUI / validation).
function PlayerManager.GetCarry(player)
	local data = playerData[player]
	local copy = {}
	if data then
		for i, typeId in ipairs(data.Carry) do
			copy[i] = typeId
		end
	end
	return copy
end

-- Remove two carry entries by index (higher first so indices stay valid).
function PlayerManager.RemoveCarryIndices(player, i, j)
	local data = playerData[player]
	if not data then
		return
	end
	local hi = math.max(i, j)
	local lo = math.min(i, j)
	if data.Carry[hi] then
		table.remove(data.Carry, hi)
	end
	if lo ~= hi and data.Carry[lo] then
		table.remove(data.Carry, lo)
	end
	syncStats(player)
end

function PlayerManager.AddToCarry(player, typeId)
	local data = playerData[player]
	if not data or not Config.SlimeTypes[typeId] then
		return false
	end
	if #data.Carry >= data.CarryCapacity then
		return false
	end
	table.insert(data.Carry, typeId)
	syncStats(player)
	return true
end

-- Bypass capacity; only for returning ingredients after a failed synthesis.
function PlayerManager.ForceAddToCarry(player, typeId)
	local data = playerData[player]
	if not data or not Config.SlimeTypes[typeId] then
		return false
	end
	table.insert(data.Carry, typeId)
	syncStats(player)
	return true
end

function PlayerManager.DepositToFloor(player, floorIndex)
	local data = playerData[player]
	if not data or not isValidFloor(floorIndex) then
		return
	end
	if not data.TowerIndex then
		notify(player, "You don't have a tower to deposit into.", "bad")
		return
	end
	local floor = data.Floors[floorIndex]
	if not floor.Unlocked then
		local cost = Config.Tower.UnlockCosts[floorIndex] or 0
		notify(player, "Floor " .. floorIndex .. " is locked! Unlock it for " .. cost .. " goop.", "bad")
		return
	end
	if #data.Carry == 0 then
		notify(player, "Your vacuum is empty. Catch some slimes first!", "info")
		return
	end
	local kind = Config.FloorKind(floorIndex)
	local capacity = floorCapacity(data, floorIndex)
	local deposited = 0
	local mismatch = 0
	local full = 0
	local remaining = {}
	for _, typeId in ipairs(data.Carry) do
		if not matchesFloor(kind, typeId) then
			mismatch = mismatch + 1
			table.insert(remaining, typeId)
		elseif #floor.Slimes >= capacity then
			full = full + 1
			table.insert(remaining, typeId)
		elseif spawnTowerSlime(player, data, floorIndex, typeId) then
			deposited = deposited + 1
		else
			table.insert(remaining, typeId)
		end
	end
	data.Carry = remaining
	if deposited > 0 then
		notify(player, "Deposited " .. deposited .. " slime(s) on " .. Config.FloorName(floorIndex) .. ".", "good")
	end
	if mismatch > 0 then
		notify(player, mismatch .. " slime(s) don't belong here - this floor is only for "
			.. kind .. " slimes. Hybrids and Golden live on freezone floors.", "bad")
	end
	if full > 0 then
		notify(player, "Floor full! " .. full .. " slime(s) still in your vacuum.", "bad")
	end
	syncStats(player)
	updateFloorSigns(player)
	PlayerManager.SendTowerState(player)
end

-- Move ONE slime (the last one placed) from a floor back into the vacuum.
-- Used by the tower UI so players can rearrange/sell/synthesize tower slimes.
function PlayerManager.WithdrawFromFloor(player, floorIndex)
	local data = playerData[player]
	if not data or not isValidFloor(floorIndex) then
		return
	end
	if not data.TowerIndex then
		notify(player, "You don't have a tower to withdraw from.", "bad")
		return
	end
	local floor = data.Floors[floorIndex]
	if not floor.Unlocked then
		notify(player, Config.FloorName(floorIndex) .. " is locked.", "bad")
		return
	end
	if #floor.Slimes == 0 then
		notify(player, Config.FloorName(floorIndex) .. " has no slimes to withdraw.", "info")
		return
	end
	if #data.Carry >= data.CarryCapacity then
		notify(player, "Your vacuum is full! Sell or deposit slimes first.", "bad")
		return
	end
	local entry = table.remove(floor.Slimes)
	if entry.Model then
		slimeManager.RemoveSlime(entry.Model)
	end
	table.insert(data.Carry, entry.TypeId)
	local slimeType = Config.SlimeTypes[entry.TypeId]
	local name = slimeType and slimeType.Name or entry.TypeId
	notify(player, "Withdrew a " .. name .. " from " .. Config.FloorName(floorIndex)
		.. " into your vacuum.", "good")
	syncStats(player)
	updateFloorSigns(player)
	PlayerManager.SendTowerState(player)
end

-- Place a slime (e.g. from the shop): matching biome floor first (double
-- goop), then the lowest freezone floor with space, then the vacuum.
function PlayerManager.AddSlimeToTower(player, typeId)
	local data = playerData[player]
	if not data or not Config.SlimeTypes[typeId] then
		return false
	end
	if data.TowerIndex then
		-- Matching biome floor.
		for i = Config.Tower.FreeFloors + 1, Config.TotalFloors do
			local kind = Config.FloorKind(i)
			if matchesFloor(kind, typeId) and data.Floors[i].Unlocked
				and #data.Floors[i].Slimes < floorCapacity(data, i) then
				if spawnTowerSlime(player, data, i, typeId) then
					notify(player, "Placed on " .. Config.FloorName(i) .. " (double goop!)", "info")
					syncStats(player)
					updateFloorSigns(player)
					PlayerManager.SendTowerState(player)
					return true
				end
			end
		end
		-- Lowest freezone floor with space.
		for i = 1, Config.Tower.FreeFloors do
			if data.Floors[i].Unlocked
				and #data.Floors[i].Slimes < floorCapacity(data, i) then
				if spawnTowerSlime(player, data, i, typeId) then
					notify(player, "Placed on " .. Config.FloorName(i) .. ".", "info")
					syncStats(player)
					updateFloorSigns(player)
					PlayerManager.SendTowerState(player)
					return true
				end
			end
		end
	end
	if #data.Carry < data.CarryCapacity then
		table.insert(data.Carry, typeId)
		syncStats(player)
		return true
	end
	return false
end

function PlayerManager.UnlockFloor(player, floorIndex)
	local data = playerData[player]
	if not data or not isValidFloor(floorIndex) then
		return
	end
	if not data.TowerIndex then
		notify(player, "You don't have a tower.", "bad")
		return
	end
	local floor = data.Floors[floorIndex]
	if floor.Unlocked then
		notify(player, Config.FloorName(floorIndex) .. " is already unlocked.", "info")
		return
	end
	if floorIndex > 1 and not data.Floors[floorIndex - 1].Unlocked then
		notify(player, "Unlock Floor " .. (floorIndex - 1) .. " first.", "bad")
		return
	end
	local cost = Config.Tower.UnlockCosts[floorIndex]
	if not cost then
		notify(player, "That floor can't be unlocked.", "bad")
		return
	end
	if not PlayerManager.SpendGoop(player, cost) then
		notify(player, "Not enough goop! Need " .. cost .. " to unlock " .. Config.FloorName(floorIndex) .. ".", "bad")
		return
	end
	floor.Unlocked = true
	playSoundAtPlayer(player, Config.Audio.Sfx.Unlock)
	notify(player, "Unlocked " .. Config.FloorName(floorIndex) .. "!", "good")
	syncStats(player)
	updateFloorSigns(player)
	PlayerManager.SendTowerState(player)
end

function PlayerManager.UpgradeFloorCapacity(player, floorIndex)
	local data = playerData[player]
	if not data or not isValidFloor(floorIndex) then
		return
	end
	if not data.TowerIndex then
		notify(player, "You don't have a tower.", "bad")
		return
	end
	local floor = data.Floors[floorIndex]
	if not floor.Unlocked then
		notify(player, "Unlock " .. Config.FloorName(floorIndex) .. " before upgrading it.", "bad")
		return
	end
	local cost = Config.Tower.CapacityUpgradeCosts[floor.CapacityLevel + 1]
	if not cost then
		notify(player, Config.FloorName(floorIndex) .. " capacity is already maxed!", "info")
		return
	end
	if not PlayerManager.SpendGoop(player, cost) then
		notify(player, "Not enough goop! Need " .. cost .. " for more floor space.", "bad")
		return
	end
	floor.CapacityLevel = floor.CapacityLevel + 1
	playSoundAtPlayer(player, Config.Audio.Sfx.Unlock)
	notify(player, Config.FloorName(floorIndex) .. " now holds " .. floorCapacity(data, floorIndex) .. " slimes!", "good")
	syncStats(player)
	updateFloorSigns(player)
	PlayerManager.SendTowerState(player)
end

function PlayerManager.TeleportToFloor(player, floorIndex)
	local data = playerData[player]
	if not data or not isValidFloor(floorIndex) then
		return
	end
	local tower = getTowerRefs(data)
	if not tower then
		notify(player, "You don't have a tower.", "bad")
		return
	end
	if not data.Floors[floorIndex].Unlocked then
		notify(player, Config.FloorName(floorIndex) .. " is locked.", "bad")
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local floorRefs = tower.Floors[floorIndex]
	if root and floorRefs and floorRefs.TeleportCFrame then
		root.CFrame = floorRefs.TeleportCFrame
	end
end

function PlayerManager.SendTowerState(player)
	local data = playerData[player]
	if not data or not remotes then
		return
	end
	local towerUpdate = remotes:FindFirstChild("TowerUpdate")
	if not towerUpdate then
		return
	end
	local floors = {}
	for i = 1, Config.TotalFloors do
		local floor = data.Floors[i]
		floors[i] = {
			Index = i,
			Kind = Config.FloorKind(i),
			Name = Config.FloorName(i),
			Unlocked = floor.Unlocked,
			Count = #floor.Slimes,
			Capacity = floorCapacity(data, i),
			UnlockCost = (not floor.Unlocked) and Config.Tower.UnlockCosts[i] or nil,
			UpgradeCost = Config.Tower.CapacityUpgradeCosts[floor.CapacityLevel + 1],
		}
	end
	towerUpdate:FireClient(player, { Floors = floors })
end

function PlayerManager.GetLeadSlimeType(player)
	local data = playerData[player]
	if not data then
		return "Forest"
	end
	local bestType = nil
	local bestScore = -1
	local function consider(typeId)
		local slimeType = Config.SlimeTypes[typeId]
		if slimeType then
			local score = slimeType.HP + slimeType.Attack + slimeType.Defense + slimeType.Speed
			if score > bestScore then
				bestScore = score
				bestType = typeId
			end
		end
	end
	for i = 1, Config.TotalFloors do
		for _, entry in ipairs(data.Floors[i].Slimes) do
			consider(entry.TypeId)
		end
	end
	for _, typeId in ipairs(data.Carry) do
		consider(typeId)
	end
	return bestType or "Forest"
end

-- Only the vacuum ("Carry") upgrade lives in the shop now; floor capacity
-- upgrades go through UpgradeFloorCapacity / TowerAction.
function PlayerManager.ApplyUpgrade(player, upgradeId)
	local data = playerData[player]
	local upgrade = Config.Upgrades[upgradeId]
	if not data or not upgrade or upgradeId ~= "Carry" then
		return false
	end
	local cost = upgrade.Costs[data.CarryLevel + 1]
	if not cost then
		notify(player, upgrade.Name .. " is already at max level!", "info")
		return false
	end
	if not PlayerManager.SpendGoop(player, cost) then
		notify(player, "Not enough goop! Need " .. cost .. " for " .. upgrade.Name .. ".", "bad")
		return false
	end
	data.CarryLevel = data.CarryLevel + 1
	data.CarryCapacity = data.CarryCapacity + 2
	notify(player, "Upgraded: " .. upgrade.Name .. " (now " .. data.CarryCapacity .. ")!", "good")
	syncStats(player)
	return true
end

return PlayerManager
