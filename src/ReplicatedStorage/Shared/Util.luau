--!strict
-- Small shared helpers. Keep this file focused.

local Util = {}

function Util.clamp(n: number, lo: number, hi: number): number
	if n < lo then return lo end
	if n > hi then return hi end
	return n
end

function Util.shuffle<T>(t: { T }): { T }
	local out = table.clone(t)
	for i = #out, 2, -1 do
		local j = math.random(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

function Util.deepCopy<T>(value: T): T
	if typeof(value) ~= "table" then
		return value
	end
	local out: any = {}
	for k, v in value :: any do
		out[k] = Util.deepCopy(v)
	end
	return out
end

function Util.merge(target: { [any]: any }, source: { [any]: any }): { [any]: any }
	for k, v in source do
		if typeof(v) == "table" and typeof(target[k]) == "table" then
			Util.merge(target[k], v)
		else
			target[k] = v
		end
	end
	return target
end

function Util.try<T...>(fn: (T...) -> any, ...: T...): (boolean, any)
	return pcall(fn, ...)
end

-- Retry a thunk with exponential backoff. Used for DataStore calls.
function Util.retry<T>(maxAttempts: number, thunk: () -> T): (boolean, T?)
	local lastErr: any = nil
	for attempt = 1, maxAttempts do
		local ok, result = pcall(thunk)
		if ok then
			return true, result :: T
		end
		lastErr = result
		task.wait(0.4 * (2 ^ (attempt - 1)))
	end
	warn(`retry exhausted: {tostring(lastErr)}`)
	return false, nil
end

function Util.now(): number
	return os.time()
end

function Util.dayOfEpoch(): number
	return math.floor(Util.now() / 86400)
end

return Util
