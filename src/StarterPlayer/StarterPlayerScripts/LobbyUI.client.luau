--!strict
-- Main menu overlay. Inspired by Attack on Titan Revolution: vertical stack of
-- semi-transparent buttons centered on screen, with the arena visible behind.
-- Title art at top, animated gold pulse for the title.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local GameModes = require(Shared.GameModes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD     = Color3.fromRGB(255, 195, 80)
local GOLD_DIM = Color3.fromRGB(180, 140, 60)
local CRIMSON  = Color3.fromRGB(190, 35, 35)
local INK      = Color3.fromRGB(20, 14, 8)
local CREAM    = Color3.fromRGB(240, 225, 195)

local screen = Instance.new("ScreenGui")
screen.Name = "LobbyUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 10
screen.Parent = playerGui

-- Root: fully transparent so the world is the backdrop.
-- Starts hidden — opened by the Contest kiosk (E) or M hotkey.
local root = Instance.new("Frame")
root.Name = "LobbyRoot"
root.Size = UDim2.fromScale(1, 1)
root.BackgroundTransparency = 1
root.Visible = false
root.Parent = screen

-- Close X (top right)
local closeBtn = Instance.new("TextButton")
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, -16, 0, 16)
closeBtn.Size = UDim2.fromOffset(48, 48)
closeBtn.BackgroundColor3 = CRIMSON
closeBtn.Font = Enum.Font.Antique
closeBtn.TextColor3 = GOLD
closeBtn.TextScaled = true
closeBtn.Text = "✕"
closeBtn.AutoButtonColor = true
closeBtn.Parent = root
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 4)
closeCorner.Parent = closeBtn
closeBtn.MouseButton1Click:Connect(function() root.Visible = false end)

-- Subtle vignette so the menu reads clearly on bright backgrounds.
local vignette = Instance.new("Frame")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.Parent = root
local vGrad = Instance.new("UIGradient")
vGrad.Color = ColorSequence.new(INK)
vGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.3),
	NumberSequenceKeypoint.new(0.5, 0.85),
	NumberSequenceKeypoint.new(1, 0.3),
})
vGrad.Rotation = 90
vGrad.Parent = vignette

-- ---- Title block (top center) -----------------------------------------

local titleHolder = Instance.new("Frame")
titleHolder.AnchorPoint = Vector2.new(0.5, 0)
titleHolder.Position = UDim2.fromScale(0.5, 0.06)
titleHolder.Size = UDim2.fromScale(0.7, 0.18)
titleHolder.BackgroundTransparency = 1
titleHolder.Parent = root

local titleMain = Instance.new("TextLabel")
titleMain.BackgroundTransparency = 1
titleMain.AnchorPoint = Vector2.new(0.5, 0)
titleMain.Position = UDim2.fromScale(0.5, 0)
titleMain.Size = UDim2.fromScale(1, 0.7)
titleMain.Font = Enum.Font.Antique
titleMain.Text = "COLOSSEUM"
titleMain.TextColor3 = GOLD
titleMain.TextScaled = true
titleMain.TextStrokeTransparency = 0.2
titleMain.TextStrokeColor3 = INK
titleMain.Parent = titleHolder

local titleSub = Instance.new("TextLabel")
titleSub.BackgroundTransparency = 1
titleSub.AnchorPoint = Vector2.new(0.5, 0)
titleSub.Position = UDim2.fromScale(0.5, 0.62)
titleSub.Size = UDim2.fromScale(1, 0.35)
titleSub.Font = Enum.Font.Garamond
titleSub.Text = "L  E  G  E  N  D  S"
titleSub.TextColor3 = CREAM
titleSub.TextScaled = true
titleSub.TextStrokeTransparency = 0.4
titleSub.TextStrokeColor3 = CRIMSON
titleSub.Parent = titleHolder

-- Decorative gold underline beneath the title
local underline = Instance.new("Frame")
underline.AnchorPoint = Vector2.new(0.5, 0)
underline.Position = UDim2.fromScale(0.5, 1.0)
underline.Size = UDim2.fromScale(0.5, 0.02)
underline.BackgroundColor3 = GOLD
underline.BorderSizePixel = 0
underline.Parent = titleHolder
local uCorner = Instance.new("UICorner")
uCorner.CornerRadius = UDim.new(1, 0)
uCorner.Parent = underline

-- ---- Vertical button stack (center) -----------------------------------

local buttonStack = Instance.new("Frame")
buttonStack.AnchorPoint = Vector2.new(0.5, 0.5)
buttonStack.Position = UDim2.fromScale(0.5, 0.55)
buttonStack.Size = UDim2.fromScale(0.32, 0.6)
buttonStack.BackgroundTransparency = 1
buttonStack.Parent = root

local stackLayout = Instance.new("UIListLayout")
stackLayout.FillDirection = Enum.FillDirection.Vertical
stackLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
stackLayout.VerticalAlignment = Enum.VerticalAlignment.Top
stackLayout.Padding = UDim.new(0, 8)
stackLayout.SortOrder = Enum.SortOrder.LayoutOrder
stackLayout.Parent = buttonStack

-- ---- Status footer ----

local statusLabel = Instance.new("TextLabel")
statusLabel.BackgroundColor3 = INK
statusLabel.BackgroundTransparency = 0.4
statusLabel.AnchorPoint = Vector2.new(0.5, 1)
statusLabel.Position = UDim2.fromScale(0.5, 0.96)
statusLabel.Size = UDim2.fromScale(0.4, 0.045)
statusLabel.Font = Enum.Font.Garamond
statusLabel.TextColor3 = GOLD
statusLabel.TextScaled = true
statusLabel.Text = "Choose your contest"
statusLabel.Parent = root
local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 4)
statusCorner.Parent = statusLabel
local statusStroke = Instance.new("UIStroke")
statusStroke.Color = GOLD_DIM
statusStroke.Thickness = 1
statusStroke.Parent = statusLabel

