-- ClientMain.client.lua
-- All GUI built in code: HUD, biome pill, shop, synthesis, round Babel tower
-- control center (deposit/withdraw/teleport/unlock/upgrade), FF battle panel,
-- notify toasts, help panel, and the random music player.
-- Theme: cozy slime ranch — dark translucent green panels, cream text,
-- goop-green accent, biome color chips (see ui-designer skill).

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
-- Theme + style helpers
----------------------------------------------------------------------

local COLOR_PANEL = Color3.fromRGB(17, 31, 25)
local COLOR_PANEL_LIGHT = Color3.fromRGB(31, 51, 41)
local COLOR_PANEL_LOCKED = Color3.fromRGB(24, 35, 31)
local COLOR_STROKE = Color3.fromRGB(74, 116, 92)
local COLOR_ACCENT = Color3.fromRGB(110, 220, 105)
local COLOR_FREEZONE = Color3.fromRGB(105, 170, 105)
local COLOR_GOLD = Color3.fromRGB(255, 205, 60)
local COLOR_RED = Color3.fromRGB(235, 90, 85)
local COLOR_BLUE = Color3.fromRGB(90, 165, 245)
local COLOR_PURPLE = Color3.fromRGB(165, 115, 235)
local COLOR_GREY = Color3.fromRGB(105, 118, 110)
local COLOR_CREAM = Color3.fromRGB(252, 248, 237)
local COLOR_MUTED = Color3.fromRGB(185, 202, 188)
local COLOR_DARK_TEXT = Color3.fromRGB(18, 32, 24)

local ELEMENT_COLORS = {
	Nature = Color3.fromRGB(94, 204, 92),
	Poison = Color3.fromRGB(150, 220, 80),
	Water = Color3.fromRGB(80, 180, 245),
	Earth = Color3.fromRGB(232, 178, 105),
	Frost = Color3.fromRGB(170, 225, 248),
	Fire = Color3.fromRGB(245, 110, 60),
	Crystal = Color3.fromRGB(196, 140, 240),
}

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

local function addStroke(instance, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or COLOR_STROKE
	stroke.Thickness = thickness or 1.5
	stroke.Transparency = 0.35
	stroke.Parent = instance
	return stroke
end

local function makeFrame(parent, size, position, color, transparency, withStroke)
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.Position = position
	frame.BackgroundColor3 = color or COLOR_PANEL
	frame.BackgroundTransparency = transparency or 0.12
	frame.BorderSizePixel = 0
	frame.Parent = parent
	addCorner(frame, 12)
	if withStroke then
		addStroke(frame)
	end
	return frame
end

local function makeLabel(parent, text, size, position, maxTextSize, color, alignment, bold)
	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = bold == false and Enum.Font.Gotham or Enum.Font.GothamBold
	label.TextColor3 = color or COLOR_CREAM
	label.TextScaled = true
	label.TextXAlignment = alignment or Enum.TextXAlignment.Left
	label.Parent = parent
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 10
	constraint.MaxTextSize = maxTextSize or 20
	constraint.Parent = label
	return label
end

local function makeDot(parent, size, position, color)
	local dot = Instance.new("Frame")
	dot.Size = UDim2.new(0, size, 0, size)
	dot.Position = position
	dot.BackgroundColor3 = color
	dot.BorderSizePixel = 0
	dot.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
	return dot
end

local function makeButton(parent, text, size, position, color, textColor)
	local button = Instance.new("TextButton")
	button.Size = size
	button.Position = position
	button.BackgroundColor3 = color or COLOR_ACCENT
	button.BorderSizePixel = 0
	button.Text = text
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = textColor or COLOR_DARK_TEXT
	button.TextScaled = true
	button.AutoButtonColor = true
	button.Parent = parent
	addCorner(button, 10)
	addStroke(button, COLOR_DARK_TEXT, 1).Transparency = 0.75
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 10
	constraint.MaxTextSize = 19
	constraint.Parent = button
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.94 }):Play()
	end)
	button.MouseButton1Up:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	button.MouseButton1Click:Connect(playClick)
	return button
end

-- Grey a button out with the reason in its text (never silently dead).
local function disableButton(button, reasonText)
	button.Active = false
	button.AutoButtonColor = false
	button.BackgroundColor3 = COLOR_GREY
	button.TextColor3 = COLOR_CREAM
	if reasonText then
		button.Text = reasonText
	end
end

local function makeChip(parent, text, position, color)
	local chip = makeFrame(parent, UDim2.new(0, 96, 0, 28), position, color, 0)
	addCorner(chip, 14)
	makeLabel(chip, text, UDim2.new(1, -8, 1, 0), UDim2.new(0, 4, 0, 0), 13,
		COLOR_DARK_TEXT, Enum.TextXAlignment.Center)
	return chip
end

-- Bar with background, animated fill, and centered value label.
local function makeBar(parent, size, position, fillColor, bgColor)
	local bg = makeFrame(parent, size, position, bgColor or Color3.fromRGB(24, 40, 32), 0)
	addCorner(bg, 7)
	bg.ClipsDescendants = true
	local fill = Instance.new("Frame")
	fill.Size = UDim2.new(0, 0, 1, 0)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = bg
	addCorner(fill, 7)
	local label = makeLabel(parent, "", size, position, 14, COLOR_CREAM,
		Enum.TextXAlignment.Center)
	return bg, fill, label
end

local function setBar(fill, value, maxValue, color)
	local fraction = 0
	if maxValue and maxValue > 0 then
		fraction = math.clamp(value / maxValue, 0, 1)
	end
	local goals = { Size = UDim2.new(fraction, 0, 1, 0) }
	if color then
		goals.BackgroundColor3 = color
	end
	TweenService:Create(fill, TweenInfo.new(0.4, Enum.EasingStyle.Quad), goals):Play()
end

