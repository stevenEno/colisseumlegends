--!strict
-- Path to Champion. Single long match: 12 waves of escalating beasts.
-- Player stays in the arena between waves (no return to hypogeum). Match ends
-- only on player death or final wave victory.
--
-- Wave 1:  Lone wolf (intro)
-- Wave 2:  Pack of wolves
-- Wave 3:  Tiger
-- Wave 4:  Tigers + wolves
-- Wave 5:  Wild boars
-- Wave 6:  Lion + boars
-- Wave 7:  Elephant
-- Wave 8:  Hydra
-- Wave 9:  Cyclops
-- Wave 10: Two elephants
-- Wave 11: Mixed beasts (lions, tigers, hydra)
-- Wave 12: Titan of the Sand (final boss)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local GameModes = require(Shared.GameModes)

local Common = require(script.Parent._Common)
local MonsterService = require(ServerScriptService.Services.MonsterService)
local ArenaService = require(ServerScriptService.Services.ArenaService)
local PlayerDataService = require(ServerScriptService.Services.PlayerDataService)
local CareerService = require(ServerScriptService.Services.CareerService)
local EconomyService = require(ServerScriptService.Services.EconomyService)

local Career = {}

type Wave = {
	title: string,
	enemies: { string },
	difficulty: number,
	reward: { kind: string, id: string }?,
	intermissionText: string,
}

local WAVES: { Wave } = {
	{ title = "Wave I — The Pit",            enemies = { "odyssean_wolf" },                                                difficulty = 0.5,  reward = { kind = "weapon", id = "pugio" },               intermissionText = "Steel yourself" },
	{ title = "Wave II — Pack Hunt",         enemies = { "odyssean_wolf", "odyssean_wolf", "odyssean_wolf" },              difficulty = 0.7,  reward = { kind = "weapon", id = "spatha" },              intermissionText = "More wolves..." },
	{ title = "Wave III — Striped Death",    enemies = { "tiger" },                                                        difficulty = 0.85, reward = { kind = "weapon", id = "sica" },                intermissionText = "A tiger stalks the sand" },
	{ title = "Wave IV — Beasts in Concert", enemies = { "tiger", "odyssean_wolf", "odyssean_wolf" },                      difficulty = 0.95, reward = { kind = "armor",  id = "lorica_hamata" },      intermissionText = "Hold your ground" },
	{ title = "Wave V — Calydonian Hunt",    enemies = { "boar", "boar", "boar" },                                         difficulty = 1.05, reward = { kind = "weapon", id = "trident" },             intermissionText = "Tusks at dawn" },
	{ title = "Wave VI — Lion & Boar",       enemies = { "arena_lion", "boar", "boar" },                                   difficulty = 1.1,  reward = { kind = "weapon", id = "hoplon_spear" },        intermissionText = "Royal hunt" },
	{ title = "Wave VII — War Elephant",     enemies = { "elephant" },                                                     difficulty = 1.15, reward = { kind = "weapon", id = "hunting_bow" },         intermissionText = "Thunder approaches" },
	{ title = "Wave VIII — Lernean Hydra",   enemies = { "hydra" },                                                        difficulty = 1.2,  reward = { kind = "armor",  id = "lorica_segmentata" }, intermissionText = "Heads grow back" },
	{ title = "Wave IX — Cyclops",           enemies = { "cyclops" },                                                      difficulty = 1.25, reward = { kind = "weapon", id = "composite_bow" },      intermissionText = "One-eyed terror" },
	{ title = "Wave X — Two Elephants",      enemies = { "elephant", "elephant" },                                         difficulty = 1.3,  reward = { kind = "armor",  id = "bronze_panoply" },    intermissionText = "Twin titans" },
	{ title = "Wave XI — The Menagerie",     enemies = { "arena_lion", "tiger", "boar", "hydra" },                         difficulty = 1.4,  reward = { kind = "weapon", id = "flail" },               intermissionText = "All at once" },
	{ title = "Wave XII — Titan of the Sand", enemies = { "titan_boss" },                                                   difficulty = 1.5,  reward = { kind = "weapon", id = "emperors_blade" },     intermissionText = "The final challenger" },
}

