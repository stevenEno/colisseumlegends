--!strict
-- First-session starter weapon picker. Shows a centered "Choose Your Path"
-- modal with three class portraits (Swordsman / Spearman / Archer). Player
-- must pick one before the menu closes. Choice is one-shot and persists.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local GOLD_DIM = Color3.fromRGB(180, 140, 60)
local CRIMSON = Color3.fromRGB(140, 25, 30)
local INK = Color3.fromRGB(20, 14, 8)
local CREAM = Color3.fromRGB(240, 225, 195)
local PARCHMENT = Color3.fromRGB(232, 215, 178)

local CLASSES = {
	{
		weaponId = "gladius",
		title = "SWORDSMAN",
		subtitle = "The Legionnaire",
		glyph = "⚔",
		description = "Balanced reach, quick swings. The Roman classic — versatile against any foe.",
		stats = "DMG 18 • SPD 1.6 • RNG 7",
		color = Color3.fromRGB(190, 60, 60),
	},
	{
		weaponId = "hasta",
		title = "SPEARMAN",
		subtitle = "The Hoplite",
		glyph = "🔱",
		description = "Longer reach lets you strike before the enemy closes. Slower swings — pick your moment.",
		stats = "DMG 20 • SPD 1.2 • RNG 10",
		color = Color3.fromRGB(60, 130, 200),
	},
	{
		weaponId = "simple_bow",
		title = "ARCHER",
		subtitle = "Suitor of Penelope",
		glyph = "🏹",
		description = "Strike from afar before they ever touch you. Mind your draw time and keep moving.",
		stats = "DMG 22 • SPD 0.9 • RNG 70",
		color = Color3.fromRGB(80, 160, 90),
	},
}

local screen = Instance.new("ScreenGui")
screen.Name = "ChooseStarterUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 80
screen.Enabled = false
screen.Parent = playerGui

local dim = Instance.new("Frame")
dim.Size = UDim2.fromScale(1, 1)
dim.BackgroundColor3 = INK
dim.BackgroundTransparency = 0.25
dim.Parent = screen

-- Title block
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.fromScale(0.5, 0.06)
title.Size = UDim2.fromScale(0.8, 0.1)
title.Font = Enum.Font.Antique
title.TextColor3 = GOLD
title.TextScaled = true
title.TextStrokeTransparency = 0.3
title.Text = "CHOOSE YOUR PATH"
title.Parent = dim

local subtitle = Instance.new("TextLabel")
subtitle.BackgroundTransparency = 1
subtitle.AnchorPoint = Vector2.new(0.5, 0)
subtitle.Position = UDim2.fromScale(0.5, 0.18)
subtitle.Size = UDim2.fromScale(0.7, 0.04)
subtitle.Font = Enum.Font.Garamond
subtitle.TextColor3 = CREAM
subtitle.TextScaled = true
subtitle.Text = "The weapon you choose now is yours. Earn more in the arena."
subtitle.Parent = dim

-- Card row
local cardRow = Instance.new("Frame")
cardRow.AnchorPoint = Vector2.new(0.5, 0.5)
cardRow.Position = UDim2.fromScale(0.5, 0.56)
cardRow.Size = UDim2.fromScale(0.85, 0.62)
cardRow.BackgroundTransparency = 1
cardRow.Parent = dim

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.VerticalAlignment = Enum.VerticalAlignment.Center
layout.Padding = UDim.new(0.02, 0)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = cardRow

