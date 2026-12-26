-- Turn-based fight rules. State is plain data (it can be saved); every visible change is logged to c.ev
-- so the client can animate exactly what the server decided.
local Rng = require("./Rng")
local Cards = require("./Data/Cards")
local Trinkets = require("./Data/Trinkets")
local Enemies = require("./Data/Enemies")
local C = {}

function C.log(c, e) table.insert(c.ev, e) end
function C.def(card)
	local d = Cards[card.id]
	return d, if card.up and d.up.fx then d.up.fx else d.fx, if card.up and d.up.cost then d.up.cost else d.cost
end
-- Calls a hook on every trinket and active transformation; numeric results are summed.
local function hook(c, name, ...)
	local sum = 0
	local a1 = ...
	local function run(on)
		local f = on[name]
		if f then
			local v = f(c, C, a1)
			if type(v) == "number" then sum += v elseif v == true then sum += 1 end
		end
	end
	for _, id in c.trinkets do run(Trinkets.list[id].on) end
	for tag in c.sets do run(Trinkets.sets[tag].on) end
	return sum
end

function C.randomFoe(c)
	local live = {}
	for _, f in c.foes do if f.hp > 0 then table.insert(live, f) end end
	return if #live > 0 then Rng.pick(c.rng, live) else nil
end
function C.guard(c, n)
	c.p.guard += n
	c.maxGuard = math.max(c.maxGuard, c.p.guard)
	C.log(c, { t = "guard", id = 0, n = n })
end
function C.selfApply(c, s, n)
	if s == "smoke" then n += hook(c, "smokeBonus") end
	c.p.st[s] = (c.p.st[s] or 0) + n
	C.log(c, { t = "st", id = 0, s = s, n = n })
end
function C.apply(c, foe, s, n)
	if foe.hp <= 0 then return end
	if s == "scorch" then n += hook(c, "scorchBonus") elseif s == "soften" then n += hook(c, "softenBonus") end
	foe.st[s] = (foe.st[s] or 0) + n
	if s == "scorch" then c.maxScorch = math.max(c.maxScorch, foe.st.scorch) end
	C.log(c, { t = "st", id = foe.uid, s = s, n = n })
end
function C.draw(c, n)
	for _ = 1, n do
		if #c.hand >= 10 then return end
		if #c.draw == 0 then
			if #c.disc == 0 then return end
			c.draw, c.disc = c.disc, {}
			Rng.shuffle(c.rng, c.draw)
			hook(c, "shuffled")
		end
		table.insert(c.hand, table.remove(c.draw))
	end
end
function C.addCard(c, id, pile) c.uid += 1; table.insert(c[pile], { id = id, uid = c.uid }) end

local function spawn(c, id, scale)
	local d = Enemies.list[id]
	c.uid += 1
	local hp = math.floor(Rng.int(c.rng, d.hp[1], d.hp[2]) * scale + 0.5)
	local f = { id = id, uid = c.uid, hp = hp, max = hp, guard = 0, st = {}, step = 0, name = d.name, boss = d.boss }
	if c.foeTemper > 0 then f.st.temper = c.foeTemper end
	table.insert(c.foes, f)
	return f
end
local function think(c, f)
	f.intent = Enemies.list[f.id].next(f, c, Rng.float(c.rng))
	f.step += 1
end
local function liveCount(c)
	local n = 0
	for _, f in c.foes do if f.hp > 0 then n += 1 end end
	return n
end
local function check(c)
	if c.over then return true end
	if c.p.hp <= 0 then
		if table.find(c.trinkets, "spareflame") and not c.used.spareflame then
			c.used.spareflame = true
			c.p.hp = math.min(20, c.p.max)
			C.log(c, { t = "revive", id = 0 })
		else
			c.over = "lose"
		end
	elseif liveCount(c) == 0 then
		c.over = "win"
	end
	return c.over ~= nil
end
local function die(c, f)
	C.log(c, { t = "die", id = f.uid })
	c.kills[f.id] = (c.kills[f.id] or 0) + 1
	local split = Enemies.list[f.id].split
	if split then
		for _ = 1, 2 do
			local s = spawn(c, split, c.scale)
			think(c, s)
			C.log(c, { t = "spawn", id = s.uid, foe = split })
		end
	end
