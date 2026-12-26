-- lune run tests/sim.luau [runs]: rule tests plus thousands of bot runs for balance and crashes.
local process = require("@lune/process")
local serde = require("@lune/serde")
local Run = require("../src/shared/Run")
local Combat = require("../src/shared/Combat")
local MapGen = require("../src/shared/MapGen")
local Rng = require("../src/shared/Rng")
local Cards = require("../src/shared/Data/Cards")
local Trinkets = require("../src/shared/Data/Trinkets")
local Enemies = require("../src/shared/Data/Enemies")
local Meta = require("../src/shared/Data/Meta")
local N = tonumber(process.args[1]) or 300
local function eq(a, b, m) if a ~= b then error(`{m}: got {a}, want {b}`, 2) end end
local function fight(trinkets, foes, deck)
	local cards = {}
	for i, id in deck or { "flick", "flick", "flick", "flick", "flick" } do cards[i] = { id = id, uid = i } end
	local r = { trinkets = trinkets or {} }
	return Combat.start(Rng.new(5), { foes = foes or { "ringer" }, deck = cards, trinkets = r.trinkets, sets = Run.sets(r), used = {}, hp = 50, max = 50, scale = 1, foeTemper = 0 })
end
local tests = {}
function tests.strike() local c = fight(); local f = c.foes[1]; local h = f.hp; Combat.play(c, 1, f.uid); eq(f.hp, h - 6, "hp"); eq(c.p.spark, 2, "spark") end
function tests.softenAndDim() local c = fight(); local f = c.foes[1]; f.st.soften = 1; eq(Combat.attackNumber(c, f, 6), 9, "soften"); c.p.st.dim = 1; eq(Combat.attackNumber(c, f, 6), 6, "both") end
function tests.noSpark() local c = fight(); c.p.spark = 0; eq(Combat.play(c, 1, c.foes[1].uid), false, "refused"); eq(#c.hand, 5, "hand") end
function tests.badTarget() local c = fight(); eq(Combat.play(c, 1, 12345), false, "target"); eq(Combat.play(c, 99, c.foes[1].uid), false, "index") end
function tests.scorchTicks() local c = fight(); local f = c.foes[1]; local h = f.hp; f.st.scorch = 5; Combat.endTurn(c); eq(f.hp, h - 5, "burn"); eq(f.st.scorch, 4, "fade") end
function tests.wildfire() local c = fight({ "matchbook", "pepper", "coals" }); local f = c.foes[1]; f.st.scorch = 5; Combat.endTurn(c); eq(f.st.scorch, 5, "stays") end
function tests.splitwick() local c = fight({ "splitwick" }, { "ringer" }, { "rivet", "rivet", "rivet", "rivet", "rivet" }); local f = c.foes[1]; local h = f.hp; for _ = 1, 4 do Combat.play(c, 1, f.uid) end; eq(f.hp, h - 20, "4th doubled") end
function tests.meltcrown() local c = fight({ "meltcrown" }); c.p.guard = 50; Combat.endTurn(c); eq(c.p.guard, (50 - 4) // 2, "half kept") end
function tests.spareflame() local c = fight({ "spareflame" }); c.p.hp = 1; Combat.endTurn(c); eq(c.p.hp, 20, "revived"); eq(c.over, nil, "alive"); c.p.hp = 1; Combat.endTurn(c); eq(c.over, "lose", "only once") end
function tests.splitter() local c = fight(nil, { "puddler" }); c.foes[1].hp = 1; Combat.play(c, 1, c.foes[1].uid); eq(c.over, nil, "not over"); eq(#c.foes, 3, "two dribbles") end
function tests.bossPhase() local c = fight(nil, { "verdigris" }); local f = c.foes[1]; f.hp = 50; Combat.play(c, 1, f.uid); eq(f.phase2, true, "phase") end
function tests.previewMatches()
	for id, d in Cards do
		if d.fx[1] and d.fx[1][1] == "dmg" and not d.fx[1].all then
			local c = fight({ "fist" }, { "hush" }, { id })
			local f = c.foes[1]; f.st.soften = 2; c.p.st.temper = 2; c.p.spark = 9
			local first = tonumber(string.match(Combat.text(c.hand[1], c, f), "Deal (%d+)"))
			Combat.play(c, 1, f.uid)
			for _, e in c.ev do if e.t == "hit" and e.k == "atk" then eq(e.n, first, id .. " preview"); break end end
		end
	end
end
function tests.maps()
	for s = 1, 400 do
		local m = MapGen.generate(Rng.new(s), s % 2 + 1)
		local seen, q, kinds = { ["0,0"] = true }, { "0,0" }, {}
		while #q > 0 do local k = m[table.remove(q)]; kinds[k.kind] = true; for d in MapGen.dirs do local n = MapGen.neighbour(k, d); if m[n] and not m[n].secret and not seen[n] then seen[n] = true; table.insert(q, n) end end end
		for key, k in m do if not k.secret and not seen[key] then error("unreachable room") end end
		for _, k in { "boss", "shop", "treasure", "elite" } do if not kinds[k] then error(`seed {s} has no {k}`) end end
	end
end
function tests.sameSeedSameMap() local a, b = Run.new({ seed = 9, char = "stub" }), Run.new({ seed = 9, char = "stub" }); for k, v in a.map do eq(b.map[k].kind, v.kind, k) end end
function tests.hostileInput()
	local r = Run.new({ seed = 3, char = "stub" })
	local bad = { {}, { a = 5 }, { a = "nope" }, { a = "play", i = 0 / 0 }, { a = "play", i = "x" }, { a = "pick", i = 1 }, { a = "buy", i = 1 }, { a = "take" }, { a = "descend" }, { a = "move", d = {} }, { a = "altar", i = 1 }, { a = "anvil", uid = 1 }, { a = "gamble" } }
	for i, a in bad do eq((Run.act(r, a)), false, "bad action " .. i) end
	eq((Run.act(r, nil)), false, "nil")
end

-- Bot: scores each playable card, explores by a fixed taste. It is a competent beginner, not an expert.
local function chooseCard(c)
	local incoming = 0
	for _, f in c.foes do if f.hp > 0 then incoming += (Combat.intentNumber(c, f) or 0) * (f.intent.times or 1) end end
	local need = math.max(0, incoming - c.p.guard)
	local best, bi, bt = 0.1, nil, nil
	for i, card in c.hand do
		local d, fx = Combat.def(card)
		local cost = Combat.cost(c, card)
		if cost <= c.p.spark and d.kind ~= "junk" then
			for _, f in c.foes do
				if f.hp > 0 then
					local s = if d.kind == "power" then 14 else 0
					for _, e in fx do
						local op, n = e[1], e[2]
						if op == "guard" then s += math.min(n, need) * 1.3 + 0.3
						elseif op == "ap" then s += (if e.s == "scorch" then 1.5 else 3) * n
						elseif op == "dblScorch" then s += (f.st.scorch or 0) * 1.5 - 4
						elseif op == "self" then s += n * 4
						elseif op == "draw" or op == "spark" or op == "later" then s += 3 * n
						elseif op == "heal" then s += if c.p.hp < c.p.max then n else 0
						elseif op == "lose" then s -= if c.p.hp < 15 then 20 else 1
						elseif op == "power" then s += 0
						else
							local b = if op == "dmg" then n elseif op == "dmgGuard" then c.p.guard elseif op == "dmgScorch" then (f.st.scorch or 0) * n elseif op == "dmgCombo" then n + e.per * c.cardsTurn else n * (c.p.st.smoke or 0)
							local dmg = Combat.attackNumber(c, f, b) * (e.times or 1)
							local kill = dmg >= f.hp + f.guard
							s += dmg * (if e.all then #c.foes else 1) + (if kill then 10 else 0) + (1 - f.hp / f.max) * 2
						end
					end
					s /= math.max(0.6, cost)
					if s > best then best, bi, bt = s, i, f.uid end
				end
			end
		end
	end
	return bi, bt
end
local function botRun(seed, char, unlocked, explore)
	local r = Run.new({ seed = seed, char = char, unlocked = unlocked })
	local rng = Rng.new(seed + 77)
	local steps = 0
	while r.phase ~= "won" and r.phase ~= "dead" do
		steps += 1
		if steps > 6000 then error(`seed {seed} stuck in {r.phase}`) end
		if steps % 40 == 0 then r = Run.relink(serde.decode("json", serde.encode("json", r))) end -- saving mid-run must be lossless
		Run.view(r)
		if r.phase == "fight" then
			local i, t = chooseCard(r.c)
			if i then assert((Run.act(r, { a = "play", i = i, t = t }))) else assert((Run.act(r, { a = "endturn" }))) end
			if r.c and (r.c.p.guard < 0 or r.c.p.hp > r.c.p.max or r.c.p.spark < 0) then error("bad state") end
		elseif r.phase == "reward" then
			local bi, bs = 0, if #r.deck > 22 then 2.5 else 0
			for i, id in r.reward.cards do if Cards[id].rarity + Rng.float(rng) > bs then bi, bs = i, Cards[id].rarity end end
			assert((Run.act(r, { a = "pick", i = bi })))
		else
			local k = Run.room(r)
			if k.item and not k.taken then Run.act(r, { a = "take" }) end
			if k.kind == "event" and not k.taken then for i = 1, 3 do if Run.act(r, { a = "event", i = i }) then break end end end
			if k.kind == "altar" and not k.taken and r.max > 45 then Run.act(r, { a = "altar", i = 1 }) end
			if k.kind == "gamble" then while r.coins > 40 and Run.act(r, { a = "gamble" }) do end end
			if k.kind == "shop" then for _, i in { 6, 4, 5 } do if i ~= 6 or r.hp < r.max * 0.6 then Run.act(r, { a = "buy", i = i }) end end
				for _, d in r.deck do if d.id ~= "flick" and d.id ~= "cup" then Run.act(r, { a = "anvil", uid = d.uid }) end end end
			if not Run.act(r, { a = "descend" }) then
				-- walk to the nearest unseen room; boss last (or as soon as it is found when not exploring)
				local prev, q, goal, boss = { [r.pos] = "" }, { r.pos }, nil, nil
				local qi = 1
				while q[qi] do
					local key = q[qi]; qi += 1
					local cell = r.map[key]
					if not cell.seen then if cell.kind == "boss" then boss = key elseif not goal then goal = key end
					else for _, d in { "n", "e", "s", "w" } do local n = MapGen.neighbour(cell, d); if r.map[n] and not r.map[n].secret and not prev[n] then prev[n] = key; table.insert(q, n) end end end
				end
				if not explore and boss then goal = boss end
				goal = goal or boss
				while prev[goal] ~= r.pos do goal = prev[goal] end
				local moved = false
				for d in MapGen.dirs do if MapGen.neighbour(k, d) == goal then moved = Run.act(r, { a = "move", d = d }) end end
				if moved and r.pos ~= goal then r.hp = 6 end
				assert(moved, "could not move")
			end
		end
	end
	return r
end

local names = {}
for n in tests do table.insert(names, n) end
table.sort(names)
for _, n in names do tests[n](); print("ok   " .. n) end
local cn, tn = 0, 0
for id, d in Cards do if d.rarity >= 0 then cn += 1 end end
for _ in Trinkets.list do tn += 1 end
print(`cards {cn}  trinkets {tn}  achievements {#Meta.achievements}`)
local all = {}
for _, a in Meta.achievements do all[a.id] = true end
local held, won = {}, {}
for _, char in { "stub", "twinwick", "stub_g", "twinwick_g" } do
	for _, explore in { true, false } do
		local w, floor2, rooms = 0, 0, 0
		for s = 1, N do
			local r = botRun(s, char, all, explore)
			if r.phase == "won" then w += 1 end
			if r.floor == 2 then floor2 += 1 end
			rooms += r.stats.rooms
			for _, t in r.trinkets do held[t] = (held[t] or 0) + 1; if r.phase == "won" then won[t] = (won[t] or 0) + 1 end end
		end
		print(string.format("%-11s %-8s win %4.1f%%  floor2 %4.1f%%  rooms %4.1f", char, if explore then "explore" else "rush", w / N * 100, floor2 / N * 100, rooms / N))
	end
end
local rows = {}
for t, n in held do table.insert(rows, { t, (won[t] or 0) / n * 100, n }) end
table.sort(rows, function(a, b) return a[2] > b[2] end)
local line = {}
for _, x in rows do table.insert(line, string.format("%s %.0f%%", x[1], x[2])) end
print("win rate when held: " .. table.concat(line, ", "))
