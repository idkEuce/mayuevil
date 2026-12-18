-- BattleManager.lua
-- Final Fantasy style turn-based PvP at the arena pads.
-- Two players queue on the pads, get teleported into the arena, and take
-- turns choosing Attack / Skill / Heal / Flee until one slime faints.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local BattleManager = {}

local mapRefs = nil
local remotes = nil
local playerManager = nil
local SlimeManager = nil -- required lazily in Init, display slimes only

local padState = { nil, nil } -- player queued on each pad
local battle = nil -- active battle table, nil when arena is free
local turnToken = 0 -- increments to invalidate stale turn timers

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------

local function notify(player, message, kind)
	if player and player.Parent then
		remotes.Notify:FireClient(player, message, kind or "info")
	end
end

local function getRoot(player)
	local character = player and player.Character
	if character then
		return character:FindFirstChild("HumanoidRootPart")
	end
	return nil
end

local function getHumanoid(player)
	local character = player and player.Character
	if character then
		return character:FindFirstChildOfClass("Humanoid")
	end
	return nil
end

local function playSoundAt(player, soundId)
	pcall(function()
		local root = getRoot(player)
		if not root then
			return
		end
		local sound = Instance.new("Sound")
		sound.SoundId = soundId
		sound.Volume = 0.7
		sound.Parent = root
		sound:Play()
		task.delay(3, function()
			pcall(function()
				sound:Destroy()
			end)
		end)
	end)
end

-- Display slimes are decoration only; never let them break a battle.
local function spawnDisplaySlime(typeId, position)
	if not SlimeManager then
		return nil
	end
	local model = nil
	local ok = pcall(function()
		model = SlimeManager.CreateSlimeModel(typeId)
		local folder = workspace:FindFirstChild("Slimes")
		model.Parent = folder or workspace
		model:PivotTo(CFrame.new(position))
		SlimeManager.StartWander(model, position, Vector3.new(2, 0, 2), nil)
	end)
	if ok and model then
		return model
	end
	return nil
end

local function despawnDisplaySlime(model)
	if not model then
		return
	end
	pcall(function()
		if SlimeManager and SlimeManager.RemoveSlime then
			SlimeManager.RemoveSlime(model)
		else
			model:Destroy()
		end
	end)
end

local function buildState()
	local players = {}
	for userId, fighter in pairs(battle.Fighters) do
		players[tostring(userId)] = {
			Name = fighter.Name,
			SlimeType = fighter.TypeId,
			SlimeName = fighter.Stats.Name,
			Element = fighter.Stats.Element,
			HP = math.max(0, fighter.HP),
			MaxHP = fighter.MaxHP,
			MP = fighter.MP,
			MaxMP = fighter.MaxMP,
			Potions = fighter.Potions,
		}
	end
	return {
		Phase = battle.Phase,
		Turn = battle.TurnUserId,
		Players = players,
		Log = battle.Log,
		Winner = battle.Winner,
	}
end

local function sendUpdate()
	if not battle then
		return
	end
	local state = buildState()
	for _, fighter in pairs(battle.Fighters) do
		if fighter.Player.Parent then
			remotes.BattleUpdate:FireClient(fighter.Player, state)
		end
	end
end

local function opponentOf(fighter)
	for _, other in pairs(battle.Fighters) do
		if other ~= fighter then
			return other
		end
	end
	return nil
end

-- Brief lunge toward the opponent and back. Purely cosmetic.
local function lunge(fighter, target)
	pcall(function()
		local root = getRoot(fighter.Player)
		local targetRoot = getRoot(target.Player)
		if not root or not targetRoot then
			return
		end
		local startCFrame = root.CFrame
		local direction = targetRoot.Position - root.Position
		direction = Vector3.new(direction.X, 0, direction.Z)
		if direction.Magnitude < 0.1 then
			return
		end
		direction = direction.Unit
		local forward = TweenService:Create(root,
			TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = startCFrame + direction * 4 })
		forward:Play()
		forward.Completed:Wait()
		local back = TweenService:Create(root,
			TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
			{ CFrame = startCFrame })
		back:Play()
	end)
end

----------------------------------------------------------------------
-- Battle flow
----------------------------------------------------------------------

local resolveAction -- forward declaration (turn timer uses it)
local endBattle

