--!strict
-- Procedural Roman Colosseum: sand floor with dunes, two-tier arched walls,
-- four grand gates with statues, inner decorative columns, alcove braziers,
-- tiered bleachers, and an invisible sky cage to prevent escape.
--
-- All geometry is anchored and placed under Workspace.ColosseumArena.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local ArenaService = {}

local ARENA_TAG = "ColosseumArena"
local SAND_LIGHT = Color3.fromRGB(220, 195, 145)
local SAND_DARK  = Color3.fromRGB(190, 165, 115)
local STONE      = Color3.fromRGB(195, 180, 155)
local STONE_DARK = Color3.fromRGB(150, 135, 115)
local STONE_BASE = Color3.fromRGB(120, 105, 90)
local GOLD       = Color3.fromRGB(212, 175, 55)

local ARENA_RADIUS = 200       -- inner floor radius (studs)
local WALL_HEIGHT = 28         -- visible outer wall
local TIER1_HEIGHT = 16        -- first row of arches
local TIER2_HEIGHT = 14        -- second row of arches
local SKY_CAGE_HEIGHT = 100    -- invisible barrier
local FLOOR_Y = 0.5            -- top of sand (above any baseplate)

local arenaFolder: Folder? = nil
local spawnPoints: { CFrame } = {}

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new(props.shape or "Part")
	for k, v in props do
		if k ~= "shape" then (p :: any)[k] = v end
	end
	p.Anchored = true
	p.CanCollide = props.CanCollide ~= false
	p.Parent = parent
	return p
end

-- ---- Floor: layered sand with random dunes -----------------------------

-- Stair shaft opening: matches HypogeumService.STAIR_TOP_Z / hole size.
-- Keep these in sync if you change the hypogeum staircase layout.
local STAIR_HOLE_X = 22
local STAIR_HOLE_Z = 14
local STAIR_HOLE_Z_CENTER = -56

local function buildFloor(parent: Folder)
	-- Floor as 4 frame pieces around a shaft opening above the hypogeum stairs.
	local floorRadius = ARENA_RADIUS + 60
	local fullW = floorRadius * 2
	local hx, hz = STAIR_HOLE_X, STAIR_HOLE_Z
	local zc = STAIR_HOLE_Z_CENTER
	local floorY = FLOOR_Y - 2
	local thickness = 4
	-- North slab (z from zc + hz/2 to +floorRadius)
	local nzMin = zc + hz / 2
	local nzMax = floorRadius
	part({
		Name = "SandBase_N",
		Size = Vector3.new(fullW, thickness, nzMax - nzMin),
		Position = Vector3.new(0, floorY, (nzMin + nzMax) / 2),
		Material = Enum.Material.Sand,
		Color = SAND_LIGHT,
	}, parent)
	-- South slab
	local szMin = -floorRadius
	local szMax = zc - hz / 2
	part({
		Name = "SandBase_S",
		Size = Vector3.new(fullW, thickness, szMax - szMin),
		Position = Vector3.new(0, floorY, (szMin + szMax) / 2),
		Material = Enum.Material.Sand,
		Color = SAND_LIGHT,
	}, parent)
	-- West strip
	local wxMin = -floorRadius
	local wxMax = -hx / 2
	part({
		Name = "SandBase_W",
		Size = Vector3.new(wxMax - wxMin, thickness, hz),
		Position = Vector3.new((wxMin + wxMax) / 2, floorY, zc),
		Material = Enum.Material.Sand,
		Color = SAND_LIGHT,
	}, parent)
	-- East strip
	local exMin = hx / 2
	local exMax = floorRadius
	part({
		Name = "SandBase_E",
		Size = Vector3.new(exMax - exMin, thickness, hz),
		Position = Vector3.new((exMin + exMax) / 2, floorY, zc),
		Material = Enum.Material.Sand,
		Color = SAND_LIGHT,
	}, parent)

	-- Decorative stone rim around the shaft so it doesn't look like a raw hole.
	for _, edge in {
		{ x = 0, z = zc + hz / 2 + 1, sx = hx + 4, sz = 2 },         -- north rim
		{ x = 0, z = zc - hz / 2 - 1, sx = hx + 4, sz = 2 },         -- south rim
		{ x = -hx / 2 - 1, z = zc, sx = 2, sz = hz + 4 },             -- west rim
		{ x = hx / 2 + 1, z = zc, sx = 2, sz = hz + 4 },              -- east rim
	} do
		part({
			Name = "ShaftRim",
			Size = Vector3.new(edge.sx, 0.6, edge.sz),
			Position = Vector3.new(edge.x, FLOOR_Y + 0.8, edge.z),
			Material = Enum.Material.Marble,
			Color = STONE_DARK,
		}, parent)
	end

	-- Invisible cap over the shaft so players on the arena floor can't fall in.
	-- Transparency=1 still lets the camera see through (look-through "glass"),
	-- so a player below in the hypogeum looking up still sees the open arena
	-- through the visible hole in the sand.
	part({
		Name = "ShaftCap",
		Size = Vector3.new(hx, 0.5, hz),
		Position = Vector3.new(0, FLOOR_Y + 0.5, zc),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 1,
	}, parent)

	-- Random sand dunes inside the arena.
	math.randomseed(42)
	for i = 1, 40 do
		local r = math.random() * (ARENA_RADIUS - 25) + 10
		local angle = math.random() * math.pi * 2
		local size = Vector3.new(
			math.random(8, 18),
			math.random(20, 60) / 100,
			math.random(8, 18)
		)
		part({
			Name = `Dune_{i}`,
			Size = size,
			Position = Vector3.new(math.cos(angle) * r, FLOOR_Y + size.Y / 2, math.sin(angle) * r),
			Material = Enum.Material.Sand,
			Color = i % 2 == 0 and SAND_LIGHT or SAND_DARK,
			CanCollide = false, -- decorative
		}, parent)
	end

	-- Bloodstains / discoloration scattered (purely cosmetic)
	for i = 1, 8 do
		local r = math.random() * (ARENA_RADIUS - 30) + 15
		local angle = math.random() * math.pi * 2
		part({
			Name = `Stain_{i}`,
			Size = Vector3.new(math.random(4, 9), 0.05, math.random(4, 9)),
			Position = Vector3.new(math.cos(angle) * r, FLOOR_Y + 0.05, math.sin(angle) * r),
			Material = Enum.Material.Sand,
			Color = Color3.fromRGB(130, 70, 50),
			Transparency = 0.3,
			CanCollide = false,
		}, parent)
	end
