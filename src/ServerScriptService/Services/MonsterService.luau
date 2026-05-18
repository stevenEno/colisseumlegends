--!strict
-- Spawns the menagerie: lions, hydras, kraken, etc.
-- Monsters are simple Models with a Humanoid; AI is server-side seek-and-strike.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)

local CombatService = require(script.Parent.CombatService)

local MonsterService = {}

export type MonsterDef = {
	id: string,
	name: string,
	health: number,
	damage: number,
	attackRange: number,
	moveSpeed: number,
	xpReward: number,
	denariiReward: number,
	color: Color3,
	scale: Vector3,
}

local DEFS: { [string]: MonsterDef } = {
	arena_lion = {
		id = "arena_lion", name = "Arena Lion",
		health = 140, damage = 12, attackRange = 7, moveSpeed = 14,
		xpReward = 40, denariiReward = 25,
		color = Color3.fromRGB(190, 130, 70),
		scale = Vector3.new(5, 4, 8),
	},
	hydra = {
		id = "hydra", name = "Lernean Hydra",
		health = 420, damage = 20, attackRange = 11, moveSpeed = 8,
		xpReward = 120, denariiReward = 80,
		color = Color3.fromRGB(60, 130, 90),
		scale = Vector3.new(8, 10, 14),
	},
	cyclops = {
		id = "cyclops", name = "Cyclops of Polyphemus",
		health = 600, damage = 26, attackRange = 9, moveSpeed = 9,
		xpReward = 180, denariiReward = 140,
		color = Color3.fromRGB(160, 140, 110),
		scale = Vector3.new(6, 18, 6),
	},
	kraken_tentacle = {
		id = "kraken_tentacle", name = "Tentacle of the Kraken",
		health = 220, damage = 16, attackRange = 12, moveSpeed = 0,
		xpReward = 60, denariiReward = 40,
		color = Color3.fromRGB(80, 50, 110),
		scale = Vector3.new(3, 22, 3),
	},
	odyssean_wolf = {
		id = "odyssean_wolf", name = "Wolf of the Underworld",
		health = 80, damage = 8, attackRange = 6, moveSpeed = 15,
		xpReward = 25, denariiReward = 18,
		color = Color3.fromRGB(60, 60, 70),
		scale = Vector3.new(3, 3, 6),
	},
	tiger = {
		id = "tiger", name = "Bengal Tiger",
		health = 180, damage = 16, attackRange = 7, moveSpeed = 17,
		xpReward = 70, denariiReward = 45,
		color = Color3.fromRGB(220, 130, 50),
		scale = Vector3.new(3.5, 3.5, 7),
	},
	boar = {
		id = "boar", name = "Calydonian Boar",
		health = 220, damage = 18, attackRange = 6, moveSpeed = 13,
		xpReward = 60, denariiReward = 38,
		color = Color3.fromRGB(80, 65, 50),
		scale = Vector3.new(3, 2.5, 5),
	},
	elephant = {
		id = "elephant", name = "War Elephant",
		health = 700, damage = 32, attackRange = 9, moveSpeed = 8,
		xpReward = 200, denariiReward = 160,
		color = Color3.fromRGB(150, 145, 140),
		scale = Vector3.new(8, 10, 14),
	},
	titan_boss = {
		id = "titan_boss", name = "Titan of the Sand",
		health = 1500, damage = 40, attackRange = 12, moveSpeed = 10,
		xpReward = 500, denariiReward = 400,
		color = Color3.fromRGB(90, 80, 70),
		scale = Vector3.new(10, 24, 10),
	},
}

type Monster = {
	def: MonsterDef,
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	alive: boolean,
	lastAttackAt: number,
}

local active: { [string]: Monster } = {}
local nextId = 0

