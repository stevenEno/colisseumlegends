--!strict
local Framework = require("../framework.luau")
local Util = require("../../src/ReplicatedStorage/Shared/Util.luau")

local describe, it, expect = Framework.describe, Framework.it, Framework.expect

return function()
	describe("Util", function()
		it("clamp keeps value in range", function()
			expect(Util.clamp(5, 1, 10)):toEqual(5)
			expect(Util.clamp(-5, 1, 10)):toEqual(1)
			expect(Util.clamp(100, 1, 10)):toEqual(10)
		end)

		it("deepCopy makes an independent copy", function()
			local source = { a = 1, nested = { b = 2 } }
			local copy = Util.deepCopy(source)
			copy.nested.b = 99
			expect(source.nested.b):toEqual(2)
			expect(copy.nested.b):toEqual(99)
		end)

		it("shuffle preserves length and members", function()
			local input = { 1, 2, 3, 4, 5 }
			local out = Util.shuffle(input)
			expect(#out):toEqual(5)
			-- All members still present
			for _, v in input do
				expect(out):toContain(v)
			end
		end)

		it("merge overrides shallow keys and recurses into tables", function()
			local target = { a = 1, b = { x = 1, y = 2 } }
			Util.merge(target, { a = 9, b = { y = 22, z = 33 } })
			expect(target.a):toEqual(9)
			expect(target.b.x):toEqual(1)
			expect(target.b.y):toEqual(22)
			expect(target.b.z):toEqual(33)
		end)

		it("dayOfEpoch is a positive integer", function()
			local d = Util.dayOfEpoch()
			expect(d):toBeA("number")
			expect(d):toBeGreaterThan(0)
		end)
	end)
end
