-- ClientMain.client.lua
-- All GUI built in code: HUD, biome indicator, shop, synthesis, dungeon garden tower,
-- FF battle panel, notify toasts, help panel, and the random music player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local ShopAction = remotes:WaitForChild("ShopAction")
local BattleAction = remotes:WaitForChild("BattleAction")
local BattleUpdate = remotes:WaitForChild("BattleUpdate")
local NotifyRemote = remotes:WaitForChild("Notify")
local OpenShop = remotes:WaitForChild("OpenShop")
local TowerAction = remotes:WaitForChild("TowerAction")
local TowerUpdate = remotes:WaitForChild("TowerUpdate")
local SynthesisAction = remotes:WaitForChild("SynthesisAction")
local SynthesisUpdate = remotes:WaitForChild("SynthesisUpdate")

----------------------------------------------------------------------
-- Style helpers
----------------------------------------------------------------------

local COLOR_PANEL = Color3.fromRGB(25, 28, 38)
local COLOR_PANEL_LIGHT = Color3.fromRGB(40, 45, 60)
local COLOR_PANEL_LOCKED = Color3.fromRGB(32, 34, 42)
local COLOR_GREEN = Color3.fromRGB(94, 204, 92)
local COLOR_FREEZONE = Color3.fromRGB(105, 150, 105)
local COLOR_GOLD = Color3.fromRGB(255, 205, 60)
local COLOR_RED = Color3.fromRGB(230, 80, 80)
local COLOR_BLUE = Color3.fromRGB(90, 160, 240)
local COLOR_PURPLE = Color3.fromRGB(155, 105, 225)
local COLOR_GREY = Color3.fromRGB(110, 115, 125)
local COLOR_TEXT = Color3.fromRGB(245, 248, 255)
local COLOR_MUTED = Color3.fromRGB(180, 188, 205)
local COLOR_DARK_TEXT = Color3.fromRGB(20, 24, 30)

local playerGui = player:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name = "SlimeRanchGui"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local clickSound = Instance.new("Sound")
clickSound.SoundId = Config.Audio.Sfx.Click
clickSound.Volume = 0.5
clickSound.Parent = SoundService

local function playClick()
	clickSound.TimePosition = 0
	clickSound:Play()
end

local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 10)
	corner.Parent = instance
	return corner
end

local function makeFrame(parent, size, position, color, transparency)
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = color or COLOR_PANEL
	frame.BackgroundTransparency = transparency or 0.15
	frame.BorderSizePixel = 0
	frame.Parent = parent
	addCorner(frame, 12)
	return frame
end

local function makeLabel(parent, text, size, position, maxTextSize, color, alignment)
	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color or COLOR_TEXT
	label.TextScaled = true
	label.TextXAlignment = alignment or Enum.TextXAlignment.Left
	label.Parent = parent
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 10
	constraint.MaxTextSize = maxTextSize or 20
	constraint.Parent = label
	return label
end

local function makeButton(parent, text, size, position, color)
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color or COLOR_GREEN
	button.BorderSizePixel = 0
	button.Text = text
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = COLOR_DARK_TEXT
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Parent = parent
	addCorner(button, 10)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 10
	constraint.MaxTextSize = 20
	constraint.Parent = button
	button.MouseButton1Click:Connect(playClick)
	return button
end

local function makePanel(widthScale, heightScale, minSize, maxSize)
	local panel = makeFrame(gui, UDim2.new(widthScale, 0, heightScale, 0),
		UDim2.new(0.5, 0, 0.5, 0), COLOR_PANEL, 0.05)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Visible = false
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = minSize
	constraint.MaxSize = maxSize
	constraint.Parent = panel
	return panel
end

local function makeScroll(parent, size, position)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = size
	scroll.Position = position
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = scroll
	return scroll
end

----------------------------------------------------------------------
-- HUD (top-left): goop, vacuum carry, tower slimes
----------------------------------------------------------------------

local hud = makeFrame(gui, UDim2.new(0, 230, 0, 104), UDim2.new(0, 12, 0, 12), COLOR_PANEL, 0.15)

local coin = Instance.new("Frame")
coin.Size = UDim2.new(0, 26, 0, 26)
coin.Position = UDim2.new(0, 12, 0, 10)
coin.BackgroundColor3 = COLOR_GOLD
coin.BorderSizePixel = 0
coin.Parent = hud
local coinCorner = Instance.new("UICorner")
coinCorner.CornerRadius = UDim.new(1, 0)
coinCorner.Parent = coin
local coinStroke = Instance.new("UIStroke")
coinStroke.Color = Color3.fromRGB(200, 145, 20)
coinStroke.Thickness = 3
coinStroke.Parent = coin

local goopLabel = makeLabel(hud, "Goop: 0", UDim2.new(1, -52, 0, 30), UDim2.new(0, 46, 0, 8), 22, COLOR_GOLD)
local carryLabel = makeLabel(hud, "Vacuum: 0/5", UDim2.new(1, -24, 0, 26), UDim2.new(0, 12, 0, 42), 18)
local towerLabel = makeLabel(hud, "Tower: 0/10", UDim2.new(1, -24, 0, 26), UDim2.new(0, 12, 0, 70), 18)

local currentGoop = 0
local towerGoopLabel = nil
local synthesisGoopLabel = nil

local function refreshGoopLabels()
	goopLabel.Text = "Goop: " .. currentGoop
	if towerGoopLabel then
		towerGoopLabel.Text = "Goop: " .. currentGoop
	end
	if synthesisGoopLabel then
		synthesisGoopLabel.Text = "Goop: " .. currentGoop
	end
end

local function refreshCarry()
	local count = player:GetAttribute("CarryCount") or 0
	local capacity = player:GetAttribute("CarryCapacity") or Config.StartCarryCapacity
	carryLabel.Text = "Vacuum: " .. count .. "/" .. capacity
