-- Characters, events, difficulty and achievements.
local M = {}
M.characters = {
	stub = { order = 1, name = "Stub", hp = 64, text = "Sturdy and steady. A good first candle.", wax = { 247, 226, 184 }, starter = "spit" },
	twinwick = { order = 2, name = "Twinwick", hp = 42, text = "Two flames, less wax. The first card each turn costs 0.", wax = { 240, 170, 176 }, starter = "twinflare", free = true, twin = true, lock = "floor1" },
	stub_g = { order = 3, name = "Guttered Stub", hp = 40, hard = true, text = "HARD. Little wax, and the Draught rises twice as fast.", wax = { 128, 122, 116 }, starter = "spit", fastDraught = true, lock = "winstub" },
	twinwick_g = { order = 4, name = "Guttered Twinwick", hp = 30, hard = true, text = "HARD. First card is free, but you begin with 2 Cold Wax.", wax = { 112, 96, 124 }, starter = "twinflare", free = true, twin = true, junk = 2, lock = "wintwin" },
}
M.depths = { [0] = "The usual climb down.", "Enemies have 8% more health.", "Enemies also hit 1 harder.", "You also heal half as much between floors.", "Shops also cost 25% more.", "You also start with a Cold Wax." }
-- Event choices: a list of { op, amount } applied in order. need = coins required.
M.events = {
	{ id = "well", title = "The Whispering Well", text = "A voice at the bottom offers to trade.", choices = { { text = "Toss 20 coins. Upgrade 2 random cards.", need = 20, fx = { { "coins", -20 }, { "upgrade", 2 } } }, { text = "Lean closer. Lose 6 health, gain 35 coins.", fx = { { "hurt", 6 }, { "coins", 35 } } }, { text = "Walk away.", fx = {} } } },
	{ id = "nest", title = "Nest of Wicks", text = "Unlit candles huddle together, shivering.", choices = { { text = "Share your flame. Lose 4 max health, gain a trinket.", fx = { { "maxhp", -4 }, { "trinket", 1 } } }, { text = "Rest beside them. Heal 14.", fx = { { "heal", 14 } } } } },
	{ id = "press", title = "The Old Wax Press", text = "It still works. Mostly.", choices = { { text = "Feed it a random starter card.", fx = { { "removeStarter", 1 } } }, { text = "Climb in. Lose 5 health, +6 max health.", fx = { { "hurt", 5 }, { "maxhp", 6 } } } } },
	{ id = "bellpull", title = "A Dangling Rope", text = "Nobody has pulled it in a hundred years.", choices = { { text = "Pull it! The Draught rises by 3; gain a trinket.", fx = { { "draught", 3 }, { "trinket", 1 } } }, { text = "Leave it. Find 12 coins on the floor.", fx = { { "coins", 12 } } } } },
	{ id = "mirror", title = "Soot-Covered Mirror", text = "Your reflection is holding a card you don't own.", choices = { { text = "Take it. Gain a random rare card.", fx = { { "rarecard", 1 } } }, { text = "Wipe the glass. The Draught falls by 3.", fx = { { "draught", -3 } } } } },
}
-- test(profile, run) is checked after every action. run may be nil in the lobby.
M.achievements = {
	{ id = "firstwin", name = "First Light", text = "Win a fight.", test = function(p) return p.fights >= 1 end },
	{ id = "firstdeath", name = "Snuffed Out", text = "Lose a run.", gives = "Spare Flame", test = function(p) return p.deaths >= 1 end },
	{ id = "floor1", name = "Deeper Down", text = "Reach the second floor.", gives = "Twinwick", test = function(_, r) return r and r.floor >= 2 end },
	{ id = "boss1", name = "Shell Shock", text = "Defeat Old Verdigris.", gives = "Echo Shell", test = function(p) return (p.kills.verdigris or 0) >= 1 end },
	{ id = "winstub", name = "The Bell Wakes", text = "Finish the chapter as Stub.", gives = "Guttered Stub", test = function(p) return (p.wins.stub or 0) >= 1 end },
	{ id = "wintwin", name = "Both Ends", text = "Finish the chapter as Twinwick.", gives = "Guttered Twinwick", test = function(p) return (p.wins.twinwick or 0) >= 1 end },
	{ id = "winhard", name = "Barely a Wick", text = "Finish with a Guttered candle.", test = function(p) return (p.wins.stub_g or 0) + (p.wins.twinwick_g or 0) >= 1 end },
	{ id = "guard50", name = "Wall of Wax", text = "Hold 40 Guard at once.", gives = "Melted Crown", test = function(_, r) return r and r.stats.maxGuard >= 40 end },
	{ id = "tencards", name = "Full Peal", text = "Play 9 cards in one turn.", gives = "Clapper Tongue", test = function(_, r) return r and r.stats.maxCards >= 9 end },
	{ id = "scorch30", name = "Inferno", text = "Put 25 Scorch on one enemy.", test = function(_, r) return r and r.stats.maxScorch >= 25 end },
	{ id = "transform", name = "Something New", text = "Transform by finding 3 trinkets of one tag.", test = function(_, r) return r and r.stats.sets >= 1 end },
	{ id = "secret", name = "Cracks in the Wall", text = "Find a hidden room.", test = function(p) return p.secrets >= 1 end },
	{ id = "cold", name = "Bitter Draught", text = "Beat a boss with the Draught at 10 or more.", test = function(_, r) return r and r.stats.coldBoss == true end },
	{ id = "depth3", name = "Deep Breath", text = "Win at Depth 3 or deeper.", test = function(p) return p.bestDepth >= 3 end },
	{ id = "collector", name = "Curio Cabinet", text = "Hold every trinket at least once.", test = function(p) local n = 0; for _ in p.seen do n += 1 end return n >= 30 end },
}
return M
