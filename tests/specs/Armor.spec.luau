--!strict
local Framework = require("../framework.luau")
local Armor = require("../../src/ReplicatedStorage/Shared/Armor.luau")

local describe, it, expect = Framework.describe, Framework.it, Framework.expect

return function()
	describe("Armor catalog", function()
		it("starter tunic is free and unranked", function()
			local a = Armor.get("tunic")
			expect(a):toBeTruthy()
			expect(a.tier):toEqual(0)
			expect(a.unlockRank):toEqual(0)
			expect(a.priceDenarii):toEqual(0)
		end)

		it("damage reduction is within [0, 1)", function()
			for _, a in Armor.list() do
				if a.damageReduction < 0 or a.damageReduction >= 1 then
					error(`Armor {a.id} has invalid damageReduction {a.damageReduction}`, 2)
				end
			end
		end)

		it("higher tiers have more HP than lower tiers (monotone)", function()
			local byTier: { [number]: number } = {}
			for _, a in Armor.list() do
				byTier[a.tier] = (byTier[a.tier] and math.max(byTier[a.tier], a.healthBonus)) or a.healthBonus
			end
			for t = 1, 4 do
				if byTier[t] and byTier[t - 1] and byTier[t] <= byTier[t - 1] then
					error(`Tier {t} max HP {byTier[t]} not greater than tier {t-1} max HP {byTier[t-1]}`, 2)
				end
			end
		end)
	end)
end
