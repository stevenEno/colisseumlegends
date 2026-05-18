--!strict
-- After a match ends, show a centered "CONTINUE" prompt that auto-queues the
-- player into the same mode again. 10s timer; if not clicked, fades away.
-- Player can still walk to the Contest kiosk to pick a different mode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local GameModes = require(Shared.GameModes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local CRIMSON = Color3.fromRGB(140, 25, 30)
local INK = Color3.fromRGB(20, 14, 8)
local CREAM = Color3.fromRGB(240, 225, 195)

local screen = Instance.new("ScreenGui")
screen.Name = "ContinueUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 40
screen.Parent = playerGui

local root = Instance.new("Frame")
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.65)
root.Size = UDim2.fromScale(0.45, 0.22)
root.BackgroundColor3 = INK
root.BackgroundTransparency = 1
root.Visible = false
root.Parent = screen

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = root
local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 3
stroke.Transparency = 1
stroke.Parent = root

-- Title
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.fromScale(0.5, 0.08)
title.Size = UDim2.fromScale(0.9, 0.25)
title.Font = Enum.Font.Antique
title.TextColor3 = GOLD
title.TextScaled = true
title.TextStrokeTransparency = 0.4
title.Text = "BATTLE CONCLUDED"
title.Parent = root

-- Mode line
local modeLine = Instance.new("TextLabel")
modeLine.BackgroundTransparency = 1
modeLine.AnchorPoint = Vector2.new(0.5, 0)
modeLine.Position = UDim2.fromScale(0.5, 0.36)
modeLine.Size = UDim2.fromScale(0.9, 0.14)
modeLine.Font = Enum.Font.Garamond
modeLine.TextColor3 = CREAM
modeLine.TextScaled = true
modeLine.Text = ""
modeLine.Parent = root

-- Continue button
local continueBtn = Instance.new("TextButton")
continueBtn.AnchorPoint = Vector2.new(0.5, 0)
continueBtn.Position = UDim2.fromScale(0.5, 0.55)
continueBtn.Size = UDim2.fromScale(0.65, 0.35)
continueBtn.BackgroundColor3 = CRIMSON
continueBtn.Font = Enum.Font.Antique
continueBtn.TextColor3 = GOLD
continueBtn.TextScaled = true
continueBtn.AutoButtonColor = true
continueBtn.Text = "⚔  CONTINUE  ⚔"
continueBtn.Parent = root
local cCorner = Instance.new("UICorner")
cCorner.CornerRadius = UDim.new(0, 8)
cCorner.Parent = continueBtn
local cStroke = Instance.new("UIStroke")
cStroke.Color = GOLD
cStroke.Thickness = 2
cStroke.Parent = continueBtn

-- Countdown subtitle
local countdown = Instance.new("TextLabel")
countdown.BackgroundTransparency = 1
countdown.AnchorPoint = Vector2.new(0.5, 1)
countdown.Position = UDim2.fromScale(0.5, 0.97)
countdown.Size = UDim2.fromScale(0.8, 0.07)
countdown.Font = Enum.Font.Garamond
countdown.TextColor3 = GOLD
countdown.TextScaled = true
countdown.Text = ""
countdown.Parent = root

local currentModeId: string? = nil
local activeTimer: number? = nil

local function fadeOut()
	TweenService:Create(root, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.3), { Transparency = 1 }):Play()
	task.delay(0.35, function() root.Visible = false end)
end

local function show(modeId: string)
	currentModeId = modeId
	local mode = GameModes[modeId]
	local name = mode and mode.displayName or modeId
	title.Text = "STAGE COMPLETE"
	modeLine.Text = `Continue to {name}?`
	continueBtn.Text = "⚔  CONTINUE  ⚔"
	root.Visible = true
	TweenService:Create(root, TweenInfo.new(0.4), { BackgroundTransparency = 0.1 }):Play()
	TweenService:Create(stroke, TweenInfo.new(0.4), { Transparency = 0 }):Play()

	-- Cancel any previous timer
	activeTimer = (activeTimer or 0) + 1
	local myTimer = activeTimer
	task.spawn(function()
		for s = 12, 1, -1 do
			if activeTimer ~= myTimer or not root.Visible then return end
			countdown.Text = `Auto-dismisses in {s}s  •  Or use the Contest kiosk for another mode`
			task.wait(1)
		end
		if activeTimer == myTimer and root.Visible then
			fadeOut()
		end
	end)
end

continueBtn.MouseButton1Click:Connect(function()
	if not currentModeId then return end
	Remotes.event("JoinQueue"):FireServer(currentModeId)
	fadeOut()
end)

-- Hover juice on the continue button
local NORMAL_COLOR = CRIMSON
local HOVER_COLOR = Color3.fromRGB(220, 60, 60)
continueBtn.MouseEnter:Connect(function()
	TweenService:Create(continueBtn, TweenInfo.new(0.15), { BackgroundColor3 = HOVER_COLOR }):Play()
end)
continueBtn.MouseLeave:Connect(function()
	TweenService:Create(continueBtn, TweenInfo.new(0.15), { BackgroundColor3 = NORMAL_COLOR }):Play()
end)

Remotes.event("MatchEnd").OnClientEvent:Connect(function(payload)
	if payload and payload.modeId and not payload.left then
		show(payload.modeId)
	end
end)
-- Hide if a new match starts (player chose differently via lobby).
Remotes.event("MatchStart").OnClientEvent:Connect(function()
	fadeOut()
end)

return {}
