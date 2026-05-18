--!strict
-- Translates input → attack/block requests sent to the server.
-- LMB / E = attack closest combatant (player or NPC) in front of camera.
-- F = hold to block / parry.
-- On mobile, MobileUI binds the same actions to on-screen buttons via
-- ContextActionService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Config  = require(Shared.Config)

local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local localPlayer = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local function playSound(assetId: string, volume: number?)
	if not assetId or assetId == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = assetId
	s.Volume = volume or 0.6
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function() s:Destroy() end)
	task.delay(3, function() if s.Parent then s:Destroy() end end)
end

-- Find the swing trail and the Motor6D the WeaponVisuals service attached.
local function findWeaponBits(): (Trail?, Motor6D?)
	local char = localPlayer.Character
	if not char then return nil, nil end
	local model = char:FindFirstChild("EquippedWeaponVisual")
	if not model then return nil, nil end
	local trail = model:FindFirstChild("SwingTrail", true)
	local motor = model:FindFirstChild("WeaponMotor", true)
	return (trail and trail:IsA("Trail")) and trail or nil,
	       (motor and motor:IsA("Motor6D")) and motor or nil
end

-- Tween the Motor6D.C0 to swing the weapon. The character's hand doesn't
-- move because Motor6D rotates Part1 (weapon) around the C0 anchor on
-- Part0 (hand). No anchoring, no physics jerk.
local activeSwing: Tween? = nil
local function playSwingAnimation()
	local trail, motor = findWeaponBits()
	if not motor then return end

	-- Cancel any in-flight swing so spamming clicks doesn't queue up.
	if activeSwing then activeSwing:Cancel() end

	local rest = motor.C0
	-- "Cocked" position: pull the blade up and back over the shoulder.
	local cocked = rest * CFrame.Angles(math.rad(70), 0, math.rad(-15))
	-- "Strike" position: blade sweeps forward and down.
	local strike = rest * CFrame.Angles(math.rad(-95), 0, math.rad(15))

	if trail then trail.Enabled = true end

	-- Wind up
	motor.C0 = cocked
	-- Strike
	activeSwing = TweenService:Create(motor, TweenInfo.new(0.12, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { C0 = strike })
	activeSwing:Play()
	task.delay(0.18, function()
		-- Return to rest, fade the trail
		if motor and motor.Parent then
			TweenService:Create(motor, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { C0 = rest }):Play()
		end
		if trail and trail.Parent then trail.Enabled = false end
	end)
end

-- Returns the best Humanoid to attack: most in-front-of-camera, within range.
-- Scans both Player characters and Workspace.NPCs.
local function pickTarget(range: number): Humanoid?
	local origin = camera.CFrame.Position
	local forward = camera.CFrame.LookVector
	local bestHum: Humanoid? = nil
	local bestScore = -math.huge

	local function consider(hum: Humanoid)
		if hum.Health <= 0 then return end
		local model = hum.Parent
		if not model or not model:IsA("Model") then return end
		if model == localPlayer.Character then return end
		local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if not root then return end
		local toTarget = (root :: BasePart).Position - origin
		local dist = toTarget.Magnitude
		if dist > range then return end
		local dir = toTarget.Unit
		local dot = dir:Dot(forward)
		if dot < 0.4 then return end
		local score = dot * (1 - dist / range)
		if score > bestScore then
			bestScore = score
			bestHum = hum
		end
	end

	for _, p in Players:GetPlayers() do
		if p == localPlayer then continue end
		local char = p.Character
		if char then
			local h = char:FindFirstChildOfClass("Humanoid")
			if h then consider(h) end
		end
	end
	local npcs = Workspace:FindFirstChild("NPCs")
	if npcs then
		for _, m in npcs:GetChildren() do
			if m:IsA("Model") then
				local h = m:FindFirstChildOfClass("Humanoid")
				if h then consider(h) end
			end
		end
	end

	return bestHum
end

local blocking = false
local function setBlocking(v: boolean)
	if blocking == v then return end
	blocking = v
	Remotes.event("BlockState"):FireServer(v)
end

local function fireAttack()
	local hum = pickTarget(90) -- server enforces real weapon range
	playSwingAnimation()
	playSound(Config.Sounds.swing, 0.5)
	if hum then
		Remotes.event("AttackRequest"):FireServer(hum)
	end
end

-- Bind via ContextActionService so MobileUI can also trigger these actions.
ContextActionService:BindAction("Colosseum_Attack", function(_action, state, _input)
	if state == Enum.UserInputState.Begin then fireAttack() end
	return Enum.ContextActionResult.Pass
end, false, Enum.UserInputType.MouseButton1, Enum.KeyCode.E)

ContextActionService:BindAction("Colosseum_Block", function(_action, state, _input)
	if state == Enum.UserInputState.Begin then setBlocking(true)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then setBlocking(false) end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.F)

-- Dodge: Q. Direction = camera forward; nudges player away from threats.
local function fireDodge()
	local fwd = camera.CFrame.LookVector
	Remotes.event("DodgeRequest"):FireServer(fwd.X, fwd.Z)
end

ContextActionService:BindAction("Colosseum_Dodge", function(_action, state, _input)
	if state == Enum.UserInputState.Begin then fireDodge() end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q)

-- ---- Sprint -----------------------------------------------------------------
local sprinting = false
local DEFAULT_FOV = 70
local SPRINT_FOV = 84

local function attachSpeedTrail()
	local char = localPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	if hrp:FindFirstChild("SprintTrail") then return end
	local a0 = Instance.new("Attachment"); a0.Name = "TrailA0"; a0.Position = Vector3.new(-1, -1, 0); a0.Parent = hrp
	local a1 = Instance.new("Attachment"); a1.Name = "TrailA1"; a1.Position = Vector3.new(1, -1, 0); a1.Parent = hrp
	local trail = Instance.new("Trail")
	trail.Name = "SprintTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.25
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 220, 130))
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.Parent = hrp
end

local function clearSpeedTrail()
	local char = localPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local t = hrp:FindFirstChild("SprintTrail")
	if t then t:Destroy() end
	local a0 = hrp:FindFirstChild("TrailA0")
	if a0 then a0:Destroy() end
	local a1 = hrp:FindFirstChild("TrailA1")
	if a1 then a1:Destroy() end
end

local function setSprint(on: boolean)
	if sprinting == on then return end
	sprinting = on
	Remotes.event("SprintState"):FireServer(on)
	if on then attachSpeedTrail() else clearSpeedTrail() end
	TweenService:Create(camera, TweenInfo.new(0.25, Enum.EasingStyle.Quad),
		{ FieldOfView = on and SPRINT_FOV or DEFAULT_FOV }):Play()
end

ContextActionService:BindAction("Colosseum_Sprint", function(_action, state, _input)
	if state == Enum.UserInputState.Begin then setSprint(true)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then setSprint(false) end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)

-- Clean up trail / sprint state on respawn so old attachments don't leak.
localPlayer.CharacterAdded:Connect(function()
	sprinting = false
	camera.FieldOfView = DEFAULT_FOV
end)

return {}