end

-- ---- Outer wall + tiered arches ----------------------------------------

local SEGMENTS = 48

-- Build the lower wall with periodic gate openings.
local function buildOuterWall(parent: Folder, gateAngles: { number })
	for i = 1, SEGMENTS do
		local angle = (i / SEGMENTS) * math.pi * 2
		local x = math.cos(angle) * ARENA_RADIUS
		local z = math.sin(angle) * ARENA_RADIUS

		-- Skip wall segments near gates so the gate openings are clear visually.
		local isGate = false
		for _, ga in gateAngles do
			local diff = math.abs(((angle - ga + math.pi) % (math.pi * 2)) - math.pi)
			if diff < 0.18 then isGate = true; break end
		end
		-- Widened width (28 > arc 26.2) so adjacent walls overlap at the inner
		-- radius and leave no gaps.
		local WALL_W = 28
		-- Invisible ground-level barrier at gate openings so players can't walk out.
		if isGate then
			local barrier = part({
				Name = `GateBarrier_{i}`,
				Size = Vector3.new(WALL_W, WALL_HEIGHT, 4),
				Material = Enum.Material.SmoothPlastic,
				Color = Color3.new(1, 1, 1),
				Transparency = 1,
			}, parent)
			barrier.CFrame = CFrame.new(x, WALL_HEIGHT / 2 + FLOOR_Y, z)
				* CFrame.Angles(0, -angle + math.pi / 2, 0)
		end
		if not isGate then
			local wall = part({
				Name = `Wall_{i}`,
				Size = Vector3.new(WALL_W, WALL_HEIGHT, 4),
				Material = Enum.Material.Slate,
				Color = STONE,
			}, parent)
			wall.CFrame = CFrame.new(x, WALL_HEIGHT / 2 + FLOOR_Y, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)

			-- Decorative bottom plinth
			local plinth = part({
				Name = `Plinth_{i}`,
				Size = Vector3.new(WALL_W + 2, 1.5, 5),
				Material = Enum.Material.Marble,
				Color = STONE_BASE,
			}, parent)
			plinth.CFrame = CFrame.new(x, FLOOR_Y + 0.75, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)
		end

		-- Sky cage: invisible barrier above EVERYTHING, all the way around.
		-- Same overlap so no gaps between adjacent barrier segments.
		local barrier = part({
			Name = `SkyBarrier_{i}`,
			Size = Vector3.new(WALL_W, SKY_CAGE_HEIGHT, 4),
			Material = Enum.Material.SmoothPlastic,
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
		}, parent)
		barrier.CFrame = CFrame.new(x, WALL_HEIGHT + SKY_CAGE_HEIGHT / 2 + FLOOR_Y, z)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)
	end
