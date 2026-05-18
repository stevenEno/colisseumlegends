--!strict
-- Build a multi-part weapon model and weld it to the player's right hand.
-- Sword shape: blade + crossguard + grip + pommel. Ranged: shaft + tip.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared.Weapons)

local WeaponVisuals = {}

local WEAPON_TAG = "EquippedWeaponVisual"

local GOLD       = Color3.fromRGB(212, 175, 55)
local DARK_GOLD  = Color3.fromRGB(160, 120, 40)
local STEEL      = Color3.fromRGB(210, 215, 220)
local STEEL_DARK = Color3.fromRGB(150, 155, 165)
local WOOD       = Color3.fromRGB(95, 60, 35)
local LEATHER    = Color3.fromRGB(70, 50, 35)

local function bladeColor(rarity: string): Color3
	if rarity == "Legendary" then return Color3.fromRGB(255, 220, 130) end
	if rarity == "Mythic"    then return Color3.fromRGB(220, 80, 220)  end
	if rarity == "Epic"      then return Color3.fromRGB(170, 120, 230) end
	return STEEL
end

local function fittingColor(rarity: string): Color3
	if rarity == "Common" then return DARK_GOLD end
	return GOLD
end

local function findRightHand(char: Model): BasePart?
	return (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
end

local function part(props: { [string]: any }, parent: Instance): BasePart
	local p = Instance.new("Part")
	for k, v in props do (p :: any)[k] = v end
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weld(parent: BasePart, child: BasePart, offset: CFrame)
	child.CFrame = parent.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = parent
	w.Part1 = child
	w.C0 = offset
	w.Parent = parent
end

local function buildSword(model: Model, hand: BasePart, weapon, length: number)
	local blade = part({
		Name = "Blade",
		Size = Vector3.new(0.3, length, 0.05),
		Material = Enum.Material.Metal,
		Color = bladeColor(weapon.rarity),
		Reflectance = 0.25,
	}, model)
	-- Slightly tapered blade tip (smaller part on top)
	local bladeTip = part({
		Name = "BladeTip",
		Size = Vector3.new(0.05, 0.5, 0.05),
		Material = Enum.Material.Metal,
		Color = bladeColor(weapon.rarity),
		Reflectance = 0.25,
	}, model)

	local crossguard = part({
		Name = "Crossguard",
		Size = Vector3.new(1.4, 0.25, 0.4),
		Material = Enum.Material.Metal,
		Color = fittingColor(weapon.rarity),
		Reflectance = 0.4,
	}, model)

	local grip = part({
		Name = "Grip",
		Size = Vector3.new(0.45, 0.85, 0.45),
		Material = Enum.Material.Fabric,
		Color = LEATHER,
		Shape = Enum.PartType.Cylinder,
	} :: any, model)
	-- Reorient cylinder to vertical (Cylinder shape's height is on X axis)
	local pommel = part({
		Name = "Pommel",
		Size = Vector3.new(0.55, 0.55, 0.55),
		Material = Enum.Material.Metal,
		Color = fittingColor(weapon.rarity),
		Reflectance = 0.4,
		Shape = Enum.PartType.Ball,
	} :: any, model)

	-- The hand grips the pommel-end. Motor6D (not Weld) so the client can tween
	-- the C0 to animate a swing without anchoring or moving the character.
	local handOffset = CFrame.new(0, -0.4, 0)

	pommel.CFrame = hand.CFrame * handOffset
	local motor = Instance.new("Motor6D")
	motor.Name = "WeaponMotor"
	motor.Part0 = hand
	motor.Part1 = pommel
	motor.C0 = handOffset
	motor.Parent = pommel

	-- Now chain everything off pommel
	weld(pommel, grip,
		CFrame.new(0, -0.55, 0) * CFrame.Angles(0, 0, math.rad(90))) -- cylinder height on X → rotate Z
	weld(pommel, crossguard,
		CFrame.new(0, -1.05, 0))
	weld(pommel, blade,
		CFrame.new(0, -1.1 - length / 2, 0))
	weld(pommel, bladeTip,
		CFrame.new(0, -1.1 - length - 0.25, 0))

	model.PrimaryPart = blade

	-- Trail on the blade
	local a0 = Instance.new("Attachment", blade)
	a0.Name = "TrailTop"
	a0.Position = Vector3.new(0, length / 2, 0)
	local a1 = Instance.new("Attachment", blade)
	a1.Name = "TrailBot"
	a1.Position = Vector3.new(0, -length / 2, 0)
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.18
	trail.LightInfluence = 0
	trail.MinLength = 0
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 100, 60)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.0),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = blade

	-- Legendary/Mythic glow
	if weapon.rarity == "Legendary" or weapon.rarity == "Mythic" then
		local light = Instance.new("PointLight")
		light.Color = bladeColor(weapon.rarity)
		light.Range = 8
		light.Brightness = 2
		light.Parent = blade
	end
end

local function buildSpear(model: Model, hand: BasePart, weapon, length: number)
	-- Shaft (long wooden part)
	local shaft = part({
		Name = "Shaft",
		Size = Vector3.new(0.25, length, 0.25),
		Material = Enum.Material.Wood,
		Color = WOOD,
	}, model)

	-- Metal tip (small triangular-ish part, just a tapered block)
	local tip = part({
		Name = "Tip",
		Size = Vector3.new(0.4, 0.8, 0.1),
		Material = Enum.Material.Metal,
		Color = bladeColor(weapon.rarity),
		Reflectance = 0.3,
	}, model)

	local handOffset = CFrame.new(0, -length / 2, 0)
	shaft.CFrame = hand.CFrame * handOffset
	local motor = Instance.new("Motor6D")
	motor.Name = "WeaponMotor"
	motor.Part0 = hand
	motor.Part1 = shaft
	motor.C0 = handOffset
	motor.Parent = shaft

	weld(shaft, tip, CFrame.new(0, -length / 2 - 0.4, 0))

	model.PrimaryPart = shaft

	-- Trail along the shaft
	local a0 = Instance.new("Attachment", shaft)
	a0.Position = Vector3.new(0, length / 2, 0)
	local a1 = Instance.new("Attachment", shaft)
	a1.Position = Vector3.new(0, -length / 2, 0)
	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.15
	trail.LightInfluence = 0
	trail.MinLength = 0
	trail.Color = ColorSequence.new(bladeColor(weapon.rarity))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Enabled = false
	trail.Parent = shaft
end

local function removeExisting(char: Model)
	for _, c in char:GetChildren() do
		if c.Name == WEAPON_TAG then c:Destroy() end
	end
end

function WeaponVisuals.attach(player: Player, weaponId: string)
	local weapon = Weapons.get(weaponId)
	local char = player.Character
	if not weapon or not char then return end
	removeExisting(char)

	local hand = findRightHand(char)
	if not hand then return end

	local model = Instance.new("Model")
	model.Name = WEAPON_TAG
	model.Parent = char

	-- Scale length to weapon's reach (melee) or fixed for ranged.
	local length = 3
	if weapon.class == "Melee" then
		length = math.clamp(weapon.range * 0.32, 1.8, 4.5)
	elseif weapon.class == "Throwing" then
		length = 5
	elseif weapon.class == "Ranged" then
		length = 4
	end

	if weapon.class == "Throwing" or weapon.class == "Ranged" then
		buildSpear(model, hand, weapon, length)
	else
		buildSword(model, hand, weapon, length)
	end
end

return WeaponVisuals
