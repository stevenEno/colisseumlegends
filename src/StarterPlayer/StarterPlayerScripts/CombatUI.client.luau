--!strict
-- Combat HUD: health bar, currencies, rank, kill feed, notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config  = require(Shared.Config)
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local function playSound(id: string, volume: number?)
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume or 0.6
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function() s:Destroy() end)
	task.delay(3, function() if s.Parent then s:Destroy() end end)
end

-- ---- Camera shake (AoT-style) ----
local camera = Workspace.CurrentCamera
local shakeIntensity = 0
local function shake(intensity: number)
	shakeIntensity = math.max(shakeIntensity, intensity)
end
game:GetService("RunService").RenderStepped:Connect(function(dt)
	if shakeIntensity > 0.01 then
		local jitter = CFrame.new(
			(math.random() - 0.5) * shakeIntensity,
			(math.random() - 0.5) * shakeIntensity,
			0
		) * CFrame.Angles(
			(math.random() - 0.5) * shakeIntensity * 0.02,
			(math.random() - 0.5) * shakeIntensity * 0.02,
			(math.random() - 0.5) * shakeIntensity * 0.02
		)
		camera.CFrame = camera.CFrame * jitter
		shakeIntensity = shakeIntensity * math.max(0, 1 - dt * 8)
	end
end)

-- ---- Brief hit-stop / slow-mo on a landed hit ----
-- We do this client-side by setting Workspace.Gravity high and back, OR by
-- tweening camera FOV. Cheapest is a quick FOV punch — no physics side effects.
local function hitStop(intensity: number)
	local original = camera.FieldOfView
	TweenService:Create(camera, TweenInfo.new(0.05, Enum.EasingStyle.Quad), { FieldOfView = original - intensity }):Play()
	task.delay(0.08, function()
		TweenService:Create(camera, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { FieldOfView = original }):Play()
	end)
end

