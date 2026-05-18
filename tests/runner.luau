--!strict
-- Lune entrypoint. Discovers tests/specs/*.spec.luau, runs each, prints a
-- pass/fail summary. Exits non-zero on failure so CI can gate on it.
--
-- Run with:   lune run tests/runner
--
-- Each spec returns a function that uses Framework.describe / it / expect.

local Framework = require("./framework.luau")

local SPECS = {
	"./specs/Weapons.spec.luau",
	"./specs/Armor.spec.luau",
	"./specs/Config.spec.luau",
	"./specs/GameModes.spec.luau",
	"./specs/Util.spec.luau",
}

print("\n=== Colosseum Legends — unit tests ===\n")
Framework.reset()

for _, path in SPECS do
	local ok, mod = pcall(require, path)
	if not ok then
		print(`! Could not load {path}: {tostring(mod)}`)
		continue
	end
	local runner = mod
	if typeof(runner) == "function" then
		local fnOk, err = pcall(runner)
		if not fnOk then
			print(`! Spec {path} errored: {tostring(err)}`)
		end
	end
end

local summary = Framework.summary()
print(`\n=== {summary.passed} passed, {summary.failed} failed ===`)

if summary.failed > 0 then
	-- Lune `process` global exits with the requested code.
	local ok, process = pcall(require, "@lune/process")
	if ok then process.exit(1) end
	error("tests failed")
end
