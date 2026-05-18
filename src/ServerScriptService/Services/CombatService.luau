--!strict
-- Server-authoritative combat. Targets are Humanoid Instances:
--   * Player humanoids → player-vs-player path (armor reduction, block, parry)
--   * Other humanoids (monsters, bots) → NPC path (raw damage)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config  = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local Armor   = require(Shared.Armor)
local Remotes = require(Shared.Remotes)

local PlayerDataService = require(script.Parent.PlayerDataService)

local CombatService = {}

type CombatState = {
	lastAttackAt: number,
	blocking: boolean,
	parryEndsAt: number,
	blockStartedAt: number,    -- when current block began (-1 if not blocking)
	blockCooldownUntil: number, -- block disabled until this time
	lastDodgeAt: number,
	weaponId: string,
	armorId: string,
	maxHealth: number,
}

local state: { [number]: CombatState } = {}

-- Team assignments for the current match. Keyed by UserId; nil = no team.
-- Mode handlers set these via setTeam/clearTeams. CombatService rejects
-- player-vs-player damage when attacker and victim share a non-nil team.
local teamOf: { [number]: number? } = {}

-- Spawn-protection grace period (seconds). Damage to a player whose grace is
-- still active is silently dropped. Set by `equip()` and cleared on timeout.
local graceUntil: { [number]: number } = {}

-- Listeners
local damageListeners: { (number, number, number) -> () } = {}
local killListeners: { (number, number) -> () } = {}      -- player→player kills
local npcKillListeners: { (Player, Humanoid) -> () } = {} -- player→npc kills

function CombatService.onDamage(fn) table.insert(damageListeners, fn) end
function CombatService.onKill(fn) table.insert(killListeners, fn) end
function CombatService.onNpcKill(fn: (Player, Humanoid) -> ()) table.insert(npcKillListeners, fn) end

function CombatService.setTeam(userId: number, team: number?)
	teamOf[userId] = team
end

function CombatService.clearTeams()
	teamOf = {}
end

function CombatService.teamOf(userId: number): number?
	return teamOf[userId]
end

local function getActiveLoadout(player: Player): (string, string)
	local profile = PlayerDataService.get(player.UserId)
	if not profile then return "gladius", "tunic" end
	local lo = profile.loadouts[profile.activeLoadout]
	return lo and lo.weaponId or "gladius", lo and lo.armorId or "tunic"
end

function CombatService.equip(player: Player)
	local weaponId, armorId = getActiveLoadout(player)
	local weapon = Weapons.get(weaponId)
	local armor  = Armor.get(armorId)
	local char = player.Character or player.CharacterAdded:Wait()
	local humanoid = char:WaitForChild("Humanoid") :: Humanoid
	local maxHealth = Config.BaseHealth + ((armor and armor.healthBonus) or 0)
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = 16 * (1 - ((armor and armor.speedPenalty) or 0))

	state[player.UserId] = {
		lastAttackAt = 0,
		blocking = false,
		parryEndsAt = 0,
		blockStartedAt = -1,
		blockCooldownUntil = 0,
		lastDodgeAt = 0,
		weaponId = weaponId,
		armorId = armorId,
		maxHealth = maxHealth,
	}

	Remotes.event("HealthUpdate"):FireClient(player, {
		health = maxHealth, maxHealth = maxHealth,
		weapon = weapon and weapon.name or weaponId,
		armor = armor and armor.name or armorId,
	})

	-- Visible weapon attach (handled by separate module to keep this file focused)
	local WeaponVisuals = require(script.Parent.WeaponVisuals)
	WeaponVisuals.attach(player, weaponId)

	-- 2-second spawn protection. Attach a visible ForceField that auto-destroys.
	local graceSeconds = Config.SpawnProtectionSeconds or 2
	graceUntil[player.UserId] = os.clock() + graceSeconds
	local existingFF = char:FindFirstChildOfClass("ForceField")
	if existingFF then existingFF:Destroy() end
	local ff = Instance.new("ForceField")
	ff.Visible = true
	ff.Parent = char
	task.delay(graceSeconds, function()
		if ff.Parent then ff:Destroy() end
	end)
end

local function inRange(attackerChar: Model, victimChar: Model, range: number): boolean
	local ap = attackerChar:FindFirstChild("HumanoidRootPart")
	local vp = victimChar:FindFirstChild("HumanoidRootPart")
	if not ap or not vp then return false end
	return ((ap :: BasePart).Position - (vp :: BasePart).Position).Magnitude <= range + 1.5
end

