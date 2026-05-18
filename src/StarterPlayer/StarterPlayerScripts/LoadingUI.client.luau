--!strict
-- Dramatic match-loading overlay. Shown when the player joins a queue;
-- swaps to a "GO" flash and dismisses when MatchStart fires.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local GameModes = require(Shared.GameModes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local PARCHMENT = Color3.fromRGB(232, 215, 178)
local INK = Color3.fromRGB(35, 22, 10)
local CRIMSON = Color3.fromRGB(140, 25, 30)

local screen = Instance.new("ScreenGui")
screen.Name = "LoadingUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.DisplayOrder = 50
screen.Parent = playerGui

local root = Instance.new("Frame")
root.Size = UDim2.fromScale(1, 1)
root.BackgroundColor3 = INK
root.BackgroundTransparency = 1 -- start hidden, tween in
root.Visible = false
root.Parent = screen

-- Vignette gradient: dark edges → translucent center for cinematic framing
local vignette = Instance.new("Frame")
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundTransparency = 1
vignette.Parent = root
local vGrad = Instance.new("UIGradient")
vGrad.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, INK),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 50, 25)),
	ColorSequenceKeypoint.new(1, INK),
})
vGrad.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.05),
	NumberSequenceKeypoint.new(0.5, 0.35),
	NumberSequenceKeypoint.new(1, 0.05),
})
vGrad.Rotation = 35
vGrad.Parent = vignette

-- Big rotating gold ring (just emoji + tween — no asset needed)
local helm = Instance.new("TextLabel")
helm.BackgroundTransparency = 1
helm.AnchorPoint = Vector2.new(0.5, 0.5)
helm.Position = UDim2.fromScale(0.5, 0.42)
helm.Size = UDim2.fromScale(0.25, 0.25)
helm.Font = Enum.Font.Antique
helm.TextColor3 = GOLD
helm.TextScaled = true
helm.Text = "⚔"
helm.TextStrokeTransparency = 0.3
helm.TextStrokeColor3 = INK
helm.Parent = root

-- Rotation lives directly on TextLabel.Rotation (degrees).
helm.Rotation = 0

-- Subtitle ring text (also rotating, slower, opposite direction)
local ring = Instance.new("TextLabel")
ring.BackgroundTransparency = 1
ring.AnchorPoint = Vector2.new(0.5, 0.5)
ring.Position = UDim2.fromScale(0.5, 0.42)
ring.Size = UDim2.fromScale(0.4, 0.4)
ring.Font = Enum.Font.Garamond
ring.TextColor3 = Color3.fromRGB(150, 120, 60)
ring.TextScaled = true
ring.TextTransparency = 0.35
ring.Text = "✦ ★ ✦ ★ ✦ ★ ✦ ★"
ring.Parent = root
ring.Rotation = 0

-- Title (mode name)
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.fromScale(0.5, 0.62)
title.Size = UDim2.fromScale(0.9, 0.10)
title.Font = Enum.Font.Garamond
title.TextColor3 = GOLD
title.TextScaled = true
title.TextStrokeTransparency = 0.3
title.TextStrokeColor3 = INK
title.Text = ""
title.Parent = root

-- Subtitle
local sub = Instance.new("TextLabel")
sub.BackgroundTransparency = 1
sub.AnchorPoint = Vector2.new(0.5, 0)
sub.Position = UDim2.fromScale(0.5, 0.73)
sub.Size = UDim2.fromScale(0.9, 0.05)
sub.Font = Enum.Font.Garamond
sub.TextColor3 = PARCHMENT
sub.TextScaled = true
sub.Text = ""
sub.Parent = root

-- Status (queue size / waiting)
local status = Instance.new("TextLabel")
status.BackgroundTransparency = 1
status.AnchorPoint = Vector2.new(0.5, 0)
status.Position = UDim2.fromScale(0.5, 0.80)
status.Size = UDim2.fromScale(0.9, 0.05)
status.Font = Enum.Font.Antique
status.TextColor3 = Color3.fromRGB(220, 200, 160)
status.TextScaled = true
status.Text = ""
status.Parent = root

-- Cancel button
local cancel = Instance.new("TextButton")
cancel.AnchorPoint = Vector2.new(0.5, 1)
cancel.Position = UDim2.fromScale(0.5, 0.93)
cancel.Size = UDim2.fromScale(0.18, 0.05)
cancel.BackgroundColor3 = CRIMSON
cancel.Font = Enum.Font.Antique
cancel.TextColor3 = GOLD
cancel.TextScaled = true
cancel.Text = "CANCEL"
cancel.Parent = root
local cancelCorner = Instance.new("UICorner")
cancelCorner.CornerRadius = UDim.new(0, 4)
cancelCorner.Parent = cancel

local hideLoading: () -> ()
cancel.MouseButton1Click:Connect(function()
	Remotes.event("LeaveQueue"):FireServer()
	hideLoading()
end)

-- Spin loop
local spinning = false
local function startSpin()
	if spinning then return end
	spinning = true
	task.spawn(function()
		while spinning and screen.Parent do
			helm.Rotation = (helm.Rotation + 2) % 360
			ring.Rotation = (ring.Rotation - 1) % 360
			RunService.RenderStepped:Wait()
		end
	end)
end
local function stopSpin() spinning = false end

local function show()
	root.Visible = true
	TweenService:Create(root, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
	startSpin()
end

hideLoading = function()
	stopSpin()
	TweenService:Create(root, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	task.delay(0.35, function() root.Visible = false end)
end

local currentMode: string? = nil

Remotes.event("QueueUpdate").OnClientEvent:Connect(function(payload)
	currentMode = payload.modeId
	local mode = GameModes[payload.modeId]
	if mode then
		title.Text = mode.displayName:upper()
		sub.Text = `"{mode.tagline}"`
	end
	status.Text = string.format(
		"Searching for gladiators... %d / %d  •  waiting %ds",
		payload.size or 0, payload.maxPlayers or 0, math.floor(payload.waitingSeconds or 0)
	)
	if not root.Visible then show() end
end)

Remotes.event("MatchStart").OnClientEvent:Connect(function(payload)
	-- Dramatic "FIGHT!" flash
	title.Text = "TO ARMS"
	status.Text = "The arena awaits..."
	cancel.Visible = false

	-- Brighten title then fade out
	TweenService:Create(title, TweenInfo.new(0.25), { TextColor3 = Color3.fromRGB(255, 230, 130) }):Play()
	task.wait(0.6)
	hideLoading()
	-- Restore default state for next time
	task.delay(0.5, function() cancel.Visible = true end)
end)

Remotes.event("MatchEnd").OnClientEvent:Connect(function()
	-- Make sure overlay isn't lingering
	hideLoading()
end)

return {}
