--!strict
-- Server bootstrap. Wires services together and handles player join/leave.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

-- Create Remotes folder first so every later require() that touches it works.
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
Remotes.event("MatchStart") -- forces folder creation

local Config  = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local Armor   = require(Shared.Armor)
local GameModes = require(Shared.GameModes)

local Services = ServerScriptService:WaitForChild("Services")
local PlayerDataService = require(Services.PlayerDataService)
local EconomyService    = require(Services.EconomyService)
local MatchService      = require(Services.MatchService)
local CombatService     = require(Services.CombatService)
local ArenaService      = require(Services.ArenaService)
local CareerService     = require(Services.CareerService)
local MonsterService    = require(Services.MonsterService)
local HypogeumService   = require(Services.HypogeumService)
local ArenaGates        = require(Services.ArenaGates)

-- ---- World setup ------------------------------------------------------

ArenaService.build()
HypogeumService.build()
ArenaGates.build()

-- ---- Service start ----------------------------------------------------

PlayerDataService.start()
EconomyService.start()
CombatService.start()
MatchService.start()
MonsterService.bindCombat(CombatService)

-- ---- Per-player join wiring ------------------------------------------

local function onPlayerAdded(player: Player)
	local profile = PlayerDataService.load(player)
	EconomyService.onPlayerReady(player)
	HypogeumService.bindRespawn(player)

	-- Send career snapshot
	Remotes.event("CareerProgress"):FireClient(player, {
		rank = profile.rank, xp = profile.xp,
		xpToNext = Config.XPCurve(profile.rank),
	})

	player.CharacterAdded:Connect(function(_char)
		-- A small delay so the humanoid is ready before equip writes to it.
		task.wait(0.1)
		CombatService.equip(player)
		-- Drop the player into the hypogeum unless they're actively in a match
		-- (the match handler is responsible for spawning them in the arena).
		if not MatchService.matchOf(player.UserId) then
			HypogeumService.teleportPlayer(player)
		end
	end)

	if player.Character then
		CombatService.equip(player)
		if not MatchService.matchOf(player.UserId) then
			HypogeumService.teleportPlayer(player)
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	CombatService.clear(player.UserId)
end)

-- ---- Function endpoints ----------------------------------------------

Remotes.event("TutorialComplete").OnServerEvent:Connect(function(player)
	local profile = PlayerDataService.get(player.UserId)
	if profile then profile.seenTutorial = true end
end)

-- First-time starter weapon choice. Players pick exactly one of three:
-- gladius (sword), hasta (spear), or simple_bow (ranged). The weapon is added
-- to inventory and set as the active loadout. Flag prevents re-asking.
local ALLOWED_STARTERS = { gladius = true, hasta = true, simple_bow = true }
Remotes.event("ChooseStarter").OnServerEvent:Connect(function(player, weaponId)
	if typeof(weaponId) ~= "string" or not ALLOWED_STARTERS[weaponId] then return end
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	if profile.starterChosen then return end -- one shot
	profile.weapons[weaponId] = true
	-- Make the chosen weapon the active loadout's weapon.
	local lo = profile.loadouts[profile.activeLoadout] or { name = "Primary", armorId = "subarmalis" }
	lo.weaponId = weaponId
	lo.armorId = lo.armorId or "subarmalis"
	lo.name = "Primary"
	profile.loadouts[profile.activeLoadout] = lo
	profile.starterChosen = true

	-- Push inventory + confirm choice to client.
	Remotes.event("InventoryUpdate"):FireClient(player, {
		weapons = profile.weapons, armor = profile.armor, skins = profile.skins,
		gamepasses = profile.gamepasses, loadouts = profile.loadouts,
		activeLoadout = profile.activeLoadout,
	})
	Remotes.event("StarterChosen"):FireClient(player, { weaponId = weaponId })
	-- Re-equip so the visible weapon updates.
	CombatService.equip(player)
end)

Remotes.func("GetProfile").OnServerInvoke = function(player)
	local p = PlayerDataService.get(player.UserId)
	if not p then return nil end
	-- Don't leak server-only fields. Return a sanitized snapshot.
	return {
		denarii = p.denarii, aurei = p.aurei,
		rank = p.rank, xp = p.xp, xpToNext = Config.XPCurve(p.rank),
		careerStage = p.careerStage,
		weapons = p.weapons, armor = p.armor, skins = p.skins,
		gamepasses = p.gamepasses,
		loadouts = p.loadouts, activeLoadout = p.activeLoadout,
		dailyStreak = p.dailyStreak, lastDailyDay = p.lastDailyDay,
		seenTutorial = p.seenTutorial,
		starterChosen = p.starterChosen,
		wins = p.wins, losses = p.losses, kills = p.kills, deaths = p.deaths,
	}
end

Remotes.func("GetCatalog").OnServerInvoke = function(_player)
	return {
		weapons = Weapons.list(),
		armor = Armor.list(),
		modes = GameModes.list(),
		devProducts = Config.DevProducts,
		gamePasses = Config.GamePasses,
	}
end

print("[Colosseum Legends] Server ready. Mode count:", #GameModes.list())
