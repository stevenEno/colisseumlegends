--!strict
-- Armory: see what you own, what's equipped, and click to equip/buy.
-- Layout: top "EQUIPPED" banner, two scrolling columns (Weapons / Armor),
-- close X in the corner, single-click to equip owned items (no Save button).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local GOLD = Color3.fromRGB(212, 175, 55)
local PARCHMENT = Color3.fromRGB(232, 215, 178)
local INK = Color3.fromRGB(45, 30, 15)
local CRIMSON = Color3.fromRGB(140, 25, 30)
local GREEN_OWNED = Color3.fromRGB(50, 120, 50)

-- Emoji "icons" for each item id. Roblox has no easy native item-icon system
-- without uploading images, so we use unicode glyphs as stand-ins.
local WEAPON_ICONS: { [string]: string } = {
	gladius = "⚔",  spatha = "⚔",   pugio = "🗡",   sica = "🗡",
	trident = "🔱", hoplon_spear = "🛡",
	pilum = "🎯",   plumbata = "🎯",
	hunting_bow = "🏹", composite_bow = "🏹", odyssean_bow = "🏹",
	flail = "⛓",
	emperors_blade = "👑", hades_warglaive = "💀",
}
local ARMOR_ICONS: { [string]: string } = {
	tunic = "👕", subarmalis = "🧥",
	lorica_hamata = "🛡", lorica_segmentata = "🛡",
	bronze_panoply = "⚜", champion_plate = "👑",
	ithacan_kingsmail = "👑", helios_aegis = "☀",
}

local function iconFor(item, kind: string): string
	local id = item.id
	if kind == "weapon" then return WEAPON_ICONS[id] or "⚔" end
	return ARMOR_ICONS[id] or "🛡"
end

local screen = Instance.new("ScreenGui")
screen.Name = "LoadoutUI"
screen.ResetOnSpawn = false
screen.Parent = playerGui

local root = Instance.new("Frame")
root.Visible = false
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromScale(0.85, 0.85)
root.BackgroundColor3 = PARCHMENT
root.Parent = screen

local stroke = Instance.new("UIStroke")
stroke.Color = GOLD
stroke.Thickness = 3
stroke.Parent = root

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = root

-- ---- Title -------------------------------------------------------------

local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.fromScale(1, 0.07)
title.Position = UDim2.fromScale(0, 0.01)
title.Font = Enum.Font.Antique
title.Text = "ARMORY"
title.TextColor3 = CRIMSON
title.TextScaled = true
title.Parent = root

-- Close X — positioned well inside the modal so the panel's UIStroke doesn't
-- clip it. High ZIndex so it sits on top of any inner element.
local closeBtn = Instance.new("TextButton")
closeBtn.AnchorPoint = Vector2.new(1, 0)
closeBtn.Position = UDim2.new(1, -20, 0, 20)
closeBtn.Size = UDim2.new(0, 44, 0, 44)
closeBtn.BackgroundColor3 = CRIMSON
closeBtn.Font = Enum.Font.Antique
closeBtn.TextColor3 = GOLD
closeBtn.TextScaled = true
closeBtn.Text = "✕"
closeBtn.AutoButtonColor = true
closeBtn.ZIndex = 100
closeBtn.Parent = root
local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 6)
closeCorner.Parent = closeBtn
local closeStroke = Instance.new("UIStroke")
closeStroke.Color = GOLD
closeStroke.Thickness = 2
closeStroke.Parent = closeBtn
closeBtn.MouseButton1Click:Connect(function()
	root.Visible = false
end)

-- ---- Equipped banner ---------------------------------------------------

local banner = Instance.new("Frame")
banner.BackgroundColor3 = INK
banner.Position = UDim2.fromScale(0.02, 0.09)
banner.Size = UDim2.fromScale(0.96, 0.13)
banner.Parent = root
local bannerStroke = Instance.new("UIStroke")
bannerStroke.Color = GOLD
bannerStroke.Thickness = 2
bannerStroke.Parent = banner
local bannerCorner = Instance.new("UICorner")
bannerCorner.CornerRadius = UDim.new(0, 6)
bannerCorner.Parent = banner

