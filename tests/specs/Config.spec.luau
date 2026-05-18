--!strict
local Framework = require("../framework.luau")
local Config = require("../../src/ReplicatedStorage/Shared/Config.luau")

local describe, it, expect = Framework.describe, Framework.it, Framework.expect

return function()
	describe("Config", function()
		it("XPCurve is monotonically increasing", function()
			local prev = -1
			for level = 1, Config.MaxRank do
				local v = Config.XPCurve(level)
				if v <= prev then
					error(`XPCurve regressed at level {level}: {prev} -> {v}`, 2)
				end
				prev = v
			end
		end)

		it("daily rewards have 7 entries", function()
			local count = 0
			for _ in Config.DailyRewards do count += 1 end
			expect(count):toEqual(7)
		end)

		it("day 7 reward is larger than day 1", function()
			expect(Config.DailyRewards[7].denarii):toBeGreaterThan(Config.DailyRewards[1].denarii)
		end)

		it("starter grants are non-negative", function()
			expect(Config.StarterDenarii):toBeGreaterThan(-1)
			expect(Config.StarterAurei):toBeGreaterThan(-1)
		end)
	end)
end
