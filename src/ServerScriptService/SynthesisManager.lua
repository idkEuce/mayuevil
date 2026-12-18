-- SynthesisManager.lua
-- Central synthesis building: combine two carried slimes into a hybrid.
-- Recipes come from Config.Synthesis.Recipes; same-type pairs roll
-- Config.Synthesis.GoldenChance for a Golden Slime (fee only on success).
-- Ingredients are consumed only on success; failed rolls return them safely.

local Players = game:GetService("Players")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local SynthesisManager = {}

local remotes = nil
local playerManager = nil
local lastActionAt = {} -- [player] = os.clock()

local RATE_LIMIT = 0.3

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
	sound.Volume = 0.7
	sound.Parent = root
	sound:Play()
	Debris:AddItem(sound, 3)
end

local function sendState(player, open)
	if remotes and remotes.SynthesisUpdate then
		remotes.SynthesisUpdate:FireClient(player, {
			Open = open and true or false,
			Carry = playerManager.GetCarry(player),
		})
	end
end

local function isInteger(value)
	return type(value) == "number" and value == math.floor(value)
end

-- Place a synthesis result; refund + return ingredients if nowhere fits.
local function placeResult(player, result, fee, typeA, typeB)
	if playerManager.AddSlimeToTower(player, result) then
		return true
	end
	if playerManager.AddToCarry(player, result) then
		return true
	end
	-- No room anywhere: undo the whole synthesis (best effort).
	if fee > 0 then
		playerManager.AddGoop(player, fee)
	end
	playerManager.ForceAddToCarry(player, typeA)
	playerManager.ForceAddToCarry(player, typeB)
	notify(player, "No room for the synthesized slime! Ingredients returned.", "bad")
	return false
end

local function finishSuccess(player, result, fee, typeA, typeB)
	if placeResult(player, result, fee, typeA, typeB) then
		playSoundAtPlayer(player, Config.Audio.Sfx.Synthesize)
		local slimeType = Config.SlimeTypes[result]
		notify(player, "Synthesized a " .. (slimeType and slimeType.Name or result) .. "!", "good")
	end
	sendState(player, false)
end

local function onSynthesize(player, i, j)
	local carry = playerManager.GetCarry(player)
	if not isInteger(i) or not isInteger(j) or i == j
		or i < 1 or j < 1 or i > #carry or j > #carry then
		notify(player, "Pick two different slimes from your vacuum.", "bad")
		sendState(player, false)
		return
	end
	local typeA, typeB = carry[i], carry[j]

	local recipe = Config.FindRecipe(typeA, typeB)
	if recipe then
		if not playerManager.SpendGoop(player, recipe.Fee) then
			notify(player, "Not enough goop! Synthesis fee is " .. recipe.Fee .. ".", "bad")
			sendState(player, false)
			return
		end
		playerManager.RemoveCarryIndices(player, i, j)
		finishSuccess(player, recipe.Result, recipe.Fee, typeA, typeB)
		return
	end

	if typeA == typeB then
		-- Fee is charged per attempt (quality-check fix: no free Golden rerolls).
		if not playerManager.SpendGoop(player, Config.Synthesis.SameTypeFee) then
			notify(player, "Need " .. Config.Synthesis.SameTypeFee .. " goop per synthesis attempt.", "bad")
			sendState(player, false)
			return
		end
		if math.random() < Config.Synthesis.GoldenChance then
			playerManager.RemoveCarryIndices(player, i, j)
			finishSuccess(player, "Golden", Config.Synthesis.SameTypeFee, typeA, typeB)
		else
			notify(player, "The synthesis fizzled... slimes returned safely.", "info")
			sendState(player, false)
		end
		return
	end

	notify(player, "Those slimes can't synthesize together. Check the recipes!", "bad")
	sendState(player, false)
end

local function onSynthesisAction(player, action, a, b)
	if type(action) ~= "string" then
		return
	end
	local now = os.clock()
	if lastActionAt[player] and now - lastActionAt[player] < RATE_LIMIT then
		return
	end
	lastActionAt[player] = now

	if action == "RequestState" then
		sendState(player, false)
	elseif action == "Synthesize" then
		onSynthesize(player, a, b)
	end
end

function SynthesisManager.Init(mapRefs, remoteFolder, players)
	remotes = remoteFolder
	playerManager = players

	if mapRefs and mapRefs.SynthesisPrompt then
		mapRefs.SynthesisPrompt.Triggered:Connect(function(player)
			sendState(player, true)
		end)
	end

	if remotes and remotes.SynthesisAction then
		remotes.SynthesisAction.OnServerEvent:Connect(onSynthesisAction)
	end

	Players.PlayerRemoving:Connect(function(player)
		lastActionAt[player] = nil
	end)
end

return SynthesisManager
