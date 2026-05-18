--!strict
-- Beasts of the Arena. Players co-op against three escalating monster waves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameModes = require(Shared.GameModes)

local Common = require(script.Parent._Common)
local MonsterService = require(ServerScriptService.Services.MonsterService)
local ArenaService = require(ServerScriptService.Services.ArenaService)
local EconomyService = require(ServerScriptService.Services.EconomyService)
local CareerService  = require(ServerScriptService.Services.CareerService)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)

local TeamVsMonster = {}

local WAVES = {
	{ kind = "wave",   defs = { "arena_lion", "arena_lion", "odyssean_wolf" } },
	{ kind = "wave",   defs = { "hydra", "odyssean_wolf", "odyssean_wolf", "odyssean_wolf" } },
	{ kind = "boss",   defs = { "cyclops" } },
	{ kind = "finale", defs = { "kraken_tentacle", "kraken_tentacle", "kraken_tentacle", "kraken_tentacle" } },
}

function TeamVsMonster.run(players: { Player }, matchId: string)
	local info = GameModes.TeamVsMonster
	if #players == 0 then return end

	local monsterKills: { [number]: number } = {}
	for _, p in players do
		monsterKills[p.UserId] = 0
		-- All co-op players share team 1 → friendly fire off.
		local CombatService = require(ServerScriptService.Services.CombatService)
		CombatService.setTeam(p.UserId, 1)
	end

	MonsterService.onKill(function(_id, def, killer)
		if killer and monsterKills[killer.UserId] ~= nil then
			monsterKills[killer.UserId] += 1
			EconomyService.grantDenarii(killer, def.denariiReward, def.name)
			CareerService.grantXP(killer, def.xpReward, def.name)
			local prof = PlayerDataService.get(killer.UserId)
			if prof then prof.monsterKills += 1 end
		end
	end)

	for _, p in players do
		ArenaService.spawnAt(p, math.random(1, math.max(1, ArenaService.spawnCount())))
	end
	Common.broadcast(players, "Notification", { text = "The gates open...", kind = "round" })
	Common.intermission(players, 5, "Brace yourselves")

	local center = ArenaService.center()
	local victory = true

	for waveIdx, wave in WAVES do
		Common.broadcast(players, "Notification", { text = `Wave {waveIdx} — {wave.kind:upper()}`, kind = "round" })
		local spawned: { string } = {}
		for _, defId in wave.defs do
			-- Scatter spawn positions around the arena
			local angle = math.random() * math.pi * 2
			local r = 40 + math.random() * 20
			local pos = center + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
			local id = MonsterService.spawn(defId, pos)
			if id then table.insert(spawned, id) end
		end

		-- Wait until all spawned monsters die, or wave timeout (90s)
		local waveDeadline = os.clock() + 90
		while os.clock() < waveDeadline do
			if MonsterService.activeCount() == 0 then break end
			-- Wipe check: if all players dead, this wave (and run) is lost.
			local livingPlayers = 0
			for _, p in players do
				if Common.alive(p) then livingPlayers += 1 end
			end
			if livingPlayers == 0 then
				victory = false
				break
			end
			task.wait(0.5)
		end
		if not victory then break end
		Common.broadcast(players, "Notification", { text = `Wave {waveIdx} cleared`, kind = "round" })
		task.wait(2)
	end

	MonsterService.clearAll()

	for _, p in players do
		if victory then
			Common.awardWin(p, info.payoutMultiplier, monsterKills[p.UserId], 0)
			Common.awardSurvival(p, info.payoutMultiplier)
		else
			Common.awardLoss(p, info.payoutMultiplier, monsterKills[p.UserId])
		end
	end
	Common.broadcast(players, "Notification", {
		text = victory and "The beasts are slain. The crowd roars!" or "The beasts have won. The sand drinks deep.",
		kind = "result",
	})
	local CombatService = require(ServerScriptService.Services.CombatService)
	CombatService.clearTeams()
end

return TeamVsMonster
