--!strict
-- Hypogeum: the Roman prep area beneath the colosseum. Players spawn here,
-- choose loadout / mode / shop via ProximityPrompt kiosks, and return here
-- after every match.
--
-- Layout (top-down, ~120×120 stud chamber centered at origin, beneath the
-- arena floor):
--     North wall ---------------- weapon racks
--                                 (decorative)
--                   armory kiosk
--   shop kiosk        spawn       mode kiosk
--                   torches
--     South wall ---------------- training dummies
--
-- All geometry is anchored, parented to Workspace.Hypogeum.

local Workspace = game:GetService("Workspace")

local HypogeumService = {}

local FLOOR_Y = -38
local CEILING_Y = -10
local HALF = 70 -- chamber extends from -HALF..+HALF in X/Z
local WALL_H = math.abs(CEILING_Y - FLOOR_Y) -- 28
local CHAMBER_Y = (FLOOR_Y + CEILING_Y) / 2  -- center Y

-- Staircase shaft dimensions. Must match ArenaService's hole coordinates so
-- the ceiling and arena-floor openings align. Defined here at the top so they
-- resolve as upvalues for every function below.
local STAIR_TOP_Z = -56
local STAIR_WIDTH = 18
local STAIR_HOLE_X = 22
local STAIR_HOLE_Z = 14
local STAIR_HOLE_Z_CENTER = STAIR_TOP_Z

local STONE       = Color3.fromRGB(120, 110, 100)
local STONE_DARK  = Color3.fromRGB(80, 72, 64)
local MORTAR      = Color3.fromRGB(60, 52, 44)
local GOLD        = Color3.fromRGB(212, 175, 55)
local CRIMSON     = Color3.fromRGB(140, 25, 30)

local folder: Folder? = nil
-- Spawn CFrame: offset south of the central fountain so players don't
-- materialize inside it.
local SPAWN_CFRAME = CFrame.new(0, FLOOR_Y + 4, 18)

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	for k, v in props do (p :: any)[k] = v end
	p.Anchored = true
	p.CanCollide = props.CanCollide ~= false
	p.Parent = parent
	return p
end

