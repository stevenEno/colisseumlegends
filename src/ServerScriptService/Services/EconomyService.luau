--!strict
-- Currency, shop, dev products, gamepasses, daily rewards.
-- Engagement levers:
--   * Daily reward streak with day-7 jackpot.
--   * First-win-of-the-day bonus.
--   * Robux developer products (consumables) + gamepasses (persistent perks).
--   * VIP gamepass = 1.5x soft currency, daily Aurei drip.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config  = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local Armor   = require(Shared.Armor)
local Remotes = require(Shared.Remotes)
local Util    = require(Shared.Util)

local PlayerDataService = require(script.Parent.PlayerDataService)

local EconomyService = {}

-- ---- internal helpers --------------------------------------------------

local function vipMultiplier(profile): number
	if profile.gamepasses[tostring(Config.GamePasses.VIPPatrician.id)] then
		return Config.GamePasses.VIPPatrician.perks.denariiBoost or 1
	end
	return 1
end

local function pushCurrency(player: Player)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	Remotes.event("CurrencyUpdate"):FireClient(player, {
		denarii = profile.denarii,
		aurei = profile.aurei,
	})
end

local function pushInventory(player: Player)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	Remotes.event("InventoryUpdate"):FireClient(player, {
		weapons    = profile.weapons,
		armor      = profile.armor,
		skins      = profile.skins,
		gamepasses = profile.gamepasses,
		loadouts   = profile.loadouts,
		activeLoadout = profile.activeLoadout,
	})
end

local function notify(player: Player, text: string, kind: string?)
	Remotes.event("Notification"):FireClient(player, { text = text, kind = kind or "info" })
end

-- ---- public API --------------------------------------------------------

function EconomyService.grantDenarii(player: Player, amount: number, reason: string?)
	if amount <= 0 then return end
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	local final = math.floor(amount * vipMultiplier(profile) + 0.5)
	profile.denarii += final
	pushCurrency(player)
	if reason then
		notify(player, `+{final} Denarii — {reason}`, "currency")
	end
end

function EconomyService.grantAurei(player: Player, amount: number, reason: string?)
	if amount <= 0 then return end
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	profile.aurei += amount
	pushCurrency(player)
	if reason then
		notify(player, `+{amount} Aurei — {reason}`, "currency")
	end
end

function EconomyService.spendDenarii(player: Player, amount: number): boolean
	local profile = PlayerDataService.get(player.UserId)
	if not profile or profile.denarii < amount then return false end
	profile.denarii -= amount
	pushCurrency(player)
	return true
end

function EconomyService.spendAurei(player: Player, amount: number): boolean
	local profile = PlayerDataService.get(player.UserId)
	if not profile or profile.aurei < amount then return false end
	profile.aurei -= amount
	pushCurrency(player)
	return true
end

-- Buy a weapon or armor with in-game currency.
function EconomyService.purchaseItem(player: Player, kind: string, itemId: string): (boolean, string)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return false, "no profile" end

	local owned: { [string]: true }
	local catalog: any
	if kind == "weapon" then
		owned = profile.weapons
		catalog = Weapons.get(itemId)
	elseif kind == "armor" then
		owned = profile.armor
		catalog = Armor.get(itemId)
	else
		return false, "bad kind"
	end
	if not catalog then return false, "unknown item" end
	if owned[itemId] then return false, "already owned" end
	if profile.rank < (catalog.unlockRank or 0) then
		return false, `rank {catalog.unlockRank} required`
	end

	if catalog.priceDenarii and catalog.priceDenarii > 0 then
		if not EconomyService.spendDenarii(player, catalog.priceDenarii) then
			return false, "not enough Denarii"
		end
	elseif catalog.priceAurei and catalog.priceAurei > 0 then
		if not EconomyService.spendAurei(player, catalog.priceAurei) then
			return false, "not enough Aurei"
		end
	elseif catalog.priceRobux then
		-- Direct Robux purchases must go through MarketplaceService — not here.
		return false, "buy with Robux from the shop"
	end

	owned[itemId] = true
	pushInventory(player)
	notify(player, `Acquired {catalog.name}`, "purchase")
	return true, "ok"
end