local function applyKnockback(attacker: Player, victimRoot: BasePart, strength: number)
	local attackerRoot = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart")
	if not attackerRoot then return end
	local dir = victimRoot.Position - (attackerRoot :: BasePart).Position
	if dir.Magnitude < 0.1 then return end
	dir = dir.Unit
	-- Horizontal push + small upward kick so it reads visually.
	victimRoot.AssemblyLinearVelocity = Vector3.new(dir.X * strength, 14, dir.Z * strength)
end

local function damagePlayerVictim(attacker: Player, victim: Player, rawDamage: number)
	if attacker == victim then return end
	-- Friendly fire prevention: same non-nil team blocks damage.
	local at = teamOf[attacker.UserId]
	local vt = teamOf[victim.UserId]
	if at ~= nil and vt ~= nil and at == vt then return end
	-- Spawn-protection grace period.
	if (graceUntil[victim.UserId] or 0) > os.clock() then return end
	local vState = state[victim.UserId]
	if not vState then return end
	local victimArmor = Armor.get(vState.armorId)
	local reduction = (victimArmor and victimArmor.damageReduction) or 0
	if vState.blocking then
		reduction = math.min(0.95, reduction + Config.BlockDamageReduction)
	end
	if os.clock() < vState.parryEndsAt then
		damagePlayerVictim(victim, attacker, rawDamage * 0.5)
		return
	end
	local final = math.max(1, math.floor(rawDamage * (1 - reduction) + 0.5))
	local hum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.Health -= final
	-- Knockback the victim away from the attacker.
	local vRoot = victim.Character and victim.Character:FindFirstChild("HumanoidRootPart")
	if vRoot then applyKnockback(attacker, vRoot :: BasePart, 35) end
	Remotes.event("DamageApplied"):FireAllClients({
		attackerId = attacker.UserId, victimId = victim.UserId,
		damage = final, blocked = vState.blocking,
	})
	Remotes.event("HealthUpdate"):FireClient(victim, { health = hum.Health, maxHealth = hum.MaxHealth })
	for _, fn in damageListeners do task.spawn(fn, attacker.UserId, victim.UserId, final) end
	if hum.Health <= 0 then
		Remotes.event("KillFeed"):FireAllClients({
			attackerName = attacker.Name, victimName = victim.Name, weaponId = vState.weaponId,
		})
		for _, fn in killListeners do task.spawn(fn, attacker.UserId, victim.UserId) end
	end
end

local function damageNpcVictim(attacker: Player, targetHum: Humanoid, rawDamage: number)
	local final = math.max(1, math.floor(rawDamage + 0.5))
	targetHum.Health -= final
	-- Knockback the NPC. They're server-owned so velocity sticks reliably.
	-- Force is much stronger than before so the hit reads visually.
	local model = targetHum.Parent
	local vRoot = model and (model :: any).PrimaryPart or
		(model and (model :: Model):FindFirstChild("HumanoidRootPart"))
	if vRoot then applyKnockback(attacker, vRoot :: BasePart, 65) end
	-- Stun: tag the model with StunnedUntil so the AI pauses for ~0.5s.
	if model then
		model:SetAttribute("StunnedUntil", os.clock() + 0.55)
	end
	Remotes.event("DamageApplied"):FireAllClients({
		attackerId = attacker.UserId, victimId = 0,
		victimModel = model, -- Instance reference for client highlight + damage number
		damage = final, victimName = model and model.Name or "NPC",
	})
	if targetHum.Health <= 0 then
		Remotes.event("KillFeed"):FireAllClients({
			attackerName = attacker.Name,
			victimName = (targetHum.Parent and targetHum.Parent.Name) or "NPC",
		})
		for _, fn in npcKillListeners do task.spawn(fn, attacker, targetHum) end
	end
end

-- Public so other code (e.g. bot AI) can apply damage to players.
function CombatService.applyAIDamage(victim: Player, rawDamage: number, sourceName: string)
	if (graceUntil[victim.UserId] or 0) > os.clock() then return end
	local st = state[victim.UserId]
	if not st then return end
	local victimArmor = Armor.get(st.armorId)
	local reduction = (victimArmor and victimArmor.damageReduction) or 0
	if st.blocking then reduction = math.min(0.95, reduction + Config.BlockDamageReduction) end
	local final = math.max(1, math.floor(rawDamage * (1 - reduction) + 0.5))
	local hum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.Health -= final
	Remotes.event("HealthUpdate"):FireClient(victim, { health = hum.Health, maxHealth = hum.MaxHealth })
	Remotes.event("DamageApplied"):FireAllClients({
		attackerId = 0, attackerName = sourceName,
		victimId = victim.UserId, damage = final,
	})
