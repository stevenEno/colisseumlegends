--!strict
-- Game mode metadata. The server reads `serverModule` to load behavior.

export type ModeInfo = {
	id: string,
	displayName: string,
	subtitle: string,
	minPlayers: number,
	maxPlayers: number,
	teams: number,           -- 0 = FFA, 1 = co-op, 2+ = team-based
	allowsBots: boolean,
	payoutMultiplier: number,
	serverModule: string,    -- name in ServerScriptService/Modes
	tagline: string,
}

local GameModes: { [string]: ModeInfo } = {
	OneVsOne = {
		id = "OneVsOne", displayName = "Duel of Champions",
		subtitle = "1 v 1 — Honor and steel.",
		minPlayers = 2, maxPlayers = 2, teams = 2,
		allowsBots = true, payoutMultiplier = 1.0,
		serverModule = "OneVsOne",
		tagline = "Pick your weapon. Pick your armor. Win the crowd.",
	},
	TeamVsTeam = {
		id = "TeamVsTeam", displayName = "Cohort War",
		subtitle = "4 v 4 — Discipline wins.",
		minPlayers = 4, maxPlayers = 8, teams = 2,
		allowsBots = true, payoutMultiplier = 1.2,
		serverModule = "TeamVsTeam",
		tagline = "Lock shields. Hold the line. Break theirs.",
	},
	TeamVsMonster = {
		id = "TeamVsMonster", displayName = "Beasts of the Arena",
		subtitle = "Co-op — Survive the menagerie.",
		minPlayers = 2, maxPlayers = 6, teams = 1,
		allowsBots = true, payoutMultiplier = 1.5,
		serverModule = "TeamVsMonster",
		tagline = "Lions, hydras, and the kraken of Ithaca's myths.",
	},
	FreeForAll = {
		id = "FreeForAll", displayName = "Sands of Slaughter",
		subtitle = "FFA — Last gladiator standing.",
		minPlayers = 3, maxPlayers = 12, teams = 0,
		allowsBots = true, payoutMultiplier = 1.1,
		serverModule = "FreeForAll",
		tagline = "No allies. No mercy. Only the sand.",
	},
	Career = {
		id = "Career", displayName = "Path to Champion",
		subtitle = "Career — Climb the ranks.",
		minPlayers = 1, maxPlayers = 1, teams = 0,
		allowsBots = true, payoutMultiplier = 1.3,
		serverModule = "Career",
		tagline = "From slave-pit to laurel crown.",
	},
}

function GameModes.list(): { ModeInfo }
	local out: { ModeInfo } = {}
	for _, mode in GameModes do
		if typeof(mode) == "table" then
			table.insert(out, mode)
		end
	end
	return out
end

return GameModes