-- Spawn a floating damage-number above the victim. Color and size depend on
-- the damage amount (white/small for small, gold/big for big).
local function spawnDamageNumber(model: Model, amount: number)
	local anchor = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		or model:FindFirstChildWhichIsA("BasePart")
	if not anchor or not anchor:IsA("BasePart") then return end
	-- Create a small invisible part above the victim that the BillboardGui follows.
	local marker = Instance.new("Part")
	marker.Size = Vector3.new(0.1, 0.1, 0.1)
	marker.Anchored = true
	marker.CanCollide = false
	marker.Transparency = 1
	marker.CFrame = anchor.CFrame * CFrame.new((math.random() - 0.5) * 2, 3, (math.random() - 0.5) * 2)
	marker.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 80, 0, 40)
	bb.AlwaysOnTop = true
	bb.Parent = marker

	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.Antique
	lbl.TextScaled = true
	lbl.TextStrokeTransparency = 0.2
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	-- Color by damage tier
	if amount >= 40 then
		lbl.TextColor3 = Color3.fromRGB(255, 220, 70) -- gold for big hits
		bb.Size = UDim2.new(0, 110, 0, 55)
	elseif amount >= 20 then
		lbl.TextColor3 = Color3.fromRGB(255, 140, 70) -- orange for medium
	else
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255) -- white for small
	end
	lbl.Text = `-{amount}`
	lbl.Parent = bb

	-- Tween: rise + fade
	local startCFrame = marker.CFrame
	local endCFrame = startCFrame * CFrame.new(0, 5, 0)
	TweenService:Create(marker, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = endCFrame }):Play()
	TweenService:Create(lbl, TweenInfo.new(0.9, Enum.EasingStyle.Linear),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	game:GetService("Debris"):AddItem(marker, 1)
end

-- Flash a red Highlight on the victim's model for 0.2s.
local function flashRed(model: Model)
	if not model or not model:IsA("Model") then return end
	local existing = model:FindFirstChild("HitFlash")
	if existing then return end -- already flashing
	local hi = Instance.new("Highlight")
	hi.Name = "HitFlash"
	hi.FillColor = Color3.fromRGB(255, 50, 50)
	hi.FillTransparency = 0.4
	hi.OutlineColor = Color3.fromRGB(255, 220, 220)
	hi.OutlineTransparency = 0
	hi.Parent = model
	task.delay(0.22, function()
		if hi and hi.Parent then hi:Destroy() end
	end)
end

local function spawnHitParticle(position: Vector3)
	-- Burst of small parts that fade. Cheap, no asset dependency.
	for _ = 1, 4 do
		local p = Instance.new("Part")
		p.Size = Vector3.new(0.4, 0.4, 0.4)
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(220, 60, 60)
		p.Anchored = false
		p.CanCollide = false
		p.Massless = true
		p.Position = position + Vector3.new((math.random()-0.5)*2, 1, (math.random()-0.5)*2)
		p.Velocity = Vector3.new((math.random()-0.5)*15, math.random()*10+5, (math.random()-0.5)*15)
		p.Parent = Workspace
		game:GetService("Debris"):AddItem(p, 0.6)
	end
end

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local INK = Color3.fromRGB(45, 30, 15)
local CRIMSON = Color3.fromRGB(140, 25, 30)
local HP_GREEN = Color3.fromRGB(80, 160, 70)

local screen = Instance.new("ScreenGui")
screen.Name = "CombatUI"
screen.ResetOnSpawn = false
screen.IgnoreGuiInset = true
screen.Parent = playerGui

-- ---- Health bar (bottom center; raised on touch devices to clear mobile buttons) ----
local UserInputService = game:GetService("UserInputService")
local IS_TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local hpFrame = Instance.new("Frame")
hpFrame.AnchorPoint = Vector2.new(0.5, 1)
hpFrame.Position = IS_TOUCH and UDim2.fromScale(0.5, 0.82) or UDim2.fromScale(0.5, 0.95)
hpFrame.Size = UDim2.fromScale(0.4, 0.04)
hpFrame.BackgroundColor3 = INK
hpFrame.Parent = screen

local hpStroke = Instance.new("UIStroke")
hpStroke.Color = GOLD
hpStroke.Thickness = 2
hpStroke.Parent = hpFrame

local hpFill = Instance.new("Frame")
hpFill.Size = UDim2.fromScale(1, 1)
hpFill.BackgroundColor3 = HP_GREEN
hpFill.BorderSizePixel = 0
hpFill.Parent = hpFrame

local hpLabel = Instance.new("TextLabel")
hpLabel.BackgroundTransparency = 1
hpLabel.Size = UDim2.fromScale(1, 1)
hpLabel.Font = Enum.Font.Antique
hpLabel.TextColor3 = Color3.new(1,1,1)
hpLabel.TextStrokeTransparency = 0
hpLabel.TextScaled = true
hpLabel.Text = "100 / 100"
hpLabel.Parent = hpFrame

-- ---- Top bar (currencies + rank) ----
local topBar = Instance.new("Frame")
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.fromScale(0.5, 0.01)
topBar.Size = UDim2.fromScale(0.45, 0.05)
topBar.BackgroundColor3 = INK
topBar.BackgroundTransparency = 0.25
topBar.Parent = screen

local topStroke = Instance.new("UIStroke")
topStroke.Color = GOLD
topStroke.Thickness = 1
topStroke.Parent = topBar

local topLabel = Instance.new("TextLabel")
topLabel.BackgroundTransparency = 1
topLabel.Size = UDim2.fromScale(1, 1)
topLabel.Font = Enum.Font.Antique
topLabel.TextColor3 = GOLD
topLabel.TextScaled = true
topLabel.Text = "Rank 1   •   D 0   •   A 0"
topLabel.Parent = topBar

local function refreshTopBar()
	local p = _G.ColosseumClient and _G.ColosseumClient.profile
	if not p then return end
	topLabel.Text = string.format(
		"Rank %d   •   %d Denarii   •   %d Aurei",
		p.rank or 1, p.denarii or 0, p.aurei or 0
	)
end

-- ---- Equipped HUD panel (top center, under the rank bar) ----
local equippedHud = Instance.new("Frame")
equippedHud.AnchorPoint = Vector2.new(0.5, 0)
equippedHud.Position = UDim2.fromScale(0.5, 0.065)
equippedHud.Size = UDim2.fromScale(0.32, 0.045)
equippedHud.BackgroundColor3 = INK
equippedHud.BackgroundTransparency = 0.35
equippedHud.Parent = screen
local equippedCorner = Instance.new("UICorner")
equippedCorner.CornerRadius = UDim.new(0, 4)
equippedCorner.Parent = equippedHud
local equippedStroke = Instance.new("UIStroke")
equippedStroke.Color = GOLD
equippedStroke.Thickness = 1
equippedStroke.Parent = equippedHud

-- Two columns: weapon (left) + armor (right)
local function hudSlot(parent: Frame, posX: number)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Position = UDim2.fromScale(posX, 0)
	f.Size = UDim2.fromScale(0.5, 1)
	f.Parent = parent
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0.05, 0.1)
	icon.Size = UDim2.fromScale(0.18, 0.8)
	icon.Font = Enum.Font.Antique
	icon.TextColor3 = GOLD
	icon.TextScaled = true
	icon.Text = "⚔"
	icon.Parent = f
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Position = UDim2.fromScale(0.25, 0.1)
	lbl.Size = UDim2.fromScale(0.7, 0.8)
	lbl.Font = Enum.Font.Antique
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Text = "—"
	lbl.Parent = f
	return icon, lbl