local function startTurnTimer()
	turnToken = turnToken + 1
	local token = turnToken
	local currentBattle = battle
	task.delay(Config.Battle.TurnTimeLimit, function()
		if battle == currentBattle and not battle.Ended
			and battle.Phase == "choose" and token == turnToken then
			local actor = battle.Fighters[battle.TurnUserId]
			if actor then
				resolveAction(actor, "Attack", true)
			end
		end
	end)
end

local function makeFighter(player)
	local typeId = playerManager.GetLeadSlimeType(player)
	if not typeId or not Config.SlimeTypes[typeId] then
		typeId = "Forest"
	end
	local stats = Config.SlimeTypes[typeId]
	local maxHP = stats.HP * 3 -- scaled up so FF battles last several turns
	return {
		Player = player,
		UserId = player.UserId,
		Name = player.Name,
		TypeId = typeId,
		Stats = stats,
		HP = maxHP,
		MaxHP = maxHP,
		MP = Config.Battle.StartMP,
		MaxMP = 50,
		Potions = Config.Battle.Potions,
	}
end

local function startBattle(player1, player2)
	if battle then
		return
	end
	if not player1.Parent or not player2.Parent then
		notify(player1, "Your opponent left before the battle started.", "info")
		notify(player2, "Your opponent left before the battle started.", "info")
		return
	end

	local fighter1 = makeFighter(player1)
	local fighter2 = makeFighter(player2)

	battle = {
		Fighters = {
			[player1.UserId] = fighter1,
			[player2.UserId] = fighter2,
		},
		Phase = "intro",
		TurnUserId = nil,
		Log = "",
		Winner = nil,
		Ended = false,
		Busy = false,
		DisplaySlimes = {},
		SavedSpeed = {},
		DeathConnections = {},
	}
	local currentBattle = battle

	-- Teleport into the arena, face each other, and freeze movement.
	local fighters = { fighter1, fighter2 }
	for i, fighter in ipairs(fighters) do
		local spawnCFrame = mapRefs.ArenaSpawns[i]
		local otherSpawn = mapRefs.ArenaSpawns[3 - i]
		local root = getRoot(fighter.Player)
		if root and spawnCFrame then
			local lookTarget = Vector3.new(otherSpawn.Position.X, spawnCFrame.Position.Y, otherSpawn.Position.Z)
			root.CFrame = CFrame.lookAt(spawnCFrame.Position, lookTarget)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		local humanoid = getHumanoid(fighter.Player)
		if humanoid then
			battle.SavedSpeed[fighter.UserId] = {
				WalkSpeed = humanoid.WalkSpeed,
				JumpPower = humanoid.JumpPower,
				JumpHeight = humanoid.JumpHeight,
			}
			humanoid.WalkSpeed = 0
			humanoid.JumpPower = 0
			humanoid.JumpHeight = 0
			-- Dying mid-battle counts as a forfeit.
			local connection = humanoid.Died:Connect(function()
				if battle == currentBattle and not battle.Ended then
					local winner = opponentOf(fighter)
					endBattle(winner, fighter, true,
						fighter.Name .. " went down! " .. winner.Name .. " wins by forfeit!")
				end
			end)
			table.insert(battle.DeathConnections, connection)
		end
		-- Display slime hopping beside the fighter.
		if spawnCFrame then
			local sidePosition = spawnCFrame.Position + spawnCFrame.RightVector * 5
			local model = spawnDisplaySlime(fighter.TypeId, sidePosition)
			if model then
				table.insert(battle.DisplaySlimes, model)
			end
		end
	end

	-- Higher Speed moves first; ties broken randomly.
	local first = fighter1
	if fighter2.Stats.Speed > fighter1.Stats.Speed then
		first = fighter2
	elseif fighter2.Stats.Speed == fighter1.Stats.Speed and math.random() < 0.5 then
		first = fighter2
	end
	battle.TurnUserId = first.UserId
	battle.Log = "A challenger appears! " .. fighter1.Name .. "'s " .. fighter1.Stats.Name
		.. " vs " .. fighter2.Name .. "'s " .. fighter2.Stats.Name .. "!"
	sendUpdate()

	task.spawn(function()
		task.wait(2)
		if battle == currentBattle and not battle.Ended then
			battle.Phase = "choose"
			battle.Log = "What will " .. first.Name .. " do?"
			sendUpdate()
			startTurnTimer()
		end
	end)
end