end
local function wound(c, f, n, kind)
	local lost = math.min(f.hp, n)
	f.hp -= lost
	C.log(c, { t = "hit", id = f.uid, n = n, k = kind })
	if f.hp <= 0 then die(c, f) return end
	local d = Enemies.list[f.id]
	if d.phase and not f.phase2 and f.hp <= f.max / 2 then
		f.phase2, f.step = true, 0
		C.log(c, { t = "phase", id = f.uid, text = d.phaseText })
		d.phase(f, c, C)
		think(c, f)
	end
end
-- Direct damage to an enemy; guard absorbs it.
function C.hit(c, f, n, kind)
	if f.hp <= 0 then return end
	local g = math.min(f.guard, n)
	f.guard -= g
	if g > 0 then C.log(c, { t = "block", id = f.uid, n = g }) end
	if n - g > 0 then wound(c, f, n - g, kind) end
end
function C.attackNumber(c, f, base)
	local n = base + (c.p.st.temper or 0) + hook(c, "atk", f)
	if (c.p.st.dim or 0) > 0 then n *= 0.75 end
	if f and (f.st.soften or 0) > 0 then n *= 1.5 end
	return math.max(0, math.floor(n))
end
function C.intentNumber(c, f)
	local i = f.intent
	if not i or not i.n then return nil end
	local n = i.n + (f.st.temper or 0)
	if (f.st.dim or 0) > 0 then n *= 0.75 end
	if (c.p.st.soften or 0) > 0 then n *= 1.5 end
	return math.max(0, math.floor(n) - hook(c, "reduce"))
end

function C.cost(c, card)
	local d, _, cost = C.def(card)
	if c.free and c.cardsTurn == 0 and d.kind ~= "junk" then return 0 end
	return cost
end

local function amount(c, e, f)
	local op = e[1]
	if op == "dmg" then return e[2]
	elseif op == "dmgGuard" then return c.p.guard * e[2]
	elseif op == "dmgScorch" then return math.floor((f and f.st.scorch or 0) * e[2])
	elseif op == "dmgCombo" then return e[2] + e.per * c.comboBase
	elseif op == "dmgSmoke" then return e[2] * (c.p.st.smoke or 0) end
	return nil
end
local function resolve(c, card, target)
	local d, fx = C.def(card)
	for _, e in fx do
		local op, n = e[1], e[2]
		local targets = {}
		if e.all then for _, f in c.foes do if f.hp > 0 then table.insert(targets, f) end end
		elseif target then targets = { target } end
		if amount(c, e, target) then
			for _ = 1, e.times or 1 do
				for _, f in targets do
					if f.hp > 0 then C.hit(c, f, C.attackNumber(c, f, amount(c, e, f)), "atk") end
				end
			end
		elseif op == "ap" then for _, f in targets do C.apply(c, f, e.s, n) end
		elseif op == "dblScorch" then for _, f in targets do local s = f.st.scorch or 0; if s > 0 then C.apply(c, f, "scorch", s) end end
		elseif op == "guard" then C.guard(c, n + hook(c, "guardBonus"))
		elseif op == "self" then C.selfApply(c, e.s, n)
		elseif op == "draw" then C.draw(c, n)
		elseif op == "spark" then c.p.spark += n
		elseif op == "later" then c.later += n
		elseif op == "heal" then c.p.hp = math.min(c.p.max, c.p.hp + n); C.log(c, { t = "heal", id = 0, n = n })
		elseif op == "lose" then c.p.hp = math.max(1, c.p.hp - n); C.log(c, { t = "hit", id = 0, n = n })
		elseif op == "power" then c.pow[e.s] = (c.pow[e.s] or 0) + n; C.log(c, { t = "power", id = 0, s = e.s }) end
	end
	return d
end

local function startTurn(c)
	c.turn += 1
	c.cardsTurn, c.atkTurn, c.turnFlags = 0, 0, {}
	c.p.spark = 3 + c.later
	c.later = 0
	C.log(c, { t = "turn", n = c.turn })
	hook(c, "turn")
	local w = c.pow
	if w.hearth then C.guard(c, w.hearth) end
	if w.fog then C.selfApply(c, "smoke", w.fog) end
	if w.ticker then C.selfApply(c, "temper", w.ticker) end
	if w.kiln then for _, f in c.foes do C.apply(c, f, "scorch", w.kiln) end end
	C.draw(c, 5)
end