local function makePanel(widthScale, heightScale, minSize, maxSize)
	local panel = makeFrame(gui, UDim2.new(widthScale, 0, heightScale, 0),
		UDim2.new(0.5, 0, 0.5, 0), COLOR_PANEL, 0.06, true)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Visible = false
	local constraint = Instance.new("UISizeConstraint")
	constraint.MinSize = minSize
	constraint.MaxSize = maxSize
	constraint.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	panel:SetAttribute("PanelScaleReady", true)
	return panel, scale
end

local panelScales = {}
local function registerPanel(panel, scale)
	panelScales[panel] = scale
end

local function openPanel(panel)
	panel.Visible = true
	local scale = panelScales[panel]
	if scale then
		scale.Scale = 0.92
		TweenService:Create(scale,
			TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }):Play()
	end
end

local function closePanel(panel)
	local scale = panelScales[panel]
	if scale and panel.Visible then
		TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad),
			{ Scale = 0.95 }):Play()
		task.delay(0.12, function()
			panel.Visible = false
			scale.Scale = 1
		end)
	else
		panel.Visible = false
	end
end

local function makeScroll(parent, size, position)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Size = size
	scroll.Position = position
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = COLOR_ACCENT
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

-- Title bar: icon dot + title + optional right label + close button.
local function makeTitleBar(panel, title, titleColor, dotColor, onClose)
	makeDot(panel, 18, UDim2.new(0, 16, 0, 20), dotColor or COLOR_ACCENT)
	makeLabel(panel, title, UDim2.new(1, -220, 0, 44), UDim2.new(0, 44, 0, 8), 29,
		titleColor or COLOR_CREAM)
	local closeButton = makeButton(panel, "X", UDim2.new(0, 40, 0, 40),
		UDim2.new(1, -52, 0, 10), COLOR_RED, COLOR_CREAM)
	closeButton.MouseButton1Click:Connect(onClose)
end

----------------------------------------------------------------------
-- HUD (top-left): goop, vacuum carry bar, tower bar
----------------------------------------------------------------------

local hud = makeFrame(gui, UDim2.new(0, 252, 0, 122), UDim2.new(0, 12, 0, 12),
	COLOR_PANEL, 0.18, true)

-- Goop droplet dot (circle + tip)
makeDot(hud, 26, UDim2.new(0, 12, 0, 14), COLOR_ACCENT)
local dropletTip = Instance.new("Frame")
dropletTip.Size = UDim2.new(0, 12, 0, 12)
dropletTip.Position = UDim2.new(0, 19, 0, 4)
dropletTip.Rotation = 45
dropletTip.BackgroundColor3 = COLOR_ACCENT
dropletTip.BorderSizePixel = 0
dropletTip.Parent = hud
addCorner(dropletTip, 3)

local goopLabel = makeLabel(hud, "Goop: 0", UDim2.new(1, -56, 0, 34),
	UDim2.new(0, 48, 0, 8), 24, COLOR_GOLD)
local carryLabel = makeLabel(hud, "Vacuum 0/5", UDim2.new(1, -24, 0, 22),
	UDim2.new(0, 12, 0, 48), 16, COLOR_CREAM)
local _, carryFill = makeBar(hud, UDim2.new(1, -24, 0, 10), UDim2.new(0, 12, 0, 71),
	COLOR_BLUE)
local towerLabel = makeLabel(hud, "Tower 0/10", UDim2.new(1, -24, 0, 22),
	UDim2.new(0, 12, 0, 86), 16, COLOR_CREAM)
local _, towerFill = makeBar(hud, UDim2.new(1, -24, 0, 10), UDim2.new(0, 12, 0, 109),
	COLOR_ACCENT)

local currentGoop = 0
local towerGoopLabel = nil
local synthesisGoopLabel = nil
local shopGoopLabel = nil

local function refreshGoopLabels()
	goopLabel.Text = "Goop: " .. currentGoop
	if towerGoopLabel then
		towerGoopLabel.Text = "Goop: " .. currentGoop
	end
	if synthesisGoopLabel then
		synthesisGoopLabel.Text = "Goop: " .. currentGoop
	end
	if shopGoopLabel then
		shopGoopLabel.Text = "Goop: " .. currentGoop
	end
end

local function refreshCarry()
	local count = player:GetAttribute("CarryCount") or 0
	local capacity = player:GetAttribute("CarryCapacity") or Config.StartCarryCapacity
	carryLabel.Text = "Vacuum " .. count .. "/" .. capacity
	setBar(carryFill, count, capacity)
end

local function refreshTowerCount()
	local count = player:GetAttribute("TowerSlimeCount") or 0
	local capacity = player:GetAttribute("TowerCapacity") or Config.Tower.FloorCapacity
	towerLabel.Text = "Tower " .. count .. "/" .. capacity
	setBar(towerFill, count, capacity)
end

player:GetAttributeChangedSignal("CarryCount"):Connect(refreshCarry)
player:GetAttributeChangedSignal("CarryCapacity"):Connect(refreshCarry)
player:GetAttributeChangedSignal("TowerSlimeCount"):Connect(refreshTowerCount)
player:GetAttributeChangedSignal("TowerCapacity"):Connect(refreshTowerCount)
refreshCarry()
refreshTowerCount()
refreshGoopLabels()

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
-- Biome indicator pill (top-center) + notify toasts below it
----------------------------------------------------------------------

local biomePill = makeFrame(gui, UDim2.new(0, 340, 0, 42), UDim2.new(0.5, -170, 0, 10),
	COLOR_PANEL, 0.18, true)