end
local hudWeaponIcon, hudWeaponLabel = hudSlot(equippedHud, 0)
local hudArmorIcon, hudArmorLabel = hudSlot(equippedHud, 0.5)

local WEAPON_ICONS = {
	gladius = "⚔",  spatha = "⚔",   pugio = "🗡",   sica = "🗡",
	trident = "🔱", hoplon_spear = "🛡",
	pilum = "🎯",   plumbata = "🎯",
	hunting_bow = "🏹", composite_bow = "🏹", odyssean_bow = "🏹",
	flail = "⛓",
	emperors_blade = "👑", hades_warglaive = "💀",
}
local ARMOR_ICONS = {
	tunic = "👕", subarmalis = "🧥",
	lorica_hamata = "🛡", lorica_segmentata = "🛡",
	bronze_panoply = "⚜", champion_plate = "👑",
	ithacan_kingsmail = "👑", helios_aegis = "☀",
}

local function findCatalogItem(list, id)
	for _, it in list do if it.id == id then return it end end
	return nil
end

local function refreshEquippedHud()
	local data = _G.ColosseumClient
	if not data or not data.profile or not data.catalog then return end
	local lo = data.profile.loadouts[data.profile.activeLoadout]
	if not lo then return end
	local w = findCatalogItem(data.catalog.weapons, lo.weaponId)
	local a = findCatalogItem(data.catalog.armor, lo.armorId)
	if w then
		hudWeaponIcon.Text = WEAPON_ICONS[w.id] or "⚔"
		hudWeaponLabel.Text = w.name
	end
	if a then
		hudArmorIcon.Text = ARMOR_ICONS[a.id] or "🛡"
		hudArmorLabel.Text = a.name
	end
end

Remotes.event("InventoryUpdate").OnClientEvent:Connect(refreshEquippedHud)
Remotes.event("LoadoutSynced").OnClientEvent:Connect(refreshEquippedHud)
task.spawn(function() task.wait(1.2); refreshEquippedHud() end)

-- ---- Notifications (top right) ----
local notifyHolder = Instance.new("Frame")
notifyHolder.AnchorPoint = Vector2.new(1, 0)
notifyHolder.Position = UDim2.fromScale(0.99, 0.08)
notifyHolder.Size = UDim2.fromScale(0.22, 0.5)
notifyHolder.BackgroundTransparency = 1
notifyHolder.Parent = screen