-- opts: foes, scale, foeTemper, deck, trinkets, sets, used, hp, max, free, elite
function C.start(rng, opts)
	local c = {
		rng = rng, turn = 0, foes = {}, uid = 1000, ev = {}, kills = {}, used = opts.used, trinkets = opts.trinkets, sets = opts.sets,
		p = { hp = opts.hp, max = opts.max, guard = 0, st = {}, spark = 3 }, pow = {}, later = 0, free = opts.free,
		draw = {}, hand = {}, disc = {}, cardsTurn = 0, cardsFight = 0, atkTurn = 0, atkFight = 0, comboBase = 0, turnFlags = {},
		scale = opts.scale, foeTemper = opts.foeTemper, maxGuard = 0, maxScorch = 0, maxCards = 0,
	}
	for _, k in opts.deck do table.insert(c.draw, { id = k.id, up = k.up, uid = k.uid }) end
	Rng.shuffle(rng, c.draw)
	for _, id in opts.foes do
		local f = spawn(c, id, opts.scale)
		if opts.elite then
			f.gild = true
			f.hp = math.floor(f.hp * 1.8); f.max = f.hp
			f.st.temper = (f.st.temper or 0) + 2
		end
		think(c, f)
	end
	startTurn(c)
	hook(c, "start")
	check(c)
	return c
end

function C.play(c, index, targetUid)
	local card = c.hand[index]
	if c.over or not card then return false end
	local d = C.def(card)
	local cost = C.cost(c, card)
	if cost > c.p.spark then return false end
	local target
	if d.aim then
		for _, f in c.foes do if f.uid == targetUid and f.hp > 0 then target = f end end
		if not target then return false end
	end
	c.p.spark -= cost
	table.remove(c.hand, index)
	c.comboBase = c.cardsTurn
	c.cardsTurn += 1; c.cardsFight += 1
	c.maxCards = math.max(c.maxCards, c.cardsTurn)
	if d.kind == "attack" then c.atkTurn += 1; c.atkFight += 1 end
	C.log(c, { t = "play", card = card.id, id = targetUid, k = d.kind, tag = d.tag })
	resolve(c, card, target)
	if d.kind ~= "junk" and d.kind ~= "power" and hook(c, "twice", d) > 0 then
		C.log(c, { t = "echo", id = 0 })
		if target and target.hp <= 0 then target = C.randomFoe(c) end
		if target or not d.aim then resolve(c, card, target) end
	end
	hook(c, "played", d)
	if c.pow.chorus then local f = C.randomFoe(c); if f then C.hit(c, f, c.pow.chorus) end end
	for _, f in c.foes do
		local p = Enemies.list[f.id].played
		if p and f.hp > 0 then p(f, c, C) end
	end
	if d.snuff then hook(c, "snuffed") elseif d.kind ~= "power" then table.insert(c.disc, card) end
	check(c)
	return true
end

local function hurtPlayer(c, f, n)
	if (c.p.st.smoke or 0) > 0 then
		c.p.st.smoke -= 1
		if Rng.float(c.rng) < 0.6 then
			C.log(c, { t = "dodge", id = 0 })
			hook(c, "dodge", f)
			return 0
		end
	end
	local g = math.min(c.p.guard, n)
	c.p.guard -= g
	if g > 0 then C.log(c, { t = "block", id = 0, n = g }) end
	local lost = n - g
	if lost > 0 then
		c.p.hp = math.max(0, c.p.hp - lost)
		C.log(c, { t = "hit", id = 0, n = lost })
		hook(c, "hurt")
	end
	return lost
end
local function tick(st, s) if (st[s] or 0) > 0 then st[s] -= 1 end end

local function act(c, f)
	local i = f.intent
	C.log(c, { t = "act", id = f.uid, k = if i.n then "atk" elseif i.flee then "flee" else "cast" })
	if i.n then
		for _ = 1, i.times or 1 do
			if f.hp <= 0 or c.p.hp <= 0 then break end
			local lost = hurtPlayer(c, f, C.intentNumber(c, f))
			if i.drain and lost > 0 and f.hp > 0 then f.hp = math.min(f.max, f.hp + lost); C.log(c, { t = "heal", id = f.uid, n = lost }) end
			if i.steal and lost > 0 then c.stolen = (c.stolen or 0) + i.steal; C.log(c, { t = "steal", id = 0, n = i.steal }) end
		end
	end
	if f.hp <= 0 then return end
	if i.guard then f.guard += i.guard; C.log(c, { t = "guard", id = f.uid, n = i.guard }) end
	if i.self then f.st[i.self[1]] = (f.st[i.self[1]] or 0) + i.self[2]; C.log(c, { t = "st", id = f.uid, s = i.self[1], n = i.self[2] }) end
	if i.ap then c.p.st[i.ap[1]] = (c.p.st[i.ap[1]] or 0) + i.ap[2]; C.log(c, { t = "st", id = 0, s = i.ap[1], n = i.ap[2] }) end
	if i.junk then for _ = 1, i.junk do C.addCard(c, "coldwax", "disc") end; C.log(c, { t = "junk", id = 0, n = i.junk }) end
	if i.summon and liveCount(c) < 4 then
		local s = spawn(c, i.summon, c.scale)
		C.log(c, { t = "spawn", id = s.uid, foe = i.summon })
	end
	if i.boom then f.hp = 0; die(c, f) end
	if i.flee then f.hp = 0; c.fled = true; C.log(c, { t = "flee", id = f.uid }) end