end

-- A row of arched columns on top of the main wall.
local function buildArchedTier(parent: Folder, baseY: number, height: number, namePrefix: string)
	local ARCH_COUNT = SEGMENTS / 2 -- 24 wider arches
	for i = 1, ARCH_COUNT do
		local angle = (i / ARCH_COUNT) * math.pi * 2
		local x = math.cos(angle) * ARENA_RADIUS
		local z = math.sin(angle) * ARENA_RADIUS

		-- Column on the right edge of each arch
		local col = part({
			Name = `{namePrefix}_Col_{i}`,
			Size = Vector3.new(3, height, 4),
			Material = Enum.Material.Marble,
			Color = STONE,
		}, parent)
		col.CFrame = CFrame.new(x, baseY + height / 2, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)

		-- Capital / lintel above
		local capital = part({
			Name = `{namePrefix}_Cap_{i}`,
			Size = Vector3.new(20, 2, 4.5),
			Material = Enum.Material.Marble,
			Color = STONE_DARK,
		}, parent)
		capital.CFrame = CFrame.new(x, baseY + height + 1, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)

		-- Gold trim strip on top of the capital — pure decoration.
		part({
			Name = `{namePrefix}_Trim_{i}`,
			Size = Vector3.new(20, 0.4, 4.6),
			Material = Enum.Material.Marble,
			Color = GOLD,
			Reflectance = 0.3,
		}, parent).CFrame = CFrame.new(x, baseY + height + 2.2, z)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)
	end
end

-- ---- Grand gates with statues ------------------------------------------