function EconomyService.setLoadout(player: Player, slot: number, loadout: any)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	if slot < 1 or slot > 3 then return end
	local maxLoadouts = profile.gamepasses[tostring(Config.GamePasses.ExtraLoadout.id)] and 3 or 1
	if slot > maxLoadouts then return end

	-- Sanity-check ownership before saving the loadout server-side.
	if not profile.weapons[loadout.weaponId] then return end
	if not profile.armor[loadout.armorId] then return end

	profile.loadouts[slot] = {
		name = tostring(loadout.name or `Loadout {slot}`),
		weaponId = loadout.weaponId,
		armorId  = loadout.armorId,
		skinId   = loadout.skinId,
	}
	profile.activeLoadout = slot
	pushInventory(player)
	Remotes.event("LoadoutSynced"):FireClient(player, profile.loadouts[slot])
end

-- ---- Daily reward ------------------------------------------------------

function EconomyService.claimDaily(player: Player): (boolean, string)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return false, "no profile" end
	local today = Util.dayOfEpoch()
	if profile.lastDailyDay == today then
		return false, "already claimed today"
	end
	if profile.lastDailyDay == today - 1 then
		profile.dailyStreak += 1
	else
		profile.dailyStreak = 1
	end
	profile.lastDailyDay = today

	local streakDay = ((profile.dailyStreak - 1) % 7) + 1
	local reward = Config.DailyRewards[streakDay]
	if reward.denarii then EconomyService.grantDenarii(player, reward.denarii, `Daily Day {streakDay}`) end
	if reward.aurei  then EconomyService.grantAurei(player, reward.aurei, `Daily Day {streakDay}`) end
	Remotes.event("DailyRewardResult"):FireClient(player, { streak = profile.dailyStreak, day = streakDay, reward = reward })
	return true, "ok"
end

-- ---- First win of day --------------------------------------------------

function EconomyService.maybeFirstWinBonus(player: Player)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	local today = Util.dayOfEpoch()
	if profile.firstWinDay ~= today then
		profile.firstWinDay = today
		EconomyService.grantDenarii(player, Config.Payouts.FirstWinDaily, "First Win of the Day")
	end
end

-- ---- Robux: dev products & gamepasses ----------------------------------

local function findDevProductInfo(productId: number): (string?, any?)
	for key, info in Config.DevProducts do
		if info.id == productId then
			return key, info
		end
	end
	return nil, nil
end

MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		-- Player left. Tell Roblox to retry later.
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local key, info = findDevProductInfo(receipt.ProductId)
	if not info then
		warn(`Unknown dev product purchased: {receipt.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if info.denarii then EconomyService.grantDenarii(player, info.denarii, `Purchased {key}`) end
	if info.aurei   then EconomyService.grantAurei(player, info.aurei, `Purchased {key}`) end
	-- Save immediately so the purchase is durable if the server crashes.
	PlayerDataService.save(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

local function refreshGamePasses(player: Player)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	for key, pass in Config.GamePasses do
		if pass.id and pass.id > 0 then
			local ok, owned = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
			if ok and owned then
				profile.gamepasses[tostring(pass.id)] = true
			end
		end
	end
	pushInventory(player)
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
	if wasPurchased then
		local profile = PlayerDataService.get(player.UserId)
		if profile then
			profile.gamepasses[tostring(passId)] = true
			pushInventory(player)
			notify(player, "Gamepass acquired!", "purchase")
		end
	end
end)

function EconomyService.onPlayerReady(player: Player)
	pushCurrency(player)
	pushInventory(player)
	refreshGamePasses(player)
end

-- ---- Remote wiring -----------------------------------------------------

function EconomyService.start()
	Remotes.event("PurchaseItem").OnServerEvent:Connect(function(player, kind, itemId)
		if typeof(kind) ~= "string" or typeof(itemId) ~= "string" then return end
		local ok, msg = EconomyService.purchaseItem(player, kind, itemId)
		Remotes.event("PurchaseResult"):FireClient(player, { ok = ok, msg = msg, itemId = itemId })
	end)

	Remotes.event("SetLoadout").OnServerEvent:Connect(function(player, slot, loadout)
		if typeof(slot) ~= "number" or typeof(loadout) ~= "table" then return end
		EconomyService.setLoadout(player, slot, loadout)
	end)

	Remotes.event("PromptDevProduct").OnServerEvent:Connect(function(player, productId)
		if typeof(productId) ~= "number" then return end
		MarketplaceService:PromptProductPurchase(player, productId)
	end)

	Remotes.event("PromptGamePass").OnServerEvent:Connect(function(player, passId)
		if typeof(passId) ~= "number" then return end
		MarketplaceService:PromptGamePassPurchase(player, passId)
	end)

	Remotes.event("DailyRewardClaim").OnServerEvent:Connect(function(player)
		EconomyService.claimDaily(player)
	end)
end

return EconomyService
