--!strict
-- XP / rank progression and unlock checks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config  = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local PlayerDataService = require(script.Parent.PlayerDataService)

local CareerService = {}

function CareerService.grantXP(player: Player, xp: number, reason: string?)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	profile.xp += xp

	local leveled = false
	while profile.rank < Config.MaxRank and profile.xp >= Config.XPCurve(profile.rank) do
		profile.xp -= Config.XPCurve(profile.rank)
		profile.rank += 1
		leveled = true
	end

	Remotes.event("CareerProgress"):FireClient(player, {
		rank = profile.rank,
		xp   = profile.xp,
		xpToNext = Config.XPCurve(profile.rank),
		gained   = xp,
		reason   = reason,
		leveled  = leveled,
	})

	if leveled then
		Remotes.event("Notification"):FireClient(player, {
			text = `Promoted to Rank {profile.rank}!`, kind = "level",
		})
	end
end

function CareerService.advanceStage(player: Player)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return end
	profile.careerStage += 1
	Remotes.event("Notification"):FireClient(player, {
		text = `Career Stage {profile.careerStage} unlocked`, kind = "level",
	})
end

return CareerService
