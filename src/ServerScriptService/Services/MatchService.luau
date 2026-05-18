--!strict
-- Per-mode queues. When a queue meets minPlayers it dispatches a match to
-- the appropriate Modes/<id>.luau handler. If QueueTimeoutSeconds elapses
-- with players waiting, the match runs with bot fill (handled by modes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config    = require(Shared.Config)
local Remotes   = require(Shared.Remotes)
local GameModes = require(Shared.GameModes)

local MatchService = {}

type Queue = {
	modeId: string,
	players: { Player },
	since: number,
}

local queues: { [string]: Queue } = {}
local activeMatches: { [string]: { modeId: string, players: { Player }, startedAt: number } } = {}
local playerMatch: { [number]: string } = {}
local nextMatchId = 0

local function broadcastQueue(modeId: string)
	local q = queues[modeId]
	if not q then return end
	local info = GameModes[modeId]
	for _, p in q.players do
		Remotes.event("QueueUpdate"):FireClient(p, {
			modeId = modeId,
			size = #q.players,
			minPlayers = info.minPlayers,
			maxPlayers = info.maxPlayers,
			waitingSeconds = os.clock() - q.since,
		})
	end
end

local function loadMode(modeId: string)
	local info = GameModes[modeId]
	if not info then return nil end
	local mods = ServerScriptService:FindFirstChild("Modes")
	if not mods then
		warn("Modes folder missing")
		return nil
	end
	local mod = mods:FindFirstChild(info.serverModule)
	if not mod then
		warn(`Mode module {info.serverModule} missing`)
		return nil
	end
	return require(mod)
end

local function startMatch(modeId: string, players: { Player })
	nextMatchId += 1
	local matchId = `match_{nextMatchId}`
	local handler = loadMode(modeId)
	if not handler or typeof(handler.run) ~= "function" then
		warn(`Cannot start {modeId}: handler.run not found`)
		return
	end
	activeMatches[matchId] = { modeId = modeId, players = players, startedAt = os.clock() }
	-- Dramatic arena gate open at match start
	local ArenaGates = require(script.Parent.ArenaGates)
	ArenaGates.matchStarted()
	for _, p in players do
		playerMatch[p.UserId] = matchId
		Remotes.event("MatchStart"):FireClient(p, { modeId = modeId, matchId = matchId })
	end

	task.spawn(function()
		local ok, err = pcall(function()
			handler.run(players, matchId)
		end)
		if not ok then
			warn(`Mode {modeId} error: {err}`)
		end
		-- Return survivors to the hypogeum. Lazy require to avoid a top-level
		-- circular dependency between MatchService and HypogeumService.
		local HypogeumService = require(script.Parent.HypogeumService)
		ArenaGates.matchEnded()
		for _, p in players do
			if playerMatch[p.UserId] == matchId then
				playerMatch[p.UserId] = nil
				if p.Parent then
					HypogeumService.teleportPlayer(p)
					Remotes.event("MatchEnd"):FireClient(p, {
						matchId = matchId,
						modeId = modeId,
					})
				end
			end
		end
		activeMatches[matchId] = nil
	end)
end

function MatchService.enqueue(player: Player, modeId: string)
	local info = GameModes[modeId]
	if not info then
		Remotes.event("Notification"):FireClient(player, { text = "Unknown mode", kind = "error" })
		return
	end
	if playerMatch[player.UserId] then
		Remotes.event("Notification"):FireClient(player, { text = "Already in a match", kind = "error" })
		return
	end
	MatchService.dequeue(player) -- in case they were in a different queue
	local q = queues[modeId]
	if not q then
		q = { modeId = modeId, players = {}, since = os.clock() }
		queues[modeId] = q
	end
	table.insert(q.players, player)
	broadcastQueue(modeId)
end

function MatchService.dequeue(player: Player)
	for _, q in queues do
		for i, p in q.players do
			if p == player then
				table.remove(q.players, i)
				broadcastQueue(q.modeId)
				return
			end
		end
	end
end

function MatchService.start()
	Remotes.event("JoinQueue").OnServerEvent:Connect(function(player, modeId)
		if typeof(modeId) ~= "string" then return end
		MatchService.enqueue(player, modeId)
	end)
	Remotes.event("LeaveQueue").OnServerEvent:Connect(function(player)
		MatchService.dequeue(player)
	end)
	Remotes.event("LeaveMatch").OnServerEvent:Connect(function(player)
		local matchId = playerMatch[player.UserId]
		if not matchId then return end
		playerMatch[player.UserId] = nil
		-- Kill the character so any mode's alive-check transitions correctly.
		if player.Character then
			local hum = player.Character:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = 0 end
		end
		-- Player will be respawned via CharacterAdded handler in Main, which
		-- routes them back to the hypogeum since matchOf returns nil now.
		Remotes.event("MatchEnd"):FireClient(player, { matchId = matchId, left = true })
		Remotes.event("Notification"):FireClient(player, { text = "Left match — returning to hypogeum", kind = "info" })
	end)
	Players.PlayerRemoving:Connect(function(player)
		MatchService.dequeue(player)
		playerMatch[player.UserId] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(Config.MatchmakingTickSeconds)
			for modeId, q in queues do
				local info = GameModes[modeId]
				if not info then continue end
				local size = #q.players
				if size == 0 then continue end

				local waited = os.clock() - q.since
				local readyToStart = size >= info.minPlayers or (waited > Config.QueueTimeoutSeconds and info.allowsBots)
				if size >= info.maxPlayers then readyToStart = true end

				if readyToStart then
					-- Take up to maxPlayers from the queue.
					local take = math.min(size, info.maxPlayers)
					local matchPlayers: { Player } = {}
					for i = 1, take do
						table.insert(matchPlayers, q.players[i])
					end
					for i = take, 1, -1 do
						table.remove(q.players, i)
					end
					if #q.players == 0 then
						q.since = os.clock()
					end
					broadcastQueue(modeId)
					startMatch(modeId, matchPlayers)
				end
			end
		end
	end)
end

function MatchService.matchOf(userId: number): string?
	return playerMatch[userId]
end

return MatchService
