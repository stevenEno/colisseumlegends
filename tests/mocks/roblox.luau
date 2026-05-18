--!strict
-- Minimal Roblox API shim for unit-testing pure modules under Lune.
-- Only stubs what our pure modules actually touch (math, os, typeof — which
-- Lune already provides). This file exists for future modules that need
-- Color3, Vector3, Instance, etc.

local M = {}

function M.Color3_fromRGB(r: number, g: number, b: number)
	return { R = r / 255, G = g / 255, B = b / 255 }
end

function M.Vector3_new(x: number, y: number, z: number)
	return setmetatable({ X = x, Y = y, Z = z }, {
		__index = function(self, key)
			if key == "Magnitude" then return math.sqrt(self.X^2 + self.Y^2 + self.Z^2) end
			return nil
		end,
		__sub = function(a, b)
			return M.Vector3_new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
		end,
	})
end

return M
