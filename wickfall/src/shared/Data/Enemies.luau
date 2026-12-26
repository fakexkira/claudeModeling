-- next(foe, c, roll) returns a plain-data intent:
-- n/times attack, guard, heal, self={s,n}, ap={s,n} on the player, junk=n Cold Wax, steal, flee, boom, summon, drain, wait
local E = {}
E.moth = { name = "Soot Moth", hp = { 11, 15 }, next = function(f, _, r) if r < 0.3 then return { ap = { "dim", 1 }, n = 3 } end return { n = 2, times = 3 } end }
E.ringer = { name = "Rust Ringer", hp = { 32, 37 }, next = function(f) return ({ { guard = 8, n = 4 }, { n = 11 }, { guard = 6, ap = { "soften", 1 } } })[f.step % 3 + 1] end }
E.leech = { name = "Wax Leech", hp = { 22, 26 }, next = function(f, _, r) if r < 0.6 then return { n = 7, drain = true } end return { n = 4, times = 2 } end }
E.clinker = { name = "Clinker", hp = { 26, 30 }, next = function(f) return ({ { wait = true, guard = 5 }, { n = 17 }, { n = 6 } })[f.step % 3 + 1] end }
E.puddler = { name = "Puddler", hp = { 27, 31 }, split = "dribble", next = function(f, _, r) if r < 0.35 then return { guard = 7 } end return { n = 9 } end }
E.dribble = { name = "Dribble", hp = { 8, 10 }, next = function() return { n = 4 } end }
E.snuffcap = { name = "Snuffcap", hp = { 23, 27 }, next = function(f) return ({ { junk = 1, n = 3 }, { n = 8 }, { ap = { "dim", 2 } } })[f.step % 3 + 1] end }
E.ropejack = { name = "Ropejack", hp = { 24, 28 }, next = function(f) if f.step == 0 or f.step == 1 then return { n = 5, steal = 8 } elseif f.step == 2 then return { guard = 8 } end return { flee = true } end }
E.fusepod = { name = "Fusepod", hp = { 19, 23 }, next = function(f) if f.step < 2 then return { wait = true, fuse = 2 - f.step } end return { n = 19, boom = true } end }
-- Bosses change their own rules at half health.
E.verdigris = { name = "Old Verdigris", hp = { 96, 96 }, boss = true, phaseText = "The bell cracks! No more hiding.",
	next = function(f)
		if f.phase2 then return ({ { n = 4, times = 4 }, { n = 15 }, { self = { "temper", 2 }, n = 7 } })[f.step % 3 + 1] end
		return ({ { guard = 14 }, { n = 13 }, { guard = 7, ap = { "soften", 2 } }, { n = 5, times = 2 } })[f.step % 4 + 1]
	end,
	phase = function(f, c, a) f.guard = 0; a.apply(c, f, "temper", 1) end }
E.hush = { name = "The Hush", hp = { 138, 138 }, boss = true, phaseText = "Silence falls. Every third card you play now heals it.",
	next = function(f)
		if f.phase2 then return ({ { n = 8, times = 2 }, { n = 6, junk = 1 }, { n = 20 } })[f.step % 3 + 1] end
		return ({ { junk = 1, ap = { "dim", 1 } }, { n = 12 }, { summon = "moth", guard = 8 }, { n = 5, times = 3 } })[f.step % 4 + 1]
	end,
	phase = function(f, c, a) f.st = {}; a.log(c, { t = "hush" }) end,
	played = function(f, c, a) if f.phase2 and c.cardsFight % 3 == 0 then f.hp = math.min(f.max, f.hp + 4); a.log(c, { t = "heal", id = f.uid, n = 4 }) end end }

local Groups = {
	{ { "moth", "moth" }, { "leech" }, { "clinker" }, { "snuffcap" }, { "ringer" }, { "ropejack" }, { "puddler" }, { "fusepod", "moth" } },
	{ { "ringer", "moth" }, { "leech", "snuffcap" }, { "clinker", "moth" }, { "puddler", "moth" }, { "fusepod", "fusepod" }, { "ropejack", "leech" }, { "moth", "moth", "moth" }, { "snuffcap", "ringer" } },
}
local Elites = { { "ringer", "leech", "puddler" }, { "clinker", "snuffcap", "ringer" } }
return { list = E, groups = Groups, elites = Elites, bosses = { "verdigris", "hush" } }
