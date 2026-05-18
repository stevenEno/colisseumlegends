--!strict
-- In-Studio integration tests. Runs only when:
--   * In Studio (RunService:IsStudio())
--   * AND ReplicatedStorage has a BoolValue named "RunTests" set to true
--
-- Add the toggle in Studio: ReplicatedStorage > BoolValue "RunTests" = true.
-- Press Play; results print to Output.

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

if not RunService:IsStudio() then return end

local toggle = ReplicatedStorage:FindFirstChild("RunTests")
if not toggle or not (toggle :: BoolValue).Value then return end

-- Lazy-require so missing services don't crash us.
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Weapons = require(Shared.Weapons)
local Armor = require(Shared.Armor)
local GameModes = require(Shared.GameModes)

local Services = ServerScriptService:WaitForChild("Services")
local PlayerDataService = require(Services:WaitForChild("PlayerDataService"))
local CareerService = require(Services:WaitForChild("CareerService"))
local EconomyService = require(Services:WaitForChild("EconomyService"))
local CombatService = require(Services:WaitForChild("CombatService"))

local pass, fail = 0, 0
local errors: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		pass += 1
		print(`  ✓ {name}`)
	else
		fail += 1
		local msg = `  ✗ {name}: {tostring(err)}`
		table.insert(errors, msg)
		warn(msg)
	end
end

local function assertEq(a: any, b: any, msg: string?)
	if a ~= b then
		error(`{msg or "values not equal"} — got {tostring(a)} expected {tostring(b)}`, 2)
	end
end

-- Wait for at least one player so we can run player-scoped tests.
local function firstPlayer(): Player?
	if #Players:GetPlayers() > 0 then return Players:GetPlayers()[1] end
	return Players.PlayerAdded:Wait()
end

print("\n=== Studio integration tests ===\n")

-- 1) Sanity: catalogs loaded
test("Weapons catalog non-empty", function()
	assertEq(#Weapons.list() > 0, true)
end)

test("Armor catalog non-empty", function()
	assertEq(#Armor.list() > 0, true)
end)

test("GameModes returns 5 modes", function()
	assertEq(#GameModes.list(), 5)
end)

-- 2) Player profile flow
local player = firstPlayer()
if not player then
	warn("No player joined — skipping player-scoped tests.")
else
	test("Player profile loads with starter currency", function()
		-- Profile may already be loaded by Main.server.luau
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		assertEq(profile.denarii >= Config.StarterDenarii, true, "starter denarii applied")
		assertEq(profile.aurei >= Config.StarterAurei, true, "starter aurei applied")
		assertEq(profile.rank, 1, "starts at rank 1")
	end)

	test("grantDenarii increases balance", function()
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		local before = profile.denarii
		EconomyService.grantDenarii(player, 100)
		assertEq(profile.denarii >= before + 100, true, "balance grew by at least 100 (VIP multiplier may boost)")
	end)

	test("spendDenarii rejects overdraft", function()
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		profile.denarii = 10
		local ok = EconomyService.spendDenarii(player, 999)
		assertEq(ok, false, "overdraft should fail")
		assertEq(profile.denarii, 10, "balance unchanged")
	end)

	test("CareerService.grantXP advances rank when curve crossed", function()
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		profile.rank = 1
		profile.xp = 0
		CareerService.grantXP(player, Config.XPCurve(1) + 10)
		assertEq(profile.rank, 2, "rank advanced to 2")
	end)

	test("purchaseItem fails for unowned-but-rank-gated weapon", function()
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		profile.rank = 1
		profile.denarii = 99999
		profile.weapons["hoplon_spear"] = nil -- ensure unowned
		local ok = EconomyService.purchaseItem(player, "weapon", "hoplon_spear")
		assertEq(ok, false, "rank 10 requirement blocks purchase")
	end)

	test("purchaseItem grants ownership when rank + funds OK", function()
		local profile = PlayerDataService.get(player.UserId) or PlayerDataService.load(player)
		profile.rank = 50
		profile.denarii = 99999
		profile.weapons["spatha"] = nil
		local ok = EconomyService.purchaseItem(player, "weapon", "spatha")
		assertEq(ok, true, "purchase succeeded")
		assertEq(profile.weapons["spatha"], true, "weapon now owned")
	end)
end

print(`\n=== {pass} passed, {fail} failed ===\n`)
if fail > 0 then
	for _, e in errors do warn(e) end
end
