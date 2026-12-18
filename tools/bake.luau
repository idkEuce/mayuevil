-- tools/bake.luau
-- Bakes Slime Ranch: Goop Gardens into an editor-visible .rbxl with Lune:
-- runs MapBuilder.Build() offline so Workspace/Map, towers, prompts and the
-- ServerStorage/Library exist in Studio EDITOR mode (not only at runtime),
-- embeds all game scripts, and serializes the place.
--
-- Run from project root:  ~/.local/bin/lune run tools/bake.luau

local roblox = require("@lune/roblox")
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local process = require("@lune/process")

-- Locate project root (support running from root or tools/).
local root = process.cwd
if not fs.isFile(root .. "src/ReplicatedStorage/Config.lua") then
	if fs.isFile(root .. "../src/ReplicatedStorage/Config.lua") then
		root = root .. "../"
	else
		error("Run from project root: lune run tools/bake.luau (cwd=" .. root .. ")")
	end
end

----------------------------------------------------------------------
-- Roblox API shim: methods Lune's Instance lacks but game code uses.
----------------------------------------------------------------------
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

-- Deterministic Random shim (Lune roblox has no Random datatype).
local Random = {}
Random.__index = Random
function Random.new(seed)
	return setmetatable({ state = (seed or 0) % 2147483647 + 1 }, Random)
end
function Random:_next()
	-- Park-Miller LCG, exact in double precision.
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

local game = roblox.Instance.new("DataModel")
game.Name = "SlimeRanchGoopGardens"
-- Pre-create services so WaitForChild-style access works during bake.
for _, serviceName in ipairs({
	"Workspace", "ReplicatedStorage", "ServerScriptService", "ServerStorage",
	"StarterPlayer", "Lighting", "Players", "Debris", "SoundService",
}) do
	game:GetService(serviceName)
end

local taskStub = {
	spawn = function(fn, ...)
		local args = { ... }
		local ok, err = pcall(fn, table.unpack(args))
		if not ok then
			print("[bake] task.spawn stub error: " .. tostring(err))
		end
	end,
	delay = function(_, fn, ...)
		-- Do not run delayed work during bake.
	end,
	wait = function()
		return 0
	end,
	defer = function() end,
}

----------------------------------------------------------------------
-- Module loading with require shim.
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
	game = game,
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
	warn = function(...)
		print("[warn]", ...)
	end,
}
local function requireShim(target)
	local name = target
	if type(target) ~= "string" then
		name = target.Name -- Instance passed by game code
	end
	if moduleCache[name] then
		return moduleCache[name]
	end
	local path = modulePaths[name]
	if not path then
		error("bake require shim: unknown module " .. tostring(name))
	end
	local source = fs.readFile(root .. path)
	local chunk = luau.load(source, { environment = env, debugName = name })
	local result = chunk()
	moduleCache[name] = result
	return result
end
env.require = requireShim

----------------------------------------------------------------------
-- Embed scripts so the baked place is fully playable.
----------------------------------------------------------------------
local function embedScript(className, name, path, parent)
	local script = roblox.Instance.new(className)
	script.Name = name
	script.Source = fs.readFile(root .. path)
	script.Parent = parent
	return script
end

embedScript("ModuleScript", "Config", modulePaths.Config, game:GetService("ReplicatedStorage"))
local sss = game:GetService("ServerScriptService")
for _, name in ipairs({
	"MapBuilder", "SlimeManager", "PlayerManager", "ShopManager",
	"SynthesisManager", "BattleManager", "BakedMapRefs",
}) do
	embedScript("ModuleScript", name, modulePaths[name], sss)
end
embedScript("Script", "Main", "src/ServerScriptService/Main.server.lua", sss)

local starterPlayer = game:GetService("StarterPlayer")
local starterPlayerScripts = roblox.Instance.new("StarterPlayerScripts")
starterPlayerScripts.Name = "StarterPlayerScripts"
starterPlayerScripts.Parent = starterPlayer
embedScript("LocalScript", "ClientMain", "src/StarterPlayerScripts/ClientMain.client.lua", starterPlayerScripts)


local Config = requireShim("Config")
local MapBuilder = requireShim("MapBuilder")
local SlimeManager = requireShim("SlimeManager")