local function buildShell(parent: Folder)
	-- Floor
	part({
		Name = "Floor",
		Size = Vector3.new(HALF * 2 + 4, 2, HALF * 2 + 4),
		Position = Vector3.new(0, FLOOR_Y - 1, 0),
		Material = Enum.Material.Cobblestone,
		Color = STONE_DARK,
	}, parent)

	-- Ceiling — built as 4 pieces around an opening above the staircase
	-- (centered at z = STAIR_TOP_Z, size STAIR_HOLE_X × STAIR_HOLE_Z).
	local hx, hz = STAIR_HOLE_X, STAIR_HOLE_Z
	local zc = STAIR_HOLE_Z_CENTER
	local CX = HALF * 2 + 4
	local CY = 2

	-- North slab: covers z from (zc + hz/2) to (HALF+2)
	local nzMin = zc + hz / 2
	local nzMax = HALF + 2
	part({
		Name = "Ceiling_N",
		Size = Vector3.new(CX, CY, nzMax - nzMin),
		Position = Vector3.new(0, CEILING_Y + 1, (nzMin + nzMax) / 2),
		Material = Enum.Material.Slate,
		Color = STONE_DARK,
	}, parent)
	-- South slab: covers z from (-HALF-2) to (zc - hz/2)
	local szMin = -HALF - 2
	local szMax = zc - hz / 2
	part({
		Name = "Ceiling_S",
		Size = Vector3.new(CX, CY, szMax - szMin),
		Position = Vector3.new(0, CEILING_Y + 1, (szMin + szMax) / 2),
		Material = Enum.Material.Slate,
		Color = STONE_DARK,
	}, parent)
	-- West strip beside the hole
	local wxMin = -HALF - 2
	local wxMax = -hx / 2
	part({
		Name = "Ceiling_W",
		Size = Vector3.new(wxMax - wxMin, CY, hz),
		Position = Vector3.new((wxMin + wxMax) / 2, CEILING_Y + 1, zc),
		Material = Enum.Material.Slate,
		Color = STONE_DARK,
	}, parent)
	-- East strip beside the hole
	local exMin = hx / 2
	local exMax = HALF + 2
	part({
		Name = "Ceiling_E",
		Size = Vector3.new(exMax - exMin, CY, hz),
		Position = Vector3.new((exMin + exMax) / 2, CEILING_Y + 1, zc),
		Material = Enum.Material.Slate,
		Color = STONE_DARK,
	}, parent)

	-- 4 walls
	for _, side in {"N", "S", "E", "W"} do
		local sz, pos
		if side == "N" then
			sz = Vector3.new(HALF * 2 + 4, WALL_H, 2)
			pos = Vector3.new(0, CHAMBER_Y, HALF)
		elseif side == "S" then
			sz = Vector3.new(HALF * 2 + 4, WALL_H, 2)
			pos = Vector3.new(0, CHAMBER_Y, -HALF)
		elseif side == "E" then
			sz = Vector3.new(2, WALL_H, HALF * 2 + 4)
			pos = Vector3.new(HALF, CHAMBER_Y, 0)
		else
			sz = Vector3.new(2, WALL_H, HALF * 2 + 4)
			pos = Vector3.new(-HALF, CHAMBER_Y, 0)
		end
		part({
			Name = `Wall_{side}`,
			Size = sz,
			Position = pos,
			Material = Enum.Material.Brick,
			Color = STONE,
		}, parent)
	end

	-- Central healing fountain — purely cosmetic; the heal happens on teleport.
	-- Visual cue that "rest here = recovery".
	local fountainBase = part({
		Name = "FountainBase",
		Size = Vector3.new(10, 1, 10),
		Position = Vector3.new(0, FLOOR_Y + 0.5, 0),
		Material = Enum.Material.Marble,
		Color = STONE_DARK,
	}, parent)
	local fountainRim = part({
		Name = "FountainRim",
		Size = Vector3.new(8, 1, 8),
		Position = Vector3.new(0, FLOOR_Y + 1.5, 0),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent)
	local fountainWater = part({
		Name = "FountainWater",
		Size = Vector3.new(6.5, 0.6, 6.5),
		Position = Vector3.new(0, FLOOR_Y + 1.7, 0),
		Material = Enum.Material.Water,
		Color = Color3.fromRGB(120, 180, 220),
		Transparency = 0.2,
		CanCollide = false,
	}, parent)
	local fountainColumn = part({
		Name = "FountainColumn",
		Size = Vector3.new(1.2, 4, 1.2),
		Position = Vector3.new(0, FLOOR_Y + 3.8, 0),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent)
	local fountainCap = part({
		Name = "FountainCap",
		Size = Vector3.new(3, 0.6, 3),
		Position = Vector3.new(0, FLOOR_Y + 6, 0),
		Material = Enum.Material.Marble,
		Color = GOLD,
		Reflectance = 0.3,
	}, parent)
	-- A subtle blue point-light to evoke healing magic.
	local heal = Instance.new("PointLight")
	heal.Color = Color3.fromRGB(140, 200, 255)
	heal.Range = 22
	heal.Brightness = 1.8
	heal.Parent = fountainCap

	-- Decorative interior columns every 25 studs to break up the space.
	for x = -50, 50, 25 do
		for z = -50, 50, 25 do
			-- Skip center so the spawn area is open.
			if math.abs(x) < 12 and math.abs(z) < 12 then continue end
			-- Skip kiosk slots (we'll put them at compass points)
			if x == 0 and math.abs(z) > 40 then continue end
			if z == 0 and math.abs(x) > 40 then continue end
			part({
				Name = `Pillar_{x}_{z}`,
				Size = Vector3.new(3, WALL_H, 3),
				Position = Vector3.new(x, CHAMBER_Y, z),
				Material = Enum.Material.Marble,
				Color = STONE,
			}, parent)
		end
	end
end

-- Wall sconces for lighting
local function buildTorches(parent: Folder)
	-- Place along each wall, mid-height.
	local POSITIONS = {
		Vector3.new(-50, CHAMBER_Y + 4, HALF - 1),
		Vector3.new(0, CHAMBER_Y + 4, HALF - 1),
		Vector3.new(50, CHAMBER_Y + 4, HALF - 1),
		Vector3.new(-50, CHAMBER_Y + 4, -HALF + 1),
		Vector3.new(0, CHAMBER_Y + 4, -HALF + 1),
		Vector3.new(50, CHAMBER_Y + 4, -HALF + 1),
		Vector3.new(HALF - 1, CHAMBER_Y + 4, -30),
		Vector3.new(HALF - 1, CHAMBER_Y + 4, 30),
		Vector3.new(-HALF + 1, CHAMBER_Y + 4, -30),
		Vector3.new(-HALF + 1, CHAMBER_Y + 4, 30),
	}
	for i, pos in POSITIONS do
		local bowl = part({
			Name = `Torch_{i}`,
			Size = Vector3.new(1.2, 0.6, 1.2),
			Position = pos,
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(110, 70, 40),
			CanCollide = false,
		}, parent)
		local fire = Instance.new("Fire")
		fire.Heat = 10
		fire.Size = 4
		fire.Color = Color3.fromRGB(255, 160, 60)
		fire.SecondaryColor = Color3.fromRGB(255, 80, 30)
		fire.Parent = bowl
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 110)
		light.Range = 22
		light.Brightness = 2.5
		light.Parent = bowl
	end
end

-- Build a kiosk: a stone pedestal with a flame on top and a ProximityPrompt.
local function buildKiosk(parent: Folder, position: Vector3, name: string,
	promptName: string, actionText: string, objectText: string, color: Color3)
	local base = part({
		Name = `Kiosk_{name}_Base`,
		Size = Vector3.new(5, 1, 5),
		Position = position,
		Material = Enum.Material.Marble,
		Color = STONE_DARK,
	}, parent)
	local column = part({
		Name = `Kiosk_{name}_Column`,
		Size = Vector3.new(2.5, 5, 2.5),
		Position = position + Vector3.new(0, 3, 0),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent)
	local capital = part({
		Name = `Kiosk_{name}_Cap`,
		Size = Vector3.new(3.5, 0.6, 3.5),
		Position = position + Vector3.new(0, 5.8, 0),
		Material = Enum.Material.Marble,
		Color = GOLD,
		Reflectance = 0.3,
	}, parent)
	local crystal = part({
		Name = `Kiosk_{name}_Crystal`,
		Size = Vector3.new(1.5, 1.5, 1.5),
		Position = position + Vector3.new(0, 7, 0),
		Material = Enum.Material.Neon,
		Color = color,
		CanCollide = false,
	}, parent)
	-- Floating, glowing
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 14
	light.Brightness = 3
	light.Parent = crystal

	-- BillboardGui label above the crystal.
	-- AlwaysOnTop=false: the hypogeum ceiling occludes it from the arena above.
	-- MaxDistance limits visibility to nearby players so distant rooms stay clean.
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 180, 0, 50)
	bb.StudsOffset = Vector3.new(0, 2.5, 0)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 28
	bb.Parent = crystal
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.Antique
	lbl.TextColor3 = GOLD
	lbl.TextStrokeTransparency = 0.2
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextScaled = true
	lbl.Text = name
	lbl.Parent = bb

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = promptName
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = column
end

local function buildKiosks(parent: Folder)
	-- Mode pedestal (north, crimson)
	buildKiosk(parent, Vector3.new(0, FLOOR_Y, 50), "Contest",
		"LobbyPrompt", "Enter", "Choose Contest", CRIMSON)
	-- Armory pedestal (east, gold)
	buildKiosk(parent, Vector3.new(50, FLOOR_Y, 0), "Armory",
		"ArmoryPrompt", "Open", "Armory", GOLD)
	-- Shop pedestal (west, purple/royal)
	buildKiosk(parent, Vector3.new(-50, FLOOR_Y, 0), "Mercatus",
		"ShopPrompt", "Browse", "Mercatus", Color3.fromRGB(160, 90, 200))
end

-- ---- Grand staircase OPENING up to the arena --------------------------
-- Steps rise from the hypogeum floor to a hole cut in the ceiling. Looking up
-- through the hole, the player sees the arena floor (also cut). An invisible
-- barrier at the top blocks physical walk-up — match teleports handle entry.

local function buildStairs(parent: Folder)
	local STEPS = 14
	local stepRise = 1.85
	local stepRun = 4
	local stepWidth = STAIR_WIDTH
	-- Stairs end at z=STAIR_TOP_Z (below the ceiling hole). Work backward.
	local topZ = STAIR_TOP_Z
	local startZ = topZ + STEPS * stepRun -- 56 + 56 = 112... too far north
	-- Actually start near the south wall but inside the chamber. Reverse so
	-- player walks SOUTH (toward -Z) climbing up.
	local startZBase = topZ + STEPS * stepRun
	for i = 1, STEPS do
		local y = FLOOR_Y - 0.5 + i * stepRise
		local z = startZBase - i * stepRun
		part({
			Name = `Stair_{i}`,
			Size = Vector3.new(stepWidth, stepRise, stepRun + 0.4),
			Position = Vector3.new(0, y, z),
			Material = Enum.Material.Marble,
			Color = STONE,
		}, parent)
		-- Stair side walls (left and right) for a corridor feel.
		part({
			Name = `StairWallL_{i}`,
			Size = Vector3.new(1.2, stepRise + 1, stepRun + 0.4),
			Position = Vector3.new(-stepWidth / 2 - 0.6, y + 0.5, z),
			Material = Enum.Material.Slate,
			Color = STONE_DARK,
		}, parent)
		part({
			Name = `StairWallR_{i}`,
			Size = Vector3.new(1.2, stepRise + 1, stepRun + 0.4),
			Position = Vector3.new(stepWidth / 2 + 0.6, y + 0.5, z),
			Material = Enum.Material.Slate,
			Color = STONE_DARK,
		}, parent)
	end

	local topY = FLOOR_Y - 0.5 + STEPS * stepRise

	-- Two flanking columns at the top of the stairs
	for side = -1, 1, 2 do
		part({
			Name = `StairColumn_{side}`,
			Size = Vector3.new(2.5, 8, 2.5),
			Position = Vector3.new(side * (stepWidth / 2 + 2), topY + 4, topZ),
			Material = Enum.Material.Marble,
			Color = STONE,
		}, parent)
		-- Wall torch on each
		local torchBowl = part({
			Name = `StairTorch_{side}`,
			Size = Vector3.new(1, 0.6, 1),
			Position = Vector3.new(side * (stepWidth / 2 + 2), topY + 7, topZ),
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(110, 70, 40),
			CanCollide = false,
		}, parent)
		local fire = Instance.new("Fire")
		fire.Heat = 8; fire.Size = 3
		fire.Color = Color3.fromRGB(255, 160, 60)
		fire.SecondaryColor = Color3.fromRGB(255, 80, 30)
		fire.Parent = torchBowl
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 110)
		light.Range = 18
		light.Brightness = 2.2
		light.Parent = torchBowl
	end

	-- Sign: "TO THE ARENA"
	local sign = part({
		Name = "StairSign",
		Size = Vector3.new(0.1, 0.1, 0.1),
		Position = Vector3.new(0, topY + 6, topZ - 2),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
		CanCollide = false,
	}, parent)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 220, 0, 36)
	bb.AlwaysOnTop = false
	bb.MaxDistance = 60
	bb.Parent = sign
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.Antique
	lbl.TextColor3 = GOLD
	lbl.TextStrokeTransparency = 0.2
	lbl.TextStrokeColor3 = Color3.new(0, 0, 0)
	lbl.TextScaled = true
	lbl.Text = "TO THE ARENA"
	lbl.Parent = bb

	-- Invisible barrier above the top step so player can't walk into the
	-- arena uninvited. The hole above still gives a clear view of the arena.
	part({
		Name = "StairBarrier",
		Size = Vector3.new(stepWidth, 8, 1),
		Position = Vector3.new(0, topY + 4, topZ - 4),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
	}, parent)