end

local function refreshTowerCount()
	local count = player:GetAttribute("TowerSlimeCount") or 0
	local capacity = player:GetAttribute("TowerCapacity") or Config.Tower.FloorCapacity
	towerLabel.Text = "Tower: " .. count .. "/" .. capacity
end

player:GetAttributeChangedSignal("CarryCount"):Connect(refreshCarry)
player:GetAttributeChangedSignal("CarryCapacity"):Connect(refreshCarry)
player:GetAttributeChangedSignal("TowerSlimeCount"):Connect(refreshTowerCount)
player:GetAttributeChangedSignal("TowerCapacity"):Connect(refreshTowerCount)
refreshCarry()
refreshTowerCount()
refreshGoopLabels()

-- leaderstats may arrive a moment after the GUI, so wait in a thread.
task.spawn(function()
	local leaderstats = player:WaitForChild("leaderstats", 30)
	if not leaderstats then
		return
	end
	local goop = leaderstats:WaitForChild("Goop", 10)
	if goop then
		local function refreshGoop()
			currentGoop = goop.Value
			refreshGoopLabels()
		end
		goop.Changed:Connect(refreshGoop)
		refreshGoop()
	end
end)

----------------------------------------------------------------------
-- Biome indicator (top-center) + notify toasts below it
----------------------------------------------------------------------

local biomeLabel = makeLabel(gui, "Slime Ranch Garden", UDim2.new(0, 420, 0, 38),
	UDim2.new(0.5, -210, 0, 10), 26, COLOR_TEXT, Enum.TextXAlignment.Center)
local biomeShadow = Instance.new("UIStroke")
biomeShadow.Color = Color3.fromRGB(15, 18, 25)
biomeShadow.Thickness = 2
biomeShadow.Parent = biomeLabel

local function flatDistance(a, b)
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

task.spawn(function()
	while true do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local position = root.Position
			local areaName
			local hubDistance = flatDistance(position, Vector3.zero)
			if math.abs(hubDistance - Config.Tower.RingRadius) <= Config.Tower.Footprint
				and position.Y > 8 then
				areaName = "Dungeon Garden Tower"
			elseif flatDistance(position, Config.ArenaCenter) < 36 then
				areaName = "PvP Arena"
			else
				local biomeId = Config.BiomeAt(position.X, position.Z)
				if biomeId == "Hub" then
					areaName = "Slime Ranch Garden"
				elseif biomeId == nil then
					areaName = "Open Ocean"
				elseif Config.BiomeById[biomeId] then
					areaName = Config.BiomeById[biomeId].Name
				else
					areaName = tostring(biomeId)
				end
			end
			biomeLabel.Text = areaName
		end
		task.wait(0.5)
	end
end)

local toastContainer = Instance.new("Frame")
toastContainer.Size = UDim2.new(0, 460, 0, 220)
toastContainer.Position = UDim2.new(0.5, -230, 0, 56)
toastContainer.BackgroundTransparency = 1
toastContainer.BorderSizePixel = 0
toastContainer.Parent = gui
local toastLayout = Instance.new("UIListLayout")
toastLayout.FillDirection = Enum.FillDirection.Vertical
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastContainer

NotifyRemote.OnClientEvent:Connect(function(message, kind)
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(0, 440, 0, 36)
	toast.BackgroundColor3 = COLOR_PANEL
	toast.BackgroundTransparency = 0.1
	toast.BorderSizePixel = 0
	toast.Text = tostring(message)
	toast.Font = Enum.Font.GothamBold
	toast.TextScaled = true
	if kind == "good" then
		toast.TextColor3 = COLOR_GREEN
	elseif kind == "bad" then
		toast.TextColor3 = COLOR_RED
	else
		toast.TextColor3 = COLOR_TEXT
	end
	toast.Parent = toastContainer
	addCorner(toast, 10)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 10
	constraint.MaxTextSize = 18
	constraint.Parent = toast

	-- Keep the stack short.
	local toasts = {}
	for _, child in ipairs(toastContainer:GetChildren()) do
		if child:IsA("TextLabel") then
			table.insert(toasts, child)
		end
	end
	if #toasts > 5 then
		toasts[1]:Destroy()
	end

	task.spawn(function()
		task.wait(3.5)
		if toast.Parent then
			local fade = TweenService:Create(toast, TweenInfo.new(0.5),
				{ TextTransparency = 1, BackgroundTransparency = 1 })
			fade:Play()
			fade.Completed:Wait()
			toast:Destroy()
		end
	end)
end)

----------------------------------------------------------------------
-- Shop GUI
----------------------------------------------------------------------

local shopPanel = makePanel(0.55, 0.78, Vector2.new(330, 380), Vector2.new(580, 580))

makeLabel(shopPanel, "Slime Seller", UDim2.new(1, -70, 0, 44), UDim2.new(0, 16, 0, 8), 30, COLOR_GOLD)
local shopClose = makeButton(shopPanel, "X", UDim2.new(0, 40, 0, 40), UDim2.new(1, -52, 0, 10), COLOR_RED)
shopClose.MouseButton1Click:Connect(function()
	shopPanel.Visible = false
end)

local sellAllButton = makeButton(shopPanel, "Sell Carried Slimes",
	UDim2.new(1, -32, 0, 42), UDim2.new(0, 16, 0, 58), COLOR_GOLD)
sellAllButton.MouseButton1Click:Connect(function()
	ShopAction:FireServer("SellAll")
end)

local carryUpgradeButton = makeButton(shopPanel, "Vacuum Tank +2",
	UDim2.new(1, -32, 0, 40), UDim2.new(0, 16, 0, 108), COLOR_BLUE)