addCorner(biomePill, 21)
local biomeDot = makeDot(biomePill, 16, UDim2.new(0, 14, 0, 13), COLOR_ACCENT)
local biomeLabel = makeLabel(biomePill, "Slime Ranch Garden",
	UDim2.new(1, -52, 1, 0), UDim2.new(0, 40, 0, 0), 22, COLOR_CREAM,
	Enum.TextXAlignment.Center)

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
			local areaName, dotColor
			local hubDistance = flatDistance(position, Vector3.zero)
			if math.abs(hubDistance - Config.Tower.RingRadius) <= Config.Tower.Footprint
				and position.Y > 8 then
				areaName = "Babel Garden Tower"
				dotColor = COLOR_PURPLE
			elseif flatDistance(position, Config.ArenaCenter) < 36 then
				areaName = "PvP Arena"
				dotColor = COLOR_RED
			else
				local biomeId = Config.BiomeAt(position.X, position.Z)
				if biomeId == "Hub" then
					areaName = "Slime Ranch Garden"
					dotColor = COLOR_ACCENT
				elseif biomeId == nil then
					areaName = "Open Ocean"
					dotColor = COLOR_BLUE
				elseif Config.BiomeById[biomeId] then
					areaName = Config.BiomeById[biomeId].Name
					local slimeType = Config.SlimeTypes[biomeId]
					dotColor = slimeType and slimeType.Color or COLOR_ACCENT
				else
					areaName = tostring(biomeId)
					dotColor = COLOR_ACCENT
				end
			end
			biomeLabel.Text = areaName
			biomeDot.BackgroundColor3 = dotColor
		end
		task.wait(0.5)
	end
end)

local toastContainer = Instance.new("Frame")
toastContainer.Size = UDim2.new(0, 480, 0, 240)
toastContainer.Position = UDim2.new(0.5, -240, 0, 62)
toastContainer.BackgroundTransparency = 1
toastContainer.BorderSizePixel = 0
toastContainer.Parent = gui
local toastLayout = Instance.new("UIListLayout")
toastLayout.FillDirection = Enum.FillDirection.Vertical
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
toastLayout.Padding = UDim.new(0, 6)
toastLayout.Parent = toastContainer

NotifyRemote.OnClientEvent:Connect(function(message, kind)
	local kindColor = COLOR_CREAM
	if kind == "good" then
		kindColor = COLOR_ACCENT
	elseif kind == "bad" then
		kindColor = COLOR_RED
	end
	local toast = makeFrame(toastContainer, UDim2.new(0, 460, 0, 38),
		UDim2.new(0, 0, 0, 0), COLOR_PANEL, 0.08, true)
	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 6, 1, -12)
	stripe.Position = UDim2.new(0, 6, 0, 6)
	stripe.BackgroundColor3 = kindColor
	stripe.BorderSizePixel = 0
	stripe.Parent = toast
	addCorner(stripe, 3)
	makeLabel(toast, tostring(message), UDim2.new(1, -28, 1, 0),
		UDim2.new(0, 20, 0, 0), 17, kindColor, Enum.TextXAlignment.Center)
	-- Slide/pop in.
	local scale = Instance.new("UIScale")
	scale.Scale = 0.85
	scale.Parent = toast
	TweenService:Create(scale,
		TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }):Play()

	local toasts = {}
	for _, child in ipairs(toastContainer:GetChildren()) do
		if child:IsA("Frame") then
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
				{ BackgroundTransparency = 1 })
			fade:Play()
			for _, child in ipairs(toast:GetDescendants()) do
				if child:IsA("TextLabel") then
					TweenService:Create(child, TweenInfo.new(0.5),
						{ TextTransparency = 1 }):Play()
				elseif child:IsA("Frame") then
					TweenService:Create(child, TweenInfo.new(0.5),
						{ BackgroundTransparency = 1 }):Play()
				end
			end
			fade.Completed:Wait()
			toast:Destroy()
		end
	end)
end)

----------------------------------------------------------------------
-- Shop GUI (slime cards grid)
----------------------------------------------------------------------

local shopPanel, shopScale = makePanel(0.62, 0.84, Vector2.new(340, 420), Vector2.new(640, 640))
registerPanel(shopPanel, shopScale)
makeTitleBar(shopPanel, "Slime Seller", COLOR_GOLD, COLOR_GOLD, function()
	closePanel(shopPanel)
end)
shopGoopLabel = makeLabel(shopPanel, "Goop: 0", UDim2.new(0, 126, 0, 36),
	UDim2.new(1, -182, 0, 12), 20, COLOR_GOLD, Enum.TextXAlignment.Right)

local sellAllButton = makeButton(shopPanel, "Sell Carried Slimes",
	UDim2.new(0.5, -22, 0, 46), UDim2.new(0, 16, 0, 60), COLOR_GOLD)
sellAllButton.MouseButton1Click:Connect(function()
	ShopAction:FireServer("SellAll")
end)
local carryUpgradeButton = makeButton(shopPanel, "Vacuum Tank +2",
	UDim2.new(0.5, -22, 0, 46), UDim2.new(0.5, 6, 0, 60), COLOR_BLUE, COLOR_CREAM)
carryUpgradeButton.MouseButton1Click:Connect(function()
	ShopAction:FireServer("BuyUpgrade", "Carry")
end)

local shopNote = makeLabel(shopPanel,
	"Bought slimes go to your tower (matching biome floor first). "
		.. "Magma, Crystal and Toxic are synthesis-only.",
	UDim2.new(1, -32, 0, 30), UDim2.new(0, 16, 0, 112), 15, COLOR_MUTED,
	Enum.TextXAlignment.Center, false)
shopNote.TextWrapped = true

local shopScroll = makeScroll(shopPanel, UDim2.new(1, -32, 1, -158), UDim2.new(0, 16, 0, 146))
-- Turn the list into a 2-column card grid.
local shopLayout = shopScroll:FindFirstChildOfClass("UIListLayout")
if shopLayout then
	shopLayout:Destroy()
end
local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.new(0.5, -6, 0, 132)
grid.CellPadding = UDim2.new(0, 10, 0, 10)
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = shopScroll

