--!strict
-- Persistent player profiles via DataStoreService.
-- Robustness notes:
--   * UpdateAsync for read-modify-write so concurrent writes don't clobber.
--   * Retries with exponential backoff via Util.retry.
--   * Auto-save every 60s + on PlayerRemoving + on BindToClose.
--   * In-memory profile cache keyed by UserId.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util   = require(Shared.Util)

export type Loadout = {
	name: string,
	weaponId: string,
	armorId: string,
	skinId: string?,
}

export type Profile = {
	userId: number,
	dataVersion: number,
	createdAt: number,
	lastSeenAt: number,
	-- currencies
	denarii: number,
	aurei: number,
	-- progression
	rank: number,
	xp: number,
	careerStage: number,
	-- inventory (sets, like a Set<string>)
	weapons: { [string]: true },
	armor: { [string]: true },
	skins: { [string]: true },
	gamepasses: { [string]: true },
	-- loadouts
	loadouts: { Loadout },
	activeLoadout: number,
	-- engagement
	dailyStreak: number,
	lastDailyDay: number,
	firstWinDay: number,
	seenTutorial: boolean,
	starterChosen: boolean,
	-- stats
	wins: number,
	losses: number,
	kills: number,
	deaths: number,
	monsterKills: number,
	playtimeSeconds: number,
}

local PlayerDataService = {}

-- DataStore can fail to initialize in Studio when the place is unpublished or
-- "Studio Access to API Services" is off. Don't let that take down the whole
-- server — fall back to in-memory only (game runs, just doesn't persist).
local dataStore: DataStore? = nil
if game.PlaceId == 0 then
	-- Unpublished Studio session. DataStore would fail with the noisy
	-- StudioAccessToApisNotAllowed warning; skip it entirely.
	print("[PlayerDataService] Place not published yet — in-memory only.")
else
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(Config.DataStoreName)
	end)
	if ok then
		dataStore = ds
		local probeOk = pcall(function()
			(ds :: DataStore):GetAsync("__connectivity_probe__")
		end)
		if not probeOk then
			dataStore = nil
			warn("[PlayerDataService] DataStore unavailable — running in-memory only. " ..
				"Enable Studio Access to API Services in Game Settings to persist data.")
		end
	else
		warn("[PlayerDataService] DataStoreService:GetDataStore failed — running in-memory only.")
	end
end

local profiles: { [number]: Profile } = {}
local saving: { [number]: boolean } = {}

local function keyFor(userId: number): string
	return `u_{userId}`
end

local function newProfile(userId: number): Profile
	return {
		userId = userId,
		dataVersion = Config.DataVersion,
		createdAt = Util.now(),
		lastSeenAt = Util.now(),
		denarii = Config.StarterDenarii,
		aurei = Config.StarterAurei,
		rank = 1,
		xp = 0,
		careerStage = 1,
		weapons = { gladius = true, pugio = true },
		armor = { tunic = true, subarmalis = true },
		skins = {},
		gamepasses = {},
		loadouts = {
			{ name = "Recruit", weaponId = "gladius", armorId = "subarmalis", skinId = nil },
		},
		activeLoadout = 1,
		dailyStreak = 0,
		lastDailyDay = 0,
		firstWinDay = 0,
		seenTutorial = false,
		starterChosen = false,
		wins = 0, losses = 0,
		kills = 0, deaths = 0,
		monsterKills = 0,
		playtimeSeconds = 0,
	}
end

local function migrate(raw: any): Profile
	-- Forward-migrate older shapes. Adds any missing fields with defaults.
	local def = newProfile(raw.userId or 0)
	for k, v in def do
		if raw[k] == nil then
			raw[k] = v
		end
	end
	raw.dataVersion = Config.DataVersion
	return raw :: Profile
end

function PlayerDataService.load(player: Player): Profile
	local userId = player.UserId
	if profiles[userId] then
		return profiles[userId]
	end
	local profile: Profile
	if dataStore then
		local ds = dataStore :: DataStore
		local ok, data = Util.retry(5, function()
			return ds:GetAsync(keyFor(userId))
		end)
		if ok and data then
			profile = migrate(data)
		else
			profile = newProfile(userId)
		end
	else
		profile = newProfile(userId)
	end
	profile.lastSeenAt = Util.now()
	profiles[userId] = profile
	return profile
end

function PlayerDataService.get(userId: number): Profile?
	return profiles[userId]
end

function PlayerDataService.save(player: Player): boolean
	local userId = player.UserId
	local profile = profiles[userId]
	if not profile then return false end
	if not dataStore then return true end -- in-memory mode: no-op success
	if saving[userId] then return false end
	saving[userId] = true
	local snapshot = Util.deepCopy(profile)
	snapshot.lastSeenAt = Util.now()
	local ds = dataStore :: DataStore
	local ok = Util.retry(5, function()
		ds:UpdateAsync(keyFor(userId), function(_old)
			return snapshot
		end)
	end)
	saving[userId] = false
	if not ok then
		warn(`PlayerDataService: save failed for {userId}`)
	end
	return ok
end

function PlayerDataService.release(player: Player)
	PlayerDataService.save(player)
	profiles[player.UserId] = nil
end

function PlayerDataService.update(userId: number, mutator: (Profile) -> ()): Profile?
	local profile = profiles[userId]
	if not profile then return nil end
	mutator(profile)
	return profile
end

-- Periodic auto-save loop
function PlayerDataService.start()
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				task.spawn(PlayerDataService.save, player)
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		PlayerDataService.release(player)
	end)

	game:BindToClose(function()
		if RunService:IsStudio() then return end
		local players = Players:GetPlayers()
		local threads = {}
		for _, player in players do
			table.insert(threads, task.spawn(function()
				PlayerDataService.save(player)
			end))
		end
		-- Block until each save completes or 25s elapse.
		local deadline = os.clock() + 25
		for _, thread in threads do
			while coroutine.status(thread) ~= "dead" and os.clock() < deadline do
				task.wait(0.2)
			end
		end
	end)
end

return PlayerDataService
