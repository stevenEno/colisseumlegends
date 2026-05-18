--!strict
-- Duel of Champions. Best-of-3 rounds, first to two round wins claims the match.
-- Solo queuer fights a bot gladiator.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local GameModes = require(Shared.GameModes)

local Common = require(script.Parent._Common)
local CombatService = require(ServerScriptService.Services.CombatService)
local BotService    = require(ServerScriptService.Services.BotService)

local OneVsOne = {}

function OneVsOne.run(players: { Player }, _matchId: string)
	local info = GameModes.OneVsOne
	if #players == 0 then return end

	local a = players[1]
	local b: Player? = players[2]
	local bot: any = nil

	-- Spawn or respawn the bot at the start of each round if no second human.
	local function spawnFreshBot()
		BotService.killAll()
		local bots = Common.fillWithBots(1, { 2 })
		bot = bots[1]
	end

	if not b then
		spawnFreshBot()
		Common.broadcast(players, "Notification", {
			text = "No challenger queued — sending in a bot gladiator", kind = "info",
		})
	end

	local kills: { [number]: number } = { [a.UserId] = 0 }
	if b then kills[b.UserId] = 0 end
	local roundWins = { aWins = 0, oppWins = 0 }

	CombatService.onKill(function(att, _vic)
		if kills[att] ~= nil then kills[att] += 1 end
	end)

	local function oppAlive(): boolean
		if b then return Common.alive(b) end
		return bot and bot.alive and bot.humanoid.Health > 0
	end

	for round = 1, 3 do
		Common.broadcast(players, "Notification", { text = `Round {round}`, kind = "round" })
		Common.spawnAll(players)
		-- Bring a fresh bot in for every round when fighting solo.
		if not b and round > 1 then spawnFreshBot() end
		-- Full heal between rounds.
		for _, p in players do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
		end
		Common.intermission(players, 3, "Engage in")

		local deadline = os.clock() + Config.RoundDuration.OneVsOne
		local roundResult: string = "draw"
		while os.clock() < deadline do
			local aAlive = Common.alive(a)
			local oAlive = oppAlive()
			if aAlive and not oAlive then roundResult = "a"; break end
			if oAlive and not aAlive then roundResult = "opp"; break end
			if not aAlive and not oAlive then break end
			task.wait(0.2)
		end
		if roundResult == "a" then
			roundWins.aWins += 1
			Common.broadcast(players, "Notification", { text = `{a.Name} wins the round`, kind = "round" })
		elseif roundResult == "opp" then
			roundWins.oppWins += 1
			Common.broadcast(players, "Notification", {
				text = (b and b.Name or (bot and bot.name) or "Opponent") .. " wins the round",
				kind = "round",
			})
		end
		if roundWins.aWins >= 2 or roundWins.oppWins >= 2 then break end
		task.wait(2)
	end

	if roundWins.aWins > roundWins.oppWins then
		Common.awardWin(a, info.payoutMultiplier, kills[a.UserId], 0)
		if b then Common.awardLoss(b, info.payoutMultiplier, kills[b.UserId]) end
	elseif roundWins.oppWins > roundWins.aWins then
		Common.awardLoss(a, info.payoutMultiplier, kills[a.UserId])
		if b then Common.awardWin(b, info.payoutMultiplier, kills[b.UserId], 0) end
	else
		Common.awardLoss(a, info.payoutMultiplier, kills[a.UserId])
		if b then Common.awardLoss(b, info.payoutMultiplier, kills[b.UserId]) end
	end

	BotService.killAll()
	Common.broadcast(players, "Notification", {
		text = roundWins.aWins > roundWins.oppWins and (a.Name .. " is victorious!")
			or roundWins.oppWins > roundWins.aWins and "The challenger prevails"
			or "Stalemate.",
		kind = "result",
	})
end

return OneVsOne