for order, typeId in ipairs(Config.ShopOrder) do
	local slimeType = Config.SlimeTypes[typeId]
	local card = makeFrame(shopScroll, UDim2.new(0, 100, 0, 132), UDim2.new(0, 0, 0, 0),
		COLOR_PANEL_LIGHT, 0.08, true)
	card.LayoutOrder = order

	-- Dome swatch with accent skirt line, like the slime model.
	local dome = Instance.new("Frame")
	dome.Size = UDim2.new(0, 52, 0, 40)
	dome.Position = UDim2.new(0, 10, 0, 12)
	dome.BackgroundColor3 = slimeType.Color
	dome.BorderSizePixel = 0
	dome.Parent = card
	local domeCorner = Instance.new("UICorner")
	domeCorner.CornerRadius = UDim.new(0.5, 0)
	domeCorner.Parent = dome
	addStroke(dome, slimeType.AccentColor, 2.5).Transparency = 0.15
	makeDot(dome, 9, UDim2.new(0, 12, 0, 18), Color3.fromRGB(255, 255, 255))
	makeDot(dome, 9, UDim2.new(0, 30, 0, 18), Color3.fromRGB(255, 255, 255))

	makeLabel(card, slimeType.Name, UDim2.new(1, -76, 0, 26),
		UDim2.new(0, 70, 0, 8), 18, COLOR_CREAM)
	local elementChip = makeChip(card, string.upper(slimeType.Element),
		UDim2.new(0, 70, 0, 36), ELEMENT_COLORS[slimeType.Element] or COLOR_GREY)
	elementChip.Size = UDim2.new(0, 82, 0, 24)
	makeLabel(card,
		"HP " .. slimeType.HP .. "  ATK " .. slimeType.Attack
			.. "  DEF " .. slimeType.Defense .. "  SPD " .. slimeType.Speed,
		UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 60), 14, COLOR_MUTED, nil, false)
	makeLabel(card,
		slimeType.GoopValue .. " goop/orb  •  Sell " .. slimeType.SellPrice .. " goop",
		UDim2.new(1, -20, 0, 20), UDim2.new(0, 10, 0, 80), 14, COLOR_GOLD, nil, false)

	if slimeType.BuyPrice then
		local buyButton = makeButton(card, "Buy - " .. slimeType.BuyPrice .. " goop",
			UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 1, -34), COLOR_ACCENT)
		local buyTypeId = typeId
		buyButton.MouseButton1Click:Connect(function()
			ShopAction:FireServer("Buy", buyTypeId)
		end)
	else
		local unavailableText = "Synthesis only"
		if typeId == "Golden" then
			unavailableText = "Rare - not for sale"
		end
		local notForSale = makeButton(card, unavailableText,
			UDim2.new(1, -20, 0, 26), UDim2.new(0, 10, 1, -34), COLOR_GREY, COLOR_CREAM)
		disableButton(notForSale, unavailableText)
	end
end

----------------------------------------------------------------------
-- Tower GUI (ranch control center: deposit / withdraw / teleport /
-- unlock / capacity upgrade). Round Babel tower, Floor 10 top -> 1.
----------------------------------------------------------------------

local towerPanel, towerScale = makePanel(0.66, 0.88, Vector2.new(370, 460), Vector2.new(660, 690))
registerPanel(towerPanel, towerScale)
makeTitleBar(towerPanel, "Babel Garden Tower", COLOR_CREAM, COLOR_PURPLE, function()
	closePanel(towerPanel)
end)
towerGoopLabel = makeLabel(towerPanel, "Goop: 0", UDim2.new(0, 126, 0, 36),
	UDim2.new(1, -182, 0, 12), 20, COLOR_GOLD, Enum.TextXAlignment.Right)

local towerHint = makeLabel(towerPanel,
	"Biome floors: matching slimes make " .. Config.Tower.BiomeGoopMultiplier
		.. "x goop! Deposit/withdraw here, or walk the spiral stairs outside your tower.",
	UDim2.new(1, -32, 0, 40), UDim2.new(0, 16, 0, 56), 16, COLOR_ACCENT,
	Enum.TextXAlignment.Center, false)
towerHint.TextWrapped = true

local towerScroll = makeScroll(towerPanel, UDim2.new(1, -32, 1, -112), UDim2.new(0, 16, 0, 100))