local notifyLayout = Instance.new("UIListLayout")
notifyLayout.Padding = UDim.new(0, 4)
notifyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
notifyLayout.Parent = notifyHolder

local function pushNotification(text: string, kind: string?)
	local n = Instance.new("TextLabel")
	n.BackgroundColor3 = (kind == "error" and CRIMSON) or (kind == "level" and GOLD) or INK
	n.BackgroundTransparency = 0.15
	n.Size = UDim2.new(1, 0, 0, 30)
	n.Font = Enum.Font.Antique
	n.TextColor3 = (kind == "level") and INK or Color3.new(1,1,1)
	n.TextScaled = true
	n.Text = " " .. text .. " "
	n.Parent = notifyHolder
	task.spawn(function()
		task.wait(4)
		local fade = TweenService:Create(n, TweenInfo.new(0.5), { TextTransparency = 1, BackgroundTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		n:Destroy()
	end)
end

-- ---- Leave Match button (top right, only during active match) ----
local leaveBtn = Instance.new("TextButton")
leaveBtn.AnchorPoint = Vector2.new(1, 0)
leaveBtn.Position = UDim2.fromScale(0.99, 0.01)
leaveBtn.Size = UDim2.fromScale(0.1, 0.05)
leaveBtn.BackgroundColor3 = CRIMSON
leaveBtn.Font = Enum.Font.Antique
leaveBtn.TextColor3 = GOLD
leaveBtn.TextScaled = true
leaveBtn.Text = "LEAVE"
leaveBtn.Visible = false
leaveBtn.Parent = screen
local leaveCorner = Instance.new("UICorner")
leaveCorner.CornerRadius = UDim.new(0, 4)
leaveCorner.Parent = leaveBtn

leaveBtn.MouseButton1Click:Connect(function()
	Remotes.event("LeaveMatch"):FireServer()
end)

Remotes.event("MatchStart").OnClientEvent:Connect(function() leaveBtn.Visible = true end)
Remotes.event("MatchEnd").OnClientEvent:Connect(function() leaveBtn.Visible = false end)

-- ---- Kill feed (top left) ----
local killFeed = Instance.new("Frame")
killFeed.AnchorPoint = Vector2.new(0, 0)
killFeed.Position = UDim2.fromScale(0.01, 0.08)
killFeed.Size = UDim2.fromScale(0.25, 0.3)
killFeed.BackgroundTransparency = 1
killFeed.Parent = screen

local killLayout = Instance.new("UIListLayout")
killLayout.Padding = UDim.new(0, 2)
killLayout.Parent = killFeed

local function pushKill(payload)
	local row = Instance.new("TextLabel")
	row.BackgroundColor3 = INK
	row.BackgroundTransparency = 0.3
	row.Size = UDim2.new(1, 0, 0, 24)
	row.Font = Enum.Font.Antique
	row.TextColor3 = GOLD
	row.TextScaled = true
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.Text = ` {payload.attackerName}  ⚔  {payload.victimName} `
	row.Parent = killFeed
	task.spawn(function()
		task.wait(5)
		row:Destroy()
	end)
end

-- ---- Wire to remotes ----
Remotes.event("HealthUpdate").OnClientEvent:Connect(function(payload)
	local h = math.clamp((payload.health or 0) / math.max(1, payload.maxHealth or 1), 0, 1)
	TweenService:Create(hpFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(h, 1) }):Play()
	hpLabel.Text = string.format("%d / %d", math.floor(payload.health or 0), math.floor(payload.maxHealth or 0))
	if h < 0.3 then hpFill.BackgroundColor3 = CRIMSON
	elseif h < 0.6 then hpFill.BackgroundColor3 = Color3.fromRGB(220, 180, 70)
	else hpFill.BackgroundColor3 = HP_GREEN end
end)

Remotes.event("CurrencyUpdate").OnClientEvent:Connect(refreshTopBar)
Remotes.event("CareerProgress").OnClientEvent:Connect(refreshTopBar)
-- Elimination overlay: shown when a notification with kind="elimination" arrives.
-- Hidden when the match ends.
local elimOverlay: Frame? = nil
local function showElimination(text: string)
	if elimOverlay then return end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BackgroundTransparency = 0.55
	f.ZIndex = 5
	f.Parent = screen
	local lbl = Instance.new("TextLabel")
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.45)
	lbl.Size = UDim2.fromScale(0.8, 0.15)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.Garamond
	lbl.TextColor3 = CRIMSON
	lbl.TextScaled = true
	lbl.TextStrokeTransparency = 0.4
	lbl.Text = "ELIMINATED"
	lbl.ZIndex = 6
	lbl.Parent = f
	local sub = Instance.new("TextLabel")
	sub.AnchorPoint = Vector2.new(0.5, 0)
	sub.Position = UDim2.fromScale(0.5, 0.58)
	sub.Size = UDim2.fromScale(0.8, 0.06)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Garamond
	sub.TextColor3 = GOLD
	sub.TextScaled = true
	sub.Text = text
	sub.ZIndex = 6
	sub.Parent = f
	elimOverlay = f