local bannerHeader = Instance.new("TextLabel")
bannerHeader.BackgroundTransparency = 1
bannerHeader.Position = UDim2.fromScale(0.02, 0.05)
bannerHeader.Size = UDim2.fromScale(0.96, 0.25)
bannerHeader.Font = Enum.Font.Antique
bannerHeader.TextColor3 = GOLD
bannerHeader.TextScaled = true
bannerHeader.TextXAlignment = Enum.TextXAlignment.Left
bannerHeader.Text = "EQUIPPED"
bannerHeader.Parent = banner

-- Equipped weapon (left half) + armor (right half)
local function bannerSlot(parent, posX: number, slotName: string)
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromScale(posX, 0.32)
	frame.Size = UDim2.fromScale(0.46, 0.65)
	frame.Parent = parent

	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0, 0)
	icon.Size = UDim2.fromScale(0.18, 1)
	icon.Font = Enum.Font.Antique
	icon.TextColor3 = GOLD
	icon.TextScaled = true
	icon.Parent = frame

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromScale(0.2, 0)
	label.Size = UDim2.fromScale(0.78, 1)
	label.Font = Enum.Font.Antique
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = `{slotName}: —`
	label.Parent = frame

	return icon, label
end

local equippedWeaponIcon, equippedWeaponLabel = bannerSlot(banner, 0.02, "Weapon")
local equippedArmorIcon, equippedArmorLabel  = bannerSlot(banner, 0.52, "Armor")

-- ---- Item columns ------------------------------------------------------