resolveAction = function(actor, action, isAuto)
	if not battle or battle.Ended or battle.Busy then
		return
	end
	if battle.Phase ~= "choose" or battle.TurnUserId ~= actor.UserId then
		return
	end
	local defender = opponentOf(actor)
	if not defender then
		return
	end

	-- Invalid choices do not consume the turn.
	if action == "Skill" and actor.MP < Config.Battle.SkillMPCost then
		notify(actor.Player, "Not enough MP for a skill!", "bad")
		return
	end
	if action == "Heal" and actor.Potions <= 0 then
		notify(actor.Player, "You are out of potions!", "bad")
		return
	end
	if actor.HP >= actor.MaxHP and action == "Heal" then
		notify(actor.Player, "Your slime is already at full HP!", "bad")
		return
	end

	battle.Busy = true
	turnToken = turnToken + 1 -- cancel the turn timer
	local currentBattle = battle
	local log = ""
	if isAuto then
		log = "(Time's up!) "
	end

	if action == "Flee" then
		log = log .. actor.Name .. " fled the battle!"
		battle.Phase = "anim"
		battle.Log = log
		sendUpdate()
		task.wait(1.2)
		if battle == currentBattle then
			endBattle(defender, actor, true, log .. " " .. defender.Name .. " wins!")
		end
		return
	end

	if action == "Heal" then
		actor.Potions = actor.Potions - 1
		local healAmount = math.floor(actor.MaxHP * Config.Battle.PotionHealFraction)
		actor.HP = math.min(actor.MaxHP, actor.HP + healAmount)
		log = log .. actor.Name .. " used a Potion! " .. actor.Stats.Name
			.. " recovered " .. healAmount .. " HP!"
		playSoundAt(actor.Player, Config.Audio.Sfx.Heal)
	else
		-- Attack or Skill
		local power = actor.Stats.Attack
		local moveName = "Tackle"
		if action == "Skill" then
			actor.MP = actor.MP - Config.Battle.SkillMPCost
			power = power * Config.Battle.SkillPowerMultiplier
			moveName = Config.Battle.Skills[actor.Stats.Element] or "Power Strike"
		end
		local typeMult = Config.TypeMultiplier(actor.Stats.Element, defender.Stats.Element)
		local critMult = 1
		local isCrit = math.random() < Config.Battle.CritChance
		if isCrit then
			critMult = Config.Battle.CritMultiplier
		end
		local variance = 0.9 + math.random() * 0.2
		local damage = math.max(1, math.floor(
			(power * 2.2 - defender.Stats.Defense * 1.1) * typeMult * variance * critMult))
		defender.HP = math.max(0, defender.HP - damage)

		log = log .. actor.Name .. "'s " .. actor.Stats.Name .. " used " .. moveName
			.. "! " .. damage .. " damage!"
		if isCrit then
			log = log .. " Critical hit!"
		end
		if typeMult > 1 then
			log = log .. " It's super effective!"
		elseif typeMult < 1 then
			log = log .. " It's not very effective..."
		end
		playSoundAt(defender.Player, Config.Audio.Sfx.Hit)
		lunge(actor, defender)
	end

	-- MP regen for the acting fighter.
	actor.MP = math.min(actor.MaxMP, actor.MP + Config.Battle.MPRegenPerTurn)

	battle.Phase = "anim"
	battle.Log = log
	sendUpdate()
	task.wait(1.2)

	if battle ~= currentBattle or battle.Ended then
		return
	end

	if defender.HP <= 0 then
		endBattle(actor, defender, false,
			log .. " " .. defender.Name .. "'s " .. defender.Stats.Name
			.. " fainted! " .. actor.Name .. " wins!")
		return
	end

	-- Hand the turn over.
	battle.TurnUserId = defender.UserId
	battle.Phase = "choose"
	battle.Busy = false
	battle.Log = log .. "\nWhat will " .. defender.Name .. " do?"
	sendUpdate()
	startTurnTimer()
end