local lastTowerState = nil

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
	lastTowerState = state or lastTowerState
	local scrollPos = towerScroll.CanvasPosition
	for _, child in ipairs(towerScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if not lastTowerState or type(lastTowerState.Floors) ~= "table" then
		local empty = makeFrame(towerScroll, UDim2.new(1, -10, 0, 54),
			UDim2.new(0, 0, 0, 0), COLOR_PANEL_LIGHT, 0.1)
		makeLabel(empty, "Loading tower floors...", UDim2.new(1, -24, 1, 0),
			UDim2.new(0, 12, 0, 0), 18, COLOR_MUTED, Enum.TextXAlignment.Center)
		return
	end

	local carryCount = player:GetAttribute("CarryCount") or 0

	for floorIndex = Config.TotalFloors, 1, -1 do
		local floor = lastTowerState.Floors[floorIndex]
			or lastTowerState.Floors[tostring(floorIndex)] or {}
		local kind = floor.Kind or Config.FloorKind(floorIndex)
		local floorName = floor.Name or Config.FloorName(floorIndex)
		local unlocked = floor.Unlocked == true
		local count = floor.Count or 0
		local capacity = floor.Capacity or Config.Tower.FloorCapacity
		local badgeText, badgeColor = badgeInfo(kind)

		local row = makeFrame(towerScroll, UDim2.new(1, -10, 0, 124),
			UDim2.new(0, 0, 0, 0),
			unlocked and COLOR_PANEL_LIGHT or COLOR_PANEL_LOCKED, 0.08, true)
		row.LayoutOrder = Config.TotalFloors - floorIndex

		makeChip(row, badgeText, UDim2.new(0, 10, 0, 10), badgeColor)
		local detailText
		if kind == "Free" then
			detailText = "Any slime can live here"
		else
			local slimeType = Config.SlimeTypes[kind]
			local slimeName = slimeType and slimeType.Name or (kind .. " Slime")
			detailText = slimeName .. " only • " .. Config.Tower.BiomeGoopMultiplier .. "x goop"
		end
		makeLabel(row, floorName, UDim2.new(1, -124, 0, 28),
			UDim2.new(0, 114, 0, 8), 19, unlocked and COLOR_CREAM or COLOR_MUTED)
		makeLabel(row, detailText, UDim2.new(1, -124, 0, 22),
			UDim2.new(0, 114, 0, 36), 14, COLOR_MUTED, nil, false)

		-- Count / capacity bar
		local _, countFill, countLabel = makeBar(row, UDim2.new(1, -20, 0, 16),
			UDim2.new(0, 10, 0, 62), badgeColor)
		countLabel.Text = unlocked
			and ("Slimes " .. count .. "/" .. capacity)
			or ("Locked • Capacity " .. capacity)
		setBar(countFill, count, capacity)

		local thisFloor = floorIndex
		if unlocked then
			-- Four actions: Teleport / Deposit / Withdraw / Capacity
			local teleportButton = makeButton(row, "Teleport",
				UDim2.new(0.25, -14, 0, 36), UDim2.new(0, 10, 0, 84), COLOR_BLUE, COLOR_CREAM)
			teleportButton.MouseButton1Click:Connect(function()
				TowerAction:FireServer("Teleport", thisFloor)
			end)

			local depositButton = makeButton(row, "Deposit",
				UDim2.new(0.25, -14, 0, 36), UDim2.new(0.25, 4, 0, 84), COLOR_ACCENT)
			if carryCount <= 0 then
				disableButton(depositButton, "Vacuum empty")
			elseif count >= capacity then
				disableButton(depositButton, "Floor full")
			else
				depositButton.MouseButton1Click:Connect(function()
					TowerAction:FireServer("Deposit", thisFloor)
				end)
			end

			local withdrawButton = makeButton(row, "Withdraw",
				UDim2.new(0.25, -14, 0, 36), UDim2.new(0.5, 2, 0, 84), COLOR_GOLD)
			if count <= 0 then
				disableButton(withdrawButton, "No slimes")
			else
				withdrawButton.MouseButton1Click:Connect(function()
					TowerAction:FireServer("Withdraw", thisFloor)
				end)
			end

			if floor.UpgradeCost then
				local upgradeButton = makeButton(row,
					"Cap +" .. Config.Tower.CapacityUpgradeAmount .. " (" .. floor.UpgradeCost .. ")",
					UDim2.new(0.25, -14, 0, 36), UDim2.new(0.75, 0, 0, 84), COLOR_PURPLE, COLOR_CREAM)
				if currentGoop < floor.UpgradeCost then
					upgradeButton.BackgroundColor3 = COLOR_GREY
					upgradeButton.Text = "Need " .. floor.UpgradeCost .. " goop"
				end
				upgradeButton.MouseButton1Click:Connect(function()
					TowerAction:FireServer("UpgradeCapacity", thisFloor)
				end)
			else
				local maxButton = makeButton(row, "Max Capacity",
					UDim2.new(0.25, -14, 0, 36), UDim2.new(0.75, 0, 0, 84), COLOR_GREY, COLOR_CREAM)
				disableButton(maxButton, "Max Capacity")
			end
		else
			local unlockText = "Unlock Floor"
			if floor.UnlockCost then
				unlockText = "Unlock - " .. floor.UnlockCost .. " goop"
			end
			local unlockButton = makeButton(row, unlockText,
				UDim2.new(1, -20, 0, 36), UDim2.new(0, 10, 0, 84), COLOR_GOLD)
			if floor.UnlockCost and currentGoop < floor.UnlockCost then
				unlockButton.BackgroundColor3 = COLOR_GREY
				unlockButton.TextColor3 = COLOR_CREAM
				unlockButton.Text = "Need " .. floor.UnlockCost .. " goop to unlock"
			end
			unlockButton.MouseButton1Click:Connect(function()
				-- Always send; server explains ordering / insufficient goop.
				TowerAction:FireServer("Unlock", thisFloor)
			end)
		end
	end
	towerScroll.CanvasPosition = scrollPos
end

buildTowerRows(nil)
refreshGoopLabels()

TowerUpdate.OnClientEvent:Connect(function(state)
	buildTowerRows(state)
	refreshGoopLabels()
end)

-- Keep Deposit button states fresh as the vacuum changes.
player:GetAttributeChangedSignal("CarryCount"):Connect(function()
	if towerPanel.Visible and lastTowerState then
		buildTowerRows(nil)
	end
end)

----------------------------------------------------------------------
-- Synthesis GUI (central buy / sell / synthesize building)
----------------------------------------------------------------------

local synthesisPanel, synthesisScale = makePanel(0.58, 0.88, Vector2.new(350, 470), Vector2.new(600, 690))
registerPanel(synthesisPanel, synthesisScale)
makeTitleBar(synthesisPanel, "Slime Synthesis", COLOR_PURPLE, COLOR_PURPLE, function()
	closePanel(synthesisPanel)
end)
synthesisGoopLabel = makeLabel(synthesisPanel, "Goop: 0", UDim2.new(0, 126, 0, 36),
	UDim2.new(1, -182, 0, 12), 20, COLOR_GOLD, Enum.TextXAlignment.Right)

local synthesisInstruction = makeLabel(synthesisPanel,
	"Pick 2 carried slimes to combine",
	UDim2.new(1, -32, 0, 28), UDim2.new(0, 16, 0, 56), 18, COLOR_MUTED,
	Enum.TextXAlignment.Center, false)
synthesisInstruction.TextWrapped = true

local synthesisCarryScroll = makeScroll(synthesisPanel,
	UDim2.new(1, -32, 0, 168), UDim2.new(0, 16, 0, 90))

-- Preview card with result color chip
local previewCard = makeFrame(synthesisPanel, UDim2.new(1, -32, 0, 52),
	UDim2.new(0, 16, 0, 266), COLOR_PANEL_LIGHT, 0.08, true)
local previewChip = makeChip(previewCard, "RESULT", UDim2.new(0, 10, 0, 12), COLOR_GREY)
local synthesisPreview = makeLabel(previewCard, "Select two slimes.",
	UDim2.new(1, -130, 1, 0), UDim2.new(0, 116, 0, 0), 17, COLOR_CREAM,
	Enum.TextXAlignment.Left, false)
synthesisPreview.TextWrapped = true

local synthesizeButton = makeButton(synthesisPanel, "Synthesize",
	UDim2.new(1, -32, 0, 48), UDim2.new(0, 16, 0, 326), COLOR_GREY, COLOR_CREAM)
disableButton(synthesizeButton, "Pick 2 slimes first")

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
	UDim2.new(0, 16, 0, 382), 20, COLOR_GOLD)