local function makePanel(title: string, posX: number)
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0, 0)
	panel.Position = UDim2.fromScale(posX, 0.24)
	panel.Size = UDim2.fromScale(0.48, 0.74)
	panel.BackgroundColor3 = Color3.fromRGB(240, 225, 195)
	panel.Parent = root

	local pStroke = Instance.new("UIStroke")
	pStroke.Color = INK
	pStroke.Thickness = 1
	pStroke.Parent = panel

	local pTitle = Instance.new("TextLabel")
	pTitle.BackgroundTransparency = 1
	pTitle.Size = UDim2.fromScale(1, 0.07)
	pTitle.Font = Enum.Font.Antique
	pTitle.TextColor3 = INK
	pTitle.TextScaled = true
	pTitle.Text = title
	pTitle.Parent = panel

	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromScale(0, 0.08)
	list.Size = UDim2.fromScale(1, 0.92)
	list.ScrollBarThickness = 6
	list.CanvasSize = UDim2.fromScale(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	return panel, list
end

local weaponPanel, weaponList = makePanel("Weapons", 0.02)
local armorPanel,  armorList  = makePanel("Armor",   0.50)

local function rarityColor(rarity: string): Color3
	if rarity == "Common"    then return Color3.fromRGB(180, 180, 180) end
	if rarity == "Rare"      then return Color3.fromRGB(80, 140, 255) end
	if rarity == "Epic"      then return Color3.fromRGB(180, 80, 255) end
	if rarity == "Legendary" then return Color3.fromRGB(255, 160, 60) end
	if rarity == "Mythic"    then return Color3.fromRGB(255, 60, 100) end
	return INK
end

local function itemRow(parent: ScrollingFrame, item, kind: string,
	owned: boolean, equipped: boolean, rankOk: boolean, currentRank: number,
	onClick: () -> ())
	local row = Instance.new("TextButton")
	row.BackgroundColor3 = equipped and Color3.fromRGB(220, 235, 210)
		or owned and Color3.fromRGB(245, 235, 210)
		or Color3.fromRGB(210, 200, 180)
	row.Size = UDim2.new(1, -10, 0, 72)
	row.Font = Enum.Font.Antique
	row.AutoButtonColor = true
	row.Text = ""
	row.Parent = parent

	local rStroke = Instance.new("UIStroke")
	rStroke.Color = equipped and GREEN_OWNED or rarityColor(item.rarity)
	rStroke.Thickness = equipped and 3 or 2
	rStroke.Parent = row

	-- Icon (left, large)
	local icon = Instance.new("TextLabel")
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0.01, 0.05)
	icon.Size = UDim2.new(0, 56, 0, 56)
	icon.Font = Enum.Font.Antique
	icon.TextColor3 = rarityColor(item.rarity)
	icon.TextScaled = true
	icon.Text = iconFor(item, kind)
	icon.Parent = row

	-- Name
	local nameLbl = Instance.new("TextLabel")
	nameLbl.BackgroundTransparency = 1
	nameLbl.Position = UDim2.new(0, 64, 0, 4)
	nameLbl.Size = UDim2.new(1, -160, 0, 30)
	nameLbl.Font = Enum.Font.Antique
	nameLbl.TextColor3 = INK
	nameLbl.TextXAlignment = Enum.TextXAlignment.Left
	nameLbl.TextScaled = true
	nameLbl.Text = item.name
	nameLbl.Parent = row

	-- Stats
	local statsLbl = Instance.new("TextLabel")
	statsLbl.BackgroundTransparency = 1
	statsLbl.Position = UDim2.new(0, 64, 0, 38)
	statsLbl.Size = UDim2.new(1, -160, 0, 30)
	statsLbl.Font = Enum.Font.Antique
	statsLbl.TextColor3 = INK
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.TextScaled = true
	if item.damage then
		statsLbl.Text = `DMG {item.damage} • SPD {item.speed} • RNG {item.range}`
	else
		statsLbl.Text = `+HP {item.healthBonus} • DR {math.floor(item.damageReduction*100)}%`
	end
	statsLbl.Parent = row

	-- Right column: status pill. Larger so price + USD breakdown is legible.
	local priceFrame = Instance.new("Frame")
	priceFrame.BackgroundTransparency = 1
	priceFrame.AnchorPoint = Vector2.new(1, 0.5)
	priceFrame.Position = UDim2.new(1, -10, 0.5, 0)
	priceFrame.Size = UDim2.new(0, 130, 0, 60)
	priceFrame.Parent = row

	local priceMain = Instance.new("TextLabel")
	priceMain.BackgroundTransparency = 1
	priceMain.Position = UDim2.fromScale(0, 0)
	priceMain.Size = UDim2.fromScale(1, 0.6)
	priceMain.Font = Enum.Font.Antique
	priceMain.TextXAlignment = Enum.TextXAlignment.Right
	priceMain.TextScaled = true
	priceMain.Parent = priceFrame

	local priceSub = Instance.new("TextLabel")
	priceSub.BackgroundTransparency = 1
	priceSub.Position = UDim2.fromScale(0, 0.62)
	priceSub.Size = UDim2.fromScale(1, 0.35)
	priceSub.Font = Enum.Font.Antique
	priceSub.TextXAlignment = Enum.TextXAlignment.Right
	priceSub.TextScaled = true
	priceSub.Parent = priceFrame

	-- Rough USD estimate for Robux: Roblox's consumer rate is ~$0.012/Robux
	-- (1,000 Robux ≈ $9.99). Display uses 2-decimal floor.
	local function robuxToUsd(robux: number): string
		local usd = robux * 0.01
		return string.format("≈ $%.2f USD", usd)
	end

	if equipped then
		priceMain.Text = "EQUIPPED"
		priceMain.TextColor3 = GREEN_OWNED
		priceSub.Text = ""
	elseif owned then
		priceMain.Text = "OWNED"
		priceMain.TextColor3 = GREEN_OWNED
		priceSub.Text = "Tap to equip"
		priceSub.TextColor3 = Color3.fromRGB(120, 120, 120)
	elseif not rankOk then
		priceMain.Text = `🔒 RANK {item.unlockRank}`
		priceMain.TextColor3 = Color3.fromRGB(180, 180, 180)
		priceSub.Text = `(you are rank {currentRank})`
		priceSub.TextColor3 = Color3.fromRGB(140, 140, 140)
	elseif item.priceDenarii and item.priceDenarii > 0 then
		priceMain.Text = `🪙 {item.priceDenarii}`
		priceMain.TextColor3 = CRIMSON
		priceSub.Text = "Denarii"
		priceSub.TextColor3 = CRIMSON
	elseif item.priceAurei then
		priceMain.Text = `💎 {item.priceAurei}`
		priceMain.TextColor3 = GOLD
		priceSub.Text = "Aurei"
		priceSub.TextColor3 = GOLD
	elseif item.priceRobux then
		priceMain.Text = `R$ {item.priceRobux}`
		priceMain.TextColor3 = Color3.fromRGB(50, 180, 90)
		priceSub.Text = robuxToUsd(item.priceRobux)
		priceSub.TextColor3 = Color3.fromRGB(100, 140, 100)
	else
		priceMain.Text = ""
		priceSub.Text = ""
	end

	row.MouseButton1Click:Connect(onClick)
