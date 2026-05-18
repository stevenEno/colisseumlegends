--!strict
-- Sands of Slaughter. Last gladiator standing wins; ties broken by kill count.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameModes = require(Shared.GameModes)

local Common = require(script.Parent._Common)
local CombatService = require(ServerScriptService.Services.CombatService)
local ArenaService = require(ServerScriptService.Services.ArenaService)

local FreeForAll = {}

function FreeForAll.run(players: { Player }, matchId: string)
	local info = GameModes.FreeForAll
	if #players == 0 then return end

	local botsNeeded = math.max(0, 3 - #players)
	if botsNeeded > 0 then
		local teams = {}
		for i = 1, botsNeeded do teams[i] = 0 end
		Common.fillWithBots(botsNeeded, teams)
		Common.broadcast(players, "Notification", {
			text = `Filling arena with {botsNeeded} bot gladiator(s)`, kind = "info",
		})
	end

	local kills: { [number]: number } = {}
	local lives: { [number]: number } = {}
	for _, p in players do
		kills[p.UserId] = 0
		lives[p.UserId] = 3 -- elimination after losing 3 lives
	end

	CombatService.onKill(function(att, vic)
		if kills[att] ~= nil then kills[att] += 1 end
		if lives[vic] ~= nil then lives[vic] = math.max(0, lives[vic] - 1) end
	end)

	local respawnConns: { RBXScriptConnection } = {}
	for _, p in players do
		table.insert(respawnConns, p.CharacterAdded:Connect(function(_c)
			task.wait(0.1)
			if (lives[p.UserId] or 0) > 0 then
				ArenaService.spawnAt(p, math.random(1, math.max(1, ArenaService.spawnCount())))
				CombatService.equip(p)
			else
				-- Eliminated: tell the client to show a spectator overlay and
				-- park the character somewhere out of the way.
				Remotes.event("Notification"):FireClient(p, {
					text = "You've been eliminated — spectate until the match ends",
					kind = "elimination",
				})
				local char = p.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if hrp then
					(hrp :: BasePart).CFrame = CFrame.new(0, 60, 0)
					-- Disable collision so spectators don't block respawning
					-- players and can't be damaged.
					for _, part in char:GetDescendants() do
						if part:IsA("BasePart") then part.CanCollide = false end
					end
					local hum = char:FindFirstChildOfClass("Humanoid")
					if hum then hum.WalkSpeed = 0; hum.JumpPower = 0 end
				end
			end
		end))
	end

	Common.broadcast(players, "Notification", { text = "Sands of Slaughter", kind = "round" })
	for _, p in players do
		ArenaService.spawnAt(p, math.random(1, math.max(1, ArenaService.spawnCount())))
	end
	Common.intermission(players, 4, "No mercy in")

	local deadline = os.clock() + Config.RoundDuration.FreeForAll
	while os.clock() < deadline do
		local stillIn = 0
		for _, p in players do
			if (lives[p.UserId] or 0) > 0 then stillIn += 1 end
		end
		if stillIn <= 1 then break end
		task.wait(0.5)
	end

	-- Rank by kills desc, then lives desc
	local ranking = {}
	for _, p in players do
		table.insert(ranking, p)
	end
	table.sort(ranking, function(x, y)
		if kills[x.UserId] ~= kills[y.UserId] then
			return kills[x.UserId] > kills[y.UserId]
		end
		return (lives[x.UserId] or 0) > (lives[y.UserId] or 0)
	end)

	for i, p in ranking do
		if i == 1 then
			Common.awardWin(p, info.payoutMultiplier, kills[p.UserId], 0)
			Common.broadcast(players, "Notification", {
				text = `{p.Name} is the last gladiator standing!`, kind = "result",
			})
		else
			Common.awardLoss(p, info.payoutMultiplier, kills[p.UserId])
		end
	end
	for _, c in respawnConns do c:Disconnect() end

	local BotService = require(ServerScriptService.Services.BotService)
	BotService.killAll()
end

return FreeForAll
