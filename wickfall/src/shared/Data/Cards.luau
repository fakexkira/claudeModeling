-- Every card is data: a list of effects { op, amount, ... }. `up` replaces fields when upgraded.
-- kind: attack | skill | power | junk.   aim = needs a target.   snuff = removed for the fight once played.
local C = {}
local function card(id, name, tag, rarity, cost, kind, fx, up, extra)
	local c = { id = id, name = name, tag = tag, rarity = rarity, cost = cost, kind = kind, fx = fx, up = up or {} }
	for k, v in extra or {} do c[k] = v end
	for _, e in fx do
		if not e.all and (e[1] == "dmg" or e[1] == "ap" or e[1] == "dmgGuard" or e[1] == "dmgScorch" or e[1] == "dblScorch" or e[1] == "dmgCombo" or e[1] == "dmgSmoke") then c.aim = true end
	end
	C[id] = c
end
local SN = { snuff = true }
-- Starters
card("flick", "Flick", "none", 0, 1, "attack", { { "dmg", 6 } }, { fx = { { "dmg", 9 } } })
card("cup", "Cupped Hands", "none", 0, 1, "skill", { { "guard", 5 } }, { fx = { { "guard", 8 } } })
card("spit", "Hot Drip", "flame", 0, 1, "attack", { { "dmg", 4 }, { "ap", 3, s = "scorch" } }, { fx = { { "dmg", 5 }, { "ap", 5, s = "scorch" } } })
card("twinflare", "Twin Flare", "flame", 0, 1, "attack", { { "dmg", 3, times = 2 }, { "draw", 1 } }, { fx = { { "dmg", 5, times = 2 }, { "draw", 1 } } })
card("coldwax", "Cold Wax", "none", -1, 1, "junk", {}, nil, SN)
-- Flame
card("kindle", "Kindle", "flame", 1, 1, "skill", { { "ap", 5, s = "scorch" } }, { fx = { { "ap", 8, s = "scorch" } } })
card("sparkshower", "Spark Shower", "flame", 1, 1, "attack", { { "dmg", 3, all = true }, { "ap", 2, s = "scorch", all = true } }, { fx = { { "dmg", 4, all = true }, { "ap", 3, s = "scorch", all = true } } })
card("backdraft", "Backdraft", "flame", 2, 1, "attack", { { "dmgScorch", 1 } }, { fx = { { "dmgScorch", 1.5 } } })
card("fan", "Fan the Flames", "flame", 2, 1, "skill", { { "dblScorch", 2 } }, { cost = 0 }, SN)
card("flashover", "Flashover", "flame", 1, 2, "attack", { { "dmg", 14 }, { "ap", 2, s = "scorch" } }, { fx = { { "dmg", 18 }, { "ap", 4, s = "scorch" } } })
card("kiln", "Slow Kiln", "flame", 3, 2, "power", { { "power", 2, s = "kiln" } }, { fx = { { "power", 3, s = "kiln" } } })
card("burnout", "Burn Bright", "flame", 2, 0, "skill", { { "lose", 3 }, { "spark", 2 } }, { fx = { { "lose", 2 }, { "spark", 2 }, { "draw", 1 } } })
-- Wax
card("coat", "Second Coat", "wax", 1, 1, "skill", { { "guard", 7 }, { "draw", 1 } }, { fx = { { "guard", 10 }, { "draw", 1 } } })
card("mold", "Heavy Mold", "wax", 1, 2, "skill", { { "guard", 14 } }, { fx = { { "guard", 19 } } })
card("slam", "Wax Slam", "wax", 2, 1, "attack", { { "dmgGuard", 1 } }, { cost = 0 })
card("seal", "Seal Shut", "wax", 1, 1, "skill", { { "guard", 6 }, { "ap", 1, s = "dim" } }, { fx = { { "guard", 8 }, { "ap", 2, s = "dim" } } })
card("mend", "Mend", "wax", 2, 1, "skill", { { "heal", 5 } }, { fx = { { "heal", 8 } } }, SN)
card("hearth", "Hearthstone", "wax", 3, 1, "power", { { "power", 4, s = "hearth" } }, { fx = { { "power", 6, s = "hearth" } } })
card("dripshield", "Drip Bash", "wax", 1, 1, "attack", { { "dmg", 5 }, { "guard", 5 } }, { fx = { { "dmg", 7 }, { "guard", 7 } } })
card("wall", "Wall of Wax", "wax", 2, 3, "skill", { { "guard", 26 } }, { cost = 2 })
-- Smoke
card("puff", "Puff", "smoke", 1, 0, "skill", { { "self", 1, s = "smoke" } }, { fx = { { "self", 1, s = "smoke" }, { "draw", 1 } } })
card("smother", "Smother", "smoke", 1, 1, "attack", { { "dmg", 6 }, { "ap", 1, s = "dim" } }, { fx = { { "dmg", 8 }, { "ap", 2, s = "dim" } } })
card("haze", "Thick Haze", "smoke", 2, 1, "skill", { { "self", 2, s = "smoke" }, { "ap", 1, s = "dim", all = true } }, { fx = { { "self", 3, s = "smoke" }, { "ap", 1, s = "dim", all = true } } })
card("chokehold", "Choking Cloud", "smoke", 2, 1, "attack", { { "dmg", 4 }, { "dmgSmoke", 4 } }, { fx = { { "dmg", 6 }, { "dmgSmoke", 6 } } })
card("vanish", "Vanish", "smoke", 2, 2, "skill", { { "self", 3, s = "smoke" }, { "guard", 6 } }, { fx = { { "self", 3, s = "smoke" }, { "guard", 12 } } })
card("fog", "Lingering Fog", "smoke", 3, 1, "power", { { "power", 1, s = "fog" } }, { cost = 0 })
card("ashes", "To Ashes", "smoke", 1, 0, "attack", { { "dmg", 8 } }, { fx = { { "dmg", 12 } } }, SN)
-- Brass
card("rivet", "Rivet", "brass", 1, 0, "attack", { { "dmg", 4 } }, { fx = { { "dmg", 6 } } })
card("ratchet", "Ratchet", "brass", 1, 1, "attack", { { "dmg", 3, times = 3 } }, { fx = { { "dmg", 3, times = 4 } } })
card("polish", "Polish", "brass", 2, 1, "skill", { { "self", 2, s = "temper" } }, { fx = { { "self", 3, s = "temper" } } }, SN)
card("windup", "Wind Up", "brass", 1, 1, "skill", { { "later", 2 }, { "guard", 4 } }, { fx = { { "later", 2 }, { "guard", 8 } } })
card("piston", "Piston Punch", "brass", 2, 2, "attack", { { "dmg", 20 } }, { fx = { { "dmg", 27 } } })
card("ticker", "Overwound", "brass", 3, 2, "power", { { "power", 1, s = "ticker" } }, { cost = 1 })
card("oil", "Oil Can", "brass", 1, 0, "skill", { { "draw", 2 } }, { fx = { { "draw", 3 } } }, SN)
-- Bell
card("chime", "Chime", "bell", 1, 1, "attack", { { "dmg", 5 }, { "ap", 2, s = "soften" } }, { fx = { { "dmg", 8 }, { "ap", 2, s = "soften" } } })
card("toll", "Toll", "bell", 1, 1, "attack", { { "dmg", 7, all = true } }, { fx = { { "dmg", 10, all = true } } })
card("peal", "Rising Peal", "bell", 2, 1, "attack", { { "dmgCombo", 4, per = 3 } }, { fx = { { "dmgCombo", 5, per = 4 } } })
card("resonate", "Resonate", "bell", 2, 1, "skill", { { "ap", 2, s = "soften", all = true }, { "draw", 1 } }, { cost = 0 })
card("callback", "Call and Answer", "bell", 1, 1, "skill", { { "draw", 3 } }, { fx = { { "draw", 4 } } })
card("chorus", "Endless Chorus", "bell", 3, 2, "power", { { "power", 2, s = "chorus" } }, { fx = { { "power", 3, s = "chorus" } } })
card("knell", "Last Knell", "bell", 3, 3, "attack", { { "dmg", 16, all = true }, { "ap", 2, s = "soften", all = true } }, { cost = 2 }, SN)
return C