carryUpgradeButton.TextColor3 = COLOR_TEXT
carryUpgradeButton.MouseButton1Click:Connect(function()
	ShopAction:FireServer("BuyUpgrade", "Carry")
end)

local shopNote = makeLabel(shopPanel,
	"Bought slimes go to your tower (matching biome floor first). Magma, Crystal and Toxic are synthesis-only.",
	UDim2.new(1, -32, 0, 26), UDim2.new(0, 16, 0, 152), 15, COLOR_MUTED,
	Enum.TextXAlignment.Center)
shopNote.TextWrapped = true

local shopScroll = makeScroll(shopPanel, UDim2.new(1, -32, 1, -196), UDim2.new(0, 16, 0, 184))

for _, typeId in ipairs(Config.ShopOrder) do
	local slimeType = Config.SlimeTypes[typeId]
	local row = makeFrame(shopScroll, UDim2.new(1, -10, 0, 66), UDim2.new(0, 0, 0, 0), COLOR_PANEL_LIGHT, 0.1)

	local swatch = Instance.new("Frame")
	swatch.Size = UDim2.new(0, 46, 0, 46)
	swatch.Position = UDim2.new(0, 10, 0, 10)
	swatch.BackgroundColor3 = slimeType.Color
	swatch.BorderSizePixel = 0
	swatch.Parent = row
	addCorner(swatch, 12)
	local swatchStroke = Instance.new("UIStroke")
	swatchStroke.Color = slimeType.AccentColor
	swatchStroke.Thickness = 3
	swatchStroke.Parent = swatch

	makeLabel(row, slimeType.Name .. "  (" .. slimeType.Element .. ")",
		UDim2.new(1, -220, 0, 28), UDim2.new(0, 66, 0, 6), 20)
	makeLabel(row, "HP " .. slimeType.HP .. "  ATK " .. slimeType.Attack
		.. "  DEF " .. slimeType.Defense .. "  SPD " .. slimeType.Speed
		.. "  •  " .. slimeType.GoopValue .. " goop/orb  •  Sell " .. slimeType.SellPrice,
		UDim2.new(1, -220, 0, 24), UDim2.new(0, 66, 0, 36), 15, COLOR_MUTED)

	if slimeType.BuyPrice then
		local buyButton = makeButton(row, "Buy - " .. slimeType.BuyPrice .. " goop",
			UDim2.new(0, 140, 0, 44), UDim2.new(1, -152, 0, 11), COLOR_GREEN)
		local buyTypeId = typeId
		buyButton.MouseButton1Click:Connect(function()
			ShopAction:FireServer("Buy", buyTypeId)
		end)
	else
		local unavailableText = "Synthesis only"
		if typeId == "Golden" then
			unavailableText = "Rare - not for sale"
		end
		local notForSale = makeButton(row, unavailableText,
			UDim2.new(0, 140, 0, 44), UDim2.new(1, -152, 0, 11), COLOR_GREY)
		notForSale.Active = false
		notForSale.AutoButtonColor = false
	end
end

----------------------------------------------------------------------
-- Dungeon garden tower GUI
----------------------------------------------------------------------

local towerPanel = makePanel(0.62, 0.86, Vector2.new(360, 440), Vector2.new(620, 660))

makeLabel(towerPanel, "Dungeon Garden Tower", UDim2.new(1, -190, 0, 44),
	UDim2.new(0, 16, 0, 8), 30, COLOR_GOLD)
towerGoopLabel = makeLabel(towerPanel, "Goop: 0", UDim2.new(0, 126, 0, 36),
	UDim2.new(1, -182, 0, 12), 20, COLOR_GOLD, Enum.TextXAlignment.Right)
local towerClose = makeButton(towerPanel, "X", UDim2.new(0, 40, 0, 40),
	UDim2.new(1, -52, 0, 10), COLOR_RED)
towerClose.MouseButton1Click:Connect(function()
	towerPanel.Visible = false
end)

local towerNote = makeLabel(towerPanel,
	"Biome floors: matching slimes make " .. Config.Tower.BiomeGoopMultiplier .. "x goop!",
	UDim2.new(1, -32, 0, 28), UDim2.new(0, 16, 0, 56), 17, COLOR_GREEN,
	Enum.TextXAlignment.Center)
towerNote.TextWrapped = true

local towerScroll = makeScroll(towerPanel, UDim2.new(1, -32, 1, -104), UDim2.new(0, 16, 0, 90))

