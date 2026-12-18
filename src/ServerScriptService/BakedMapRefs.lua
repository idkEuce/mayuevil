-- BakedMapRefs.lua
-- Reconstructs mapRefs from the baked editor map (Workspace/Map) using Role
-- attributes tagged by MapBuilder / the Lune bake (tools/bake.luau).
-- Returns nil when no complete baked map exists, so Main falls back to
-- MapBuilder.Build() and the game still runs from a Rojo-built place.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local BakedMapRefs = {}

local function promptChild(instance)
	if not instance then
		return nil
	end
	for _, child in ipairs(instance:GetChildren()) do
		if child:IsA("ProximityPrompt") then
			return child
		end
	end
	return nil
end

local function ensureFolder(name)
	local folder = Workspace:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
		folder.Parent = Workspace
	end
	return folder
end

function BakedMapRefs.Collect()
	local map = Workspace:FindFirstChild("Map")
	if not map then
		return nil
	end

	local refs = {
		BattlePads = {},
		ArenaSpawns = {},
		Towers = {},
	}
	local towerModels = {}
	local floorParts = {} -- [towerIndex][floorIndex] = { ... }

	for _, inst in ipairs(map:GetDescendants()) do
		local role = inst:GetAttribute("Role")
		if role == "ShopCounter" then
			refs.ShopPrompt = promptChild(inst)
		elseif role == "SellCounter" then
			refs.SellPrompt = promptChild(inst)
		elseif role == "SynthesisStation" then
			refs.SynthesisPrompt = promptChild(inst)
		elseif role == "BattlePad" then
			local padIndex = inst:GetAttribute("PadIndex")
			if padIndex then
				refs.BattlePads[padIndex] = { Part = inst, Prompt = promptChild(inst) }
			end
		elseif role == "ArenaSpawn" then
			local padIndex = inst:GetAttribute("PadIndex")
			if padIndex then
				refs.ArenaSpawns[padIndex] = inst.CFrame
			end
		elseif role == "HubSpawn" then
			refs.HubSpawn = inst.CFrame.Position
		elseif role == "OwnerSign" or role == "Gate" or role == "LockSign"
			or role == "DepositPedestal" or role == "FloorCenter"
			or role == "TeleportPoint" or role == "TowerSpawn" then
			local towerIndex = inst:GetAttribute("TowerIndex")
			if towerIndex then
				if not refs.Towers[towerIndex] then
					refs.Towers[towerIndex] = { Index = towerIndex, Floors = {} }
					floorParts[towerIndex] = {}
				end
				local tower = refs.Towers[towerIndex]
				if role == "OwnerSign" then
					tower.OwnerSignLabel = inst
				elseif role == "TowerSpawn" then
					tower.SpawnCFrame = inst.CFrame
				else
					local floorIndex = inst:GetAttribute("FloorIndex")
					if floorIndex then
						if not floorParts[towerIndex][floorIndex] then
							floorParts[towerIndex][floorIndex] = { Index = floorIndex }
						end
						local floor = floorParts[towerIndex][floorIndex]
						if role == "Gate" then
							floor.Gate = inst
						elseif role == "LockSign" then
							floor.LockLabel = inst
						elseif role == "DepositPedestal" then
							floor.DepositPrompt = promptChild(inst)
						elseif role == "FloorCenter" then
							floor.Center = inst.CFrame.Position
							floor.Size = inst:GetAttribute("WanderSize")
							floor.Kind = inst:GetAttribute("Kind")
							floor.Name = inst:GetAttribute("FloorName")
						elseif role == "TeleportPoint" then
							floor.TeleportCFrame = inst.CFrame
						end
					end
				end
			end
		end
		if inst:IsA("Model") then
			local towerIndex = inst:GetAttribute("TowerIndex")
			if towerIndex and inst.Name == "Tower" .. towerIndex then
				towerModels[towerIndex] = inst
			end
		end
	end

	-- Validate completeness; anything missing -> nil (runtime rebuild).
	if not refs.ShopPrompt or not refs.SellPrompt or not refs.SynthesisPrompt then
		return nil
	end
	for i = 1, 2 do
		if not refs.BattlePads[i] or not refs.BattlePads[i].Prompt or not refs.ArenaSpawns[i] then
			return nil
		end
	end
	if not refs.HubSpawn then
		return nil
	end
	refs.ArenaCenter = Vector3.new(0, 2, -82) -- matches MapBuilder.Build()

	local towerCount = 0
	for towerIndex, tower in pairs(refs.Towers) do
		towerCount = towerCount + 1
		tower.Model = towerModels[towerIndex]
		if not tower.Model or not tower.OwnerSignLabel then
			return nil
		end
		if not tower.SpawnCFrame then
			-- Derive: in front of the tower (toward hub), facing the tower.
			local pivot = tower.Model:GetPivot()
			local pos = pivot.Position
			local toHub = Vector3.new(-pos.X, 0, -pos.Z)
			if toHub.Magnitude < 0.01 then
				toHub = Vector3.new(0, 0, 1)
			end
			toHub = toHub.Unit
			local spawnPos = pos + toHub * 26 + Vector3.new(0, 3, 0)
			tower.SpawnCFrame = CFrame.lookAt(spawnPos, Vector3.new(pos.X, spawnPos.Y, pos.Z))
		end
		local floorCount = 0
		for floorIndex, floor in pairs(floorParts[towerIndex]) do
			floorCount = floorCount + 1
			if not floor.Center or not floor.Size or not floor.Kind or not floor.Name
				or not floor.Gate or not floor.LockLabel or not floor.DepositPrompt
				or not floor.TeleportCFrame then
				return nil
			end
			tower.Floors[floorIndex] = floor
		end
		if floorCount ~= Config.TotalFloors then
			return nil -- partial baked map: fall back to rebuild
		end
	end
	if towerCount ~= Config.Tower.Count then
		return nil
	end

	ensureFolder("Slimes")
	ensureFolder("GoopOrbs")
	return refs
end

return BakedMapRefs