local function buildGate(parent: Folder, angle: number, idx: number)
	local x = math.cos(angle) * ARENA_RADIUS
	local z = math.sin(angle) * ARENA_RADIUS

	-- Two flanking columns
	for side = -1, 1, 2 do
		local off = Vector3.new(math.cos(angle + math.pi / 2) * 7 * side, 0, math.sin(angle + math.pi / 2) * 7 * side)
		local col = part({
			Name = `Gate{idx}_Col_{side}`,
			Size = Vector3.new(5, WALL_HEIGHT + 4, 5),
			Material = Enum.Material.Marble,
			Color = STONE_DARK,
		}, parent)
		col.CFrame = CFrame.new(x + off.X, (WALL_HEIGHT + 4) / 2 + FLOOR_Y, z + off.Z)
	end

	-- Arch top spanning the gate
	local archTop = part({
		Name = `Gate{idx}_Arch`,
		Size = Vector3.new(20, 4, 5),
		Material = Enum.Material.Marble,
		Color = STONE_DARK,
	}, parent)
	archTop.CFrame = CFrame.new(x, WALL_HEIGHT + 4 + 2 + FLOOR_Y, z) * CFrame.Angles(0, -angle + math.pi / 2, 0)

	-- Marble statue on top of the arch with torso, head, and arms holding a spear.
	local baseY = WALL_HEIGHT + 4 + FLOOR_Y
	-- Plinth
	part({
		Name = `Gate{idx}_StatueBase`,
		Size = Vector3.new(5, 1.5, 5),
		Material = Enum.Material.Marble,
		Color = STONE_BASE,
	}, parent).CFrame = CFrame.new(x, baseY + 0.75, z)
	-- Lower body / robe
	part({
		Name = `Gate{idx}_StatueLegs`,
		Size = Vector3.new(2.8, 4, 2.5),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent).CFrame = CFrame.new(x, baseY + 1.5 + 2, z)
	-- Torso
	part({
		Name = `Gate{idx}_StatueTorso`,
		Size = Vector3.new(3.2, 4.5, 2.5),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent).CFrame = CFrame.new(x, baseY + 1.5 + 4 + 2.25, z)
	-- Head
	part({
		Name = `Gate{idx}_StatueHead`,
		Size = Vector3.new(1.6, 1.8, 1.6),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent).CFrame = CFrame.new(x, baseY + 1.5 + 4 + 4.5 + 1.1, z)
	-- Laurel wreath: gold ring around head
	part({
		Name = `Gate{idx}_StatueWreath`,
		Size = Vector3.new(2, 0.4, 2),
		Material = Enum.Material.Marble,
		Color = GOLD,
		Reflectance = 0.3,
	}, parent).CFrame = CFrame.new(x, baseY + 1.5 + 4 + 4.5 + 1.6, z)
	-- Left/right arms hanging at the sides
	for side = -1, 1, 2 do
		local armX = x + math.cos(angle + math.pi / 2) * 2.2 * side
		local armZ = z + math.sin(angle + math.pi / 2) * 2.2 * side
		part({
			Name = `Gate{idx}_StatueArm_{side}`,
			Size = Vector3.new(1.1, 4, 1.1),
			Material = Enum.Material.Marble,
			Color = STONE,
		}, parent).CFrame = CFrame.new(armX, baseY + 1.5 + 4 + 2, armZ)
	end
	-- Spear in the right hand
	local spearX = x + math.cos(angle + math.pi / 2) * 3.4
	local spearZ = z + math.sin(angle + math.pi / 2) * 3.4
	part({
		Name = `Gate{idx}_StatueSpear`,
		Size = Vector3.new(0.4, 11, 0.4),
		Material = Enum.Material.Wood,
		Color = Color3.fromRGB(70, 45, 25),
	}, parent).CFrame = CFrame.new(spearX, baseY + 1.5 + 4 + 1.5, spearZ)
	part({
		Name = `Gate{idx}_StatueSpearTip`,
		Size = Vector3.new(0.5, 1.2, 0.1),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(170, 170, 175),
		Reflectance = 0.3,
	}, parent).CFrame = CFrame.new(spearX, baseY + 1.5 + 4 + 7.5, spearZ)
end

-- ---- Inner decorative columns ------------------------------------------

-- Build a Roman pillar: stepped base, fluted shaft, warrior relief plaque,
-- ornate capital. Topped with a wall-sconce flame.
local function buildPillar(parent: Folder, idx: number, x: number, z: number)
	-- Stepped base (3 steps)
	for tier = 1, 3 do
		local size = 5 - tier * 0.6
		part({
			Name = `Pillar{idx}_Base{tier}`,
			Size = Vector3.new(size, 0.7, size),
			Position = Vector3.new(x, FLOOR_Y + tier * 0.7 - 0.35, z),
			Material = Enum.Material.Marble,
			Color = STONE_BASE,
		}, parent)
	end
	-- Main shaft
	local shaft = part({
		Name = `Pillar{idx}_Shaft`,
		Size = Vector3.new(2.8, 14, 2.8),
		Position = Vector3.new(x, FLOOR_Y + 9, z),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent)
	-- Fluted strips — 4 vertical thin parts on each face create the Doric look.
	for face = 0, 3 do
		local theta = face * math.pi / 2
		local fx = math.cos(theta) * 1.45
		local fz = math.sin(theta) * 1.45
		part({
			Name = `Pillar{idx}_Flute{face}`,
			Size = Vector3.new(0.4, 13.6, 0.4),
			Position = Vector3.new(x + fx, FLOOR_Y + 9, z + fz),
			Material = Enum.Material.Marble,
			Color = STONE_DARK,
		}, parent)
	end
	-- Warrior relief plaque — a darker plaque on the front of the shaft with
	-- a tiny silhouette built from inset parts.
	local plaque = part({
		Name = `Pillar{idx}_Plaque`,
		Size = Vector3.new(2.2, 5, 0.4),
		Position = Vector3.new(x, FLOOR_Y + 7, z - 1.5),
		Material = Enum.Material.Marble,
		Color = STONE_BASE,
	}, parent)
	-- Warrior silhouette: head + body + sword
	local hC = Color3.fromRGB(95, 80, 65)
	part({ Name = `Pillar{idx}_WarriorHead`, Size = Vector3.new(0.6, 0.7, 0.15),
		Position = Vector3.new(x, FLOOR_Y + 8.7, z - 1.7), Material = Enum.Material.Marble, Color = hC }, parent)
	part({ Name = `Pillar{idx}_WarriorBody`, Size = Vector3.new(1.1, 1.8, 0.15),
		Position = Vector3.new(x, FLOOR_Y + 7.3, z - 1.7), Material = Enum.Material.Marble, Color = hC }, parent)
	part({ Name = `Pillar{idx}_WarriorLegs`, Size = Vector3.new(0.8, 1.2, 0.15),
		Position = Vector3.new(x, FLOOR_Y + 5.9, z - 1.7), Material = Enum.Material.Marble, Color = hC }, parent)
	-- Sword held to the side
	part({ Name = `Pillar{idx}_WarriorSword`, Size = Vector3.new(0.2, 2, 0.15),
		Position = Vector3.new(x - 0.8, FLOOR_Y + 7, z - 1.7), Material = Enum.Material.Marble, Color = hC }, parent)
	-- Shield
	part({ Name = `Pillar{idx}_WarriorShield`, Size = Vector3.new(0.8, 1.0, 0.15),
		Position = Vector3.new(x + 0.7, FLOOR_Y + 7.2, z - 1.7), Material = Enum.Material.Marble, Color = hC }, parent)

	-- Capital (Corinthian-ish: stacked plates)
	part({
		Name = `Pillar{idx}_Cap1`,
		Size = Vector3.new(3.6, 0.5, 3.6),
		Position = Vector3.new(x, FLOOR_Y + 16.25, z),
		Material = Enum.Material.Marble,
		Color = STONE_DARK,
	}, parent)
	part({
		Name = `Pillar{idx}_Cap2`,
		Size = Vector3.new(4.2, 0.4, 4.2),
		Position = Vector3.new(x, FLOOR_Y + 16.7, z),
		Material = Enum.Material.Marble,
		Color = STONE,
	}, parent)
	-- Gold band on the capital
	part({
		Name = `Pillar{idx}_GoldBand`,
		Size = Vector3.new(4.3, 0.2, 4.3),
		Position = Vector3.new(x, FLOOR_Y + 17, z),
		Material = Enum.Material.Marble,
		Color = GOLD,
		Reflectance = 0.3,
	}, parent)

	-- Torch bowl on top
	local bowl = part({
		Name = `Pillar{idx}_Bowl`,
		Size = Vector3.new(2.2, 0.9, 2.2),
		Position = Vector3.new(x, FLOOR_Y + 17.6, z),
		Material = Enum.Material.Metal,
		Color = Color3.fromRGB(110, 70, 40),
		CanCollide = false,
	}, parent)
	local fire = Instance.new("Fire")
	fire.Heat = 14; fire.Size = 6
	fire.Color = Color3.fromRGB(255, 160, 60)
	fire.SecondaryColor = Color3.fromRGB(255, 80, 30)
	fire.Parent = bowl
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 180, 100)
	pl.Range = 24
	pl.Brightness = 3.5
	pl.Parent = bowl
end

local function buildInnerColumns(parent: Folder)
	local COUNT = 8
	local innerR = ARENA_RADIUS - 35
	for i = 1, COUNT do
		local angle = (i / COUNT) * math.pi * 2 + math.pi / COUNT
		local x = math.cos(angle) * innerR
		local z = math.sin(angle) * innerR
		buildPillar(parent, i, x, z)
	end
end

-- ---- Bleachers (packed crowd, solid risers, no sky gaps) ---------------

local function buildBleachers(parent: Folder)
	local TIERS = 8
	local SEGS = 80
	local TIER_RISE = 6
	local TIER_RADIAL_STEP = 10
	for tier = 1, TIERS do
		local ringR = ARENA_RADIUS + 6 + tier * TIER_RADIAL_STEP
		local benchY = WALL_HEIGHT + tier * TIER_RISE + FLOOR_Y
		for i = 1, SEGS do
			local angle = (i / SEGS) * math.pi * 2
			local x = math.cos(angle) * ringR
			local z = math.sin(angle) * ringR

			-- Solid bench
			part({
				Name = `Bench_T{tier}_{i}`,
				Size = Vector3.new(18, 2.5, 10),
				Material = Enum.Material.Marble,
				Color = tier % 2 == 0 and STONE_DARK or STONE,
			}, parent).CFrame = CFrame.new(x, benchY, z)
				* CFrame.Angles(0, -angle + math.pi / 2, 0)

			-- Solid riser BEHIND each bench. This is the key fix for "sky
			-- visible through the seats" — the wall closes the gap to the
			-- next tier behind.
			local riserHeight = TIER_RISE + 2
			local riserR = ringR + 5 -- shifted outward, behind the bench
			part({
				Name = `Riser_T{tier}_{i}`,
				Size = Vector3.new(18, riserHeight, 2.5),
				Material = Enum.Material.Slate,
				Color = STONE_BASE,
			}, parent).CFrame = CFrame.new(
				math.cos(angle) * riserR,
				benchY + riserHeight / 2,
				math.sin(angle) * riserR
			) * CFrame.Angles(0, -angle + math.pi / 2, 0)

			-- DENSE crowd: 5 figures per segment in a tight row, varied colors
			-- and slight jitter so the stands look packed at any distance.
			for slot = 1, 5 do
				-- Spread 5 slots across the bench width; angles spaced by 0.022 rad
				local jitterAngle = angle + ((slot - 3) * 0.022)
				-- Two depth layers: alternate row alternates radial offset
				local depthOffset = (slot % 2 == 0) and 2.5 or 1
				local cx = math.cos(jitterAngle) * (ringR - depthOffset)
				local cz = math.sin(jitterAngle) * (ringR - depthOffset)
				local crowdHeight = math.random(170, 240) / 100
				-- 70% body color, 30% bright robe color for visual variety
				local color
				if math.random() < 0.3 then
					color = Color3.fromRGB(
						math.random(180, 255),
						math.random(60, 200),
						math.random(60, 200)
					)
				else
					color = Color3.fromRGB(
						math.random(80, 160),
						math.random(60, 130),
						math.random(50, 110)
					)
				end
				part({
					Name = `Crowd_T{tier}_{i}_{slot}`,
					Size = Vector3.new(1.6, crowdHeight, 1.6),
					Material = Enum.Material.Fabric,
					Color = color,
					CanCollide = false,
				}, parent).CFrame = CFrame.new(cx, benchY + 1.25 + crowdHeight / 2, cz)
					* CFrame.Angles(0, -jitterAngle + math.pi / 2, math.rad(math.random(-4, 4)))

				-- Heads: smaller skin-tone cube on top
				part({
					Name = `Head_T{tier}_{i}_{slot}`,
					Size = Vector3.new(0.8, 0.8, 0.8),
					Material = Enum.Material.Plastic,
					Color = Color3.fromRGB(
						math.random(180, 230),
						math.random(140, 190),
						math.random(110, 150)
					),
					CanCollide = false,
				}, parent).CFrame = CFrame.new(cx, benchY + 1.25 + crowdHeight + 0.5, cz)
			end
		end
	end

	-- Tall outer wall behind the topmost tier — completely seals the back of
	-- the crowd so no sky shows through from any angle.
	local backR = ARENA_RADIUS + 6 + (TIERS + 1) * TIER_RADIAL_STEP
	local backY = WALL_HEIGHT + (TIERS + 1) * TIER_RISE + FLOOR_Y
	for i = 1, SEGS do
		local angle = (i / SEGS) * math.pi * 2
		part({
			Name = `BackWall_{i}`,
			Size = Vector3.new(20, 30, 4),
			Material = Enum.Material.Slate,
			Color = STONE_BASE,
		}, parent).CFrame = CFrame.new(
			math.cos(angle) * backR,
			backY + 15,
			math.sin(angle) * backR
		) * CFrame.Angles(0, -angle + math.pi / 2, 0)
	end
end

-- ---- Alcove braziers (between gates) -----------------------------------

local function buildBraziers(parent: Folder)
	local COUNT = 12
	for i = 1, COUNT do
		local angle = (i / COUNT) * math.pi * 2 + math.pi / COUNT
		-- Pull braziers further inside so they can't double as launch pads.
		local r = ARENA_RADIUS - 18
		local x = math.cos(angle) * r
		local z = math.sin(angle) * r
		local pillar = part({
			Name = `Brazier_{i}`,
			Size = Vector3.new(1.8, 18, 1.8),
			Position = Vector3.new(x, 9 + FLOOR_Y, z),
			Material = Enum.Material.Marble,
			Color = STONE_DARK,
		}, parent)
		local bowl = part({
			Name = `BrazierBowl_{i}`,
			Size = Vector3.new(3, 1.2, 3),
			Position = Vector3.new(x, 18.5 + FLOOR_Y, z),
			Material = Enum.Material.Metal,
			Color = Color3.fromRGB(110, 70, 40),
			CanCollide = false,
		}, parent)
		local fire = Instance.new("Fire")
		fire.Heat = 16
		fire.Size = 8
		fire.Color = Color3.fromRGB(255, 145, 50)
		fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
		fire.Parent = bowl
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 100)
		light.Range = 16
		light.Brightness = 2
		light.Parent = bowl
	end
end

-- ---- Banners between gates ---------------------------------------------

local function buildBanners(parent: Folder)
	-- Banners hang from the upper tier of arches, midway between each pair of
	-- gates. Crimson cloth with a gold trim.
	local COUNT = 8
	for i = 1, COUNT do
		local angle = (i / COUNT) * math.pi * 2 + math.pi / COUNT
		local r = ARENA_RADIUS + 4
		local x = math.cos(angle) * r
		local z = math.sin(angle) * r

		local cloth = part({
			Name = `Banner_{i}`,
			Size = Vector3.new(10, 18, 0.4),
			Material = Enum.Material.Fabric,
			Color = Color3.fromRGB(140, 25, 30),
			CanCollide = false,
		}, parent)
		cloth.CFrame = CFrame.new(x, WALL_HEIGHT + 8 + FLOOR_Y, z)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)

		-- Gold trim along top
		part({
			Name = `BannerTop_{i}`,
			Size = Vector3.new(10.5, 1, 0.6),
			Material = Enum.Material.Marble,
			Color = GOLD,
			CanCollide = false,
		}, parent).CFrame = CFrame.new(x, WALL_HEIGHT + 16.5 + FLOOR_Y, z)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)

		-- Gold tassels along bottom
		part({
			Name = `BannerBot_{i}`,
			Size = Vector3.new(10.5, 0.5, 0.6),
			Material = Enum.Material.Marble,
			Color = GOLD,
			CanCollide = false,
		}, parent).CFrame = CFrame.new(x, WALL_HEIGHT - 1 + FLOOR_Y, z)
			* CFrame.Angles(0, -angle + math.pi / 2, 0)
	end