local function clearTowerRows()
	for _, child in ipairs(towerScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function badgeInfo(kind)
	if kind == "Free" then
		return "FREEZONE", COLOR_FREEZONE
	end
	local slimeType = Config.SlimeTypes[kind]
	if slimeType then
		return string.upper(kind), slimeType.Color
	end
	return string.upper(tostring(kind)), COLOR_GREY
end

local function buildTowerRows(state)
	clearTowerRows()
	if not state or type(state.Floors) ~= "table" then
		local empty = makeFrame(towerScroll, UDim2.new(1, -10, 0, 54),
			UDim2.new(0, 0, 0, 0), COLOR_PANEL_LIGHT, 0.1)
		makeLabel(empty, "Loading tower floors...", UDim2.new(1, -24, 1, 0),
			UDim2.new(0, 12, 0, 0), 18, COLOR_MUTED, Enum.TextXAlignment.Center)
		return
	end

	-- Top floor is created first / sorted first, so the list reads like a tower.
	for floorIndex = Config.TotalFloors, 1, -1 do
		local floor = state.Floors[floorIndex] or state.Floors[tostring(floorIndex)] or {}
		local kind = floor.Kind or Config.FloorKind(floorIndex)
		local floorName = floor.Name or Config.FloorName(floorIndex)
		local unlocked = floor.Unlocked == true
		local count = floor.Count or 0
		local capacity = floor.Capacity or Config.Tower.FloorCapacity
		local badgeText, badgeColor = badgeInfo(kind)

		local rowColor = COLOR_PANEL_LIGHT
		if not unlocked then
			rowColor = COLOR_PANEL_LOCKED
		end
		local row = makeFrame(towerScroll, UDim2.new(1, -10, 0, 100),
			UDim2.new(0, 0, 0, 0), rowColor, 0.08)
		row.LayoutOrder = Config.TotalFloors - floorIndex

		local badge = makeFrame(row, UDim2.new(0, 92, 0, 30),
			UDim2.new(0, 10, 0, 10), badgeColor, 0)
		addCorner(badge, 8)
		makeLabel(badge, badgeText, UDim2.new(1, -8, 1, 0),
			UDim2.new(0, 4, 0, 0), 13, COLOR_DARK_TEXT, Enum.TextXAlignment.Center)

		local detailText
		if kind == "Free" then
			detailText = "Any slime can live here"
		else
			local slimeType = Config.SlimeTypes[kind]
			local slimeName = kind .. " Slime"
			if slimeType then
				slimeName = slimeType.Name
			end
			detailText = slimeName .. " only • " .. Config.Tower.BiomeGoopMultiplier .. "x goop"
		end

		local nameColor = COLOR_TEXT
		if not unlocked then
			nameColor = COLOR_MUTED
		end
		makeLabel(row, floorName, UDim2.new(1, -124, 0, 30),
			UDim2.new(0, 112, 0, 8), 19, nameColor)
		local countText = "Slimes: " .. count .. "/" .. capacity .. " • " .. detailText
		if not unlocked then
			countText = "Locked • Capacity " .. capacity .. " • " .. detailText
		end
		makeLabel(row, countText, UDim2.new(1, -124, 0, 24),
			UDim2.new(0, 112, 0, 39), 15, COLOR_MUTED)

		if unlocked then
			local teleportButton = makeButton(row, "Teleport",
				UDim2.new(0.5, -16, 0, 28), UDim2.new(0, 10, 0, 66), COLOR_BLUE)
			teleportButton.TextColor3 = COLOR_TEXT
			local teleportFloor = floorIndex
			teleportButton.MouseButton1Click:Connect(function()
				TowerAction:FireServer("Teleport", teleportFloor)
			end)

			if floor.UpgradeCost then
				local upgradeButton = makeButton(row,
					"Capacity +" .. Config.Tower.CapacityUpgradeAmount
						.. " - " .. floor.UpgradeCost .. " goop",
					UDim2.new(0.5, -16, 0, 28), UDim2.new(0.5, 6, 0, 66), COLOR_GREEN)
				local upgradeFloor = floorIndex
				upgradeButton.MouseButton1Click:Connect(function()
					TowerAction:FireServer("UpgradeCapacity", upgradeFloor)
				end)
			else
				local maxButton = makeButton(row, "Max Capacity",
					UDim2.new(0.5, -16, 0, 28), UDim2.new(0.5, 6, 0, 66), COLOR_GREY)
				maxButton.Active = false
				maxButton.AutoButtonColor = false
			end
		else
			local unlockText = "Unlock"
			if floor.UnlockCost then
				unlockText = "Unlock - " .. floor.UnlockCost .. " goop"
			end
			local unlockButton = makeButton(row, unlockText,
				UDim2.new(1, -20, 0, 28), UDim2.new(0, 10, 0, 66), COLOR_GOLD)
			local unlockFloor = floorIndex
			unlockButton.MouseButton1Click:Connect(function()
				-- Always send the request; the server explains if an earlier
				-- floor must be unlocked first or if goop is insufficient.
				TowerAction:FireServer("Unlock", unlockFloor)
			end)
		end
	end
end

buildTowerRows(nil)
refreshGoopLabels()

TowerUpdate.OnClientEvent:Connect(function(state)
	buildTowerRows(state)
	refreshGoopLabels()
end)


----------------------------------------------------------------------
-- Synthesis GUI (central buy / sell / synthesize building)
----------------------------------------------------------------------

local synthesisPanel = makePanel(0.58, 0.86, Vector2.new(350, 460), Vector2.new(600, 680))

makeLabel(synthesisPanel, "Slime Synthesis", UDim2.new(1, -190, 0, 44),
	UDim2.new(0, 16, 0, 8), 30, COLOR_PURPLE)
synthesisGoopLabel = makeLabel(synthesisPanel, "Goop: 0", UDim2.new(0, 126, 0, 36),
	UDim2.new(1, -182, 0, 12), 20, COLOR_GOLD, Enum.TextXAlignment.Right)
local synthesisClose = makeButton(synthesisPanel, "X", UDim2.new(0, 40, 0, 40),
	UDim2.new(1, -52, 0, 10), COLOR_RED)
synthesisClose.MouseButton1Click:Connect(function()
	synthesisPanel.Visible = false
end)

local synthesisInstruction = makeLabel(synthesisPanel,
	"Pick 2 carried slimes to combine",
	UDim2.new(1, -32, 0, 28), UDim2.new(0, 16, 0, 56), 18, COLOR_MUTED,
	Enum.TextXAlignment.Center)
synthesisInstruction.TextWrapped = true

local synthesisCarryScroll = makeScroll(synthesisPanel,
	UDim2.new(1, -32, 0, 176), UDim2.new(0, 16, 0, 90))

local synthesisPreview = makeLabel(synthesisPanel, "Select two slimes.",
	UDim2.new(1, -32, 0, 38), UDim2.new(0, 16, 0, 274), 18, COLOR_TEXT,
	Enum.TextXAlignment.Center)
synthesisPreview.TextWrapped = true

local synthesizeButton = makeButton(synthesisPanel, "Synthesize",
	UDim2.new(1, -32, 0, 46), UDim2.new(0, 16, 0, 318), COLOR_GREY)
synthesizeButton.Active = false
synthesizeButton.AutoButtonColor = false

local synthesisRecipeLines = {}
for _, recipe in ipairs(Config.Synthesis.Recipes) do
	local aType = Config.SlimeTypes[recipe.A]
	local bType = Config.SlimeTypes[recipe.B]
	local resultType = Config.SlimeTypes[recipe.Result]
	table.insert(synthesisRecipeLines,
		"• " .. aType.Name .. " + " .. bType.Name .. " = " .. resultType.Name
		.. " (Fee " .. recipe.Fee .. " goop)")
end
table.insert(synthesisRecipeLines,
	"• Same type + same type = " .. math.floor(Config.Synthesis.GoldenChance * 100)
	.. "% chance Golden Slime (Fee " .. Config.Synthesis.SameTypeFee
	.. " goop, charged per attempt)")

makeLabel(synthesisPanel, "Recipes", UDim2.new(1, -32, 0, 30),
	UDim2.new(0, 16, 0, 374), 20, COLOR_GOLD)
local synthesisRecipeScroll = makeScroll(synthesisPanel,
	UDim2.new(1, -32, 1, -416), UDim2.new(0, 16, 0, 406))
local synthesisRecipes = makeLabel(synthesisRecipeScroll,
	table.concat(synthesisRecipeLines, "\n"),
	UDim2.new(1, -10, 0, 150), UDim2.new(0, 0, 0, 0), 16, COLOR_MUTED)
synthesisRecipes.TextWrapped = true
synthesisRecipes.TextYAlignment = Enum.TextYAlignment.Top
synthesisRecipes.TextScaled = false
synthesisRecipes.TextSize = 15

local synthesisCarry = {}
local synthesisSelected = {}
local synthesisPending = false
local synthesisCarryButtons = {}

local function synthesisIsSelected(index)
	for _, selectedIndex in ipairs(synthesisSelected) do
		if selectedIndex == index then
			return true
		end
	end
	return false
end

local function refreshSynthesisPreview()
	if #synthesisSelected < 2 then
		if #synthesisCarry == 0 then
			synthesisPreview.Text = "Your vacuum is empty. Catch slimes first!"
		elseif #synthesisSelected == 1 then
			synthesisPreview.Text = "Select one more slime."
		else
			synthesisPreview.Text = "Select two slimes."
		end
		synthesizeButton.Active = false
		synthesizeButton.AutoButtonColor = false
		synthesizeButton.BackgroundColor3 = COLOR_GREY
		return
	end

	local typeA = synthesisCarry[synthesisSelected[1]]
	local typeB = synthesisCarry[synthesisSelected[2]]
	if typeA == typeB then
		synthesisPreview.Text = "Same type: "
			.. math.floor(Config.Synthesis.GoldenChance * 100)
			.. "% chance Golden Slime - Fee " .. Config.Synthesis.SameTypeFee
			.. " goop (charged per attempt)"
	else
		local recipe = Config.FindRecipe(typeA, typeB)
		if recipe then
			local resultType = Config.SlimeTypes[recipe.Result]
			synthesisPreview.Text = "Result: " .. resultType.Name
				.. " - Fee " .. recipe.Fee .. " goop"
		else
			synthesisPreview.Text = "No recipe for this pair"
		end
	end

	synthesizeButton.Active = not synthesisPending
	synthesizeButton.AutoButtonColor = not synthesisPending
	if synthesisPending then
		synthesizeButton.BackgroundColor3 = COLOR_GREY
	else
		synthesizeButton.BackgroundColor3 = COLOR_PURPLE
	end
end

local function refreshSynthesisSelection()
	for index, button in pairs(synthesisCarryButtons) do
		if synthesisIsSelected(index) then
			button.BackgroundColor3 = COLOR_GOLD
			button.TextColor3 = COLOR_DARK_TEXT
		else
			local slimeType = Config.SlimeTypes[synthesisCarry[index]]
			if slimeType then
				button.BackgroundColor3 = slimeType.Color
			else
				button.BackgroundColor3 = COLOR_PANEL_LIGHT
			end
			button.TextColor3 = COLOR_DARK_TEXT
		end
	end
	refreshSynthesisPreview()
end

local function rebuildSynthesisCarry()
	for _, child in ipairs(synthesisCarryScroll:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("Frame") then
			child:Destroy()
		end
	end
	synthesisCarryButtons = {}

	if #synthesisCarry == 0 then
		local empty = makeFrame(synthesisCarryScroll, UDim2.new(1, -10, 0, 52),
			UDim2.new(0, 0, 0, 0), COLOR_PANEL_LIGHT, 0.1)
		makeLabel(empty, "No carried slimes", UDim2.new(1, -24, 1, 0),
			UDim2.new(0, 12, 0, 0), 18, COLOR_MUTED, Enum.TextXAlignment.Center)
	else
		for index, typeId in ipairs(synthesisCarry) do
			local slimeType = Config.SlimeTypes[typeId]
			local displayName = tostring(typeId)
			local buttonColor = COLOR_PANEL_LIGHT
			if slimeType then
				displayName = slimeType.Name .. " (" .. slimeType.Element .. ")"
				buttonColor = slimeType.Color
			end
			local button = makeButton(synthesisCarryScroll,
				"       " .. index .. ". " .. displayName,
				UDim2.new(1, -10, 0, 44), UDim2.new(0, 0, 0, 0), buttonColor)
			button.LayoutOrder = index
			button.TextXAlignment = Enum.TextXAlignment.Left
			local swatch = Instance.new("Frame")
			swatch.Size = UDim2.new(0, 28, 0, 28)
			swatch.Position = UDim2.new(0, 8, 0, 8)
			swatch.BackgroundColor3 = buttonColor
			swatch.BorderSizePixel = 0
			swatch.Active = false
			swatch.Parent = button
			addCorner(swatch, 8)
			local swatchStroke = Instance.new("UIStroke")
			swatchStroke.Color = COLOR_DARK_TEXT
			swatchStroke.Thickness = 2
			swatchStroke.Parent = swatch
			synthesisCarryButtons[index] = button
			local carryIndex = index
			button.MouseButton1Click:Connect(function()
				if synthesisPending then
					return
				end
				local existingPosition = nil
				for position, selectedIndex in ipairs(synthesisSelected) do
					if selectedIndex == carryIndex then
						existingPosition = position
						break
					end
				end
				if existingPosition then
					table.remove(synthesisSelected, existingPosition)
				else
					if #synthesisSelected >= 2 then
						table.remove(synthesisSelected, 1)
					end
					table.insert(synthesisSelected, carryIndex)
				end
				refreshSynthesisSelection()
			end)
		end
	end
	refreshSynthesisSelection()
end

synthesizeButton.MouseButton1Click:Connect(function()
	if synthesisPending or #synthesisSelected ~= 2 then
		return
	end
	synthesisPending = true
	refreshSynthesisPreview()
	SynthesisAction:FireServer("Synthesize", synthesisSelected[1], synthesisSelected[2])
end)

local function openSynthesisPanel()
	synthesisPanel.Visible = true
	refreshGoopLabels()
	SynthesisAction:FireServer("RequestState")
end

rebuildSynthesisCarry()
refreshGoopLabels()

----------------------------------------------------------------------
-- Help panel
----------------------------------------------------------------------

local helpPanel = makePanel(0.58, 0.84, Vector2.new(340, 420), Vector2.new(600, 640))

makeLabel(helpPanel, "How to Play", UDim2.new(1, -70, 0, 44), UDim2.new(0, 16, 0, 8), 30, COLOR_GOLD)
local helpClose = makeButton(helpPanel, "X", UDim2.new(0, 40, 0, 40), UDim2.new(1, -52, 0, 10), COLOR_RED)
helpClose.MouseButton1Click:Connect(function()
	helpPanel.Visible = false
end)

local biomeLines = {}
for _, biome in ipairs(Config.Biomes) do
	local slimeType = Config.SlimeTypes[biome.SlimeType]
	table.insert(biomeLines, "• " .. biome.Name .. " — " .. slimeType.Name
		.. " (" .. slimeType.Element .. ")")
end

local helpScroll = makeScroll(helpPanel, UDim2.new(1, -32, 1, -76), UDim2.new(0, 16, 0, 60))
local synthesisHelpLines = {}
for _, recipe in ipairs(Config.Synthesis.Recipes) do
	table.insert(synthesisHelpLines, "• " .. Config.SlimeTypes[recipe.A].Name
		.. " + " .. Config.SlimeTypes[recipe.B].Name .. " = "
		.. Config.SlimeTypes[recipe.Result].Name .. " (Fee " .. recipe.Fee .. " goop)")
end
table.insert(synthesisHelpLines, "• Same type + same type = "
	.. math.floor(Config.Synthesis.GoldenChance * 100)
	.. "% chance Golden Slime (Fee " .. Config.Synthesis.SameTypeFee
	.. " goop, charged per attempt)")

local helpText = makeLabel(helpScroll,
	"1. You start in the Slime Ranch Garden at the center of one big flat continent. "
	.. "The five biomes blend into each other with organic, unnatural borders, and each biome has "
	.. "one entrance from the garden. Follow the entrance path for the biome you want.\n\n"
	.. "2. Catch tiny jelly slimes with E. Your vacuum holds a limited number.\n\n"
	.. "3. Take slimes to your dungeon garden tower and deposit them with E at a floor gate.\n\n"
	.. "4. Floors 1-5 are freezone gardens: any slime can live there, starting at "
	.. Config.Tower.FloorCapacity .. " slimes per floor.\n\n"
	.. "5. Higher floors are biome-locked in this order: Forest, Swamp, Aqua, Desert, then Tundra. "
	.. "Only the matching slime can live on each biome floor, and matching slimes make "
	.. Config.Tower.BiomeGoopMultiplier .. "x goop there.\n\n"
	.. "6. Tower slimes drop goop orbs over time. Walk over orbs to collect goop, your currency.\n\n"
	.. "7. Open the Tower menu to unlock floors, upgrade floor capacity, and teleport between unlocked floors.\n\n"
	.. "8. The central building is for buying, selling, and synthesizing slimes. "
	.. "Sell carried slimes, buy new slimes for your tower, upgrade your vacuum, or combine two carried slimes. "
	.. "Magma, Crystal, and Toxic slimes are synthesis-only.\n\n"
	.. "Synthesis recipes:\n" .. table.concat(synthesisHelpLines, "\n") .. "\n\n"
	.. "9. For PvP, stand on a battle pad at the arena with another player on the other pad. "
	.. "Final Fantasy style: take turns choosing Attack, Skill, Heal, or Flee. Element matchups matter — "
	.. "Fire beats Nature and Frost; Water beats Fire; Nature beats Earth; Poison beats Nature; "
	.. "Earth beats Fire and Poison; Frost beats Nature, Earth, and Water; Crystal beats almost everything!\n\n"
	.. "10. Rare Golden Slimes sometimes appear in any biome. They are worth a fortune!\n\n"
	.. "Biomes:\n" .. table.concat(biomeLines, "\n"),
	UDim2.new(1, -10, 0, 980), UDim2.new(0, 0, 0, 0), 17)
helpText.TextYAlignment = Enum.TextYAlignment.Top
helpText.TextWrapped = true
helpText.TextScaled = false
helpText.TextSize = 16

local function closePanels(exceptPanel)
	if shopPanel ~= exceptPanel then
		shopPanel.Visible = false
	end
	if towerPanel ~= exceptPanel then
		towerPanel.Visible = false
	end
	if synthesisPanel ~= exceptPanel then
		synthesisPanel.Visible = false
	end
	if helpPanel ~= exceptPanel then
		helpPanel.Visible = false
	end
end

OpenShop.OnClientEvent:Connect(function()
	closePanels(shopPanel)
	shopPanel.Visible = true
end)

SynthesisUpdate.OnClientEvent:Connect(function(state)
	if type(state) ~= "table" then
		return
	end
	synthesisCarry = state.Carry or {}
	synthesisSelected = {}
	synthesisPending = false
	rebuildSynthesisCarry()
	refreshGoopLabels()
	if state.Open then
		closePanels(synthesisPanel)
		synthesisPanel.Visible = true
	end
end)

----------------------------------------------------------------------
-- Music player (random playlist)
----------------------------------------------------------------------

local music = Instance.new("Sound")
music.Name = "BackgroundMusic"
music.Volume = Config.Audio.MusicVolume
music.Looped = false
music.Parent = SoundService

local musicOn = true
local currentTrackIndex = nil
local trackToken = 0

local function playRandomTrack()
	local playlist = Config.Audio.MusicPlaylist
	if #playlist == 0 then
		return
	end
	local index = math.random(1, #playlist)
	if #playlist > 1 then
		while index == currentTrackIndex do
			index = math.random(1, #playlist)
		end
	end
	currentTrackIndex = index
	trackToken = trackToken + 1
	local token = trackToken
	music.SoundId = "rbxassetid://" .. playlist[index]
	music.TimePosition = 0
	if musicOn then
		music:Play()
	end
	-- Skip tracks that fail to load.
	task.spawn(function()
		task.wait(4)
		if token == trackToken and music.TimeLength == 0 then
			playRandomTrack()
		end
	end)
end

music.Ended:Connect(function()
	if musicOn then
		playRandomTrack()
	end
end)

playRandomTrack()

----------------------------------------------------------------------
-- Bottom-right buttons: Shop / Tower / Synthesize / Music / Help
----------------------------------------------------------------------

local shopButton = makeButton(gui, "Shop", UDim2.new(0, 118, 0, 42),
	UDim2.new(1, -130, 1, -246), COLOR_GOLD)
shopButton.MouseButton1Click:Connect(function()
	local opening = not shopPanel.Visible
	closePanels(shopPanel)
	shopPanel.Visible = opening
end)

local towerButton = makeButton(gui, "Tower", UDim2.new(0, 118, 0, 42),
	UDim2.new(1, -130, 1, -198), COLOR_PURPLE)
towerButton.TextColor3 = COLOR_TEXT
towerButton.MouseButton1Click:Connect(function()
	local opening = not towerPanel.Visible
	closePanels(towerPanel)
	towerPanel.Visible = opening
	if opening then
		refreshGoopLabels()
		TowerAction:FireServer("RequestState")
	end
end)

local synthesizeButton = makeButton(gui, "Synthesize", UDim2.new(0, 118, 0, 42),
	UDim2.new(1, -130, 1, -150), COLOR_PURPLE)
synthesizeButton.TextColor3 = COLOR_TEXT
synthesizeButton.MouseButton1Click:Connect(function()
	local opening = not synthesisPanel.Visible
	closePanels(synthesisPanel)
	if opening then
		openSynthesisPanel()
	else
		synthesisPanel.Visible = false
	end
end)

local musicButton = makeButton(gui, "Music: On", UDim2.new(0, 118, 0, 42),
	UDim2.new(1, -130, 1, -102), COLOR_BLUE)
musicButton.TextColor3 = COLOR_TEXT
musicButton.MouseButton1Click:Connect(function()
	musicOn = not musicOn
	if musicOn then
		musicButton.Text = "Music: On"
		if music.TimeLength > 0 and music.TimePosition > 0 then
			music:Resume()
		else
			playRandomTrack()
		end
	else
		musicButton.Text = "Music: Off"
		music:Pause()
	end
end)

local helpButton = makeButton(gui, "Help", UDim2.new(0, 118, 0, 42),
	UDim2.new(1, -130, 1, -54), COLOR_GREEN)
helpButton.MouseButton1Click:Connect(function()
	local opening = not helpPanel.Visible
	closePanels(helpPanel)
	helpPanel.Visible = opening
end)

----------------------------------------------------------------------
-- Battle GUI (FF style, bottom panel)
----------------------------------------------------------------------

local battlePanel = makeFrame(gui, UDim2.new(0.92, 0, 0, 196), UDim2.new(0.5, 0, 1, -12), COLOR_PANEL, 0.05)
battlePanel.AnchorPoint = Vector2.new(0.5, 1)
battlePanel.Visible = false
local battleSizeConstraint = Instance.new("UISizeConstraint")
battleSizeConstraint.MaxSize = Vector2.new(780, 196)
battleSizeConstraint.Parent = battlePanel

-- Enemy block (top-right)
local enemyNameLabel = makeLabel(battlePanel, "Enemy", UDim2.new(0.46, 0, 0, 28),
	UDim2.new(0.52, 0, 0, 8), 20, COLOR_RED, Enum.TextXAlignment.Right)
local enemyHpBg = makeFrame(battlePanel, UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.52, 0, 0, 38), Color3.fromRGB(45, 30, 32), 0)
enemyHpBg.ClipsDescendants = true
local enemyHpFill = Instance.new("Frame")
enemyHpFill.Size = UDim2.new(1, 0, 1, 0)
enemyHpFill.BackgroundColor3 = COLOR_RED
enemyHpFill.BorderSizePixel = 0
enemyHpFill.Parent = enemyHpBg
local enemyHpLabel = makeLabel(battlePanel, "", UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.52, 0, 0, 38), 15, COLOR_TEXT, Enum.TextXAlignment.Center)

-- Player block (top-left)
local selfNameLabel = makeLabel(battlePanel, "You", UDim2.new(0.46, 0, 0, 28),
	UDim2.new(0.02, 0, 0, 8), 20, COLOR_GREEN)
local selfHpBg = makeFrame(battlePanel, UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.02, 0, 0, 38), Color3.fromRGB(28, 42, 30), 0)
selfHpBg.ClipsDescendants = true
local selfHpFill = Instance.new("Frame")
selfHpFill.Size = UDim2.new(1, 0, 1, 0)
selfHpFill.BackgroundColor3 = COLOR_GREEN
selfHpFill.BorderSizePixel = 0
selfHpFill.Parent = selfHpBg
local selfHpLabel = makeLabel(battlePanel, "", UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.02, 0, 0, 38), 15, COLOR_TEXT, Enum.TextXAlignment.Center)

