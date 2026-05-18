--!strict
-- Spawns AI gladiator NPCs to fill matches. Bots:
--   * Live in Workspace.NPCs.Bots so the client target-picker finds them.
--   * Use a basic seek-and-strike AI that targets opposing players or bots.
--   * Are killed via the standard CombatService NPC path.
--   * Don't earn rewards or rank up — only humans do.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)

local BotService = {}

export type Bot = {
	id: string,
	name: string,
	team: number,           -- 0 = no team (FFA), 1+ = team index
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	alive: boolean,
	lastAttackAt: number,
	damage: number,
	walkSpeed: number,
	attackRange: number,
}

local active: { [string]: Bot } = {}
local nextId = 0

local FIRST_NAMES = {
	"Maximus", "Crixus", "Spartacus", "Decimus", "Quintus", "Lucius", "Cassius",
	"Achilles", "Odysseus", "Hector", "Ajax", "Telemachus", "Patroclus",
	"Brutus", "Gallus", "Tigris", "Vorenus", "Magnus", "Sextus",
}
local EPITHETS = {
	"the Bold", "the Quick", "of Capua", "of Ithaca", "the Veteran", "the Cruel",
	"Crowdpleaser", "Ironhand", "the Survivor", "the Lion", "the Wolf",
}

local function nicknameFor(): string
	return FIRST_NAMES[math.random(1, #FIRST_NAMES)] .. " " .. EPITHETS[math.random(1, #EPITHETS)]
end

local function npcFolder(): Folder
	local f = Workspace:FindFirstChild("NPCs")
	if not f then
		local n = Instance.new("Folder")
		n.Name = "NPCs"
		n.Parent = Workspace
		f = n
	end
	local bots = f:FindFirstChild("Bots")
	if not bots then
		local b = Instance.new("Folder")
		b.Name = "Bots"
		b.Parent = f
		bots = b
	end
	return bots :: Folder
end

local function teamColor(team: number): Color3
	if team == 1 then return Color3.fromRGB(160, 30, 30) end -- Crimson Eagles
	if team == 2 then return Color3.fromRGB(40, 70, 180) end -- Azure Wolves
	return Color3.fromRGB(120, 110, 95) -- neutral
end

local function buildBotModel(team: number, position: Vector3, displayName: string): Model
	local model = Instance.new("Model")
	model.Name = displayName

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 4, 1.5)
	root.Material = Enum.Material.SmoothPlastic
	root.Color = teamColor(team)
	root.Anchored = false
	root.CanCollide = true
	root.CFrame = CFrame.new(position)
	root.Parent = model
	model.PrimaryPart = root

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(1.5, 1.5, 1.5)
	head.Material = Enum.Material.SmoothPlastic
	head.Color = Color3.fromRGB(230, 200, 170)
	head.CanCollide = false
	head.CFrame = root.CFrame * CFrame.new(0, 2.5, 0)
	head.Parent = model
	local headWeld = Instance.new("WeldConstraint")
	headWeld.Part0 = root
	headWeld.Part1 = head
	headWeld.Parent = root

	-- Crude weapon visual (bots always carry a gladius look-alike)
	local sword = Instance.new("Part")
	sword.Name = "BotWeapon"
	sword.Size = Vector3.new(0.4, 3, 0.4)
	sword.Material = Enum.Material.Metal
	sword.Color = Color3.fromRGB(200, 200, 200)
	sword.CanCollide = false
	sword.CFrame = root.CFrame * CFrame.new(1.4, 0, -0.5)
	sword.Parent = model
	local swordWeld = Instance.new("WeldConstraint")
	swordWeld.Part0 = root
	swordWeld.Part1 = sword
	swordWeld.Parent = root

	-- BillboardGui name tag
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.new(0, 100, 0, 24)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.AlwaysOnTop = true
	bb.Parent = head
	local lbl = Instance.new("TextLabel")
	lbl.BackgroundTransparency = 1
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextStrokeTransparency = 0.3
	lbl.TextScaled = true
	lbl.Text = displayName .. " [BOT]"
	lbl.Parent = bb

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = Config.BaseHealth + 25 -- subarmalis equivalent
	hum.Health = hum.MaxHealth
	hum.WalkSpeed = 14
	hum.AutoRotate = true
	hum.Parent = model

	-- Team marker attribute (read by AI)
	model:SetAttribute("Team", team)

	model.Parent = npcFolder()
	return model
end

local function nearestEnemy(bot: Bot, players: { Player }): (Humanoid?, BasePart?)
	local CombatService = require(script.Parent.CombatService)
	local best: Humanoid? = nil
	local bestRoot: BasePart? = nil
	local bestDist = math.huge

	-- Players: skip same-team players when the bot has a team.
	for _, p in players do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum and root and hum.Health > 0 then
			local pTeam = CombatService.teamOf(p.UserId)
			if bot.team > 0 and pTeam == bot.team then continue end
			local dist = (bot.root.Position - (root :: BasePart).Position).Magnitude
			if dist < bestDist then bestDist = dist; best = hum; bestRoot = root :: BasePart end
		end
	end

	-- Other bots on the opposing team
	if bot.team > 0 then
		for _, other in active do
			if other ~= bot and other.alive and other.team ~= bot.team and other.team > 0 then
				local dist = (bot.root.Position - other.root.Position).Magnitude
				if dist < bestDist then bestDist = dist; best = other.humanoid; bestRoot = other.root end
			end
		end
	end

	return best, bestRoot
end

local function aiTick(bot: Bot)
	if not bot.alive or bot.humanoid.Health <= 0 then
		bot.alive = false
		return
	end
	-- Stun check (CombatService sets this on damage).
	local stunnedUntil = bot.model:GetAttribute("StunnedUntil")
	if typeof(stunnedUntil) == "number" and os.clock() < stunnedUntil then
		bot.humanoid:MoveTo(bot.root.Position)
		return
	end
	local players = Players:GetPlayers()
	local target, targetRoot = nearestEnemy(bot, players)
	if not target or not targetRoot then return end

	bot.humanoid:MoveTo(targetRoot.Position)
	local dist = (bot.root.Position - targetRoot.Position).Magnitude
	if dist <= bot.attackRange and os.clock() - bot.lastAttackAt > 1.0 then
		bot.lastAttackAt = os.clock()
		-- If targeting a player humanoid, deal damage via CombatService.
		local CombatService = require(script.Parent.CombatService)
		local model = target.Parent
		if model then
			local p = Players:GetPlayerFromCharacter(model)
			if p then
				CombatService.applyAIDamage(p, bot.damage, bot.id)
			else
				target.Health -= bot.damage -- bot-on-bot damage
			end
		end
	end
end

function BotService.spawn(team: number, position: Vector3): Bot
	nextId += 1
	local id = `bot_{nextId}`
	local name = nicknameFor()
	local model = buildBotModel(team, position, name)
	local bot: Bot = {
		id = id, name = name, team = team,
		model = model,
		humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid,
		root = model.PrimaryPart :: BasePart,
		alive = true,
		lastAttackAt = 0,
		damage = 16,
		walkSpeed = 14,
		attackRange = 7,
	}
	active[id] = bot

	bot.humanoid.HealthChanged:Connect(function(h)
		if h <= 0 and bot.alive then
			bot.alive = false
			task.delay(2, function()
				if model.Parent then model:Destroy() end
				active[id] = nil
			end)
		end
	end)

	task.spawn(function()
		while bot.alive and bot.model.Parent do
			aiTick(bot)
			task.wait(0.35)
		end
	end)

	return bot
end

function BotService.spawnSquad(team: number, positions: { Vector3 }): { Bot }
	local out: { Bot } = {}
	for _, pos in positions do
		table.insert(out, BotService.spawn(team, pos))
	end
	return out
end

function BotService.killAll()
	for id, bot in active do
		if bot.model.Parent then bot.model:Destroy() end
		active[id] = nil
	end
end

function BotService.activeCount(): number
	local n = 0
	for _ in active do n += 1 end
	return n
end

return BotService
