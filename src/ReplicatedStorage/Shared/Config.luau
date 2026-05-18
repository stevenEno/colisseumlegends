--!strict
-- Game-wide configuration. Tweak these to rebalance.
-- Theme: Roman Colosseum gladiator combat, riding the Gladiator/Odyssey hype.

local Config = {}

-- Currencies
Config.Currency = {
	Denarii = "Denarii",   -- soft currency, earned in-game
	Aurei  = "Aurei",      -- hard currency, purchased with Robux
}

-- Starter grants for new accounts
Config.StarterDenarii = 250
Config.StarterAurei = 10

-- Career progression
Config.MaxRank = 100
Config.XPCurve = function(level: number): number
	-- Steep mid-game curve so mid-tier ranks feel earned but not grindy.
	return math.floor(100 * (level ^ 1.45))
end

-- Match payouts: base + per-kill, multiplied by mode multiplier
Config.Payouts = {
	BaseWin       = 50,
	BaseLoss      = 15,
	PerKill       = 8,
	PerAssist     = 3,
	SurvivalBonus = 20,
	FirstWinDaily = 200, -- once-per-day login-style boost
}

-- Match length / matchmaking
Config.MatchmakingTickSeconds = 2
Config.QueueTimeoutSeconds    = 60      -- bots fill if queue stalls
Config.IntermissionSeconds    = 12
Config.RoundDuration = {
	OneVsOne      = 90,
	TeamVsTeam    = 240,
	TeamVsMonster = 300,
	FreeForAll    = 180,
	Career        = 240,
}

-- Player health / combat tuning
Config.BaseHealth          = 100
Config.HealthPerArmorTier  = 25
Config.MeleeRange          = 7        -- studs
Config.RangedRange         = 90
Config.BlockDamageReduction = 0.65
Config.ParryWindowSeconds   = 0.30
Config.GlobalCooldown       = 0.40
Config.RespawnSeconds       = 5
Config.SpawnProtectionSeconds = 2
Config.SprintMultiplier = 1.6        -- 16 → 25.6 walkspeed at base, less in heavy armor

-- Dodge: Q gives the player ~0.3s of invulnerability and an impulse.
Config.DodgeInvincibilitySeconds = 0.35
Config.DodgeCooldownSeconds = 1.5
Config.DodgeImpulse = 60

-- Block: held with F, up to a max duration before forced release + cooldown.
Config.BlockMaxHoldSeconds = 5
Config.BlockCooldownSeconds = 3

-- Sound asset IDs. Empty by default — Roblox locked down most public audio in
-- 2022, so generic IDs fail with HTTP 403 unless you own them.
-- To enable SFX: upload your own audio at create.roblox.com → Asset Manager →
-- Audio, then paste the asset IDs (format: "rbxassetid://1234567890") below.
-- playSound() helpers ignore empty strings so nothing logs while you're set up.
Config.Sounds = {
	swing       = "",
	hit         = "",
	kill        = "",
	levelUp     = "",
	matchStart  = "",
}

-- Robux developer products (assign real product IDs in the developer dashboard)
Config.DevProducts = {
	SmallDenariiPouch  = { id = 0, denarii = 1000,  robux = 99 },
	MediumDenariiPouch = { id = 0, denarii = 5500,  robux = 499 },
	LargeDenariiPouch  = { id = 0, denarii = 12000, robux = 999 },
	Aurei100           = { id = 0, aurei   = 100,   robux = 99 },
	Aurei600           = { id = 0, aurei   = 600,   robux = 499 },
	Aurei1500          = { id = 0, aurei   = 1500,  robux = 999 },
}

-- Robux gamepasses
Config.GamePasses = {
	VIPPatrician  = { id = 0, perks = { denariiBoost = 1.5, dailyAurei = 5, vipChat = true } },
	XPBoost2x     = { id = 0, perks = { xpBoost = 2.0 } },
	ExtraLoadout  = { id = 0, perks = { extraLoadout = true } },
	GoldenSkinPack = { id = 0, perks = { goldenSkin = true } },
}

-- Daily login / engagement loop
Config.DailyRewards = {
	[1] = { denarii = 100 },
	[2] = { denarii = 150 },
	[3] = { denarii = 200, aurei = 5 },
	[4] = { denarii = 300 },
	[5] = { denarii = 400, aurei = 10 },
	[6] = { denarii = 600 },
	[7] = { denarii = 1000, aurei = 25 }, -- streak bonus
}

-- DataStore version. Bump when data shape changes; old keys get migrated.
Config.DataVersion = 1
Config.DataStoreName = "ColosseumPlayerData_v1"

return Config