local selfMpBg = makeFrame(battlePanel, UDim2.new(0.46, 0, 0, 14),
	UDim2.new(0.02, 0, 0, 62), Color3.fromRGB(26, 34, 52), 0)
selfMpBg.ClipsDescendants = true
local selfMpFill = Instance.new("Frame")
selfMpFill.Size = UDim2.new(1, 0, 1, 0)
selfMpFill.BackgroundColor3 = COLOR_BLUE
selfMpFill.BorderSizePixel = 0
selfMpFill.Parent = selfMpBg
local selfMpLabel = makeLabel(battlePanel, "", UDim2.new(0.46, 0, 0, 14),
	UDim2.new(0.02, 0, 0, 62), 12, COLOR_TEXT, Enum.TextXAlignment.Center)

-- Battle log (center)
local battleLogLabel = makeLabel(battlePanel, "", UDim2.new(0.96, 0, 0, 52),
	UDim2.new(0.02, 0, 0, 82), 18, COLOR_TEXT, Enum.TextXAlignment.Center)
battleLogLabel.TextWrapped = true
battleLogLabel.TextYAlignment = Enum.TextYAlignment.Top

-- Action buttons
local lastBattleState = nil
local actionButtons = {}

local function makeActionButton(action, text, xScale, color)
	local button = makeButton(battlePanel, text, UDim2.new(0.235, 0, 0, 46),
		UDim2.new(xScale, 0, 1, -56), color)
	button.MouseButton1Click:Connect(function()
		if lastBattleState and lastBattleState.Phase == "choose"
			and lastBattleState.Turn == player.UserId then
			BattleAction:FireServer(action)
		end
	end)
	actionButtons[action] = button
	return button
