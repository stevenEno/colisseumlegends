--!strict
-- Tiny test framework. Inspired by TestEZ's describe/it/expect API.
-- Matchers use OOP `:` syntax (self is the matcher; value lives on self).

export type TestResult = {
	passed: number,
	failed: number,
	errors: { string },
}

local Framework = {}

local currentSuite: string = ""
local results: TestResult = { passed = 0, failed = 0, errors = {} }

function Framework.describe(name: string, fn: () -> ())
	local previous = currentSuite
	currentSuite = previous == "" and name or `{previous} > {name}`
	fn()
	currentSuite = previous
end

function Framework.it(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		results.passed += 1
		print(`  ✓ {currentSuite} > {name}`)
	else
		results.failed += 1
		local line = `  ✗ {currentSuite} > {name}\n      {tostring(err)}`
		table.insert(results.errors, line)
		print(line)
	end
end

local Matcher = {}
Matcher.__index = Matcher

function Matcher:toEqual(other: any)
	if self.value ~= other then
		error(`expected {tostring(other)}, got {tostring(self.value)}`, 2)
	end
end

function Matcher:toBeTruthy()
	if not self.value then
		error(`expected truthy, got {tostring(self.value)}`, 2)
	end
end

function Matcher:toBeFalsy()
	if self.value then
		error(`expected falsy, got {tostring(self.value)}`, 2)
	end
end

function Matcher:toBeNil()
	if self.value ~= nil then
		error(`expected nil, got {tostring(self.value)}`, 2)
	end
end

function Matcher:toBeA(typeName: string)
	if typeof(self.value) ~= typeName then
		error(`expected {typeName}, got {typeof(self.value)}`, 2)
	end
end

function Matcher:toBeGreaterThan(threshold: number)
	if not (typeof(self.value) == "number" and self.value > threshold) then
		error(`expected > {threshold}, got {tostring(self.value)}`, 2)
	end
end

function Matcher:toContain(needle: any)
	if typeof(self.value) ~= "table" then
		error("toContain requires a table", 2)
	end
	for _, v in self.value do
		if v == needle then return end
	end
	error(`expected table to contain {tostring(needle)}`, 2)
end

function Matcher:toHaveKey(key: any)
	if typeof(self.value) ~= "table" then
		error("toHaveKey requires a table", 2)
	end
	if self.value[key] == nil then
		error(`expected table to have key {tostring(key)}`, 2)
	end
end

function Framework.expect(value: any)
	return setmetatable({ value = value }, Matcher)
end

function Framework.reset()
	results = { passed = 0, failed = 0, errors = {} }
	currentSuite = ""
end

function Framework.summary(): TestResult
	return results
end

return Framework