end

local hypogeumSpawn: SpawnLocation? = nil

local function buildSpawnLocation(parent: Folder)
	-- SpawnLocation needs CanCollide=true to actually accept player spawns.
	-- We keep it invisible (Transparency=1) and slightly below floor surface
	-- so the player visually lands on the hypogeum stone, not on a glow pad.
	local sl = Instance.new("SpawnLocation")
	sl.Name = "HypogeumSpawn"
	sl.Size = Vector3.new(8, 0.6, 8)
	sl.CFrame = SPAWN_CFRAME * CFrame.new(0, -0.3, 0)
	sl.Anchored = true
	sl.CanCollide = true
	sl.Transparency = 1
	sl.Material = Enum.Material.SmoothPlastic
	sl.Neutral = true
	sl.AllowTeamChangeOnTouch = false
	sl.Enabled = true
	-- Hide the default Roblox decal Roblox auto-applies to SpawnLocations.
	for _, child in sl:GetChildren() do
		if child:IsA("Decal") then child:Destroy() end
	end
	sl.Parent = parent
	task.delay(0.2, function()
		for _, child in sl:GetChildren() do
			if child:IsA("Decal") then child:Destroy() end
		end
	end)
	hypogeumSpawn = sl
end

-- ---- Public API --------------------------------------------------------

function HypogeumService.build()
	if folder then return end
	local f = Instance.new("Folder")
	f.Name = "Hypogeum"
	f.Parent = Workspace
	folder = f
	buildShell(f)
	buildTorches(f)
	buildKiosks(f)
	buildStairs(f)
	buildSpawnLocation(f)
end

function HypogeumService.spawnCFrame(): CFrame
	-- Small random offset so multiple players don't stack.
	local jx = (math.random() - 0.5) * 8
	local jz = (math.random() - 0.5) * 8
	return SPAWN_CFRAME * CFrame.new(jx, 0, jz)
end

function HypogeumService.teleportPlayer(player: Player)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		(hrp :: BasePart).CFrame = HypogeumService.spawnCFrame()
	end
	-- Returning to the hypogeum fully heals the player. Healing fountain lore.
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then
		hum.Health = hum.MaxHealth
	end
end

function HypogeumService.bindRespawn(player: Player)
	if hypogeumSpawn then
		player.RespawnLocation = hypogeumSpawn
	end
end

-- Apply healing to all players currently in the hypogeum (within radius).
function HypogeumService.healAt(player: Player, amount: number)
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.Health = math.min(hum.MaxHealth, hum.Health + amount)
end

return HypogeumService