local function spawnWave(enemies: { string }, difficulty: number)
	local center = ArenaService.center()
	for _, defId in enemies do
		local angle = math.random() * math.pi * 2
		local r = 45 + math.random() * 20
		MonsterService.spawn(defId, center + Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r), difficulty)
	end
end

local function grantReward(player: Player, profile, reward)
	if not reward or not reward.id then return end
	local set = (reward.kind == "armor") and profile.armor or profile.weapons
	if set[reward.id] then return end -- already owned
	set[reward.id] = true
	local Weapons = require(Shared.Weapons)
	local Armor = require(Shared.Armor)
	local catalog = (reward.kind == "armor") and Armor.get(reward.id) or Weapons.get(reward.id)
	local name = catalog and catalog.name or reward.id
	Common.broadcast({player}, "InventoryUpdate", {
		weapons = profile.weapons, armor = profile.armor, skins = profile.skins,
		gamepasses = profile.gamepasses, loadouts = profile.loadouts,
		activeLoadout = profile.activeLoadout,
	})
	Common.broadcast({player}, "Notification", {
		text = `🏆 Wave reward: {name}!`,
		kind = "level",
	})
end

function Career.run(players: { Player }, _matchId: string)
	local info = GameModes.Career
	local player = players[1]
	if not player then return end
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end

	ArenaService.spawnAt(player, math.random(1, math.max(1, ArenaService.spawnCount())))
	Common.broadcast({player}, "Notification", {
		text = "Path to Champion — 12 waves. Survive them all.", kind = "round",
	})

	local totalKills = 0
	local wavesCleared = 0

	-- Listen for monster kills credited to the player.
	local killConnFlag = { active = true }
	MonsterService.onKill(function(_id, def, killer)
		if killConnFlag.active and killer == player then
			totalKills += 1
			EconomyService.grantDenarii(player, def.denariiReward, def.name)
			CareerService.grantXP(player, def.xpReward, def.name)
		end
	end)

	for waveIdx, wave in WAVES do
		-- Brief intermission with announcement
		Common.broadcast({player}, "CareerObjective", {
			stage = waveIdx, title = wave.title,
			description = wave.intermissionText,
		})
		Common.broadcast({player}, "Notification", {
			text = `\u{2694} {wave.title}`, kind = "round",
		})
		-- 4-second countdown so the player can prepare
		for s = 4, 1, -1 do
			Common.broadcast({player}, "Notification", { text = `{wave.intermissionText} ({s})`, kind = "info" })
			task.wait(1)
		end
		-- Heal player to full at start of each wave so they have a fighting chance.
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end

		-- Spawn enemies
		spawnWave(wave.enemies, wave.difficulty)

		-- Loop until either all monsters die or the player dies.
		while true do
			if not Common.alive(player) then break end
			if MonsterService.activeCount() == 0 then
				wavesCleared = waveIdx
				break
			end
			task.wait(0.4)
		end

		if not Common.alive(player) then
			-- Player died this wave; bail out, monsters cleared at end.
			break
		end

		-- Wave cleared: grant reward and update career stage.
		grantReward(player, profile, wave.reward)
		profile.careerStage = math.max(profile.careerStage, waveIdx + 1)
		Common.broadcast({player}, "Notification", {
			text = `Wave {waveIdx} cleared`, kind = "result",
		})

		if waveIdx < #WAVES then
			task.wait(3) -- brief breather between waves
		end
	end

	killConnFlag.active = false
	MonsterService.clearAll()

	if wavesCleared >= #WAVES then
		Common.awardWin(player, info.payoutMultiplier * 2, totalKills, 0)
		Common.broadcast({player}, "Notification", {
			text = "CROWN OF LAURELS — You are Champion of Rome.",
			kind = "result",
		})
	elseif wavesCleared > 0 then
		Common.awardWin(player, info.payoutMultiplier * (wavesCleared / #WAVES), totalKills, 0)
		Common.broadcast({player}, "Notification", {
			text = `You fell on Wave {wavesCleared + 1}. {wavesCleared} waves cleared.`,
			kind = "result",
		})
	else
		Common.awardLoss(player, info.payoutMultiplier, totalKills)
	end
	Common.broadcast({player}, "CareerComplete", { stage = wavesCleared, advanced = wavesCleared >= #WAVES })
end

return Career