end

-- ---- Ambient particles: embers + dust ----------------------------------

local function buildAtmosphere(parent: Folder)
	-- Central particle emitter for dust motes
	local hub = part({
		Name = "AtmosphereHub",
		Size = Vector3.new(1, 1, 1),
		Position = Vector3.new(0, 35, 0),
		Material = Enum.Material.SmoothPlastic,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
		CanCollide = false,
	}, parent)

	-- Dust motes: slow, large area
	local dustAtt = Instance.new("Attachment")
	dustAtt.Parent = hub
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(220, 195, 150))
	dust.Lifetime = NumberRange.new(6, 10)
	dust.Rate = 50
	dust.Speed = NumberRange.new(0.5, 2)
	dust.SpreadAngle = Vector2.new(180, 180)
	dust.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	dust.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.5, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	dust.Rotation = NumberRange.new(0, 360)
	dust.LightInfluence = 0
	dust.Parent = dustAtt

	-- Embers: rising hot particles from braziers' general area
	local emberAtt = Instance.new("Attachment")
	emberAtt.Position = Vector3.new(0, -20, 0)
	emberAtt.Parent = hub
	local ember = Instance.new("ParticleEmitter")
	ember.Texture = "rbxasset://textures/particles/fire_main.dds"
	ember.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 100)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 50, 30)),
	})
	ember.Lifetime = NumberRange.new(2, 4)
	ember.Rate = 30
	ember.Speed = NumberRange.new(2, 4)
	ember.SpreadAngle = Vector2.new(40, 40)
	ember.Acceleration = Vector3.new(0, 2, 0)
	ember.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	ember.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	ember.LightEmission = 0.8
	ember.Parent = emberAtt