local synthesisRecipeScroll = makeScroll(synthesisPanel,
	UDim2.new(1, -32, 1, -424), UDim2.new(0, 16, 0, 414))
local synthesisRecipes = makeLabel(synthesisRecipeScroll,
	table.concat(synthesisRecipeLines, "\n"),
	UDim2.new(1, -10, 0, 150), UDim2.new(0, 0, 0, 0), 16, COLOR_MUTED, nil, false)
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

local function setPreviewChip(text, color)
	previewChip.BackgroundColor3 = color
	local label = previewChip:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = text
	end
end

local function refreshSynthesisPreview()
	if #synthesisSelected < 2 then
		setPreviewChip("RESULT", COLOR_GREY)
		if #synthesisCarry == 0 then
			synthesisPreview.Text = "Your vacuum is empty. Catch slimes first!"
		elseif #synthesisSelected == 1 then
			synthesisPreview.Text = "Select one more slime."
		else
			synthesisPreview.Text = "Select two slimes."
		end
		disableButton(synthesizeButton, "Pick 2 slimes first")
		return
	end

	local typeA = synthesisCarry[synthesisSelected[1]]
	local typeB = synthesisCarry[synthesisSelected[2]]
	local valid = true
	if typeA == typeB then
		setPreviewChip("GOLDEN?", COLOR_GOLD)
		synthesisPreview.Text = "Same type: "
			.. math.floor(Config.Synthesis.GoldenChance * 100)
			.. "% chance Golden Slime - Fee " .. Config.Synthesis.SameTypeFee
			.. " goop (charged per attempt)"
	else
		local recipe = Config.FindRecipe(typeA, typeB)
		if recipe then
			local resultType = Config.SlimeTypes[recipe.Result]
			setPreviewChip(string.upper(recipe.Result), resultType.Color)
			synthesisPreview.Text = "Result: " .. resultType.Name
				.. " - Fee " .. recipe.Fee .. " goop"
		else
			valid = false
			setPreviewChip("NO RECIPE", COLOR_RED)
			synthesisPreview.Text = "No recipe for this pair. Pick different slimes."
		end
	end

	if synthesisPending then
		disableButton(synthesizeButton, "Synthesizing...")
	elseif not valid then
		disableButton(synthesizeButton, "No recipe for this pair")
	else
		synthesizeButton.Active = true
		synthesizeButton.AutoButtonColor = true
		synthesizeButton.BackgroundColor3 = COLOR_PURPLE
		synthesizeButton.TextColor3 = COLOR_CREAM
		synthesizeButton.Text = "Synthesize"
	end
end

local function refreshSynthesisSelection()
	for index, button in pairs(synthesisCarryButtons) do
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if synthesisIsSelected(index) then
			button.BackgroundColor3 = COLOR_GOLD
			button.TextColor3 = COLOR_DARK_TEXT
			if stroke then
				stroke.Color = COLOR_CREAM
				stroke.Thickness = 3
				stroke.Transparency = 0
			end
		else
			local slimeType = Config.SlimeTypes[synthesisCarry[index]]
			button.BackgroundColor3 = slimeType and slimeType.Color or COLOR_PANEL_LIGHT
			button.TextColor3 = COLOR_DARK_TEXT
			if stroke then
				stroke.Color = COLOR_DARK_TEXT
				stroke.Thickness = 1
				stroke.Transparency = 0.75
			end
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
				UDim2.new(1, -10, 0, 46), UDim2.new(0, 0, 0, 0), buttonColor)
			button.LayoutOrder = index
			button.TextXAlignment = Enum.TextXAlignment.Left
			-- Mini dome swatch with white eyes, like the model.
			local dome = Instance.new("Frame")
			dome.Size = UDim2.new(0, 34, 0, 26)
			dome.Position = UDim2.new(0, 8, 0, 10)
			dome.BackgroundColor3 = buttonColor
			dome.BorderSizePixel = 0
			dome.Active = false
			dome.Parent = button
			local domeCorner = Instance.new("UICorner")
			domeCorner.CornerRadius = UDim.new(0.5, 0)
			domeCorner.Parent = dome
			addStroke(dome, COLOR_DARK_TEXT, 2).Transparency = 0.4
			makeDot(dome, 7, UDim2.new(0, 8, 0, 11), Color3.fromRGB(255, 255, 255))
			makeDot(dome, 7, UDim2.new(0, 19, 0, 11), Color3.fromRGB(255, 255, 255))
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
	openPanel(synthesisPanel)
	refreshGoopLabels()
	SynthesisAction:FireServer("RequestState")
end

rebuildSynthesisCarry()
refreshGoopLabels()

----------------------------------------------------------------------
-- Help panel
----------------------------------------------------------------------

