--!strict
-- Helpers shared by mode handlers. Not a mode itself.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config  = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Services = ServerScriptService:WaitForChild("Services")
local PlayerDataService = require(Services.PlayerDataService)
local EconomyService    = require(Services.EconomyService)
local CombatService     = require(Services.CombatService)
local CareerService     = require(Services.CareerService)
local ArenaService      = require(Services.ArenaService)
local BotService        = require(Services.BotService)

local Common = {}

function Common.spawnAll(players: { Player })
	for i, player in players do
		local spawnIdx = ((i - 1) % math.max(1, ArenaService.spawnCount())) + 1
		ArenaService.spawnAt(player, spawnIdx)
		CombatService.equip(player)
	end
end

function Common.broadcast(players: { Player }, eventName: string, payload: any)
	for _, p in players do
		if p.Parent then
			Remotes.event(eventName):FireClient(p, payload)
		end
	end
end

function Common.alive(player: Player): boolean
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

function Common.awardWin(player: Player, multiplier: number, killCount: number, assistCount: number)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	profile.wins += 1
	profile.kills += killCount
	local payout = Config.Payouts.BaseWin + (Config.Payouts.PerKill * killCount) + (Config.Payouts.PerAssist * assistCount)
	payout = math.floor(payout * multiplier)
	EconomyService.grantDenarii(player, payout, "Match win")
	CareerService.grantXP(player, math.floor(60 * multiplier + killCount * 12), "Victory")
	EconomyService.maybeFirstWinBonus(player)
end

function Common.awardLoss(player: Player, multiplier: number, killCount: number)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	profile.losses += 1
	profile.kills += killCount
	local payout = math.floor((Config.Payouts.BaseLoss + Config.Payouts.PerKill * killCount) * multiplier)
	EconomyService.grantDenarii(player, payout, "Consolation")
	CareerService.grantXP(player, math.floor(20 * multiplier + killCount * 8), "Defeat")
end

function Common.awardSurvival(player: Player, multiplier: number)
	EconomyService.grantDenarii(player, math.floor(Config.Payouts.SurvivalBonus * multiplier), "Survived")
end

-- Fill missing roster slots with bots. `teamAssignments` is parallel to
-- `slots` and indicates which team each slot should be on (0 = FFA).
function Common.fillWithBots(needed: number, teams: { number }): { any }
	local bots = {}
	local center = ArenaService.center()
	for i = 1, needed do
		local team = teams[i] or 0
		local angle = (i / math.max(1, needed)) * math.pi * 2
		local r = 30 + math.random() * 15
		local pos = center + Vector3.new(math.cos(angle) * r, 2, math.sin(angle) * r)
		table.insert(bots, BotService.spawn(team, pos))
	end
	return bots
end

-- Pretty pre-match intermission with a countdown notification.
function Common.intermission(players: { Player }, seconds: number, message: string)
	for s = seconds, 1, -1 do
		Common.broadcast(players, "Notification", { text = `{message} ({s}s)`, kind = "info" })
		task.wait(1)
	end
end

return Common