end

-- ---- Spawn points ------------------------------------------------------

local function buildSpawnPoints(parent: Folder)
	spawnPoints = {}
	local POINTS = 16
	for i = 1, POINTS do
		local angle = (i / POINTS) * math.pi * 2
		local r = ARENA_RADIUS - 22
		local x = math.cos(angle) * r
		local z = math.sin(angle) * r
		table.insert(spawnPoints, CFrame.new(x, FLOOR_Y + 4, z) * CFrame.Angles(0, -angle + math.pi, 0))

		-- Floating gold marker so players can see spawn rings.
		part({
			Name = `SpawnMarker_{i}`,
			Size = Vector3.new(4, 0.2, 4),
			Position = Vector3.new(x, FLOOR_Y + 0.3, z),
			Material = Enum.Material.Neon,
			Color = GOLD,
			Transparency = 0.4,
			CanCollide = false,
		}, parent)
	end
end

-- ---- Workspace cleanup -------------------------------------------------

-- Anything wider than 200 studs and very thin sitting at/near y=0 is treated
-- as a default baseplate and removed. Belt-and-suspenders: also catch parts
-- added later (rare, but defensive).
local function looksLikeBaseplate(p: BasePart): boolean
	if not p:IsA("BasePart") then return false end
	local s = p.Size
	if s.Y > 4 then return false end
	if s.X < 200 or s.Z < 200 then return false end
	if math.abs(p.Position.Y) > 5 then return false end
	-- Don't accidentally delete OUR sand floor (which we name "SandBase").
	if p.Name == "SandBase" then return false end
	-- Avoid deleting the hypogeum floor/ceiling (parented under Workspace.Hypogeum).
	if p:FindFirstAncestor("Hypogeum") then return false end
	return true
