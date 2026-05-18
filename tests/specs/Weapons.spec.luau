--!strict
local Framework = require("../framework.luau")
local Weapons = require("../../src/ReplicatedStorage/Shared/Weapons.luau")

local describe, it, expect = Framework.describe, Framework.it, Framework.expect

return function()
	describe("Weapons catalog", function()
		it("contains the starter gladius", function()
			local w = Weapons.get("gladius")
			expect(w):toBeTruthy()
			expect(w.name):toEqual("Gladius")
			expect(w.unlockRank):toEqual(0)
		end)

		it("every weapon has all required fields", function()
			for _, w in Weapons.list() do
				expect(w.id):toBeA("string")
				expect(w.name):toBeA("string")
				expect(w.damage):toBeA("number")
				expect(w.damage):toBeGreaterThan(0)
				expect(w.speed):toBeGreaterThan(0)
				expect(w.range):toBeGreaterThan(0)
				expect(w.rarity):toBeA("string")
			end
		end)

		it("rarity values are within the allowed set", function()
			local allowed = { Common = true, Rare = true, Epic = true, Legendary = true, Mythic = true }
			for _, w in Weapons.list() do
				if not allowed[w.rarity] then
					error(`Weapon {w.id} has invalid rarity {w.rarity}`, 2)
				end
			end
		end)

		it("returns nil for unknown ids", function()
			expect(Weapons.get("not_a_real_weapon")):toBeNil()
		end)
	end)
end