endBattle = function(winner, loser, fled, endLog)
	if not battle or battle.Ended then
		return
	end
	battle.Ended = true
	battle.Phase = "ended"
	battle.Winner = winner.UserId
	battle.Log = endLog
	turnToken = turnToken + 1

	local prize = Config.Battle.PrizeGoop
	if fled then
		prize = math.floor(prize / 2)
	end
	if winner.Player.Parent then
		playerManager.AddGoop(winner.Player, prize)
		notify(winner.Player, "Victory! You won " .. prize .. " goop!", "good")
	end
	if loser.Player.Parent then
		notify(loser.Player, "Defeat... better luck next time!", "bad")
	end
	sendUpdate()

	local finishedBattle = battle
	task.spawn(function()
		task.wait(3)
		-- Restore movement, send both back to the hub, clean up.
		local offsets = { Vector3.new(-6, 2, 0), Vector3.new(6, 2, 0) }
		local index = 0
		for _, fighter in pairs(finishedBattle.Fighters) do
			index = index + 1
			local humanoid = getHumanoid(fighter.Player)
			local saved = finishedBattle.SavedSpeed[fighter.UserId]
			if humanoid and saved then
				humanoid.WalkSpeed = saved.WalkSpeed
				humanoid.JumpPower = saved.JumpPower
				humanoid.JumpHeight = saved.JumpHeight
			end
			local root = getRoot(fighter.Player)
			if root and fighter.Player.Parent then
				root.CFrame = CFrame.new(Config.HubSpawn + offsets[index])
				root.AssemblyLinearVelocity = Vector3.zero
			end
			if fighter.Player.Parent then
				remotes.BattleUpdate:FireClient(fighter.Player, nil)
			end
		end
		for _, model in ipairs(finishedBattle.DisplaySlimes) do
			despawnDisplaySlime(model)
		end
		for _, connection in ipairs(finishedBattle.DeathConnections) do
			connection:Disconnect()
		end
		if battle == finishedBattle then
			battle = nil
		end
	end)
end

----------------------------------------------------------------------
-- Queue pads
----------------------------------------------------------------------

local function onPadTriggered(padIndex, player)
	if battle then
		notify(player, "Arena busy — battle in progress!", "info")
		return
	end
	if padState[1] == player or padState[2] == player then
		notify(player, "You're already queued for battle!", "info")
		return
	end
	if padState[padIndex] then
		notify(player, "That pad is taken — use the other pad!", "info")
		return
	end
	padState[padIndex] = player
	notify(player, "You are ready! Waiting for an opponent on the other pad...", "good")

	if padState[1] and padState[2] and padState[1] ~= padState[2] then
		local player1 = padState[1]
		local player2 = padState[2]
		padState[1] = nil
		padState[2] = nil
		startBattle(player1, player2)
	end
end

function BattleManager.Init(refs, rem, pm)
	mapRefs = refs
	remotes = rem
	playerManager = pm

	pcall(function()
		SlimeManager = require(ServerScriptService:WaitForChild("SlimeManager", 5))
	end)

	for i, pad in ipairs(mapRefs.BattlePads) do
		local padIndex = i
		pad.Prompt.Triggered:Connect(function(player)
			onPadTriggered(padIndex, player)
		end)
	end

	local lastBattleActionAt = {}
	remotes.BattleAction.OnServerEvent:Connect(function(player, action)
		if type(action) ~= "string" then
			return
		end
		local now = os.clock()
		if lastBattleActionAt[player] and now - lastBattleActionAt[player] < 0.25 then
			return
		end
		lastBattleActionAt[player] = now
		if action ~= "Attack" and action ~= "Skill"
			and action ~= "Heal" and action ~= "Flee" then
			return
		end
		if not battle or battle.Ended then
			return
		end
		local actor = battle.Fighters[player.UserId]
		if not actor then
			return
		end
		task.spawn(resolveAction, actor, action, false)
	end)

	Players.PlayerRemoving:Connect(function(player)
		for i = 1, 2 do
			if padState[i] == player then
				padState[i] = nil
			end
		end
		if battle and not battle.Ended then
			local leaver = battle.Fighters[player.UserId]
			if leaver then
				local winner = opponentOf(leaver)
				endBattle(winner, leaver, true,
					leaver.Name .. " left the battle! " .. winner.Name .. " wins by forfeit!")
			end
		end
	end)

	-- Clear queued players who wander away from their pad.
	task.spawn(function()
		while true do
			task.wait(2)
			for i = 1, 2 do
				local queued = padState[i]
				if queued then
					local root = getRoot(queued)
					local padPart = mapRefs.BattlePads[i].Part
					if not queued.Parent or not root
						or (root.Position - padPart.Position).Magnitude > 30 then
						padState[i] = nil
						notify(queued, "You left the battle pad.", "info")
					end
				end
			end
		end
	end)
end

return BattleManager