end

function C.endTurn(c)
	if c.over then return false end
	for _, k in c.hand do table.insert(c.disc, k) end
	c.hand = {}
	tick(c.p.st, "soften"); tick(c.p.st, "dim")
	C.log(c, { t = "enemies" })
	local order = table.clone(c.foes)
	for _, f in order do
		if f.hp > 0 and not c.over then
			f.guard = 0
			local s = f.st.scorch or 0
			if s > 0 then
				if hook(c, "scorchStays") == 0 then f.st.scorch -= 1 end
				wound(c, f, s, "scorch")
			end
			if f.hp > 0 then act(c, f) end
			tick(f.st, "soften"); tick(f.st, "dim")
			if check(c) then return true end
		end
	end
	for i = #c.foes, 1, -1 do if c.foes[i].hp <= 0 then table.remove(c.foes, i) end end
	for _, f in c.foes do think(c, f) end
	local left = c.p.guard
	if left > 0 then hook(c, "guardLeft", left) end
	c.p.guard = hook(c, "keepGuard", left)
	startTurn(c)
	check(c)
	return true
end

-- Card text is generated from the effects, so it always shows the real numbers.
local NAMES = { scorch = "Scorch", soften = "Soften", dim = "Dim", temper = "Temper", smoke = "Smoke" }
local POWERS = { kiln = "Each turn, apply %d Scorch to every enemy.", hearth = "Each turn, gain %d Guard.", fog = "Each turn, gain %d Smoke.", ticker = "Each turn, gain %d Temper.", chorus = "Whenever you play a card, deal %d damage to a random enemy." }
function C.text(card, c, f)
	local d, fx = C.def(card)
	local out = {}
	for _, e in fx do
		local op, n = e[1], e[2]
		local to = if e.all then " to every enemy" else ""
		local shown = if c then C.attackNumber(c, f, amount(c, e, f) or 0) else n
		local times = if e.times then ` {e.times} times` else ""
		if op == "dmg" then table.insert(out, `Deal {shown} damage{to}{times}.`)
		elseif op == "dmgGuard" then table.insert(out, "Deal damage equal to your Guard" .. (if c then ` ({shown}).` else "."))
		elseif op == "dmgScorch" then table.insert(out, `Deal damage equal to {if n == 1 then "" else n .. "x "}the target's Scorch.`)
		elseif op == "dmgCombo" then table.insert(out, if c then `Deal {C.attackNumber(c, f, n + e.per * c.cardsTurn)} damage. +{e.per} for each card played this turn.` else `Deal {n} damage, +{e.per} for each card played this turn.`)
		elseif op == "dmgSmoke" then table.insert(out, `Deal {n} more damage per Smoke you have.`)
		elseif op == "ap" then table.insert(out, `Apply {n} {NAMES[e.s]}{to}.`)
		elseif op == "dblScorch" then table.insert(out, "Double the target's Scorch.")
		elseif op == "guard" then table.insert(out, `Gain {n + (if c then hook(c, "guardBonus") else 0)} Guard.`)
		elseif op == "self" then table.insert(out, `Gain {n} {NAMES[e.s]}.`)
		elseif op == "draw" then table.insert(out, `Draw {n} card{if n == 1 then "" else "s"}.`)
		elseif op == "spark" then table.insert(out, `Gain {n} Sparks.`)
		elseif op == "later" then table.insert(out, `Next turn, gain {n} Sparks.`)
		elseif op == "heal" then table.insert(out, `Heal {n}.`)
		elseif op == "lose" then table.insert(out, `Lose {n} health.`)
		elseif op == "power" then table.insert(out, string.format(POWERS[e.s], n)) end
	end
	if d.kind == "junk" then table.insert(out, "Does nothing.") end
	if d.snuff then table.insert(out, "Snuffed after use.") end
	return table.concat(out, " ")
end
return C