local helpPanel, helpScale = makePanel(0.58, 0.86, Vector2.new(340, 430), Vector2.new(600, 650))
registerPanel(helpPanel, helpScale)
makeTitleBar(helpPanel, "How to Play", COLOR_GOLD, COLOR_ACCENT, function()
	closePanel(helpPanel)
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
	.. "The five biomes blend into each other with organic borders, and each biome has "
	.. "one entrance gate from the garden. Follow the entrance path for the biome you want.\n\n"
	.. "2. Catch slimes with E. Your vacuum holds a limited number.\n\n"
	.. "3. Your home is a round Babel garden tower. Walk the spiral stairs outside it, "
	.. "or use the Tower menu to teleport, deposit carried slimes, and withdraw slimes "
	.. "back to your vacuum. You can also deposit with E at a floor gate.\n\n"
	.. "4. Floors 1-5 are freezone gardens: any slime can live there, starting at "
	.. Config.Tower.FloorCapacity .. " slimes per floor.\n\n"
	.. "5. Higher floors are biome-locked in this order: Forest, Swamp, Aqua, Desert, then Tundra. "
	.. "Only the matching slime can live on each biome floor, and matching slimes make "
	.. Config.Tower.BiomeGoopMultiplier .. "x goop there.\n\n"
	.. "6. Tower slimes drop goop orbs over time. Walk over orbs to collect goop, your currency.\n\n"
	.. "7. Open the Tower menu to unlock floors in order, upgrade floor capacity, "
	.. "deposit/withdraw slimes, and teleport between unlocked floors.\n\n"
	.. "8. The central Slime Exchange building is for buying, selling, and synthesizing slimes. "
	.. "Sell carried slimes, buy new slimes for your tower, upgrade your vacuum, or combine two carried slimes. "
	.. "Magma, Crystal, and Toxic slimes are synthesis-only.\n\n"
	.. "Synthesis recipes:\n" .. table.concat(synthesisHelpLines, "\n") .. "\n\n"
	.. "9. For PvP, stand on a battle pad at the arena with another player on the other pad. "
	.. "Final Fantasy style: take turns choosing Attack, Skill, Heal, or Flee. Element matchups matter — "
	.. "Fire beats Nature and Frost; Water beats Fire; Nature beats Earth; Poison beats Nature; "
	.. "Earth beats Fire, Poison, and Crystal; Frost beats Nature, Earth, and Water; "
	.. "Crystal beats almost everything!\n\n"
	.. "10. Rare Golden Slimes sometimes appear in any biome. They are worth a fortune!\n\n"
	.. "Biomes:\n" .. table.concat(biomeLines, "\n"),
	UDim2.new(1, -10, 0, 1020), UDim2.new(0, 0, 0, 0), 17, COLOR_CREAM, nil, false)
helpText.TextYAlignment = Enum.TextYAlignment.Top
helpText.TextWrapped = true
helpText.TextScaled = false
helpText.TextSize = 16

local allPanels = { shopPanel, towerPanel, synthesisPanel, helpPanel }
local function closePanels(exceptPanel)
	for _, panel in ipairs(allPanels) do
		if panel ~= exceptPanel and panel.Visible then
			closePanel(panel)
		end
	end
end

OpenShop.OnClientEvent:Connect(function()
	closePanels(shopPanel)
	openPanel(shopPanel)
	refreshGoopLabels()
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
		openPanel(synthesisPanel)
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

local function togglePanel(panel, onOpen)
	local opening = not panel.Visible
	closePanels(panel)
	if opening then
		openPanel(panel)
		if onOpen then
			onOpen()
		end
	else
		closePanel(panel)
	end
end

local shopButton = makeButton(gui, "● Shop", UDim2.new(0, 132, 0, 44),
	UDim2.new(1, -144, 1, -256), COLOR_GOLD)
shopButton.MouseButton1Click:Connect(function()
	togglePanel(shopPanel, refreshGoopLabels)
end)

local towerButton = makeButton(gui, "▲ Tower", UDim2.new(0, 132, 0, 44),
	UDim2.new(1, -144, 1, -206), COLOR_PURPLE, COLOR_CREAM)
towerButton.MouseButton1Click:Connect(function()
	togglePanel(towerPanel, function()
		refreshGoopLabels()
		TowerAction:FireServer("RequestState")
	end)
end)

local synthesizeNavButton = makeButton(gui, "◆ Synthesize", UDim2.new(0, 132, 0, 44),
	UDim2.new(1, -144, 1, -156), COLOR_PURPLE, COLOR_CREAM)
synthesizeNavButton.MouseButton1Click:Connect(function()
	local opening = not synthesisPanel.Visible
	closePanels(synthesisPanel)
	if opening then
		openSynthesisPanel()
	else
		closePanel(synthesisPanel)
	end
end)

local musicButton = makeButton(gui, "♪ Music: On", UDim2.new(0, 132, 0, 44),
	UDim2.new(1, -144, 1, -106), COLOR_BLUE, COLOR_CREAM)
musicButton.MouseButton1Click:Connect(function()
	musicOn = not musicOn
	if musicOn then
		musicButton.Text = "♪ Music: On"
		if music.TimeLength > 0 and music.TimePosition > 0 then
			music:Resume()
		else
			playRandomTrack()
		end
	else
		musicButton.Text = "♪ Music: Off"
		music:Pause()
	end
end)

local helpButton = makeButton(gui, "? Help", UDim2.new(0, 132, 0, 44),
	UDim2.new(1, -144, 1, -56), COLOR_ACCENT)
helpButton.MouseButton1Click:Connect(function()
	togglePanel(helpPanel)
end)

----------------------------------------------------------------------
-- Battle GUI (FF style, bottom panel)
----------------------------------------------------------------------

local battlePanel = makeFrame(gui, UDim2.new(0.94, 0, 0, 216), UDim2.new(0.5, 0, 1, -12),
	COLOR_PANEL, 0.05, true)
battlePanel.AnchorPoint = Vector2.new(0.5, 1)
battlePanel.Visible = false
local battleSizeConstraint = Instance.new("UISizeConstraint")
battleSizeConstraint.MaxSize = Vector2.new(800, 216)
battleSizeConstraint.Parent = battlePanel

-- Turn banner
local turnBanner = makeLabel(battlePanel, "", UDim2.new(0.5, 0, 0, 30),
	UDim2.new(0.25, 0, 0, 6), 22, COLOR_GOLD, Enum.TextXAlignment.Center)

-- Enemy block (right)
local enemyNameLabel = makeLabel(battlePanel, "Enemy", UDim2.new(0.34, 0, 0, 28),
	UDim2.new(0.52, 0, 0, 40), 19, COLOR_RED, Enum.TextXAlignment.Right)
local enemyChip = makeChip(battlePanel, "ELEMENT", UDim2.new(0.88, 0, 0, 40), COLOR_GREY)
enemyChip.Size = UDim2.new(0, 86, 0, 26)
local _, enemyHpFill, enemyHpLabel = makeBar(battlePanel, UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.52, 0, 0, 72), COLOR_RED, Color3.fromRGB(45, 30, 32))

