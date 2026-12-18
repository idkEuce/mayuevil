-- PlayerManager.lua
-- Owns per-player data: goop, carried slimes (vacuum), pen slimes, upgrades,
-- plot assignment, leaderstats/HUD attributes, and DataStore save/load.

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
local plotOwners = {} -- [plotIndex] = player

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
			slimes.Value = #data.Carry + #data.Pen
		end
	end
	player:SetAttribute("CarryCount", #data.Carry)
	player:SetAttribute("CarryCapacity", data.CarryCapacity)
	player:SetAttribute("PenCount", #data.Pen)
	player:SetAttribute("PenCapacity", data.PenCapacity)
end

local function getPlotRefs(data)
	if data and data.PlotIndex and mapRefs then
		return mapRefs.Plots[data.PlotIndex]
	end
	return nil
end

-- Spawn one slime model into the player's pen. Assumes plot + space exist.
local function spawnPenSlime(player, data, typeId)
	local plot = getPlotRefs(data)
	if not plot then
		return false
	end
	local model = slimeManager.CreateSlimeModel(typeId)
	local center = plot.PenCenter
	local size = plot.PenSize
	local x = center.X + (math.random() - 0.5) * math.max(size.X - 4, 1)
	local z = center.Z + (math.random() - 0.5) * math.max(size.Z - 4, 1)
	model:PivotTo(CFrame.new(x, center.Y, z))
	model.Parent = slimesFolder
	slimeManager.StartWander(model, center, size, player)
	table.insert(data.Pen, { TypeId = typeId, Model = model })
	return true
end

local function assignPlot(player, data)
	for i, plot in ipairs(mapRefs.Plots) do
		if plotOwners[i] == nil then
			plotOwners[i] = player
			data.PlotIndex = i
			if plot.SignLabel then
				plot.SignLabel.Text = player.DisplayName .. "'s Ranch"
			end
			return true
		end
	end
	data.PlotIndex = nil
	notify(player, "All ranch plots are taken! You can still catch and sell slimes.", "bad")
	return false
end

local function freePlot(player, data)
	local index = data.PlotIndex
	if index and plotOwners[index] == player then
		plotOwners[index] = nil
		local plot = mapRefs.Plots[index]
		if plot and plot.SignLabel then
			plot.SignLabel.Text = "Empty Plot"
		end
	end
	data.PlotIndex = nil
end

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
	local key = "player_" .. player.UserId
	local ok, saved = pcall(function()
		return dataStore:GetAsync(key)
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
	if type(saved.PenCapacity) == "number" then
		data.PenCapacity = saved.PenCapacity
	end
	if type(saved.CarryLevel) == "number" then
		data.CarryLevel = saved.CarryLevel
	end
	if type(saved.PenLevel) == "number" then
		data.PenLevel = saved.PenLevel
	end

	-- Restore pen slimes. Without a plot, squeeze what fits into the vacuum.
	if type(saved.PenTypes) == "table" then
		local lost = 0
		for _, typeId in ipairs(saved.PenTypes) do
			if type(typeId) == "string" and Config.SlimeTypes[typeId] then
				if data.PlotIndex and #data.Pen < data.PenCapacity then
					spawnPenSlime(player, data, typeId)
				elseif #data.Carry < data.CarryCapacity then
					table.insert(data.Carry, typeId)
				else
					lost = lost + 1
				end
			end
		end
		if lost > 0 then
			notify(player, lost .. " saved slime(s) had no room and were released.", "bad")
		end
	end
end

local function saveData(player)
	local data = playerData[player]
	if not data or not dataStore then
		return
	end
	local penTypes = {}
	for _, entry in ipairs(data.Pen) do
		table.insert(penTypes, entry.TypeId)
	end
	local payload = {
		Goop = data.Goop,
		PenTypes = penTypes,
		CarryCapacity = data.CarryCapacity,
		PenCapacity = data.PenCapacity,
		CarryLevel = data.CarryLevel,
		PenLevel = data.PenLevel,
	}
	local ok, err = pcall(function()
		dataStore:SetAsync("player_" .. player.UserId, payload)
	end)
	if not ok then
		warnDataStoreOnce(err)
	end
end

local function teleportToPlot(player, data)
	local plot = getPlotRefs(data)
	if not plot or not plot.SpawnCFrame then
		return
	end
	task.spawn(function()
		task.wait(0.2)
		local character = player.Character
		if character then
			local root = character:FindFirstChild("HumanoidRootPart")
			if root then
				root.CFrame = plot.SpawnCFrame
			end
		end
	end)
end

local function onPlayerAdded(player)
	if playerData[player] then
		return
	end
	local data = {
		Goop = Config.StartGoop,
		Carry = {},
		Pen = {},
		CarryCapacity = Config.StartCarryCapacity,
		PenCapacity = Config.StartPenCapacity,
		CarryLevel = 0,
		PenLevel = 0,
		PlotIndex = nil,
		Potions = Config.Battle.Potions,
	}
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

	-- Plot first, then saved data, so pen slimes have somewhere to spawn.
	assignPlot(player, data)
	loadData(player, data)
	syncStats(player)

	player.CharacterAdded:Connect(function()
		teleportToPlot(player, data)
	end)
	if player.Character then
		teleportToPlot(player, data)
	end
end

local function onPlayerRemoving(player)
	local data = playerData[player]
	if not data then
		return
	end
	saveData(player)
	for _, entry in ipairs(data.Pen) do
		if entry.Model then
			slimeManager.RemoveSlime(entry.Model)
		end
	end
	data.Pen = {}
	freePlot(player, data)
	playerData[player] = nil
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

	-- Deposit prompts: only the plot owner can deposit.
	for i, plot in ipairs(mapRefs.Plots) do
		local plotIndex = i
		if plot.DepositPrompt then
			plot.DepositPrompt.Triggered:Connect(function(player)
				local owner = plotOwners[plotIndex]
				if owner == player then
					PlayerManager.DepositAll(player)
				elseif owner then
					notify(player, "This is " .. owner.DisplayName .. "'s ranch!", "info")
				else
					notify(player, "This plot is empty.", "info")
				end
			end)
		end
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

function PlayerManager.GetData(player)
	return playerData[player]
end

function PlayerManager.GetPlot(player)
	return getPlotRefs(playerData[player])
end

function PlayerManager.AddGoop(player, amount)
	local data = playerData[player]
	if not data then
		return
	end
	data.Goop = data.Goop + amount
	syncStats(player)
end

function PlayerManager.SpendGoop(player, amount)
	local data = playerData[player]
	if not data or data.Goop < amount then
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

function PlayerManager.DepositAll(player)
	local data = playerData[player]
	if not data then
		return
	end
	if not data.PlotIndex then
		notify(player, "You don't have a ranch plot to deposit into.", "bad")
		return
	end
	if #data.Carry == 0 then
		notify(player, "Your vacuum is empty. Catch some slimes first!", "info")
		return
	end
	local deposited = 0
	while #data.Carry > 0 and #data.Pen < data.PenCapacity do
		local typeId = table.remove(data.Carry, 1)
		if spawnPenSlime(player, data, typeId) then
			deposited = deposited + 1
		else
			table.insert(data.Carry, 1, typeId)
			break
		end
	end
	if deposited > 0 then
		notify(player, "Deposited " .. deposited .. " slime(s) into your pen.", "good")
	end
	if #data.Carry > 0 then
		notify(player, "Pen full! " .. #data.Carry .. " slime(s) still in your vacuum.", "bad")
	end
	syncStats(player)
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

function PlayerManager.AddSlimeToPen(player, typeId)
	local data = playerData[player]
	if not data or not Config.SlimeTypes[typeId] then
		return false
	end
	if data.PlotIndex and #data.Pen < data.PenCapacity then
		if spawnPenSlime(player, data, typeId) then
			syncStats(player)
			return true
		end
	end
	if #data.Carry < data.CarryCapacity then
		table.insert(data.Carry, typeId)
		syncStats(player)
		return true
	end
	return false
end

function PlayerManager.GetLeadSlimeType(player)
	local data = playerData[player]
	if not data then
		return "Meadow"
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
	for _, entry in ipairs(data.Pen) do
		consider(entry.TypeId)
	end
	for _, typeId in ipairs(data.Carry) do
		consider(typeId)
	end
	return bestType or "Meadow"
end

function PlayerManager.ApplyUpgrade(player, upgradeId)
	local data = playerData[player]
	local upgrade = Config.Upgrades[upgradeId]
	if not data or not upgrade then
		return false
	end
	local levelField = upgradeId .. "Level"
	local capacityField = upgradeId .. "Capacity"
	local level = data[levelField]
	local cost = upgrade.Costs[level + 1]
	if not cost then
		notify(player, upgrade.Name .. " is already at max level!", "info")
		return false
	end
	if not PlayerManager.SpendGoop(player, cost) then
		notify(player, "Not enough goop! Need " .. cost .. " for " .. upgrade.Name .. ".", "bad")
		return false
	end
	data[levelField] = level + 1
	data[capacityField] = data[capacityField] + 2
	notify(player, "Upgraded: " .. upgrade.Name .. " (now " .. data[capacityField] .. ")!", "good")
	syncStats(player)
	return true
end

return PlayerManager
