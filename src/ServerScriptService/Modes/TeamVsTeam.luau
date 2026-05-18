--!strict
-- Cohort War. Two teams ("Crimson Eagles" vs "Azure Wolves").
-- Team with most kills (or last team standing) at time expiry wins.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameModes = require(Shared.GameModes)

local Common = require(script.Parent._Common)
local CombatService = require(ServerScriptService.Services.CombatService)
local ArenaService = require(ServerScriptService.Services.ArenaService)

local TeamVsTeam = {}

function TeamVsTeam.run(players: { Player }, matchId: string)
	local info = GameModes.TeamVsTeam
	if #players == 0 then return end

	-- Split alternating into two teams for balance.
	local teamOf: { [number]: number } = {}
	local scores = { [1] = 0, [2] = 0 }
	local kills: { [number]: number } = {}
	for i, p in players do
		teamOf[p.UserId] = ((i - 1) % 2) + 1
		kills[p.UserId] = 0
		CombatService.setTeam(p.UserId, teamOf[p.UserId])
	end

	-- Bot fill: ensure at least 2 per team.
	local team1Count, team2Count = 0, 0
	for _, t in teamOf do
		if t == 1 then team1Count += 1 else team2Count += 1 end
	end
	local botTeams = {}
	while team1Count < 2 do table.insert(botTeams, 1); team1Count += 1 end
	while team2Count < 2 do table.insert(botTeams, 2); team2Count += 1 end
	if #botTeams > 0 then
		Common.fillWithBots(#botTeams, botTeams)
		Common.broadcast(players, "Notification", {
			text = `Filling cohorts with {#botTeams} bot(s)`, kind = "info",
		})
	end

	local function spawnAtTeamSide(player: Player)
		local team = teamOf[player.UserId] or 1
		local spawnsTotal = ArenaService.spawnCount()
		local half = math.floor(spawnsTotal / 2)
		local idx = (team == 1)
			and (math.random(1, math.max(1, half)))
			or (half + math.random(1, math.max(1, spawnsTotal - half)))
		ArenaService.spawnAt(player, idx)
		CombatService.equip(player)
	end

	-- Friendly-fire prevention + score tracking
	local killConn = nil
	CombatService.onKill(function(attackerUserId, victimUserId)
		if not teamOf[attackerUserId] or not teamOf[victimUserId] then return end
		if teamOf[attackerUserId] == teamOf[victimUserId] then return end
		kills[attackerUserId] = (kills[attackerUserId] or 0) + 1
		scores[teamOf[attackerUserId]] += 1
	end)

	-- Respawn loop: tracking each player's character
	local respawnConns: { RBXScriptConnection } = {}
	for _, p in players do
		table.insert(respawnConns, p.CharacterAdded:Connect(function(_c)
			task.wait(0.1)
			spawnAtTeamSide(p)
		end))
	end

	Common.broadcast(players, "Notification", { text = "Cohort War begins", kind = "round" })
	for _, p in players do
		spawnAtTeamSide(p)
	end
	Common.intermission(players, 4, "Form ranks in")

	local deadline = os.clock() + Config.RoundDuration.TeamVsTeam
	while os.clock() < deadline do
		-- Early win: a team has zero living players for 8 consecutive seconds.
		local alive = { [1] = 0, [2] = 0 }
		for _, p in players do
			if Common.alive(p) then alive[teamOf[p.UserId]] += 1 end
		end
		if alive[1] == 0 or alive[2] == 0 then
			-- Confirm with a short hold so respawns don't spuriously trigger.
			task.wait(8)
			local recheck = { [1] = 0, [2] = 0 }
			for _, p in players do
				if Common.alive(p) then recheck[teamOf[p.UserId]] += 1 end
			end
			if recheck[1] == 0 or recheck[2] == 0 then break end
		end
		task.wait(0.5)
	end

	local winningTeam = 0
	if scores[1] > scores[2] then winningTeam = 1
	elseif scores[2] > scores[1] then winningTeam = 2 end

	for _, p in players do
		if teamOf[p.UserId] == winningTeam then
			Common.awardWin(p, info.payoutMultiplier, kills[p.UserId], 0)
		else
			Common.awardLoss(p, info.payoutMultiplier, kills[p.UserId])
		end
	end
	for _, c in respawnConns do c:Disconnect() end

	Common.broadcast(players, "Notification", {
		text = winningTeam == 0 and "Draw — the crowd is silent." or `Team {winningTeam} claims the day!`,
		kind = "result",
	})
	local BotService = require(ServerScriptService.Services.BotService)
	BotService.killAll()
	CombatService.clearTeams()
end

return TeamVsTeam
