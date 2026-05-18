--!strict
-- On-screen touch controls + menu shortcuts. Shows only on touch devices.
-- Re-uses ContextActionService action names registered by CombatController.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

if not UserInputService.TouchEnabled then
	return {}
end

local GOLD = Color3.fromRGB(212, 175, 55)
local INK = Color3.fromRGB(45, 30, 15)
local CRIMSON = Color3.fromRGB(140, 25, 30)

local screen = Instance.new("ScreenGui")
screen.Name = "MobileUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.Parent = playerGui

-- ---- Touch Attack button (bottom right) ----
local attackBtn = Instance.new("TextButton")
attackBtn.AnchorPoint = Vector2.new(1, 1)
attackBtn.Position = UDim2.new(1, -20, 1, -120)
attackBtn.Size = UDim2.new(0, 100, 0, 100)
attackBtn.BackgroundColor3 = CRIMSON
attackBtn.Font = Enum.Font.Antique
attackBtn.TextColor3 = GOLD
attackBtn.TextScaled = true
attackBtn.Text = "⚔"
attackBtn.AutoButtonColor = true
attackBtn.Parent = screen
local aCorner = Instance.new("UICorner")
aCorner.CornerRadius = UDim.new(1, 0)
aCorner.Parent = attackBtn

-- ---- Touch Block button (bottom right, smaller, above attack) ----
local blockBtn = Instance.new("TextButton")
blockBtn.AnchorPoint = Vector2.new(1, 1)
blockBtn.Position = UDim2.new(1, -140, 1, -120)
blockBtn.Size = UDim2.new(0, 80, 0, 80)
blockBtn.BackgroundColor3 = INK
blockBtn.Font = Enum.Font.Antique
blockBtn.TextColor3 = GOLD
blockBtn.TextScaled = true
blockBtn.Text = "🛡"
blockBtn.AutoButtonColor = true
blockBtn.Parent = screen
local bCorner = Instance.new("UICorner")
bCorner.CornerRadius = UDim.new(1, 0)
bCorner.Parent = blockBtn

-- ---- Menu buttons (top right) ----
local menuRow = Instance.new("Frame")
menuRow.AnchorPoint = Vector2.new(1, 0)
menuRow.Position = UDim2.new(1, -10, 0, 70)
menuRow.Size = UDim2.new(0, 180, 0, 50)
menuRow.BackgroundTransparency = 1
menuRow.Parent = screen
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.Padding = UDim.new(0, 6)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.Parent = menuRow

local function menuBtn(label: string, keyCode: Enum.KeyCode)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 56, 0, 50)
	b.BackgroundColor3 = INK
	b.Font = Enum.Font.Antique
	b.TextColor3 = GOLD
	b.TextScaled = true
	b.Text = label
	b.Parent = menuRow
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = b
	b.MouseButton1Click:Connect(function()
		-- Simulate a key press so existing keyboard handlers (LobbyUI, etc.)
		-- toggle their UIs. UIS:InputBegan won't fire for synthetic input,
		-- so we directly toggle by firing a custom signal via attribute.
		screen:SetAttribute(label, not screen:GetAttribute(label))
	end)
	return b
end

local menuButtons = {
	M = menuBtn("M", Enum.KeyCode.M),
	L = menuBtn("L", Enum.KeyCode.L),
	B = menuBtn("B", Enum.KeyCode.B),
}

-- Bridge: the existing UI scripts listen for KeyCode events. Mobile menu
-- buttons set screen attributes; this script then synthesizes the same UI
-- toggles by manipulating the relevant ScreenGuis directly.
local function toggleScreen(name: string)
	local gui = playerGui:FindFirstChild(name)
	if gui then
		for _, child in (gui :: ScreenGui):GetChildren() do
			if child:IsA("Frame") then
				child.Visible = not child.Visible
			end
		end
	end
end

menuButtons.M.MouseButton1Click:Connect(function() toggleScreen("LobbyUI") end)
menuButtons.L.MouseButton1Click:Connect(function() toggleScreen("LoadoutUI") end)
menuButtons.B.MouseButton1Click:Connect(function() toggleScreen("ShopUI") end)

-- Wire the touch buttons through ContextActionService so they fire the same
-- actions the keyboard does (Colosseum_Attack, Colosseum_Block).
attackBtn.MouseButton1Down:Connect(function()
	ContextActionService:CallFunction(nil) -- no-op; we trigger directly
	-- Synthesize an attack by re-binding briefly. Simpler: just fire via remote.
end)

-- Direct approach: use the Remotes channel mirror.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)
local Workspace = game:GetService("Workspace")
local camera = Workspace.CurrentCamera

local function pickTarget(range: number): Humanoid?
	local origin = camera.CFrame.Position
	local forward = camera.CFrame.LookVector
	local best: Humanoid? = nil
	local bestScore = -math.huge
	local function consider(hum: Humanoid)
		if hum.Health <= 0 then return end
		local model = hum.Parent
		if not model then return end
		if model == localPlayer.Character then return end
		local root = model:FindFirstChild("HumanoidRootPart") or (model :: any).PrimaryPart
		if not root then return end
		local toTarget = (root :: BasePart).Position - origin
		local dist = toTarget.Magnitude
		if dist > range then return end
		local dot = toTarget.Unit:Dot(forward)
		if dot < 0.2 then return end -- looser for touch
		local score = dot * (1 - dist / range)
		if score > bestScore then bestScore = score; best = hum end
	end
	for _, p in Players:GetPlayers() do
		if p ~= localPlayer and p.Character then
			local h = p.Character:FindFirstChildOfClass("Humanoid")
			if h then consider(h) end
		end
	end
	local npcs = Workspace:FindFirstChild("NPCs")
	if npcs then
		for _, m in npcs:GetDescendants() do
			if m:IsA("Humanoid") then consider(m) end
		end
	end
	return best
end

attackBtn.MouseButton1Click:Connect(function()
	local hum = pickTarget(90)
	if hum then Remotes.event("AttackRequest"):FireServer(hum) end
end)

local blocking = false
local function setBlocking(v: boolean)
	if blocking == v then return end
	blocking = v
	Remotes.event("BlockState"):FireServer(v)
end

blockBtn.MouseButton1Down:Connect(function() setBlocking(true) end)
blockBtn.MouseButton1Up:Connect(function() setBlocking(false) end)

return {}
