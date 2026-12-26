-- One player's descent. The server owns this state; every player choice goes through Run.act, which validates it.
local Rng = require("./Rng")
local MapGen = require("./MapGen")
local Combat = require("./Combat")
local Cards = require("./Data/Cards")
local Trinkets = require("./Data/Trinkets")
local Enemies = require("./Data/Enemies")
local Meta = require("./Data/Meta")
local R = {}
R.FLOORS = 2

local function uid(r) r.uid += 1; return r.uid end
local function addCard(r, id, up) table.insert(r.deck, { id = id, uid = uid(r), up = up or nil }) end
local function note(r, text) table.insert(r.notes, text) end
local function heal(r, n) r.hp = math.min(r.max, r.hp + n) end
local function room(r) return r.map[r.pos] end
R.room = room

function R.sets(r)
	local n, sets = {}, {}
	for _, id in r.trinkets do local t = Trinkets.list[id].tag; n[t] = (n[t] or 0) + 1 end
	for tag, k in n do if k >= 3 then sets[tag] = true end end
	return sets, n
end
function R.chill(r) return math.min(5, r.draught // 3) end
local function addDraught(r, n) r.draught = math.clamp(r.draught + n, 0, 20) end

local function sorted(t)
	local k = {}
	for id in t do table.insert(k, id) end
	table.sort(k)
	return k
end
-- Rewards lean towards tags the player already owns, so builds come together.
local function tagWeight(r, tag)
	local _, n = R.sets(r)
	return 1 + 0.35 * math.min(3, n[tag] or 0)
end
local RARITY = { { 60, 30, 10 }, { 45, 36, 19 }, { 25, 45, 30 } }
local function rollCard(r, luck, taken)
	local w = RARITY[luck]
	local pool = {}
	for _, id in sorted(Cards) do
		local d = Cards[id]
		if d.rarity >= 1 and not taken[id] then table.insert(pool, { id, w[d.rarity] * tagWeight(r, d.tag) }) end
	end
	local id = Rng.weighted(r.rng, pool)
	taken[id] = true
	return id
end
local function rollTrinket(r, luck, taken)
	taken = taken or {}
	local w = RARITY[math.min(3, luck + (if R.chill(r) >= 2 then 1 else 0))]
	local pool = {}
	for _, id in sorted(Trinkets.list) do
		local t = Trinkets.list[id]
		if not taken[id] and not table.find(r.trinkets, id) and (not t.lock or r.unlocked[t.lock]) then table.insert(pool, { id, w[t.rarity] * tagWeight(r, t.tag) }) end
	end
	if #pool == 0 then return nil end
	local id = Rng.weighted(r.rng, pool)
	taken[id] = true
	return id
end
local function giveTrinket(r, id)
	if not id then r.coins += 30; note(r, "Nothing left to find. +30 coins."); return end
	local before = R.sets(r)
	table.insert(r.trinkets, id)
	local t = Trinkets.list[id]
	if t.maxhp then r.max += t.maxhp; heal(r, t.maxhp) end
	note(r, `{t.name}: {t.text}`)
	local after = R.sets(r)
	if after[t.tag] and not before[t.tag] then
		local s = Trinkets.sets[t.tag]
		r.stats.sets += 1
		if s.maxhp then r.max += s.maxhp; heal(r, s.maxhp) end
		note(r, `TRANSFORMED: {s.name}! {s.text}`)
	end
end
local function upgradable(r)
	local l = {}
	for _, k in r.deck do if not k.up and Cards[k.id].kind ~= "junk" then table.insert(l, k) end end
	return l
end

local function enterFloor(r, floor)
	r.floor, r.draught = floor, 0
	r.map = MapGen.generate(r.rng, floor)
	r.pos = "0,0"
	r.from = nil
	r.map["0,0"].seen, r.map["0,0"].clear = true, true
	r.phase = "map"
end

-- opts: seed, char, depth, daily, unlocked
function R.new(opts)
	local ch = Meta.characters[opts.char]
	local r = {
		v = 1, seed = opts.seed, rng = Rng.new(opts.seed), char = opts.char, depth = opts.depth or 0, daily = opts.daily, unlocked = opts.unlocked or {},
		hp = ch.hp, max = ch.hp, coins = 15, deck = {}, trinkets = {}, used = {}, uid = 0, notes = {}, draught = 0,
		stats = { maxGuard = 0, maxCards = 0, maxScorch = 0, sets = 0, rooms = 0, fights = 0, kills = {}, secrets = 0 },
	}
	for _ = 1, 4 do addCard(r, "flick") end
	for _ = 1, 4 do addCard(r, "cup") end
	addCard(r, ch.starter); addCard(r, ch.starter)
	for _ = 1, (ch.junk or 0) + (if r.depth >= 5 then 1 else 0) do addCard(r, "coldwax") end
	enterFloor(r, 1)
	return r
end
-- Saved runs come back from JSON without shared references; restore them.
function R.relink(r)
	if r.c then r.c.rng, r.c.used, r.c.trinkets, r.c.sets = r.rng, r.used, r.trinkets, R.sets(r) end
	return r
end

local function startFight(r, foes, elite)
	local chill = R.chill(r)
	r.c = Combat.start(r.rng, {
		foes = foes, elite = elite, deck = r.deck, trinkets = r.trinkets, sets = R.sets(r), used = r.used, hp = r.hp, max = r.max,
		free = Meta.characters[r.char].free, scale = 1 + 0.07 * chill + (if r.depth >= 1 then 0.08 else 0), foeTemper = chill // 2 + (if r.depth >= 2 then 1 else 0),
	})
	r.phase = "fight"
end
local function price(r, n) return math.floor(n * (if r.depth >= 4 then 1.25 else 1)) end
local function stock(r, k)
	if k.kind == "treasure" or k.kind == "hidden" then k.item = rollTrinket(r, 2)
	elseif k.kind == "curse" then k.item = rollTrinket(r, 3)
	elseif k.kind == "altar" then local t = {}; k.items = { rollTrinket(r, 3, t), rollTrinket(r, 2, t) }
	elseif k.kind == "gamble" then k.pulls = 0
	elseif k.kind == "event" then k.event = Rng.int(r.rng, 1, #Meta.events)
	elseif k.kind == "shop" then
		local t = {}
		k.shop = {}
		for i = 1, 3 do table.insert(k.shop, { card = rollCard(r, 2, t), cost = price(r, 18 + i * 4) }) end
		for _ = 1, 2 do local id = rollTrinket(r, 2, t); if id then table.insert(k.shop, { trinket = id, cost = price(r, 45 + 15 * Trinkets.list[id].rarity) }) end end
		table.insert(k.shop, { heal = 18, cost = price(r, 20) })
		k.anvil, k.remove = price(r, 25), price(r, 30)
	end
end
local function enter(r, key, dir)
	r.pos, r.from = key, dir
	local k = room(r)
	if k.seen and k.clear then return end
	if not k.seen then
		k.seen = true
		r.stats.rooms += 1
		if k.kind ~= "boss" then addDraught(r, if Meta.characters[r.char].fastDraught then 2 else 1) end
		stock(r, k)
	end
	if k.kind == "fight" then startFight(r, Rng.pick(r.rng, Enemies.groups[r.floor]))
	elseif k.kind == "elite" then startFight(r, { Rng.pick(r.rng, Enemies.elites[r.floor]) }, true)
	elseif k.kind == "boss" then startFight(r, { Enemies.bosses[r.floor] })
	else k.clear = true end
end

local function finishFight(r)
	local c, k = r.c, room(r)
	r.hp = c.p.hp
	local s = r.stats
	s.maxGuard, s.maxCards, s.maxScorch = math.max(s.maxGuard, c.maxGuard), math.max(s.maxCards, c.maxCards), math.max(s.maxScorch, c.maxScorch)
	for id, n in c.kills do s.kills[id] = (s.kills[id] or 0) + n end
	if c.over == "lose" then r.phase = "dead"; return end
	s.fights += 1
	k.clear = true
	local luck = if k.kind == "fight" then 1 elseif k.kind == "elite" then 2 else 3
	local coins = ({ 11, 26, 45 })[luck] + Rng.int(r.rng, 0, 5)
	coins *= 1 + 0.15 * R.chill(r)
	for _, id in r.trinkets do coins *= Trinkets.list[id].coinMult or 1 end
	-- A thief that escapes keeps what it took; a slain one drops it.
	local stolen = if c.fled then math.min(r.coins, c.stolen or 0) else 0
	coins = math.floor(coins)
	r.coins += coins - stolen
	local taken = {}
	r.reward = { coins = coins - stolen, cards = {} }
	for _ = 1, 3 do table.insert(r.reward.cards, rollCard(r, math.min(3, luck + (if R.chill(r) >= 3 then 1 else 0)), taken)) end
	if k.kind == "elite" or k.kind == "boss" then r.reward.trinket = rollTrinket(r, luck); giveTrinket(r, r.reward.trinket) end
	if k.kind == "boss" and r.draught >= 10 then s.coldBoss = true end
	if k.kind == "fight" and Rng.float(r.rng) < 0.22 then heal(r, 6); note(r, "You find a warm ember. Healed 6.") end
	r.phase = "reward"
end

local FX = {
	coins = function(r, n) r.coins = math.max(0, r.coins + n) end,
	hurt = function(r, n) r.hp = math.max(1, r.hp - n) end,
	heal = heal,
	maxhp = function(r, n) r.max = math.max(1, r.max + n); if n > 0 then heal(r, n) end; r.hp = math.min(r.hp, r.max) end,
	draught = addDraught,
	trinket = function(r) giveTrinket(r, rollTrinket(r, 2)) end,
	upgrade = function(r, n) for _ = 1, n do local l = upgradable(r); if #l > 0 then local k = Rng.pick(r.rng, l); k.up = true; note(r, `Upgraded {Cards[k.id].name}.`) end end end,
	removeStarter = function(r) for i, k in r.deck do if k.id == "flick" or k.id == "cup" then table.remove(r.deck, i); note(r, `Removed {Cards[k.id].name}.`); return end end end,
	rarecard = function(r) local l = {}; for _, id in sorted(Cards) do if Cards[id].rarity == 3 then table.insert(l, id) end end; local id = Rng.pick(r.rng, l); addCard(r, id); note(r, `Gained {Cards[id].name}.`) end,
}
local function int(v) return type(v) == "number" and v == v and v % 1 == 0 and math.abs(v) < 1e6 end

local A = {}
function A.move(r, a)
	if r.phase ~= "map" or type(a.d) ~= "string" or not MapGen.dirs[a.d] then return false end
	local key = MapGen.neighbour(room(r), a.d)
	local k = r.map[key]
	if not k or k.secret then return false end
	if k.kind == "curse" and not k.seen then
		if r.hp <= 5 then note(r, "The thorns would kill you."); return true end
		r.hp -= 5; note(r, "Thorns tear at your wax. -5 health.")
	end
	enter(r, key, a.d)
	return true
end
function A.search(r, a) -- knock on a blank wall to look for the hidden room
	if r.phase ~= "map" or type(a.d) ~= "string" or not MapGen.dirs[a.d] then return false end
	local k = r.map[MapGen.neighbour(room(r), a.d)]
	if (k and not k.secret) or r.hp <= 2 then return false end
	if k then
		k.secret = nil; r.stats.secrets += 1; note(r, "The wall crumbles. A hidden room!")
	else r.hp -= 2; note(r, "Solid stone. -2 health.") end
	return true
end
function A.play(r, a)
	if r.phase ~= "fight" or not int(a.i) then return false end
	local ok = Combat.play(r.c, a.i, a.t)
	if r.c.over then finishFight(r) end
	return ok
end
function A.endturn(r)
	if r.phase ~= "fight" then return false end
	Combat.endTurn(r.c)
	if r.c.over then finishFight(r) end
	return true
end
function A.pick(r, a)
	if r.phase ~= "reward" or not int(a.i) then return false end
	local id = r.reward.cards[a.i]
	if a.i ~= 0 and not id then return false end
	if id then addCard(r, id) end
	r.reward, r.c = nil, nil
	r.phase = "map"
	if room(r).kind == "boss" and r.floor >= R.FLOORS then r.phase = "won" end
	return true
end
function A.take(r)
	local k = room(r)
	if r.phase ~= "map" or not k.item or k.taken then return false end
	k.taken = true
	giveTrinket(r, k.item)
	if k.kind == "curse" then addCard(r, "coldwax"); note(r, "A Cold Wax slips into your deck.") end
	return true
end
function A.altar(r, a)
	local k = room(r)
	if r.phase ~= "map" or k.kind ~= "altar" or k.taken or not int(a.i) or not k.items[a.i] or r.max <= 16 then return false end
	k.taken = true
	FX.maxhp(r, -8)
	giveTrinket(r, k.items[a.i])
	return true
end
function A.gamble(r)
	local k = room(r)
	if r.phase ~= "map" or k.kind ~= "gamble" or k.taken or r.coins < 10 then return false end
	r.coins -= 10
	k.pulls += 1
	local x = Rng.float(r.rng)
	if x < 0.42 then note(r, "Clunk. Nothing.")
	elseif x < 0.68 then r.coins += 25; note(r, "Jackpot! +25 coins.")
	elseif x < 0.85 then heal(r, 9); note(r, "Warm wax pours out. Healed 9.")
	else k.taken = true; giveTrinket(r, rollTrinket(r, 2)) end
	return true
end
function A.event(r, a)
	local k = room(r)
	if r.phase ~= "map" or k.kind ~= "event" or k.taken or not int(a.i) then return false end
	local ch = Meta.events[k.event].choices[a.i]
	if not ch or r.coins < (ch.need or 0) then return false end
	k.taken = true
	for _, f in ch.fx do FX[f[1]](r, f[2]) end
	return true
end
function A.buy(r, a)
	local k = room(r)
	if r.phase ~= "map" or k.kind ~= "shop" or not int(a.i) then return false end
	local it = k.shop[a.i]
	if not it or it.sold or r.coins < it.cost then return false end
	r.coins -= it.cost
	it.sold = true
	if it.card then addCard(r, it.card) elseif it.trinket then giveTrinket(r, it.trinket) else heal(r, it.heal) end
	return true
end
local function shopCard(r, a, field)
	local k = room(r)
	if r.phase ~= "map" or k.kind ~= "shop" or not k[field] or r.coins < k[field] or not int(a.uid) then return nil end
	for i, d in r.deck do if d.uid == a.uid then return i, k end end
	return nil
end
function A.anvil(r, a)
	local i, k = shopCard(r, a, "anvil")
	if not i or r.deck[i].up or Cards[r.deck[i].id].kind == "junk" then return false end
	r.coins -= k.anvil; k.anvil += 10
	r.deck[i].up = true
	return true
end
function A.remove(r, a)
	local i, k = shopCard(r, a, "remove")
	if not i or #r.deck <= 5 then return false end
	r.coins -= k.remove; k.remove = nil
	table.remove(r.deck, i)
	return true
end
function A.descend(r)
	if r.phase ~= "map" or room(r).kind ~= "boss" or r.floor >= R.FLOORS then return false end
	local n = math.floor(r.max * (if r.depth >= 3 then 0.2 else 0.4))
	heal(r, n); note(r, `You rest on the stairs. Healed {n}.`)
	enterFloor(r, r.floor + 1)
	return true
end
function A.abandon(r)
	if r.phase == "won" or r.phase == "dead" then return false end
	r.phase = "dead"
	return true
end

-- Returns ok, combat events, notes.
function R.act(r, a)
	if type(a) ~= "table" or type(a.a) ~= "string" or not A[a.a] then return false, {}, {} end
	r.notes = {}
	if r.c then r.c.ev = {} end
	local c = r.c
	local ok = A[a.a](r, a)
	if ok and r.c then c = r.c end
	return ok == true, if c then c.ev else {}, r.notes
end
function R.score(r)
	return r.stats.rooms * 10 + r.stats.fights * 15 + (r.floor - 1) * 150 + (if r.phase == "won" then 500 + r.hp * 2 else 0)
end

-- What the client may see. Unvisited rooms are only shown when next to a visited one.
function R.view(r)
	local map = {}
	for key, k in r.map do
		if k.seen then map[key] = { x = k.x, y = k.y, kind = k.kind, seen = true, clear = k.clear }
		elseif not k.secret then
			for d in MapGen.dirs do
				local o = r.map[MapGen.neighbour(k, d)]
				if o and o.seen then map[key] = { x = k.x, y = k.y, kind = if k.kind == "fight" or k.kind == "event" then "unknown" else k.kind } break end
			end
		end
	end
	local k = room(r)
	local v = {
		phase = r.phase, floor = r.floor, hp = r.hp, max = r.max, coins = r.coins, char = r.char, depth = r.depth, daily = r.daily, draught = r.draught, chill = R.chill(r),
		deck = r.deck, trinkets = r.trinkets, sets = R.sets(r), map = map, pos = r.pos, from = r.from, reward = r.reward, score = R.score(r), seed = r.seed,
		room = { kind = k.kind, x = k.x, y = k.y, taken = k.taken, item = k.item, items = k.items, event = k.event, shop = k.shop, anvil = k.anvil, remove = k.remove, clear = k.clear },
	}
	local c = r.c
	if c and (r.phase == "fight" or r.phase == "reward") then
		v.fight = { turn = c.turn, p = c.p, pow = c.pow, drawN = #c.draw, discN = #c.disc, foes = {}, hand = {}, cardsFight = c.cardsFight }
		for _, f in c.foes do
			if f.hp > 0 then
				local i = f.intent
				table.insert(v.fight.foes, { id = f.id, uid = f.uid, name = f.name, hp = f.hp, max = f.max, guard = f.guard, st = f.st, gild = f.gild, boss = f.boss, phase2 = f.phase2, dmg = Combat.intentNumber(c, f), intent = i })
			end
		end
		for i, card in c.hand do
			local d = Combat.def(card)
			local per = {}
			if d.aim then for _, f in c.foes do if f.hp > 0 then per[tostring(f.uid)] = Combat.text(card, c, f) end end end
			v.fight.hand[i] = { id = card.id, up = card.up, uid = card.uid, cost = Combat.cost(c, card), text = Combat.text(card, c), per = per }
		end
	end
	return v
end
return R