end

function CombatService.start()
	Remotes.event("AttackRequest").OnServerEvent:Connect(function(player, targetHum)
		-- Accept either a Humanoid or a Character model.
		local hum: Humanoid? = nil
		if typeof(targetHum) == "Instance" then
			if targetHum:IsA("Humanoid") then
				hum = targetHum
			elseif targetHum:IsA("Model") then
				local h = targetHum:FindFirstChildOfClass("Humanoid")
				if h then hum = h end
			end
		end
		if not hum or hum.Health <= 0 then return end
		local targetModel = hum.Parent
		if not targetModel or not targetModel:IsA("Model") then return end

		local st = state[player.UserId]
		if not st then return end
		local weapon = Weapons.get(st.weaponId)
		if not weapon then return end
		if not player.Character then return end

		local now = os.clock()
		local cooldown = math.max(Config.GlobalCooldown, 1 / weapon.speed)
		if now - st.lastAttackAt < cooldown then return end
		st.lastAttackAt = now

		if not inRange(player.Character, targetModel, weapon.range) then return end

		local victimPlayer = Players:GetPlayerFromCharacter(targetModel)
		if victimPlayer then
			damagePlayerVictim(player, victimPlayer, weapon.damage)
		else
			damageNpcVictim(player, hum, weapon.damage)
		end
		Remotes.event("AttackResult"):FireClient(player, { ok = true, weaponId = st.weaponId })
	end)

	Remotes.event("BlockState").OnServerEvent:Connect(function(player, blocking)
		local st = state[player.UserId]
		if not st then return end
		local now = os.clock()
		if blocking == true then
			-- Honor cooldown: can't start blocking if we recently maxed out.
			if now < st.blockCooldownUntil then return end
			st.blocking = true
			st.blockStartedAt = now
			st.parryEndsAt = now + Config.ParryWindowSeconds
		else
			st.blocking = false
			st.blockStartedAt = -1
		end
	end)

	-- Periodic check: force release block if held longer than max.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local now = os.clock()
			for userId, st in state do
				if st.blocking and st.blockStartedAt > 0 then
					local heldFor = now - st.blockStartedAt
					if heldFor >= (Config.BlockMaxHoldSeconds or 5) then
						st.blocking = false
						st.blockStartedAt = -1
						st.blockCooldownUntil = now + (Config.BlockCooldownSeconds or 3)
						local p = Players:GetPlayerByUserId(userId)
						if p then
							Remotes.event("BlockState"):FireClient(p, {
								forcedRelease = true,
								cooldownSeconds = Config.BlockCooldownSeconds or 3,
							})
						end
					end
				end
			end
		end
	end)

	-- Dodge: brief i-frames + impulse away from camera-forward direction.
	Remotes.event("DodgeRequest").OnServerEvent:Connect(function(player, dirX, dirZ)
		local st = state[player.UserId]
		if not st then return end
		local now = os.clock()
		if now - st.lastDodgeAt < (Config.DodgeCooldownSeconds or 1.5) then
			return
		end
		st.lastDodgeAt = now
		-- Grant invulnerability via the existing grace-period mechanism.
		graceUntil[player.UserId] = math.max(graceUntil[player.UserId] or 0,
			now + (Config.DodgeInvincibilitySeconds or 0.35))
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			-- Validate direction inputs
			local dx = tonumber(dirX) or 0
			local dz = tonumber(dirZ) or -1
			local mag = math.sqrt(dx * dx + dz * dz)
			if mag < 0.01 then dx, dz, mag = 0, -1, 1 end
			dx, dz = dx / mag, dz / mag
			local impulse = Config.DodgeImpulse or 60
			(hrp :: BasePart).AssemblyLinearVelocity = Vector3.new(dx * impulse, 8, dz * impulse)
		end
		Remotes.event("DodgeResult"):FireClient(player, {
			cooldownSeconds = Config.DodgeCooldownSeconds or 1.5,
		})
	end)

	Remotes.event("SprintState").OnServerEvent:Connect(function(player, sprinting)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		local st = state[player.UserId]
		local armorId = st and st.armorId or "tunic"
		local armor = Armor.get(armorId)
		local penalty = (armor and armor.speedPenalty) or 0
		local base = 16 * (1 - penalty)
		hum.WalkSpeed = sprinting == true and base * (Config.SprintMultiplier or 1.5) or base
	end)
end

function CombatService.clear(userId: number)
	state[userId] = nil
end

return CombatService