end

-- ---- Confirmation popup for in-game-currency purchases ----------------
-- Roblox handles Robux confirmations internally, so we only intercept
-- Denarii/Aurei buys.

local function confirmPurchase(item, kind: string, onConfirm: () -> ())
	-- Only Denarii or Aurei items need the confirmation. Robux items just
	-- call the server which triggers Roblox's native prompt.
	local needsLocalConfirm = (item.priceDenarii and item.priceDenarii > 0)
		or (item.priceAurei and item.priceAurei > 0)
	if not needsLocalConfirm then
		onConfirm()
		return
	end

	-- Build a centered modal on top of the armory.
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.45
	dim.ZIndex = 200
	dim.Parent = root

	local modal = Instance.new("Frame")
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	modal.Position = UDim2.fromScale(0.5, 0.5)
	modal.Size = UDim2.fromScale(0.5, 0.4)
	modal.BackgroundColor3 = PARCHMENT
	modal.ZIndex = 201
	modal.Parent = dim
	local mC = Instance.new("UICorner")
	mC.CornerRadius = UDim.new(0, 8)
	mC.Parent = modal
	local mS = Instance.new("UIStroke")
	mS.Color = GOLD
	mS.Thickness = 3
	mS.Parent = modal

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromScale(0.05, 0.08)
	title.Size = UDim2.fromScale(0.9, 0.15)
	title.Font = Enum.Font.Antique
	title.TextColor3 = CRIMSON
	title.TextScaled = true
	title.Text = "CONFIRM PURCHASE"
	title.ZIndex = 202
	title.Parent = modal

	local body = Instance.new("TextLabel")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromScale(0.05, 0.27)
	body.Size = UDim2.fromScale(0.9, 0.22)
	body.Font = Enum.Font.Antique
	body.TextColor3 = INK
	body.TextScaled = true
	body.TextWrapped = true
	body.Text = `Purchase {item.name}?`
	body.ZIndex = 202
	body.Parent = modal

	local cost = Instance.new("TextLabel")
	cost.BackgroundTransparency = 1
	cost.Position = UDim2.fromScale(0.05, 0.5)
	cost.Size = UDim2.fromScale(0.9, 0.15)
	cost.Font = Enum.Font.Antique
	cost.TextScaled = true
	cost.ZIndex = 202
	if item.priceDenarii and item.priceDenarii > 0 then
		cost.Text = `Cost: 🪙 {item.priceDenarii} Denarii`
		cost.TextColor3 = CRIMSON
	else
		cost.Text = `Cost: 💎 {item.priceAurei} Aurei`
		cost.TextColor3 = GOLD
	end
	cost.Parent = modal

	-- Confirm + Cancel buttons
	local function btn(text: string, color: Color3, posX: number, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(0, 1)
		b.Position = UDim2.fromScale(posX, 0.95)
		b.Size = UDim2.fromScale(0.4, 0.18)
		b.BackgroundColor3 = color
		b.Font = Enum.Font.Antique
		b.TextColor3 = GOLD
		b.TextScaled = true
		b.Text = text
		b.ZIndex = 203
		b.Parent = modal
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = b
		b.MouseButton1Click:Connect(onClick)
		return b
	end

	btn("CANCEL", INK, 0.07, function()
		dim:Destroy()
	end)
	btn("CONFIRM ⚔", CRIMSON, 0.53, function()
		dim:Destroy()
		onConfirm()
	end)
end

local function findById(catalog, id: string)
	for _, item in catalog do
		if item.id == id then return item end
	end
	return nil
end

local function refreshEquippedBanner()
	local data = _G.ColosseumClient
	if not data or not data.profile or not data.catalog then return end
	local lo = data.profile.loadouts[data.profile.activeLoadout]
	if not lo then return end
	local wItem = findById(data.catalog.weapons, lo.weaponId)
	local aItem = findById(data.catalog.armor, lo.armorId)
	if wItem then
		equippedWeaponIcon.Text = iconFor(wItem, "weapon")
		equippedWeaponLabel.Text = `Weapon: {wItem.name}`
	end
	if aItem then
		equippedArmorIcon.Text = iconFor(aItem, "armor")
		equippedArmorLabel.Text = `Armor: {aItem.name}`
	end
end

local function rebuild()
	for _, c in weaponList:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	for _, c in armorList:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local data = _G.ColosseumClient
	if not data or not data.catalog or not data.profile then return end
	refreshEquippedBanner()

	local activeLoadout = data.profile.loadouts[data.profile.activeLoadout]
	local equippedW = activeLoadout and activeLoadout.weaponId
	local equippedA = activeLoadout and activeLoadout.armorId
	local currentRank = data.profile.rank or 1

	for _, w in data.catalog.weapons do
		local owned = data.profile.weapons[w.id] == true
		local equipped = owned and equippedW == w.id
		local rankOk = currentRank >= (w.unlockRank or 0)
		itemRow(weaponList, w, "weapon", owned, equipped, rankOk, currentRank, function()
			if owned then
				Remotes.event("SetLoadout"):FireServer(1, {
					name = "Primary",
					weaponId = w.id,
					armorId = equippedA or "tunic",
				})
			elseif not rankOk then
				-- Just bounce — the row already shows the rank requirement
				return
			else
				confirmPurchase(w, "weapon", function()
					Remotes.event("PurchaseItem"):FireServer("weapon", w.id)
				end)
			end
		end)
	end
	for _, a in data.catalog.armor do
		local owned = data.profile.armor[a.id] == true
		local equipped = owned and equippedA == a.id
		local rankOk = currentRank >= (a.unlockRank or 0)
		itemRow(armorList, a, "armor", owned, equipped, rankOk, currentRank, function()
			if owned then
				Remotes.event("SetLoadout"):FireServer(1, {
					name = "Primary",
					weaponId = equippedW or "gladius",
					armorId = a.id,
				})
			elseif not rankOk then
				return
			else
				confirmPurchase(a, "armor", function()
					Remotes.event("PurchaseItem"):FireServer("armor", a.id)
				end)
			end
		end)
	end
end

-- ---- Event wiring ------------------------------------------------------

Remotes.event("PurchaseResult").OnClientEvent:Connect(function(payload)
	if payload and not payload.ok and payload.msg then
		-- Local toast inside the armory window so player sees why it failed.
		local toast = Instance.new("TextLabel")
		toast.AnchorPoint = Vector2.new(0.5, 1)
		toast.Position = UDim2.fromScale(0.5, 0.94)
		toast.Size = UDim2.fromScale(0.5, 0.06)
		toast.BackgroundColor3 = CRIMSON
		toast.BackgroundTransparency = 0.1
		toast.Font = Enum.Font.Antique
		toast.TextColor3 = GOLD
		toast.TextScaled = true
		toast.Text = `❌ {payload.msg}`
		toast.ZIndex = 50
		toast.Parent = root
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 6)
		c.Parent = toast
		task.delay(3, function()
			if toast.Parent then toast:Destroy() end
		end)
	end
	task.wait(0.1)
	rebuild()
end)
Remotes.event("InventoryUpdate").OnClientEvent:Connect(function()
	rebuild()
end)
Remotes.event("LoadoutSynced").OnClientEvent:Connect(function()
	rebuild()
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == Enum.KeyCode.L then
		root.Visible = not root.Visible
		if root.Visible then rebuild() end
	end
end)

local ProximityPromptService = game:GetService("ProximityPromptService")
ProximityPromptService.PromptTriggered:Connect(function(prompt, _player)
	if prompt.Name == "ArmoryPrompt" then
		root.Visible = true
		rebuild()
	end
end)

task.spawn(function()
	task.wait(1)
	rebuild()
end)

return {}
