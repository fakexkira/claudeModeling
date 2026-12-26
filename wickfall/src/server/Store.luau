--!strict
-- Player profiles: loaded once with a session lock, saved with UpdateAsync. A failed load is never saved over.
local DataStoreService = game:GetService("DataStoreService")
local Store = {}
local LOCK = 120
local ok, ds = pcall(function() return DataStoreService:GetDataStore("Wickfall_v1") end)
local store: any = if ok then ds else nil

local function fresh(): any
	return { v = 1, fights = 0, deaths = 0, secrets = 0, bestDepth = -1, kills = {}, wins = {}, seen = {}, done = {}, daily = "" }
end
local function reconcile(p: any)
	for k, v in fresh() do if p[k] == nil then p[k] = v end end
	return p
end
-- Returns profile, canSave
function Store.load(userId: number): (any, boolean)
	if not store then return fresh(), false end
	for attempt = 1, 6 do
		local held = false
		local success, data = pcall(function()
			return store:UpdateAsync(`p{userId}`, function(old: any)
				held = false
				local p = old or fresh()
				if p.lock and p.lock.job ~= game.JobId and os.time() - p.lock.at < LOCK then held = true; return nil end
				p.lock = { job = game.JobId, at = os.time() }
				return p
			end)
		end)
		if success and data and not held then return reconcile(data), true end
		task.wait(2 * attempt)
	end
	return fresh(), false
end
function Store.save(userId: number, profile: any, release: boolean): boolean
	for attempt = 1, 3 do
		local lost = false
		local success = pcall(function()
			store:UpdateAsync(`p{userId}`, function(old: any)
				lost = old ~= nil and old.lock ~= nil and old.lock.job ~= game.JobId
				if lost then return nil end
				profile.lock = if release then nil else { job = game.JobId, at = os.time() }
				return profile
			end)
		end)
		if success then return not lost end
		task.wait(attempt)
	end
	return false
end
local function board(day: string): any
	local s, b = pcall(function() return DataStoreService:GetOrderedDataStore("Daily_" .. day) end)
	return if s then b else nil
end
function Store.postDaily(day: string, userId: number, score: number)
	local b = board(day)
	if b then pcall(function() b:SetAsync(tostring(userId), math.floor(score)) end) end
end
function Store.topDaily(day: string): { any }
	local out = {}
	local b = board(day)
	if b then
		pcall(function()
			for _, e in b:GetSortedAsync(false, 10):GetCurrentPage() do
				local s, n = pcall(function() return game:GetService("Players"):GetNameFromUserIdAsync(tonumber(e.key)) end)
				table.insert(out, { name = if s then n else "Candle", score = e.value })
			end
		end)
	end
	return out
end
return Store