end

local function removeDefaultBaseplate()
	for _, child in Workspace:GetChildren() do
		if child:IsA("BasePart") and looksLikeBaseplate(child) then
			child:Destroy()
		elseif child.Name == "Baseplate" or child.Name == "Base" then
			child:Destroy()
		elseif child:IsA("SpawnLocation") and not child:FindFirstAncestor("Hypogeum") then
			child:Destroy()
		end
	end
	-- Keep watching: anything baseplate-shaped that gets added later goes too.
	Workspace.ChildAdded:Connect(function(child)
		task.wait(0.05) -- let properties settle
		if child:IsA("BasePart") and looksLikeBaseplate(child) then
			child:Destroy()
		end
	end)
end

-- ---- Lighting / atmosphere ---------------------------------------------

local function applyAtmosphere()
	-- Dim Gladiator-movie style: low ambient, heavy amber/brown haze, late
	-- afternoon sun. Torches do the visible lighting work.
	Lighting.Ambient = Color3.fromRGB(50, 40, 30)
	Lighting.OutdoorAmbient = Color3.fromRGB(95, 75, 55)
	Lighting.Brightness = 1.2
	Lighting.ClockTime = 17.5 -- late golden hour
	Lighting.GeographicLatitude = 41.9
	Lighting.FogColor = Color3.fromRGB(140, 110, 80)
	Lighting.FogStart = 120
	Lighting.FogEnd = 600
	Lighting.ColorShift_Top = Color3.fromRGB(60, 30, 10)
	Lighting.ColorShift_Bottom = Color3.fromRGB(40, 25, 15)

	-- Atmosphere: thick, dusty, golden — feels like the Colosseum at dusk.
	local atm = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
	atm.Density = 0.45
	atm.Offset = 0.2
	atm.Color = Color3.fromRGB(200, 165, 130)
	atm.Decay = Color3.fromRGB(120, 85, 55)
	atm.Glare = 0.3
	atm.Haze = 2.5

	-- Soft sun rays
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect") or Instance.new("SunRaysEffect", Lighting)
	rays.Intensity = 0.18
	rays.Spread = 0.7

	-- Stronger bloom so torches and gold trim glow against the dim scene.
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect") or Instance.new("BloomEffect", Lighting)
	bloom.Intensity = 0.8
	bloom.Size = 32
	bloom.Threshold = 0.85

	-- Color correction: crush blacks, slight orange tint.
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		or Instance.new("ColorCorrectionEffect", Lighting)
	cc.Brightness = -0.05
	cc.Contrast = 0.18
	cc.Saturation = -0.1
	cc.TintColor = Color3.fromRGB(255, 220, 180)

	-- DOF cinematic
	local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect") or Instance.new("DepthOfFieldEffect", Lighting)
	dof.FarIntensity = 0.25
	dof.FocusDistance = 80
	dof.InFocusRadius = 60
	dof.NearIntensity = 0.0