local currentQueue: string? = nil

local function refreshStatus()
	if currentQueue then
		local mode = GameModes[currentQueue]
		statusLabel.Text = mode and `In queue: {mode.displayName} — click again to leave` or "In queue"
		statusLabel.BackgroundColor3 = CRIMSON
	else
		statusLabel.Text = "Choose your contest"
		statusLabel.BackgroundColor3 = INK
	end
end

-- ---- Menu row builder --------------------------------------------------

local function makeRow(mode, order: number)
	local row = Instance.new("TextButton")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, 56)
	row.BackgroundColor3 = INK
	row.BackgroundTransparency = 0.35
	row.AutoButtonColor = false
	row.Text = ""
	row.Parent = buttonStack

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = row

	-- Left gold accent bar (thickens on hover)
	local accent = Instance.new("Frame")
	accent.Size = UDim2.new(0, 4, 1, 0)
	accent.Position = UDim2.new(0, 0, 0, 0)
	accent.BackgroundColor3 = GOLD
	accent.BorderSizePixel = 0
	accent.Parent = row
	local accentCorner = Instance.new("UICorner")
	accentCorner.CornerRadius = UDim.new(0, 2)
	accentCorner.Parent = accent

	-- Glow stroke for hover (initially invisible)
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 0
	stroke.Transparency = 0.3
	stroke.Parent = row

	-- Mode glyph (left)
	local glyphs = {
		OneVsOne = "⚔", TeamVsTeam = "🛡", TeamVsMonster = "🐉",
		FreeForAll = "💀", Career = "👑",
	}
	local glyph = Instance.new("TextLabel")
	glyph.BackgroundTransparency = 1
	glyph.Position = UDim2.new(0, 14, 0, 0)
	glyph.Size = UDim2.new(0, 50, 1, 0)
	glyph.Font = Enum.Font.Antique
	glyph.TextColor3 = GOLD
	glyph.TextScaled = true
	glyph.Text = glyphs[mode.id] or "⚔"
	glyph.Parent = row

	-- Mode name (centered, large)
	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Position = UDim2.new(0, 70, 0, 0)
	name.Size = UDim2.new(1, -90, 0.55, 0)
	name.Font = Enum.Font.Antique
	name.TextColor3 = CREAM
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Text = mode.displayName:upper()
	name.Parent = row

	-- Tagline (small, below name)
	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.Position = UDim2.new(0, 70, 0.58, 0)
	tag.Size = UDim2.new(1, -90, 0.38, 0)
	tag.Font = Enum.Font.Garamond
	tag.TextColor3 = GOLD_DIM
	tag.TextScaled = true
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Text = mode.subtitle
	tag.Parent = row

	-- Hover / press tweens
	local HOVER = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local NORMAL = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

	row.MouseEnter:Connect(function()
		TweenService:Create(row, HOVER, { BackgroundTransparency = 0.15 }):Play()
		TweenService:Create(accent, HOVER, { Size = UDim2.new(0, 8, 1, 0) }):Play()
		TweenService:Create(stroke, HOVER, { Thickness = 2 }):Play()
		TweenService:Create(name, HOVER, { TextColor3 = GOLD }):Play()
	end)
	row.MouseLeave:Connect(function()
		TweenService:Create(row, NORMAL, { BackgroundTransparency = 0.35 }):Play()
		TweenService:Create(accent, NORMAL, { Size = UDim2.new(0, 4, 1, 0) }):Play()
		TweenService:Create(stroke, NORMAL, { Thickness = 0 }):Play()
		TweenService:Create(name, NORMAL, { TextColor3 = CREAM }):Play()
	end)

	row.MouseButton1Click:Connect(function()
		if currentQueue == mode.id then
			Remotes.event("LeaveQueue"):FireServer()
			currentQueue = nil
		else
			Remotes.event("JoinQueue"):FireServer(mode.id)
			currentQueue = mode.id
		end
		refreshStatus()
	end)
end

local order = 0
for _, mode in GameModes.list() do
	order += 1
	makeRow(mode, order)
end

-- ---- Pulse the title gold tone ----

task.spawn(function()
	while screen.Parent do
		TweenService:Create(titleMain, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ TextColor3 = Color3.fromRGB(255, 230, 130) }):Play()
		task.wait(1.9)
		TweenService:Create(titleMain, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ TextColor3 = GOLD }):Play()
		task.wait(1.9)
	end
end)

-- ---- Visibility / hotkeys ---------------------------------------------

Remotes.event("QueueUpdate").OnClientEvent:Connect(function(payload)
	statusLabel.Text = `Queue: {payload.size}/{payload.maxPlayers} — waiting {math.floor(payload.waitingSeconds)}s`
end)

Remotes.event("MatchStart").OnClientEvent:Connect(function()
	currentQueue = nil
	root.Visible = false
end)
-- Don't auto-open the menu when a match ends. The server teleports the player
-- back to the hypogeum where they can use the Contest kiosk (E) or press M.
Remotes.event("MatchEnd").OnClientEvent:Connect(function()
	currentQueue = nil
	refreshStatus()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.M then
		root.Visible = not root.Visible
	end
end)

-- Hypogeum Contest kiosk opens the menu.
local ProximityPromptService = game:GetService("ProximityPromptService")
ProximityPromptService.PromptTriggered:Connect(function(prompt, _player)
	if prompt.Name == "LobbyPrompt" then
		root.Visible = true
		refreshStatus()
	end
end)

return {}