-- Player block (left)
local selfNameLabel = makeLabel(battlePanel, "You", UDim2.new(0.34, 0, 0, 28),
	UDim2.new(0.02, 0, 0, 40), 19, COLOR_ACCENT)
local selfChip = makeChip(battlePanel, "ELEMENT", UDim2.new(0.36, 0, 0, 40), COLOR_GREY)
selfChip.Size = UDim2.new(0, 86, 0, 26)
local _, selfHpFill, selfHpLabel = makeBar(battlePanel, UDim2.new(0.46, 0, 0, 20),
	UDim2.new(0.02, 0, 0, 72), COLOR_ACCENT, Color3.fromRGB(26, 42, 30))
local _, selfMpFill, selfMpLabel = makeBar(battlePanel, UDim2.new(0.46, 0, 0, 15),
	UDim2.new(0.02, 0, 0, 96), COLOR_BLUE, Color3.fromRGB(24, 34, 52))

-- Battle log (center)
local battleLogLabel = makeLabel(battlePanel, "", UDim2.new(0.96, 0, 0, 46),
	UDim2.new(0.02, 0, 0, 116), 18, COLOR_CREAM, Enum.TextXAlignment.Center, false)
battleLogLabel.TextWrapped = true
battleLogLabel.TextYAlignment = Enum.TextYAlignment.Top

-- Action buttons
local lastBattleState = nil
local actionButtons = {}

local function makeActionButton(action, text, xScale, color)
	local button = makeButton(battlePanel, text, UDim2.new(0.235, 0, 0, 48),
		UDim2.new(xScale, 0, 1, -58), color, COLOR_CREAM)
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
local skillButton = makeActionButton("Skill", "Skill", 0.265, COLOR_BLUE)
local healButton = makeActionButton("Heal", "Heal", 0.51, COLOR_ACCENT)
healButton.TextColor3 = COLOR_DARK_TEXT
local fleeButton = makeActionButton("Flee", "Flee", 0.755, COLOR_GREY)

local buttonBaseColors = {
	Attack = COLOR_RED,
	Skill = COLOR_BLUE,
	Heal = COLOR_ACCENT,
	Flee = COLOR_GREY,
}

local function hpColor(value, maxValue)
	local fraction = (maxValue and maxValue > 0) and (value / maxValue) or 0
	if fraction <= 0.25 then
		return COLOR_RED
	elseif fraction <= 0.5 then
		return COLOR_GOLD
	end
	return COLOR_ACCENT
end

local function setChip(chip, element)
	chip.BackgroundColor3 = ELEMENT_COLORS[element] or COLOR_GREY
	local label = chip:FindFirstChildOfClass("TextLabel")
	if label then
		label.Text = string.upper(element or "?")
	end
end

BattleUpdate.OnClientEvent:Connect(function(state)
	lastBattleState = state
	if not state then
		battlePanel.Visible = false
		return
	end
	if not battlePanel.Visible then
		battlePanel.Visible = true
	end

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
	enemyNameLabel.Text = enemyInfo.Name .. "'s " .. enemyInfo.SlimeName
	setChip(selfChip, selfInfo.Element)
	setChip(enemyChip, enemyInfo.Element)

	setBar(selfHpFill, selfInfo.HP, selfInfo.MaxHP, hpColor(selfInfo.HP, selfInfo.MaxHP))
	selfHpLabel.Text = "HP " .. selfInfo.HP .. " / " .. selfInfo.MaxHP
	setBar(selfMpFill, selfInfo.MP, selfInfo.MaxMP)
	selfMpLabel.Text = "MP " .. selfInfo.MP .. " / " .. selfInfo.MaxMP
	setBar(enemyHpFill, enemyInfo.HP, enemyInfo.MaxHP, hpColor(enemyInfo.HP, enemyInfo.MaxHP))
	enemyHpLabel.Text = "HP " .. enemyInfo.HP .. " / " .. enemyInfo.MaxHP

	battleLogLabel.Text = state.Log or ""

	local myTurn = state.Phase == "choose" and state.Turn == player.UserId
	if state.Phase == "choose" then
		if myTurn then
			turnBanner.Text = "Your turn!"
			turnBanner.TextColor3 = COLOR_ACCENT
		else
			turnBanner.Text = "Enemy turn..."
			turnBanner.TextColor3 = COLOR_MUTED
		end
	elseif state.Phase == "ended" or state.Ended then
		turnBanner.Text = "Battle over"
		turnBanner.TextColor3 = COLOR_GOLD
	else
		turnBanner.Text = "Battle!"
		turnBanner.TextColor3 = COLOR_GOLD
	end

	local skillName = Config.Battle.Skills[selfInfo.Element] or "Skill"
	attackButton.Text = "Attack"
	fleeButton.Text = "Flee"

	for action, button in pairs(actionButtons) do
		button.Active = myTurn
		button.AutoButtonColor = myTurn
		button.BackgroundColor3 = myTurn and buttonBaseColors[action] or COLOR_GREY
		button.TextColor3 = (action == "Heal" and myTurn) and COLOR_DARK_TEXT or COLOR_CREAM
	end

	-- Disabled reasons on the buttons themselves.
	if selfInfo.MP < Config.Battle.SkillMPCost then
		skillButton.Text = skillName .. " (need " .. Config.Battle.SkillMPCost .. " MP)"
		if myTurn then
			skillButton.BackgroundColor3 = COLOR_GREY
		end
	else
		skillButton.Text = skillName .. " (" .. Config.Battle.SkillMPCost .. " MP)"
	end
	if (selfInfo.Potions or 0) <= 0 then
		healButton.Text = "Heal (no potions)"
		if myTurn then
			healButton.BackgroundColor3 = COLOR_GREY
			healButton.TextColor3 = COLOR_CREAM
		end
	else
		healButton.Text = "Heal (x" .. selfInfo.Potions .. ")"
	end
end)
