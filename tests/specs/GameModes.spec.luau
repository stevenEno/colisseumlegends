--!strict
local Framework = require("../framework.luau")
local GameModes = require("../../src/ReplicatedStorage/Shared/GameModes.luau")

local describe, it, expect = Framework.describe, Framework.it, Framework.expect

return function()
	describe("GameModes", function()
		it("has exactly 5 modes", function()
			expect(#GameModes.list()):toEqual(5)
		end)

		it("every mode has consistent minPlayers / maxPlayers", function()
			for _, m in GameModes.list() do
				if m.minPlayers > m.maxPlayers then
					error(`Mode {m.id} has minPlayers ({m.minPlayers}) > maxPlayers ({m.maxPlayers})`, 2)
				end
			end
		end)

		it("Career allows solo play", function()
			expect(GameModes.Career.minPlayers):toEqual(1)
		end)

		it("co-op mode uses team count = 1", function()
			expect(GameModes.TeamVsMonster.teams):toEqual(1)
		end)

		it("payout multipliers are positive", function()
			for _, m in GameModes.list() do
				expect(m.payoutMultiplier):toBeGreaterThan(0)
			end
		end)
	end)
end