end

-- ---- Public API --------------------------------------------------------

function ArenaService.build()
	if arenaFolder then return end
	removeDefaultBaseplate()
	applyAtmosphere()

	local folder = Instance.new("Folder")
	folder.Name = ARENA_TAG
	folder.Parent = Workspace
	arenaFolder = folder

	-- N / E / S / W gates
	local gateAngles = { 0, math.pi / 2, math.pi, math.pi * 1.5 }

	buildFloor(folder)
	buildOuterWall(folder, gateAngles)
	buildArchedTier(folder, WALL_HEIGHT + FLOOR_Y + 1, TIER1_HEIGHT, "Tier1")
	buildArchedTier(folder, WALL_HEIGHT + TIER1_HEIGHT + FLOOR_Y + 3, TIER2_HEIGHT, "Tier2")
	for i, a in gateAngles do buildGate(folder, a, i) end
	buildInnerColumns(folder)
	buildBleachers(folder)
	buildBraziers(folder)
	buildBanners(folder)
	buildAtmosphere(folder)
	buildSpawnPoints(folder)
end

function ArenaService.spawnAt(player: Player, index: number)
	if not spawnPoints[index] then return end
	local char = player.Character or player.CharacterAdded:Wait()
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		(hrp :: BasePart).CFrame = spawnPoints[index]
	end
end

function ArenaService.getSpawn(index: number): CFrame?
	return spawnPoints[index]
end

function ArenaService.spawnCount(): number
	return #spawnPoints
end

function ArenaService.center(): Vector3
	return Vector3.new(0, FLOOR_Y + 4, 0)
end

return ArenaService
