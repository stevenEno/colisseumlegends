--!strict
-- Robux shop: dev product pouches + gamepasses + daily reward.
-- Toggled with B (for buy).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config  = require(Shared.Config)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local INK = Color3.fromRGB(45, 30, 15)
local CRIMSON = Color3.fromRGB(140, 25, 30)
local PARCHMENT = Color3.fromRGB(232, 215, 178)

local screen = Instance.new("ScreenGui")
screen.Name = "ShopUI"
screen.ResetOnSpawn = false
screen.Parent = playerGui

local root = Instance.new("Frame")
root.Visible = false
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromScale(0.7, 0.7)
root.BackgroundColor3 = PARCHMENT
root.Parent = screen

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = root

local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 3
stroke.Parent = root

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.fromScale(1, 0.08)
title.Position = UDim2.fromScale(0, 0.02)
title.Font = Enum.Font.Garamond
title.Text = "MERCATUS — Shop"
title.TextColor3 = CRIMSON
title.TextScaled = true
title.Parent = root

local close = Instance.new("TextButton")
close.AnchorPoint = Vector2.new(1, 0)
close.Position = UDim2.new(1, -20, 0, 20)
close.Size = UDim2.fromOffset(44, 44)
close.BackgroundColor3 = CRIMSON
close.TextColor3 = GOLD
close.Font = Enum.Font.Antique
close.Text = "✕"
close.TextScaled = true
close.ZIndex = 100
close.Parent = root
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = close
local closeStroke = Instance.new("UIStroke")
closeStroke.Color = GOLD
closeStroke.Thickness = 2
closeStroke.Parent = close
close.MouseButton1Click:Connect(function() root.Visible = false end)

local function section(parentY: number, label: string)
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromScale(0.05, parentY)
	lbl.Size = UDim2.fromScale(0.9, 0.05)
	lbl.Font = Enum.Font.Antique
	lbl.TextColor3 = INK
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextScaled = true
	lbl.Text = label
	lbl.Parent = root
	return lbl
end

local function pill(x: number, y: number, w: number, h: number, text: string, sub: string, color: Color3, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.fromScale(x, y)
	b.Size = UDim2.fromScale(w, h)
	b.BackgroundColor3 = color
	b.Font = Enum.Font.Antique
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	b.AutoButtonColor = true
	b.Text = ""
	b.Parent = root

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b

	local nameLbl = Instance.new("TextLabel")
	nameLbl.BackgroundTransparency = 1
	nameLbl.Size = UDim2.fromScale(1, 0.55)
	nameLbl.Font = Enum.Font.Antique
	nameLbl.TextColor3 = Color3.new(1, 1, 1)
	nameLbl.TextScaled = true
	nameLbl.Text = text
	nameLbl.Parent = b

	local subLbl = Instance.new("TextLabel")
	subLbl.BackgroundTransparency = 1
	subLbl.Position = UDim2.fromScale(0, 0.55)
	subLbl.Size = UDim2.fromScale(1, 0.4)
	subLbl.Font = Enum.Font.Antique
	subLbl.TextColor3 = Color3.fromRGB(245, 230, 200)
	subLbl.TextScaled = true
	subLbl.Text = sub
	subLbl.Parent = b

	b.MouseButton1Click:Connect(onClick)
	return b
end

-- Section: Daily Reward
section(0.10, "DAILY TRIBUTE")
local dailyBtn = pill(0.05, 0.15, 0.9, 0.08, "Claim Today's Tribute", "Streak grows with each consecutive day. Day 7 = jackpot.", GOLD, function()
	Remotes.event("DailyRewardClaim"):FireServer()
end)
dailyBtn.TextColor3 = INK

-- Section: Dev products (currency packs)
section(0.26, "DENARII & AUREI")
local px = 0.05
local py = 0.31
local pw = 0.21
local ph = 0.13
local i = 0
-- Helper to format Robux + USD estimate.
local function robuxUsd(robux: number): string
	return string.format("R$ %d  •  ≈ $%.2f USD", robux, robux * 0.01)
end

for key, info in Config.DevProducts do
	local color = if info.aurei then GOLD else CRIMSON
	local label = key:gsub("(%l)(%u)", "%1 %2")
	local grant = info.denarii and `+{info.denarii} 🪙 Denarii` or `+{info.aurei} 💎 Aurei`
	local sub = `{grant}\n{robuxUsd(info.robux)}`
	local row = math.floor(i / 4)
	local col = i % 4
	local btn = pill(px + col * (pw + 0.01), py + row * (ph + 0.02), pw, ph, label, sub, color, function()
		if info.id and info.id > 0 then
			-- Roblox shows its own confirmation dialog; no need to add our own.
			Remotes.event("PromptDevProduct"):FireServer(info.id)
		else
			-- Placeholder ID (0): nothing happens until you publish + add real IDs.
			Remotes.event("Notification"):FireServer()
		end
	end)
	if info.aurei then btn.TextColor3 = INK end
	i += 1
end

-- Section: Gamepasses
section(0.62, "PATRICIAN PERKS (Gamepasses)")
local gx = 0.05
local gy = 0.67
local gw = 0.43
local gh = 0.12
local j = 0
for key, pass in Config.GamePasses do
	local row = math.floor(j / 2)
	local col = j % 2
	local perks = pass.perks
	local subParts = {}
	if perks.denariiBoost then table.insert(subParts, `{perks.denariiBoost}x Denarii`) end
	if perks.xpBoost then table.insert(subParts, `{perks.xpBoost}x XP`) end
	if perks.dailyAurei then table.insert(subParts, `+{perks.dailyAurei} Aurei daily`) end
	if perks.extraLoadout then table.insert(subParts, `Extra loadouts`) end
	if perks.goldenSkin then table.insert(subParts, `Golden cosmetic`) end
	if perks.vipChat then table.insert(subParts, `VIP chat tag`) end
	pill(gx + col * (gw + 0.02), gy + row * (gh + 0.02), gw, gh,
		key:gsub("(%l)(%u)", "%1 %2"),
		table.concat(subParts, " • "),
		col == 0 and CRIMSON or INK,
		function()
			if pass.id and pass.id > 0 then
				Remotes.event("PromptGamePass"):FireServer(pass.id)
			end
		end)
	j += 1
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.B then
		root.Visible = not root.Visible
	end
end)

local ProximityPromptService = game:GetService("ProximityPromptService")
ProximityPromptService.PromptTriggered:Connect(function(prompt, _player)
	if prompt.Name == "ShopPrompt" then
		root.Visible = true
	end
end)

Remotes.event("DailyRewardResult").OnClientEvent:Connect(function(payload)
	-- Notification handler will display the result text.
end)

return {}
