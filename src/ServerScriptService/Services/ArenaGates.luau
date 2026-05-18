--!strict
-- Two large iron doors above the staircase shaft. Closed by default;
-- on MatchStart they slide apart with a satisfying tween. Close on MatchEnd.
-- Doors live in Workspace.ColosseumArena.Gates.

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Remotes = require(ReplicatedStorage:WaitForChild("Shared").Remotes)

local ArenaGates = {}

-- These must match ArenaService's STAIR_HOLE_* constants for the shaft.
local HOLE_X = 22
local HOLE_Z = 14
local HOLE_Z_CENTER = -56
local FLOOR_Y = 0.5

local DOOR_W = HOLE_X / 2
local DOOR_H = 1.6
local DOOR_D = HOLE_Z

local leftDoor: BasePart? = nil
local rightDoor: BasePart? = nil
local leftClosedCFrame: CFrame? = nil
local rightClosedCFrame: CFrame? = nil

local function buildDoors(parent: Folder)
	local gates = Instance.new("Folder")
	gates.Name = "Gates"
	gates.Parent = parent

	-- Left door (closed): center at x = -DOOR_W/2 = -5.5
	local left = Instance.new("Part")
	left.Name = "GateLeft"
	left.Size = Vector3.new(DOOR_W, DOOR_H, DOOR_D)
	left.Material = Enum.Material.DiamondPlate
	left.Color = Color3.fromRGB(60, 50, 45)
	left.Reflectance = 0.15
	left.Anchored = true
	left.CanCollide = true
	left.CFrame = CFrame.new(-DOOR_W / 2, FLOOR_Y + 0.4, HOLE_Z_CENTER)
	left.Parent = gates
	leftDoor = left
	leftClosedCFrame = left.CFrame

	-- Right door (closed)
	local right = Instance.new("Part")
	right.Name = "GateRight"
	right.Size = Vector3.new(DOOR_W, DOOR_H, DOOR_D)
	right.Material = Enum.Material.DiamondPlate
	right.Color = Color3.fromRGB(60, 50, 45)
	right.Reflectance = 0.15
	right.Anchored = true
	right.CanCollide = true
	right.CFrame = CFrame.new(DOOR_W / 2, FLOOR_Y + 0.4, HOLE_Z_CENTER)
	right.Parent = gates
	rightDoor = right
	rightClosedCFrame = right.CFrame

	-- Decorative gold rivets running along the doors.
	for _, door in {left, right} do
		for i = -1, 1, 2 do
			for j = -2, 2 do
				local rivet = Instance.new("Part")
				rivet.Size = Vector3.new(0.5, 0.5, 0.5)
				rivet.Shape = Enum.PartType.Ball
				rivet.Material = Enum.Material.Metal
				rivet.Color = Color3.fromRGB(180, 140, 60)
				rivet.Anchored = true
				rivet.CanCollide = false
				rivet.Massless = true
				rivet.CFrame = door.CFrame * CFrame.new(i * DOOR_W / 3, 0.3, j * 3)
				rivet.Parent = door
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = door
				weld.Part1 = rivet
				weld.Parent = rivet
			end
		end
	end
end

local function openDoors()
	if not leftDoor or not rightDoor or not leftClosedCFrame or not rightClosedCFrame then return end
	local slide = DOOR_W + 1
	local lOpen = leftClosedCFrame * CFrame.new(-slide, 0, 0)
	local rOpen = rightClosedCFrame * CFrame.new(slide, 0, 0)
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	TweenService:Create(leftDoor, info, { CFrame = lOpen }):Play()
	TweenService:Create(rightDoor, info, { CFrame = rOpen }):Play()
end

local function closeDoors()
	if not leftDoor or not rightDoor or not leftClosedCFrame or not rightClosedCFrame then return end
	local info = TweenInfo.new(1.0, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	TweenService:Create(leftDoor, info, { CFrame = leftClosedCFrame }):Play()
	TweenService:Create(rightDoor, info, { CFrame = rightClosedCFrame }):Play()
end

function ArenaGates.build()
	local arena = Workspace:FindFirstChild("ColosseumArena")
	if not arena then
		warn("[ArenaGates] Arena folder missing; gates not built")
		return
	end
	buildDoors(arena :: Folder)
end

function ArenaGates.start()
	Remotes.event("MatchStart").OnServerEvent:Connect(function() end) -- placeholder
	-- These are RemoteEvents we OWN — they fire from server to clients only.
	-- We hook into MatchService's events by listening to the server-fired
	-- events as well. Each is also fired locally before clients receive.
end

-- Public hooks for MatchService to call.
function ArenaGates.matchStarted()
	openDoors()
end

function ArenaGates.matchEnded()
	closeDoors()
end

return ArenaGates
