-- ShopManager.lua
-- Wires the shop prompt to the client GUI and handles shop actions:
-- sell carried slimes, buy slimes (placed into the player's dungeon garden
-- tower), and buy the vacuum capacity upgrade.

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local ShopManager = {}

local remotes = nil
local playerManager = nil
local lastActionAt = {} -- [player] = os.clock() of last accepted action

local RATE_LIMIT = 0.25 -- seconds between shop actions per player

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

local function handleBuy(player, typeId)
	if type(typeId) ~= "string" then
		return
	end
	local slimeType = Config.SlimeTypes[typeId]
	if not slimeType or slimeType.BuyPrice == nil then
		notify(player, "That slime is not for sale.", "bad")
		return
	end
	if not playerManager.SpendGoop(player, slimeType.BuyPrice) then
		notify(player, "Not enough goop! Need " .. slimeType.BuyPrice .. ".", "bad")
		return
	end
	if not playerManager.AddSlimeToTower(player, typeId) then
		-- No room anywhere: refund so the player never loses goop.
		playerManager.AddGoop(player, slimeType.BuyPrice)
		notify(player, "No room in your tower or vacuum!", "bad")
		return
	end
	playSoundAtPlayer(player, Config.Audio.Sfx.Sell)
	notify(player, "Bought a " .. slimeType.Name .. "!", "good")
end

local function onShopAction(player, action, arg)
	if type(action) ~= "string" then
		return
	end
	local now = os.clock()
	if lastActionAt[player] and now - lastActionAt[player] < RATE_LIMIT then
		return
	end
	lastActionAt[player] = now

	if action == "SellAll" then
		playerManager.SellCarried(player)
	elseif action == "Buy" then
		handleBuy(player, arg)
	elseif action == "BuyUpgrade" then
		if arg == "Carry" then
			playerManager.ApplyUpgrade(player, arg)
		end
	end
end

function ShopManager.Init(mapRefs, remoteFolder, players)
	remotes = remoteFolder
	playerManager = players

	-- Buy and sell stations both open the same shop GUI.
	local function openShop(player)
		if remotes and remotes.OpenShop then
			remotes.OpenShop:FireClient(player)
		end
	end
	if mapRefs and mapRefs.ShopPrompt then
		mapRefs.ShopPrompt.Triggered:Connect(openShop)
	end
	if mapRefs and mapRefs.SellPrompt then
		mapRefs.SellPrompt.Triggered:Connect(openShop)
	end

	if remotes and remotes.ShopAction then
		remotes.ShopAction.OnServerEvent:Connect(onShopAction)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastActionAt[player] = nil
	end)
end

return ShopManager
