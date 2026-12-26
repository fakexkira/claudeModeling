-- Trinkets change the rules. Hooks get (c = fight state, api = Combat module, ...).
-- look: how the player's candle visibly changes. slot = head | face | back | hand | belt | feet | orbit
local T = {}
local function tk(id, name, tag, rarity, text, look, on, extra)
	local t = { id = id, name = name, tag = tag, rarity = rarity, text = text, look = look, on = on or {} }
	for k, v in extra or {} do t[k] = v end
	T[id] = t
end
local function each(c, f) for _, e in c.foes do if e.hp > 0 then f(e) end end end

-- Flame
tk("matchbook", "Damp Matchbook", "flame", 1, "Fights start with 2 Scorch on every enemy.", { slot = "back" }, { start = function(c, a) each(c, function(e) a.apply(c, e, "scorch", 2) end) end })
tk("pepper", "Ember Pepper", "flame", 1, "Attacks deal 2 more damage to Scorched enemies.", { slot = "face", flame = { 255, 70, 40 } }, { atk = function(_, _, e) return if e and (e.st.scorch or 0) > 0 then 2 else 0 end })
tk("coals", "Banked Coals", "flame", 2, "Guard you don't use becomes Scorch on a random enemy (up to 10).", { slot = "belt" }, { guardLeft = function(c, a, n) local e = a.randomFoe(c); if e then a.apply(c, e, "scorch", math.min(10, n)) end end })
tk("splitwick", "Split Wick", "flame", 3, "Every fourth card you play is played twice.", { slot = "head", flameScale = 1.15 }, { twice = function(c) return c.cardsFight % 4 == 0 end })
tk("spareflame", "Spare Flame", "flame", 3, "Once per run, survive a killing blow with 20 health.", { slot = "orbit" }, {}, { lock = "firstdeath" })
tk("bellows", "Bellows Lung", "flame", 2, "Whenever you apply Scorch, apply 1 more.", { slot = "back", fat = 1.12 }, { scorchBonus = function() return 1 end })
-- Wax
tk("stamp", "Sealing Stamp", "wax", 1, "Start each fight with 7 Guard.", { slot = "face" }, { start = function(c, a) a.guard(c, 7) end })
tk("honeycomb", "Honeycomb Heart", "wax", 1, "+10 maximum health, and heal 10.", { slot = "belt", wax = { 255, 196, 84 } }, {}, { maxhp = 10 })
tk("drippings", "Thick Drippings", "wax", 1, "Cards that give Guard give 2 more.", { slot = "feet", fat = 1.15 }, { guardBonus = function() return 2 end })
tk("beads", "Paraffin Beads", "wax", 2, "When an enemy hurts you, gain 4 Guard.", { slot = "belt" }, { hurt = function(c, a) a.guard(c, 4) end })
tk("meltcrown", "Melted Crown", "wax", 3, "Keep half your Guard between turns.", { slot = "head" }, { keepGuard = function(_, _, g) return g // 2 end }, { lock = "guard50" })
tk("waxtwin", "Wax Twin", "wax", 2, "The first Wax card each turn is played twice.", { slot = "orbit" }, { twice = function(c, _, d) if d.tag == "wax" and not c.turnFlags.waxtwin then c.turnFlags.waxtwin = true; return true end return false end })
-- Smoke
tk("veil", "Soot Veil", "smoke", 1, "Start each fight with 2 Smoke.", { slot = "face" }, { start = function(c, a) a.selfApply(c, "smoke", 2) end })
tk("mothcloak", "Moth Cloak", "smoke", 2, "When you dodge, deal 6 damage to the attacker.", { slot = "back" }, { dodge = function(c, a, e) a.hit(c, e, 6) end })
tk("coughdrop", "Cough Drop", "smoke", 1, "The first Smoke card each turn draws a card.", { slot = "hand", flame = { 160, 130, 255 } }, { played = function(c, a, d) if d.tag == "smoke" and not c.turnFlags.cough then c.turnFlags.cough = true; a.draw(c, 1) end end })
tk("chimney", "Chimney Hat", "smoke", 2, "Whenever you gain Smoke, gain 1 more.", { slot = "head" }, { smokeBonus = function() return 1 end })
tk("urn", "Ash Urn", "smoke", 2, "When a card is snuffed, deal 4 damage to every enemy.", { slot = "belt" }, { snuffed = function(c, a) each(c, function(e) a.hit(c, e, 4) end) end })
tk("blindeye", "Clouded Eye", "smoke", 1, "Attacks deal 3 more damage to Dimmed enemies.", { slot = "face" }, { atk = function(_, _, e) return if e and (e.st.dim or 0) > 0 then 3 else 0 end })
-- Brass
tk("windkey", "Wind-Up Key", "brass", 1, "Gain 1 extra Spark on the first turn.", { slot = "back" }, { start = function(c) c.p.spark += 1 end })
tk("gear", "Loose Gear", "brass", 2, "Every third attack in a turn gives 1 Temper.", { slot = "orbit" }, { played = function(c, a, d) if d.kind == "attack" and c.atkTurn % 3 == 0 then a.selfApply(c, "temper", 1) end end })
tk("monocle", "Penny Monocle", "brass", 1, "Find 40% more coins.", { slot = "face" }, {}, { coinMult = 1.4 })
tk("thimble", "Thimble Helm", "brass", 2, "Take 1 less damage from every hit.", { slot = "head" }, { reduce = function() return 1 end })
tk("fist", "Brass Fist", "brass", 1, "Your first attack each fight deals 8 more damage.", { slot = "hand" }, { atk = function(c) return if c.atkFight <= 1 then 8 else 0 end })
tk("spring", "Pocket Spring", "brass", 1, "Draw 2 extra cards on the first turn.", { slot = "feet", tall = 1.1 }, { start = function(c, a) a.draw(c, 2) end })
-- Bell
tk("handbell", "Cracked Handbell", "bell", 1, "Every tenth card deals 10 damage to every enemy.", { slot = "hand" }, { played = function(c, a) if c.cardsFight % 10 == 0 then each(c, function(e) a.hit(c, e, 10) end) end end })
tk("fork", "Tuning Fork", "bell", 1, "Whenever you apply Soften, apply 1 more.", { slot = "head" }, { softenBonus = function() return 1 end })
tk("strap", "Jingle Strap", "bell", 1, "When you shuffle your deck, gain 6 Guard.", { slot = "belt" }, { shuffled = function(c, a) a.guard(c, 6) end })
tk("tongue", "Clapper Tongue", "bell", 2, "The fifth card each turn gives 1 Spark and draws a card.", { slot = "face" }, { played = function(c, a) if c.cardsTurn == 5 then c.p.spark += 1; a.draw(c, 1) end end }, { lock = "tencards" })
tk("echoshell", "Echo Shell", "bell", 3, "The first Bell card each turn is played twice.", { slot = "back" }, { twice = function(c, _, d) if d.tag == "bell" and not c.turnFlags.echo then c.turnFlags.echo = true; return true end return false end }, { lock = "boss1" })
tk("hollowchime", "Hollow Chime", "bell", 2, "Enemies start each fight with 1 Soften.", { slot = "orbit" }, { start = function(c, a) each(c, function(e) a.apply(c, e, "soften", 1) end) end })

-- Three trinkets of one tag transform the candle.
local Sets = {
	flame = { id = "set_flame", name = "Wildfire", text = "Your Scorch no longer fades from enemies.", look = { flame = { 80, 170, 255 }, flameScale = 1.8, wax = { 255, 128, 74 } }, on = { scorchStays = function() return true end } },
	wax = { id = "set_wax", name = "Colossus", text = "+12 maximum health. Gain 3 Guard every turn.", maxhp = 12, look = { fat = 1.35, tall = 1.25, wax = { 255, 236, 190 } }, on = { turn = function(c, a) a.guard(c, 3) end } },
	smoke = { id = "set_smoke", name = "Wraith", text = "Start each turn with at least 1 Smoke.", look = { ghost = 0.45, flame = { 176, 120, 255 }, wax = { 120, 118, 150 } }, on = { turn = function(c, a) if (c.p.st.smoke or 0) < 1 then a.selfApply(c, "smoke", 1) end end } },
	brass = { id = "set_brass", name = "Automaton", text = "Start each fight with 2 Temper.", look = { metal = true, wax = { 214, 160, 72 } }, on = { start = function(c, a) a.selfApply(c, "temper", 2) end } },
	bell = { id = "set_bell", name = "Resonant", text = "Every fourth card in a turn deals 6 damage to every enemy.", look = { halo = true, wax = { 150, 214, 205 }, flame = { 150, 255, 225 } }, on = { played = function(c, a) if c.cardsTurn % 4 == 0 then each(c, function(e) a.hit(c, e, 6) end) end end } },
}
return { list = T, sets = Sets }