end
local function hideElimination()
	if elimOverlay then elimOverlay:Destroy(); elimOverlay = nil end
end
Remotes.event("MatchEnd").OnClientEvent:Connect(hideElimination)

Remotes.event("Notification").OnClientEvent:Connect(function(payload)
	if payload.kind == "elimination" then
		showElimination(payload.text)
	else
		pushNotification(payload.text, payload.kind)
	end
end)
Remotes.event("KillFeed").OnClientEvent:Connect(pushKill)

Remotes.event("DamageApplied").OnClientEvent:Connect(function(payload)
	-- Find the victim model (for highlight + particle position).
	local victimModel: Model? = nil
	if payload.victimId and payload.victimId ~= 0 then
		local p = Players:GetPlayerByUserId(payload.victimId)
		victimModel = p and p.Character
	elseif payload.victimModel and payload.victimModel:IsA("Model") then
		victimModel = payload.victimModel
	end

	local victimPos: Vector3? = nil
	if victimModel then
		local hrp = victimModel:FindFirstChild("HumanoidRootPart") or victimModel.PrimaryPart
		if hrp then victimPos = (hrp :: BasePart).Position end
		flashRed(victimModel)
		-- Damage number only for hits WE land (not us getting hit, and not
		-- player-vs-player from the other side).
		if payload.attackerId == localPlayer.UserId and payload.damage then
			spawnDamageNumber(victimModel, payload.damage)
		end
	end

	if victimPos then spawnHitParticle(victimPos) end
	playSound(Config.Sounds.hit, 0.5)

	-- Hit-stop only when WE landed the hit (attacker = local player)
	if payload.attackerId == localPlayer.UserId then
		hitStop(6)
	end

	if payload.victimId == localPlayer.UserId then
		-- Took damage: camera shake + red flash
		shake(1.5)
		local flash = Instance.new("Frame")
		flash.Size = UDim2.fromScale(1, 1)
		flash.BackgroundColor3 = CRIMSON
		flash.BackgroundTransparency = 0.7
		flash.ZIndex = 0
		flash.Parent = screen
		TweenService:Create(flash, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.delay(0.4, function() flash:Destroy() end)
	end
end)

Remotes.event("KillFeed").OnClientEvent:Connect(function(_payload)
	playSound(Config.Sounds.kill, 0.4)
end)

Remotes.event("CareerProgress").OnClientEvent:Connect(function(payload)
	if payload.leveled then
		playSound(Config.Sounds.levelUp, 0.7)
	end
end)

Remotes.event("MatchStart").OnClientEvent:Connect(function()
	playSound(Config.Sounds.matchStart, 0.6)
end)

task.spawn(function() task.wait(1); refreshTopBar() end)

return {}