----------------------------------------------------------------------
-- Build the world into Workspace (editor-visible).
----------------------------------------------------------------------
print("[bake] building map...")
local mapRefs = MapBuilder.Build()
print("[bake] map built, towers:", mapRefs and mapRefs.Towers and #mapRefs.Towers)

----------------------------------------------------------------------
-- ServerStorage/Library: 3D library for placing models/designs.
----------------------------------------------------------------------
local serverStorage = game:GetService("ServerStorage")
local library = roblox.Instance.new("Folder")
library.Name = "Library"
library.Parent = serverStorage

local function libraryFolder(name)
	local folder = roblox.Instance.new("Folder")
	folder.Name = name
	folder.Parent = library
	return folder
end

local slimesLib = libraryFolder("Slimes")
local col = 0
for _, typeId in ipairs(Config.ShopOrder) do
	local slimeType = Config.SlimeTypes[typeId]
	if slimeType then
		local model = SlimeManager.CreateSlimeModel(typeId)
		model.Name = slimeType.Name
		-- Row grid for editor browsing; anchored display copies.
		local x = (col % 5) * 8
		local z = math.floor(col / 5) * 8
		for _, inst in ipairs(model:GetDescendants()) do
			if inst:IsA("BasePart") then
				inst.Anchored = true
				inst.CFrame = roblox.CFrame.new(x, 0, z) * inst.CFrame
			end
		end
		model.WorldPivot = roblox.CFrame.new(x, 0, z)
		model.Parent = slimesLib
		col += 1
	end
end
print("[bake] library slimes:", col)

local decorLib = libraryFolder("Decor")
local structuresLib = libraryFolder("Structures")
if MapBuilder.BuildLibrary then
	local ok, err = pcall(function()
		local built = MapBuilder.BuildLibrary(decorLib, structuresLib)
		-- Some implementations return their own Library folder instead of
		-- filling the folders passed in; merge its children into ours.
		if built and type(built) ~= "boolean" and built.GetChildren then
			for _, child in ipairs(built:GetChildren()) do
				local target = (child.Name == "Structures") and structuresLib or decorLib
				for _, prefab in ipairs(child:GetChildren()) do
					prefab.Parent = target
				end
			end
		end
	end)
	if not ok then
		print("[bake] MapBuilder.BuildLibrary failed (continuing): " .. tostring(err))
	else
		print("[bake] library decor/structures built")
	end
else
	print("[bake] MapBuilder.BuildLibrary not present; Decor/Structures left as empty folders")
end

----------------------------------------------------------------------
-- Spawn + lighting mood.
----------------------------------------------------------------------
local workspace = game:GetService("Workspace")
local hubSpawn = (mapRefs and mapRefs.HubSpawn) or Config.HubSpawn
local spawn = roblox.Instance.new("SpawnLocation")
spawn.Name = "SpawnLocation"
spawn.Size = roblox.Vector3.new(10, 1, 10)
spawn.CFrame = roblox.CFrame.new(hubSpawn.X, 1.5, hubSpawn.Z)
spawn.Anchored = true
spawn.Neutral = true
spawn.Color = roblox.Color3.fromRGB(242, 217, 115)
spawn.Material = roblox.Enum.Material.SmoothPlastic
spawn.Parent = workspace

local lighting = game:GetService("Lighting")
pcall(function()
	lighting.ClockTime = 14.5
	lighting.Brightness = 2
	lighting.Ambient = roblox.Color3.fromRGB(140, 140, 153)
	lighting.OutdoorAmbient = roblox.Color3.fromRGB(179, 179, 191)
	lighting.FogColor = roblox.Color3.fromRGB(191, 217, 242)
	lighting.FogStart = 350
	lighting.FogEnd = 1100
	local atmosphere = roblox.Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Offset = 0.2
	atmosphere.Color = roblox.Color3.fromRGB(199, 224, 245)
	atmosphere.Decay = roblox.Color3.fromRGB(120, 160, 200)
	atmosphere.Parent = lighting
end)
pcall(function()
	workspace.Gravity = 196.2
end)

----------------------------------------------------------------------
-- Serialize + report.
----------------------------------------------------------------------
local bytes = roblox.serializePlace(game)
local outPath = root .. "SlimeRanchGoopGardens.rbxl"
fs.writeFile(outPath, bytes)
local home = process.env.HOME or "/home/hatch"
local copyPath = home .. "/workspace/your_files/SlimeRanchGoopGardens.rbxl"
local okCopy, copyErr = pcall(fs.writeFile, copyPath, bytes)
if not okCopy then
	print("[bake] copy to your_files failed: " .. tostring(copyErr))
end

local counts = { parts = 0, prompts = 0, models = 0, scripts = 0, total = 0 }
for _, inst in ipairs(game:GetDescendants()) do
	counts.total += 1
	if inst:IsA("BasePart") then
		counts.parts += 1
	elseif inst:IsA("ProximityPrompt") then
		counts.prompts += 1
	elseif inst:IsA("Model") then
		counts.models += 1
	elseif inst:IsA("LuaSourceContainer") then
		counts.scripts += 1
	end
end
print(string.format(
	"[bake] wrote %s (%d bytes) copy=%s | instances=%d parts=%d prompts=%d models=%d scripts=%d",
	outPath, #bytes, tostring(okCopy), counts.total, counts.parts, counts.prompts, counts.models, counts.scripts
))
for _, child in ipairs(game:GetChildren()) do
	print("[bake] tree:", child.ClassName, child.Name, "(" .. #child:GetDescendants() .. " descendants)")
end