local function makeCard(idx: number, class)
	local card = Instance.new("Frame")
	card.LayoutOrder = idx
	card.Size = UDim2.fromScale(0.3, 1)
	card.BackgroundColor3 = PARCHMENT
	card.Parent = cardRow
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD_DIM
	stroke.Thickness = 2
	stroke.Parent = card
	-- UIScale for hover
	local scale = Instance.new("UIScale")
	scale.Scale = 1
	scale.Parent = card

	-- Header band
	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, 0.12)
	header.BackgroundColor3 = class.color
	header.BorderSizePixel = 0
	header.Parent = card
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 10)
	headerCorner.Parent = header

	local titleLbl = Instance.new("TextLabel")
	titleLbl.BackgroundTransparency = 1
	titleLbl.Size = UDim2.fromScale(1, 1)
	titleLbl.Font = Enum.Font.Antique
	titleLbl.TextColor3 = GOLD
	titleLbl.TextScaled = true
	titleLbl.Text = class.title
	titleLbl.Parent = header

	-- Subtitle
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.13)
	sub.Size = UDim2.fromScale(1, 0.06)
	sub.Font = Enum.Font.Garamond
	sub.TextColor3 = CRIMSON
	sub.TextScaled = true
	sub.Text = class.subtitle
	sub.Parent = card

	-- Big icon
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0, 0.2)
	icon.Size = UDim2.fromScale(1, 0.30)
	icon.Font = Enum.Font.Antique
	icon.TextColor3 = INK
	icon.TextScaled = true
	icon.Text = class.glyph
	icon.Parent = card

	-- Description
	local desc = Instance.new("TextLabel")
	desc.BackgroundTransparency = 1
	desc.Position = UDim2.fromScale(0.08, 0.52)
	desc.Size = UDim2.fromScale(0.84, 0.22)
	desc.Font = Enum.Font.Garamond
	desc.TextColor3 = INK
	desc.TextScaled = true
	desc.TextWrapped = true
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.Text = class.description
	desc.Parent = card

	-- Stats line
	local stats = Instance.new("TextLabel")
	stats.BackgroundTransparency = 1
	stats.Position = UDim2.fromScale(0.05, 0.77)
	stats.Size = UDim2.fromScale(0.9, 0.06)
	stats.Font = Enum.Font.Antique
	stats.TextColor3 = CRIMSON
	stats.TextScaled = true
	stats.Text = class.stats
	stats.Parent = card

	-- Choose button
	local btn = Instance.new("TextButton")
	btn.AnchorPoint = Vector2.new(0.5, 1)
	btn.Position = UDim2.fromScale(0.5, 0.95)
	btn.Size = UDim2.fromScale(0.85, 0.1)
	btn.BackgroundColor3 = class.color
	btn.Font = Enum.Font.Antique
	btn.TextColor3 = GOLD
	btn.TextScaled = true
	btn.AutoButtonColor = true
	btn.Text = "CHOOSE"
	btn.Parent = card
	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn
	local btnStroke = Instance.new("UIStroke")
	btnStroke.Color = GOLD
	btnStroke.Thickness = 2
	btnStroke.Parent = btn

	-- Hover effect
	local HOVER = TweenInfo.new(0.18, Enum.EasingStyle.Quad)
	card.MouseEnter = nil
	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(scale, HOVER, { Scale = 1.04 }):Play()
			TweenService:Create(stroke, HOVER, { Color = GOLD, Thickness = 3 }):Play()
		end
	end)
	card.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(scale, HOVER, { Scale = 1 }):Play()
			TweenService:Create(stroke, HOVER, { Color = GOLD_DIM, Thickness = 2 }):Play()
		end
	end)

	btn.MouseButton1Click:Connect(function()
		Remotes.event("ChooseStarter"):FireServer(class.weaponId)
		-- Optimistically hide; server will fire StarterChosen too.
		screen.Enabled = false
	end)

	return card
end

for i, c in CLASSES do makeCard(i, c) end

-- Footer hint
local footer = Instance.new("TextLabel")
footer.BackgroundTransparency = 1
footer.AnchorPoint = Vector2.new(0.5, 1)
footer.Position = UDim2.fromScale(0.5, 0.96)
footer.Size = UDim2.fromScale(0.8, 0.04)
footer.Font = Enum.Font.Garamond
footer.TextColor3 = GOLD_DIM
footer.TextScaled = true
footer.Text = "Tip: you can buy other weapons later at the Armory kiosk."
footer.Parent = dim

-- Decide whether to show. Poll _G.ColosseumClient.profile for a few seconds
-- since Main.client populates it asynchronously.
task.spawn(function()
	for _ = 1, 50 do
		local data = _G.ColosseumClient
		if data and data.profile ~= nil then
			if not data.profile.starterChosen then
				screen.Enabled = true
			end
			return
		end
		task.wait(0.15)
	end
end)

-- Hide if server confirms the choice (e.g., another tab won the race).
Remotes.event("StarterChosen").OnClientEvent:Connect(function()
	if _G.ColosseumClient and _G.ColosseumClient.profile then
		_G.ColosseumClient.profile.starterChosen = true
	end
	screen.Enabled = false
end)

return {}