-- Helper: build a part and weld it to `root`.
local function welded(model: Model, root: BasePart, name: string,
	size: Vector3, color: Color3, offset: CFrame, material: Enum.Material?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Material = material or Enum.Material.SmoothPlastic
	p.Color = color
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.CFrame = root.CFrame * offset
	p.Parent = model
	local w = Instance.new("Weld")
	w.Part0 = root
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	return p
end

-- Tiger: similar to wolf but bigger, orange with black stripes.
local function buildTigerShape(model: Model, root: BasePart, def: MonsterDef)
	local body = def.color
	local stripe = Color3.fromRGB(40, 25, 15)
	local dark = body:Lerp(Color3.new(0, 0, 0), 0.3)
	welded(model, root, "Body", Vector3.new(2.5, 2, 4.5), body, CFrame.new(0, 0, 0))
	-- Stripes along the body
	for i = 1, 4 do
		welded(model, root, `Stripe_{i}`, Vector3.new(2.6, 0.2, 0.4), stripe,
			CFrame.new(0, 0.5 - i * 0.3, -1.8 + i * 0.9))
	end
	welded(model, root, "Head", Vector3.new(1.8, 1.8, 1.8), body, CFrame.new(0, 0.4, -2.8))
	welded(model, root, "Snout", Vector3.new(1.1, 0.9, 1.4), dark, CFrame.new(0, 0, -3.8))
	-- Tiger ears (small, rounded)
	welded(model, root, "EarL", Vector3.new(0.4, 0.5, 0.4), dark, CFrame.new(-0.5, 1.4, -2.5))
	welded(model, root, "EarR", Vector3.new(0.4, 0.5, 0.4), dark, CFrame.new(0.5, 1.4, -2.5))
	-- Glowing green eyes
	welded(model, root, "EyeL", Vector3.new(0.25, 0.2, 0.1),
		Color3.fromRGB(120, 255, 100), CFrame.new(-0.45, 0.5, -3.6), Enum.Material.Neon)
	welded(model, root, "EyeR", Vector3.new(0.25, 0.2, 0.1),
		Color3.fromRGB(120, 255, 100), CFrame.new(0.45, 0.5, -3.6), Enum.Material.Neon)
	-- Thicker, more muscular legs
	welded(model, root, "LegFL", Vector3.new(0.75, 2.5, 0.75), body, CFrame.new(-1.0, -2.2, -1.8))
	welded(model, root, "LegFR", Vector3.new(0.75, 2.5, 0.75), body, CFrame.new(1.0, -2.2, -1.8))
	welded(model, root, "LegBL", Vector3.new(0.75, 2.5, 0.75), body, CFrame.new(-1.0, -2.2, 1.8))
	welded(model, root, "LegBR", Vector3.new(0.75, 2.5, 0.75), body, CFrame.new(1.0, -2.2, 1.8))
	welded(model, root, "Tail", Vector3.new(0.4, 0.4, 2.5),
		body, CFrame.new(0, 0.6, 3.0) * CFrame.Angles(math.rad(-25), 0, 0))
	-- Tail tip (dark)
	welded(model, root, "TailTip", Vector3.new(0.45, 0.45, 0.5), dark, CFrame.new(0, 1.1, 4.0))
end

-- Boar: low-slung, gray, with curved tusks.
local function buildBoarShape(model: Model, root: BasePart, def: MonsterDef)
	local body = def.color
	local tuskColor = Color3.fromRGB(230, 220, 200)
	welded(model, root, "Body", Vector3.new(2.8, 2.2, 4.5), body, CFrame.new(0, 0, 0))
	-- Head (lower than body, more forward)
	welded(model, root, "Head", Vector3.new(1.8, 1.8, 1.5), body, CFrame.new(0, -0.2, -2.6))
	-- Snout
	welded(model, root, "Snout", Vector3.new(1.0, 0.9, 1.2), body:Lerp(Color3.new(0, 0, 0), 0.2),
		CFrame.new(0, -0.4, -3.4))
	-- Two curved tusks
	welded(model, root, "TuskL", Vector3.new(0.25, 0.8, 0.25), tuskColor,
		CFrame.new(-0.35, -0.1, -3.6) * CFrame.Angles(math.rad(15), 0, 0))
	welded(model, root, "TuskR", Vector3.new(0.25, 0.8, 0.25), tuskColor,
		CFrame.new(0.35, -0.1, -3.6) * CFrame.Angles(math.rad(15), 0, 0))
	-- Red angry eyes
	welded(model, root, "EyeL", Vector3.new(0.18, 0.18, 0.1),
		Color3.fromRGB(220, 30, 30), CFrame.new(-0.5, 0.2, -3.2), Enum.Material.Neon)
	welded(model, root, "EyeR", Vector3.new(0.18, 0.18, 0.1),
		Color3.fromRGB(220, 30, 30), CFrame.new(0.5, 0.2, -3.2), Enum.Material.Neon)
	-- Stubby legs (short and thick)
	welded(model, root, "LegFL", Vector3.new(0.7, 1.6, 0.7), body, CFrame.new(-0.9, -1.5, -1.5))
	welded(model, root, "LegFR", Vector3.new(0.7, 1.6, 0.7), body, CFrame.new(0.9, -1.5, -1.5))
	welded(model, root, "LegBL", Vector3.new(0.7, 1.6, 0.7), body, CFrame.new(-0.9, -1.5, 1.5))
	welded(model, root, "LegBR", Vector3.new(0.7, 1.6, 0.7), body, CFrame.new(0.9, -1.5, 1.5))
	-- Tail (short, curly — approximated)
	welded(model, root, "Tail", Vector3.new(0.3, 0.3, 0.8), body, CFrame.new(0, 0.4, 2.4))
	-- Bristle stripe
	welded(model, root, "Bristle", Vector3.new(0.4, 0.6, 3),
		body:Lerp(Color3.new(0, 0, 0), 0.5), CFrame.new(0, 1.2, 0))
end

-- Elephant: massive gray body, trunk, tusks, big ears.
local function buildElephantShape(model: Model, root: BasePart, def: MonsterDef)
	local body = def.color
	local tuskColor = Color3.fromRGB(230, 220, 200)
	welded(model, root, "Body", Vector3.new(6, 7, 10), body, CFrame.new(0, 0, 0))
	-- Head
	welded(model, root, "Head", Vector3.new(5, 5, 4), body, CFrame.new(0, 1, -6))
	-- Trunk — three segments curving down
	welded(model, root, "Trunk1", Vector3.new(1.5, 1.5, 2.5), body, CFrame.new(0, -0.5, -8))
	welded(model, root, "Trunk2", Vector3.new(1.2, 1.2, 2), body, CFrame.new(0, -2, -8.5))
	welded(model, root, "Trunk3", Vector3.new(1, 1, 1.5), body, CFrame.new(0, -3.4, -8))
	-- Tusks
	welded(model, root, "TuskL", Vector3.new(0.5, 0.5, 3.5), tuskColor,
		CFrame.new(-1.6, -1.5, -8) * CFrame.Angles(math.rad(20), 0, 0))
	welded(model, root, "TuskR", Vector3.new(0.5, 0.5, 3.5), tuskColor,
		CFrame.new(1.6, -1.5, -8) * CFrame.Angles(math.rad(20), 0, 0))
	-- Big ears
	welded(model, root, "EarL", Vector3.new(0.4, 4, 3.5),
		body:Lerp(Color3.fromRGB(180, 90, 90), 0.2), CFrame.new(-3, 1.5, -5.5))
	welded(model, root, "EarR", Vector3.new(0.4, 4, 3.5),
		body:Lerp(Color3.fromRGB(180, 90, 90), 0.2), CFrame.new(3, 1.5, -5.5))
	-- Eyes
	welded(model, root, "EyeL", Vector3.new(0.3, 0.3, 0.15),
		Color3.fromRGB(60, 40, 20), CFrame.new(-1.5, 1.5, -7.5))
	welded(model, root, "EyeR", Vector3.new(0.3, 0.3, 0.15),
		Color3.fromRGB(60, 40, 20), CFrame.new(1.5, 1.5, -7.5))
	-- Four thick pillar legs
	welded(model, root, "LegFL", Vector3.new(1.8, 5.5, 1.8), body, CFrame.new(-2, -6.3, -3))
	welded(model, root, "LegFR", Vector3.new(1.8, 5.5, 1.8), body, CFrame.new(2, -6.3, -3))
	welded(model, root, "LegBL", Vector3.new(1.8, 5.5, 1.8), body, CFrame.new(-2, -6.3, 3))
	welded(model, root, "LegBR", Vector3.new(1.8, 5.5, 1.8), body, CFrame.new(2, -6.3, 3))
	-- Tail
	welded(model, root, "Tail", Vector3.new(0.4, 0.4, 3),
		body, CFrame.new(0, 0, 6.5) * CFrame.Angles(math.rad(-30), 0, 0))
end

-- Titan: huge armored humanoid final boss.
local function buildTitanShape(model: Model, root: BasePart, def: MonsterDef)
	local body = def.color
	local armor = Color3.fromRGB(60, 50, 45)
	local gold = Color3.fromRGB(180, 140, 60)
	welded(model, root, "Torso", Vector3.new(8, 10, 4), body, CFrame.new(0, 2, 0))
	-- Massive armored shoulders
	welded(model, root, "ShoulderL", Vector3.new(3, 2, 3), armor, CFrame.new(-5, 6, 0))
	welded(model, root, "ShoulderR", Vector3.new(3, 2, 3), armor, CFrame.new(5, 6, 0))
	-- Arms
	welded(model, root, "ArmL", Vector3.new(2.5, 8, 2.5), body, CFrame.new(-5.5, 0, 0))
	welded(model, root, "ArmR", Vector3.new(2.5, 8, 2.5), body, CFrame.new(5.5, 0, 0))
	-- Massive sword in right hand
	welded(model, root, "TitanSword", Vector3.new(1.5, 14, 0.4),
		Color3.fromRGB(180, 180, 200), CFrame.new(6.5, -5, -1), Enum.Material.Metal)
	-- Head — helmet with gold trim
	welded(model, root, "Head", Vector3.new(3.5, 4, 3.5), armor, CFrame.new(0, 9, 0))
	welded(model, root, "HelmetCrest", Vector3.new(0.5, 1.5, 3),
		Color3.fromRGB(200, 30, 30), CFrame.new(0, 11, 0))
	welded(model, root, "HelmetTrim", Vector3.new(4, 0.4, 4), gold,
		CFrame.new(0, 7.2, 0), Enum.Material.Metal)
	-- Glowing red visor (eye slit)
	welded(model, root, "Visor", Vector3.new(2.5, 0.3, 0.2),
		Color3.fromRGB(255, 40, 40), CFrame.new(0, 9.4, -1.8), Enum.Material.Neon)
	-- Legs — two thick pillars
	welded(model, root, "LegL", Vector3.new(3, 8, 3), body, CFrame.new(-2, -7, 0))
	welded(model, root, "LegR", Vector3.new(3, 8, 3), body, CFrame.new(2, -7, 0))
	-- Greaves
	welded(model, root, "GreaveL", Vector3.new(3.2, 3, 3.2), armor, CFrame.new(-2, -10, 0))
	welded(model, root, "GreaveR", Vector3.new(3.2, 3, 3.2), armor, CFrame.new(2, -10, 0))
end

-- Wolf-shaped model: body + head with snout, four legs, ears, eyes, tail.
local function buildWolfShape(model: Model, root: BasePart, def: MonsterDef)
	local body = def.color
	local dark = def.color:Lerp(Color3.new(0, 0, 0), 0.4)
	local snout = def.color:Lerp(Color3.new(0, 0, 0), 0.2)
	-- Head + snout
	welded(model, root, "Head", Vector3.new(1.6, 1.6, 1.8), body, CFrame.new(0, 0.4, -2.5))
	welded(model, root, "Snout", Vector3.new(1.0, 0.8, 1.4), snout, CFrame.new(0, 0.1, -3.5))
	-- Ears (two small triangles, faked with thin parts)
	welded(model, root, "EarL", Vector3.new(0.5, 0.8, 0.4), dark, CFrame.new(-0.5, 1.4, -2.3))
	welded(model, root, "EarR", Vector3.new(0.5, 0.8, 0.4), dark, CFrame.new(0.5, 1.4, -2.3))
	-- Eyes (yellow neon dots)
	welded(model, root, "EyeL", Vector3.new(0.2, 0.2, 0.1),
		Color3.fromRGB(255, 220, 80), CFrame.new(-0.4, 0.5, -3.3), Enum.Material.Neon)
	welded(model, root, "EyeR", Vector3.new(0.2, 0.2, 0.1),
		Color3.fromRGB(255, 220, 80), CFrame.new(0.4, 0.5, -3.3), Enum.Material.Neon)
	-- Four legs
	welded(model, root, "LegFL", Vector3.new(0.6, 2.2, 0.6), dark, CFrame.new(-0.9, -2, -1.5))
	welded(model, root, "LegFR", Vector3.new(0.6, 2.2, 0.6), dark, CFrame.new(0.9, -2, -1.5))
	welded(model, root, "LegBL", Vector3.new(0.6, 2.2, 0.6), dark, CFrame.new(-0.9, -2, 1.5))
	welded(model, root, "LegBR", Vector3.new(0.6, 2.2, 0.6), dark, CFrame.new(0.9, -2, 1.5))
	-- Tail (angled up and back)
	welded(model, root, "Tail", Vector3.new(0.4, 0.4, 2),
		dark, CFrame.new(0, 0.6, 2.5) * CFrame.Angles(math.rad(-30), 0, 0))
	-- Fur stripe along the back
	welded(model, root, "Stripe", Vector3.new(0.6, 0.3, 3.5), dark, CFrame.new(0, 0.85, 0))
end

local function buildModel(def: MonsterDef, spawnAt: CFrame): Model
	local model = Instance.new("Model")
	model.Name = def.name

	-- Quadruped / custom shapes hide the cube root and use welded sub-parts.
	local quadrupeds = {
		odyssean_wolf = true, tiger = true, boar = true,
		elephant = true,
	}
	local custom = quadrupeds[def.id] or def.id == "titan_boss"

	local rootSize: Vector3
	if def.id == "odyssean_wolf" then rootSize = Vector3.new(2, 1.8, 4)
	elseif def.id == "tiger" then rootSize = Vector3.new(2.5, 2, 4.5)
	elseif def.id == "boar" then rootSize = Vector3.new(2.8, 2.2, 4.5)
	elseif def.id == "elephant" then rootSize = Vector3.new(6, 7, 10)
	elseif def.id == "titan_boss" then rootSize = Vector3.new(4, 4, 3)
	else rootSize = def.scale end

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = rootSize
	root.Material = Enum.Material.SmoothPlastic
	root.Color = def.color
	root.Anchored = false
	root.CanCollide = true
	root.Transparency = custom and 1 or 0
	root.CFrame = spawnAt
	root.Parent = model
	model.PrimaryPart = root

	if def.id == "odyssean_wolf" then
		buildWolfShape(model, root, def)
	elseif def.id == "tiger" then
		buildTigerShape(model, root, def)
	elseif def.id == "boar" then
		buildBoarShape(model, root, def)
	elseif def.id == "elephant" then
		buildElephantShape(model, root, def)
	elseif def.id == "titan_boss" then
		buildTitanShape(model, root, def)
	else
		-- Generic monster head (legacy shape: hydra, cyclops, kraken_tentacle)
		local head = Instance.new("Part")
		head.Name = "Head"
		head.Size = Vector3.new(def.scale.X * 0.7, def.scale.Y * 0.25, def.scale.X * 0.7)
		head.Material = Enum.Material.SmoothPlastic
		head.Color = def.color:Lerp(Color3.new(0, 0, 0), 0.2)
		head.CFrame = root.CFrame * CFrame.new(0, def.scale.Y * 0.45, 0)
		head.CanCollide = false
		head.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = head
		weld.Parent = root
	end

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = def.health
	hum.Health = def.health
	hum.WalkSpeed = def.moveSpeed
	hum.AutoRotate = true
	-- Hip heights tuned so legs land on the floor instead of clipping.
	if def.id == "odyssean_wolf" then hum.HipHeight = 2
	elseif def.id == "tiger" then hum.HipHeight = 2.2
	elseif def.id == "boar" then hum.HipHeight = 1.4
	elseif def.id == "elephant" then hum.HipHeight = 5
	elseif def.id == "titan_boss" then hum.HipHeight = 11 end
	hum.Parent = model

	-- Keep all NPCs (monsters, bots) in a single folder so client-side target
	-- pickers can iterate it cheaply.
	local npcFolder = Workspace:FindFirstChild("NPCs") or (function()
		local f = Instance.new("Folder")
		f.Name = "NPCs"
		f.Parent = Workspace
		return f
	end)()
	model.Parent = npcFolder
	return model
end

local function nearestPlayer(root: BasePart): Player?
	local best: Player? = nil
	local bestDist = math.huge
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 then
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local dist = (root.Position - (hrp :: BasePart).Position).Magnitude
				if dist < bestDist then
					bestDist = dist
					best = player
				end
			end
		end
	end
	return best
end

local function aiTick(m: Monster)
	if not m.alive then return end
	if m.humanoid.Health <= 0 then
		m.alive = false
		return
	end
	-- If the model is stunned (just took damage), skip this tick — don't move,
	-- don't attack. Visible bounce-back has time to play out.
	local stunnedUntil = m.model:GetAttribute("StunnedUntil")
	if typeof(stunnedUntil) == "number" and os.clock() < stunnedUntil then
		-- Halt any pathing so the knockback velocity isn't immediately overridden.
		m.humanoid:MoveTo(m.root.Position)
		return
	end
	if m.def.moveSpeed > 0 then
		local target = nearestPlayer(m.root)
		if target and target.Character then
			local hrp = target.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				m.humanoid:MoveTo((hrp :: BasePart).Position)
				local dist = (m.root.Position - (hrp :: BasePart).Position).Magnitude
				if dist <= m.def.attackRange and os.clock() - m.lastAttackAt > 1.2 then
					m.lastAttackAt = os.clock()
					if CombatService.applyAIDamage then
						CombatService.applyAIDamage(target, m.def.damage, m.def.name)
					end
				end
			end
		end
	else
		-- Stationary monster: scan and strike anything in range.
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and (m.root.Position - (hrp :: BasePart).Position).Magnitude <= m.def.attackRange then
				if os.clock() - m.lastAttackAt > 1.5 then
					m.lastAttackAt = os.clock()
					if CombatService.applyAIDamage then
						CombatService.applyAIDamage(player, m.def.damage, m.def.name)
					end
				end
			end
		end
	end
end

function MonsterService.spawn(defId: string, position: Vector3, statMul: number?): string?
	local baseDef = DEFS[defId]
	if not baseDef then return nil end
	-- Clone-and-scale the def so the stat multiplier doesn't leak into other
	-- spawns of the same monster.
	local mul = statMul or 1.0
	local def = table.clone(baseDef)
	def.health = math.floor(def.health * mul)
	def.damage = math.floor(def.damage * math.min(mul, 1.5)) -- cap dmg scaling
	nextId += 1
	local id = `m_{nextId}`
	local model = buildModel(def, CFrame.new(position))
	local m: Monster = {
		def = def,
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model.PrimaryPart :: BasePart,
		alive = true,
		lastAttackAt = 0,
	}
	active[id] = m

	Remotes.event("MonsterSpawned"):FireAllClients({
		id = id, defId = defId, name = def.name, health = def.health,
		position = position,
	})

	-- AI loop for this monster
	task.spawn(function()
		while m.alive and m.model.Parent do
			aiTick(m)
			task.wait(0.3)
		end
	end)

	-- Death handling: any player damage to the model counts. We hook humanoid
	-- HealthChanged because Roblox combat tools and CombatService both reduce
	-- humanoid.Health directly on the target.
	m.humanoid.HealthChanged:Connect(function(h)
		Remotes.event("MonsterHealth"):FireAllClients({ id = id, health = h })
		if h <= 0 and m.alive then
			m.alive = false
			MonsterService.kill(id, nil)
		end
	end)

	return id
end

function MonsterService.kill(id: string, killer: Player?)
	local m = active[id]
	if not m then return end
	m.alive = false
	if m.model.Parent then
		m.model:Destroy()
	end
	active[id] = nil
	Remotes.event("MonsterDespawned"):FireAllClients({ id = id })
	-- Reward handled by mode handler via listener
	for _, fn in MonsterService._onKill do
		task.spawn(fn, id, m.def, killer)
	end
end

MonsterService._onKill = {} :: { (string, MonsterDef, Player?) -> () }

function MonsterService.onKill(fn: (string, MonsterDef, Player?) -> ())
	table.insert(MonsterService._onKill, fn)
end

function MonsterService.defs(): { [string]: MonsterDef }
	return DEFS
end

function MonsterService.activeCount(): number
	local n = 0
	for _ in active do n += 1 end
	return n
end

function MonsterService.clearAll()
	for id, _ in active do
		MonsterService.kill(id, nil)
	end
end

-- Register with CombatService so player-killed NPCs attribute correctly.
-- We resolve `humanoid → monster id` by walking the active table.
function MonsterService.bindCombat(combatService)
	combatService.onNpcKill(function(killer: Player, hum: Humanoid)
		for id, m in active do
			if m.humanoid == hum then
				MonsterService.kill(id, killer)
				return
			end
		end
	end)
end

return MonsterService