end

local attackButton = makeActionButton("Attack", "Attack", 0.02, COLOR_RED)
attackButton.TextColor3 = COLOR_TEXT
local skillButton = makeActionButton("Skill", "Skill", 0.265, COLOR_BLUE)
skillButton.TextColor3 = COLOR_TEXT
local healButton = makeActionButton("Heal", "Heal", 0.51, COLOR_GREEN)
local fleeButton = makeActionButton("Flee", "Flee", 0.755, COLOR_GREY)
fleeButton.TextColor3 = COLOR_TEXT

local buttonBaseColors = {
	Attack = COLOR_RED,
	Skill = COLOR_BLUE,
	Heal = COLOR_GREEN,
	Flee = COLOR_GREY,
}

local function setBar(fill, value, maxValue)
	local fraction = 0
	if maxValue and maxValue > 0 then
		fraction = math.clamp(value / maxValue, 0, 1)
	end
	local tween = TweenService:Create(fill, TweenInfo.new(0.4, Enum.EasingStyle.Quad),
		{ Size = UDim2.new(fraction, 0, 1, 0) })
	tween:Play()
end

BattleUpdate.OnClientEvent:Connect(function(state)
	lastBattleState = state
	if not state then
		battlePanel.Visible = false
		return
	end
	battlePanel.Visible = true

	local selfInfo = state.Players[tostring(player.UserId)]
	local enemyInfo = nil
	for userId, info in pairs(state.Players) do
		if userId ~= tostring(player.UserId) then
			enemyInfo = info
		end
	end
	if not selfInfo or not enemyInfo then
		return
	end

	selfNameLabel.Text = selfInfo.Name .. "'s " .. selfInfo.SlimeName
		.. " (" .. selfInfo.Element .. ")"
	enemyNameLabel.Text = enemyInfo.Name .. "'s " .. enemyInfo.SlimeName
		.. " (" .. enemyInfo.Element .. ")"

	setBar(selfHpFill, selfInfo.HP, selfInfo.MaxHP)
	selfHpLabel.Text = "HP " .. selfInfo.HP .. " / " .. selfInfo.MaxHP
	setBar(selfMpFill, selfInfo.MP, selfInfo.MaxMP)
	selfMpLabel.Text = "MP " .. selfInfo.MP .. " / " .. selfInfo.MaxMP
	setBar(enemyHpFill, enemyInfo.HP, enemyInfo.MaxHP)
	enemyHpLabel.Text = "HP " .. enemyInfo.HP .. " / " .. enemyInfo.MaxHP

	battleLogLabel.Text = state.Log or ""

	local skillName = Config.Battle.Skills[selfInfo.Element] or "Skill"
	skillButton.Text = skillName .. " (" .. Config.Battle.SkillMPCost .. " MP)"
	healButton.Text = "Heal (x" .. selfInfo.Potions .. ")"

	local myTurn = state.Phase == "choose" and state.Turn == player.UserId
	for action, button in pairs(actionButtons) do
		button.Active = myTurn
		button.AutoButtonColor = myTurn
		if myTurn then
			button.BackgroundColor3 = buttonBaseColors[action]
		else
			button.BackgroundColor3 = Color3.fromRGB(70, 74, 84)
		end
	end
end)
