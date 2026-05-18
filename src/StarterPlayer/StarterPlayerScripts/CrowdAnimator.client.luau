--!strict
-- Client-side cheering crowd animation. Finds all crowd parts in the arena,
-- captures their original positions, and bobs them in a sine-wave pattern
-- with phase offset per part — gives a "stadium wave" cheering effect.
--
-- Position changes on the client don't replicate, so this costs zero network.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local crowdParts: { BasePart } = {}
local origY: { number } = {}
local phase: { number } = {}

local function collectCrowd()
	crowdParts = {}
	origY = {}
	phase = {}
	local arena = Workspace:FindFirstChild("ColosseumArena")
	if not arena then return end
	for _, desc in arena:GetDescendants() do
		if desc:IsA("BasePart") and (desc.Name:sub(1, 6) == "Crowd_" or desc.Name:sub(1, 5) == "Head_") then
			table.insert(crowdParts, desc)
			table.insert(origY, desc.Position.Y)
			-- Phase offset based on position so the wave is spatial.
			table.insert(phase, desc.Position.X * 0.05 + desc.Position.Z * 0.05)
		end
	end
end

-- Wait for the arena to be built (server creates it on startup).
task.spawn(function()
	for _ = 1, 50 do
		if Workspace:FindFirstChild("ColosseumArena") then break end
		task.wait(0.2)
	end
	-- A short wait to let the server finish populating the arena.
	task.wait(1)
	collectCrowd()
end)

local SPEED = 2.5     -- radians per second
local AMPLITUDE = 0.9 -- studs of bob

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i, part in ipairs(crowdParts) do
		if part.Parent then
			-- Sine wave at this part's phase. Two waves overlap (low+high freq)
			-- for organic motion.
			local p = phase[i]
			local y = origY[i]
				+ math.sin(t * SPEED + p) * AMPLITUDE
				+ math.sin(t * 1.1 + p * 0.5) * 0.25
			part.Position = Vector3.new(part.Position.X, y, part.Position.Z)
		end
	end
end)

return {}
