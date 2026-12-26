-- Random connected floor on a grid. Special rooms sit at dead ends; the boss is the farthest one.
local Rng = require("./Rng")
local M = {}
M.dirs = { n = { 0, 1 }, s = { 0, -1 }, e = { 1, 0 }, w = { -1, 0 } }
M.opposite = { n = "s", s = "n", e = "w", w = "e" }
local ORDER = { "n", "e", "s", "w" }
function M.key(x, y) return `{x},{y}` end
function M.neighbour(room, d) return M.key(room.x + M.dirs[d][1], room.y + M.dirs[d][2]) end
local function around(rooms, x, y)
	local n = 0
	for _, d in ORDER do if rooms[M.key(x + M.dirs[d][1], y + M.dirs[d][2])] then n += 1 end end
	return n
end

local function try(rng, count)
	local rooms, list = {}, {}
	local function add(x, y, dist)
		local r = { x = x, y = y, dist = dist, kind = "fight" }
		rooms[M.key(x, y)] = r
		table.insert(list, r)
	end
	add(0, 0, 0)
	local guard = 0
	while #list < count and guard < 400 do
		guard += 1
		local from = Rng.pick(rng, list)
		local d = M.dirs[Rng.pick(rng, ORDER)]
		local x, y = from.x + d[1], from.y + d[2]
		if not rooms[M.key(x, y)] and math.abs(x) <= 4 and math.abs(y) <= 4 and around(rooms, x, y) == 1 then add(x, y, from.dist + 1) end
	end
	local ends = {}
	for i, r in list do if i > 1 and around(rooms, r.x, r.y) == 1 then table.insert(ends, r) end end
	if #list < count or #ends < 5 then return nil end
	table.sort(ends, function(a, b) if a.dist ~= b.dist then return a.dist > b.dist end return M.key(a.x, a.y) < M.key(b.x, b.y) end)
	if ends[1].dist < 4 then return nil end
	list[1].kind = "start"
	ends[1].kind = "boss"
	local special = { "treasure", "shop" }
	local extra = { "altar", "curse", "gamble" }
	Rng.shuffle(rng, extra)
	for _, k in extra do table.insert(special, k) end
	for i = 2, #ends do if special[i - 1] then ends[i].kind = special[i - 1] end end
	local rest = {}
	for _, r in list do if r.kind == "fight" and r.dist > 1 then table.insert(rest, r) end end
	Rng.shuffle(rng, rest)
	if #rest < 5 then return nil end
	rest[1].kind, rest[2].kind, rest[3].kind = "elite", "event", "event"
	-- Hidden room: an empty cell touching the most rooms, never the boss.
	local best, bestN
	for _, r in list do
		for _, d in ORDER do
			local x, y = r.x + M.dirs[d][1], r.y + M.dirs[d][2]
			if not rooms[M.key(x, y)] then
				local n, boss = around(rooms, x, y), false
				for _, q in ORDER do local o = rooms[M.key(x + M.dirs[q][1], y + M.dirs[q][2])]; if o and o.kind == "boss" then boss = true end end
				if not boss and (not bestN or n > bestN) then best, bestN = { x = x, y = y }, n end
			end
		end
	end
	if not best then return nil end
	rooms[M.key(best.x, best.y)] = { x = best.x, y = best.y, dist = 99, kind = "hidden", secret = true }
	return rooms
end
function M.generate(rng, floor)
	while true do
		local m = try(rng, 11 + floor * 2)
		if m then return m end
	end
end
return M
