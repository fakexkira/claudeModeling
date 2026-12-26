-- lune run tests/e2e.luau [games]: loads the built place into a mock Roblox and plays through real server + client code.
-- Instances, properties and types are checked by Lune's Roblox reflection data; physics and rendering are not simulated.
local fs, roblox, luau, process, task, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/luau"), require("@lune/process"), require("@lune/task"), require("@lune/serde")
local GAMES = tonumber(process.args[1]) or 2
local game = roblox.deserializePlace(fs.readFile("Wickfall.rbxl"))
local Instance = roblox.Instance
local errors, clock = {}, 0
local VERBOSE, T0 = process.args[2] ~= nil, os.clock()
local function fail(m) table.insert(errors, tostring(m)) end
-- virtual time: waits cost almost nothing
local T = {}
function T.wait(n) if n and n >= 30 then return coroutine.yield() end clock += math.max(n or 0, 1 / 60); task.wait(0); return n or 0 end
local function guarded(f) return function(...) local ok, e = xpcall(f, function(m) return tostring(m) .. "\n" .. debug.traceback() end, ...); if not ok then fail(e) end end end
function T.spawn(f, ...) if type(f) == "thread" then return task.spawn(f, ...) end return task.spawn(guarded(f), ...) end
function T.defer(f, ...) return task.defer(guarded(f), ...) end
function T.delay(n, f, ...) local a = { ... }; return T.spawn(function() local at = clock + n; local k = 0; while clock < at and k < 200 do k += 1; task.wait(0) end; f(table.unpack(a)) end) end
local store, nid = {}, 0
local function data(i) local id = i:GetAttribute("__id"); if not id then nid += 1; id = nid; i:SetAttribute("__id", id) end; store[id] = store[id] or {}; return store[id] end
local function signal() local s = { l = {} }
	function s:Connect(f) local g = guarded(f); table.insert(s.l, g); for _, a in s.q or {} do task.spawn(g, table.unpack(a, 1, a.n)) end; s.q = nil; return { Disconnect = function() end } end
	s.Once = s.Connect
	function s:Wait() task.wait(0) end
	function s:Fire(...) if s.queue and #s.l == 0 then s.q = s.q or {}; table.insert(s.q, table.pack(...)) end; for _, f in table.clone(s.l) do task.spawn(f, ...) end end
	return s end
local function sig(i, n) local d = data(i); d[n] = d[n] or signal(); return d[n] end
local function sigs(class, ...) for _, n in { ... } do roblox.implementProperty(class, n, function(i) return sig(i, n) end, function() end) end end
local function method(c, n, f) roblox.implementMethod(c, n, f) end
sigs("Instance", "DescendantAdded", "ChildAdded"); sigs("Players", "PlayerAdded", "PlayerRemoving"); sigs("Player", "CharacterAdded"); sigs("GuiButton", "Activated"); sigs("RunService", "Heartbeat")
sigs("RemoteEvent", "OnServerEvent", "OnClientEvent")
method("Instance", "GetPropertyChangedSignal", function(i, n) return sig(i, "p_" .. n) end)
method("Instance", "GetAttributeChangedSignal", function(i, n) return sig(i, "a_" .. n) end)
method("Instance", "WaitForChild", function(i, n) for _ = 1, 500 do local c = i:FindFirstChild(n); if c then return c end; task.wait(0) end; error("WaitForChild timed out: " .. n) end)
local me = Instance.new("Player"); me.Name = "Tester"; me.Parent = game:GetService("Players")
local pgui = Instance.new("PlayerGui"); pgui.Name = "PlayerGui"; pgui.Parent = me
local ps = Instance.new("Folder"); ps.Name = "PlayerScripts"; ps.Parent = me
local pm = Instance.new("ModuleScript"); pm.Name = "PlayerModule"; pm.Source = "return { GetControls = function() return { Enable = function() end, Disable = function() end } end }"; pm.Parent = ps
local char = Instance.new("Model"); char.Name = "Tester"
local hrp = Instance.new("Part"); hrp.Name = "HumanoidRootPart"; hrp.Size = roblox.Vector3.new(2, 2, 1); hrp.Parent = char
local hum = Instance.new("Humanoid"); hum.HipHeight = 2; hum.Parent = char
char.Parent = game:GetService("Workspace")
roblox.implementProperty("Player", "Character", function() return char end, function() end)
roblox.implementProperty("Player", "UserId", function() return 1 end, function() end)
roblox.implementProperty("Players", "LocalPlayer", function() return me end, function() end)
roblox.implementProperty("BasePart", "AssemblyLinearVelocity", function() return roblox.Vector3.new(6, 0, 3) end, function() end)
roblox.implementProperty("GuiBase2d", "AbsoluteSize", function() return roblox.Vector2.new(1280, 720) end, function() end)
method("Players", "GetPlayers", function() return { me } end)
method("PVInstance", "PivotTo", function() end)
method("Model", "GetBoundingBox", function() return roblox.CFrame.new(0, 1, 0), roblox.Vector3.new(2, 3, 2) end)
local moved = 0
method("Workspace", "BulkMoveTo", function(_, l, c) assert(#l == #c, `BulkMoveTo {#l} parts, {#c} frames`); for _, x in c do assert(x.X == x.X, "NaN position") end; moved += #l end)
local cam = Instance.new("Camera")
roblox.implementProperty("Workspace", "CurrentCamera", function() return cam end, function() end)
roblox.implementProperty("Workspace", "Terrain", function() return game:GetService("Workspace") end, function() end)
roblox.implementProperty("Camera", "ViewportSize", function() return roblox.Vector2.new(1280, 720) end, function() end)
method("StarterGui", "SetCoreGuiEnabled", function() end); method("Sound", "Play", function() end)
method("UserInputService", "GetLastInputType", function() return roblox.Enum.UserInputType.Gamepad1 end)
roblox.implementProperty("GuiService", "SelectedObject", function() return nil end, function(_, v) assert(v and v.ClassName == "TextButton", "bad selection") end)
method("ContextActionService", "BindAction", function() end)
method("TweenService", "Create", function(_, i, _, goal) return { Completed = signal(), Play = function() for k, v in goal do i[k] = v end end } end)
method("PhysicsService", "RegisterCollisionGroup", function() end); method("PhysicsService", "CollisionGroupSetCollidable", function() end)
local render
local function trace(m) if VERBOSE then require('@lune/stdio').ewrite('TRACE ' .. m .. '\n') end end
method("RunService", "BindToRenderStep", function(_, _, _, f) render = f end)
local db = {}
method("DataStoreService", "GetDataStore", function() return { UpdateAsync = function(_, k, f) local v = f(db[k] and serde.decode("json", db[k])); if v ~= nil then db[k] = serde.encode("json", v) end; return v end } end)
local daily = {}
method("DataStoreService", "GetOrderedDataStore", function() return { SetAsync = function(_, k, v) daily[k] = v end, GetSortedAsync = function() return { GetCurrentPage = function() local o = {}; for k, v in daily do table.insert(o, { key = k, value = v }) end; return o end } end } end)
method("Players", "GetNameFromUserIdAsync", function() return "Tester" end)
method("DataModel", "BindToClose", function() end)
local wire = {}
method("RemoteEvent", "FireServer", function(r, m) trace("server <- " .. tostring(m.a)); sig(r, "OnServerEvent"):Fire(me, serde.decode("json", serde.encode("json", m))) end)
method("RemoteEvent", "FireClient", function(r, _, ...) trace("client <- " .. r.Name); local a = { n = select("#", ...), ... }; if r.Name == "State" then wire.state = a[1]; wire.count = (wire.count or 0) + 1; wire.size = math.max(wire.size or 0, #serde.encode("json", a)) end; local o = sig(r, "OnClientEvent"); o.queue = true; o:Fire(table.unpack(a, 1, a.n)) end)
local Osx = setmetatable({ clock = function() return clock end, time = function() return 1766700000 + math.floor(clock) end }, { __index = os })
-- scripts
local cache = {}
local env
local function run(s)
	local e = { script = s, require = function(x)
		if type(x) == "string" then
			local at = s
			for seg in string.gmatch(x, "[^/]+") do if seg == "." then at = at.Parent elseif seg == ".." then at = at.Parent.Parent else at = assert(at:FindFirstChild(seg), x) end end
			x = at
		end
		local k = x:GetFullName()
		if not cache[k] then cache[k] = { run(x) } end
		return cache[k][1]
	end }
	for k, v in env do e[k] = v end
	-- engine-owned read-only properties that reflection data cannot supply
	local src = s.Source
	for _, r in { { "local p = r%.Position", "local p = r.CFrame.Position" }, { "WorldPosition = part%.Position", "Name = 'at'" }, { "game%.JobId", "'job'" }, { "plr%.UserId", "1" }, { "Players%.LocalPlayer", "MOCK.me" }, { "me%.Character%f[%W]", "MOCK.char" }, { "plr%.Character%f[%W]", "MOCK.char" }, { "gui%.AbsoluteSize", "MOCK.size" }, { "workspace%.CurrentCamera", "MOCK.cam" }, { "camera%.ViewportSize", "MOCK.size" }, { "[%w]+%.AssemblyLinearVelocity = ", "MOCK.vel = " }, { "r%.AssemblyLinearVelocity", "MOCK.vel" }, { "GuiService%.SelectedObject = b", "MOCK.pick = b" }, { "workspace%.Terrain", "workspace" } } do src = string.gsub(src, r[1], r[2]) end
	return luau.load(src, { debugName = s:GetFullName(), environment = e, injectGlobals = true })()
end
local realPcall = pcall
local function loudPcall(f, ...) local r = table.pack(realPcall(f, ...)); if not r[1] and VERBOSE then require('@lune/stdio').ewrite('   pcall caught: ' .. string.sub(tostring(r[2]), 1, 300) .. '\n') end; return table.unpack(r, 1, r.n) end
env = { pcall = loudPcall, MOCK = { me = me, char = char, cam = cam, size = (process.args[5] == 'phone' and roblox.Vector2.new(844, 390) or roblox.Vector2.new(1280, 720)), vel = roblox.Vector3.new(6, 0, 3) }, game = game, workspace = game:GetService("Workspace"), Instance = Instance, task = T, os = Osx, print = print, warn = function(...) local t = { ... }; for i, v in t do t[i] = tostring(v) end; fail(table.concat(t, " ")) end }
for _, n in { "CFrame", "Vector3", "Vector2", "Color3", "UDim2", "UDim", "Enum", "ColorSequence", "NumberSequence", "NumberRange" } do env[n] = roblox[n] end
env.TweenInfo = { new = function() return {} end }
env.Random = { new = function() return { NextNumber = function(_, a, b) return (a or 0) + math.random() * ((b or 1) - (a or 0)) end, NextInteger = function(_, a, b) return math.random(a, b) end } end }

game:GetService("Workspace"):SetAttribute("x", 1)
T.spawn(function() run(game:GetService("ServerScriptService"):FindFirstChild("Server")) end)
task.wait(0.05)
T.spawn(function() run(game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")) end)
task.wait(0.2)
local function report() if #errors > 0 then print("ERRORS " .. #errors); for i = 1, math.min(4, #errors) do print("  " .. string.sub(errors[i], 1, 700)) end; process.exit(1) end end
report()
if process.args[3] == 'tank' then for _, c in cache['ReplicatedStorage.Shared.Data.Meta'][1].characters do c.hp = 900 end end
local gui = pgui:FindFirstChild("Wickfall")
-- Find a visible button whose text (or a child's text) contains the words, and press it.
local function find(words, inside)
	for _, b in (inside or gui):GetDescendants() do
		if b.ClassName == "TextButton" and b.Visible then
			if string.find(b.Text, words, 1, true) then return b end
			for _, c in b:GetChildren() do if c.ClassName == "TextLabel" and string.find(c.Text, words, 1, true) then return b end end
		end
	end
	return nil
end
local canvas
local function press(b) if not b then local t = {}; for _, l in canvas:GetChildren() do table.insert(t, l.Name) end; error(`button missing: phase {wire.state and wire.state.phase}, room {wire.state and wire.state.room.kind}, open layers {table.concat(t, ' ')}`, 2) end; sig(b, "Activated"):Fire() end
local function settle() for _ = 1, 400 do task.wait(0); clock += 0.2; if render then T.spawn(render, 1 / 60) end; sig(game:GetService("RunService"), "Heartbeat"):Fire(1 / 60); if not gui then return end; local n = wire.count; if n == wire.seen then wire.quiet = (wire.quiet or 0) + 1 else wire.quiet = 0; wire.seen = n end; if wire.quiet > 12 then return end end end
for _, c in gui:GetChildren() do if c:FindFirstChildOfClass("UIScale") then canvas = c end end
local function layer(n) return canvas:FindFirstChild(n) end
local act = game:GetService("ReplicatedStorage"):FindFirstChild("Net"):FindFirstChild("Act")
local function stage(m) if VERBOSE then require('@lune/stdio').ewrite(string.format('%.2f %s\n', os.clock() - T0, m)) end end
stage('booted')
local dirs = { n = { 0, 1 }, s = { 0, -1 }, e = { 1, 0 }, w = { -1, 0 } }
local shots = {}
local function dump(name)
	if not process.args[4] or shots[name] then return end
	shots[name] = true
	local function u(d) return { d.X.Scale, d.X.Offset, d.Y.Scale, d.Y.Offset } end
	local function col(c) return { math.floor(c.R * 255), math.floor(c.G * 255), math.floor(c.B * 255) } end
	local function walk(i)
		local n = { c = i.ClassName, kids = {} }
		local function get(k, d) local ok, v = realPcall(function() return i[k] end); if ok and v ~= nil then return v end return d end
		if i:IsA("GuiObject") then
			n.pos, n.size, n.bg, n.bt, n.z, n.vis, n.rot = u(get('Position', roblox.UDim2.new())), u(get('Size', roblox.UDim2.new())), col(get('BackgroundColor3', roblox.Color3.new())), get('BackgroundTransparency', 0), get('ZIndex', 1), get('Visible', true), get('Rotation', 0)
			local ap = get('AnchorPoint', roblox.Vector2.new()); n.ax, n.ay = ap.X, ap.Y
			if i.ClassName:find("Text") then n.text, n.ts, n.tc, n.tt, n.xa, n.ya, n.font = get('Text', ''), get('TextSize', 14), col(get('TextColor3', roblox.Color3.new())), get('TextTransparency', 0), get('TextXAlignment', { Name = 'Center' }).Name, get('TextYAlignment', { Name = 'Center' }).Name, get('Font', { Name = 'Gotham' }).Name end
		elseif i.ClassName == "UIScale" then n.scale = i.Scale
		elseif i.ClassName == "UIStroke" then n.w, n.col = i.Thickness, col(i.Color)
		elseif i.ClassName == "UICorner" then n.r = i.CornerRadius.Offset
		elseif i.ClassName == "UIGridLayout" then n.cell, n.gap = u(get('CellSize')), u(get('CellPadding'))
		elseif i.ClassName == "UIListLayout" then n.dir = get('FillDirection', { Name = 'Vertical' }).Name end
		for _, k in i:GetChildren() do table.insert(n.kids, walk(k)) end
		return n
	end
	fs.writeFile(`{process.args[4]}/{name}.json`, serde.encode("json", walk(gui)))
end
local uiPlays, rooms, peak = 0, {}, 0
for g = 1, GAMES do
	settle(); stage('lobby settled')
	for _ = 1, 300 do if layer('lobby') and find('Descend', layer('lobby')) then break end; settle() end
	report()
	if VERBOSE then for _, b in layer('lobby'):GetDescendants() do if b.ClassName:find('Text') then stage('   ' .. b.Text) end end end
	dump('lobby')
	press(find(if g == 2 then "Daily run" else "Descend", layer("lobby")))
	settle(); report()
	assert(wire.state, "run did not start")
	local steps, last = 0, 0
	while true do
		steps += 1
		if steps > 900 then act:FireServer({ a = "abandon" }) end
		if steps > 930 then error("stuck in " .. wire.state.phase) end
		local v = wire.state
		local n0 = wire.count
		if VERBOSE then stage(string.format('step %d %s %s hp %d count %d', steps, v.phase, v.room.kind, v.hp, n0)) end
		if v.phase == "fight" then
			local layerF = layer("fight")
			assert(layerF, "no fight interface")
			if #v.trinkets > 3 then dump('fight') end
			local pick
			for i, k in v.fight.hand do if k.cost <= v.fight.p.spark and k.id ~= "coldwax" and (not pick or math.random() < 0.4) then pick = k end end
			if pick then
				local Cards = cache["ReplicatedStorage.Shared.Data.Cards"][1]
				for _ = 1, 60 do if find(Cards[pick.id].name, layer("fight")) then break end; settle() end -- attack animations still playing
				for _ = 1, 2 do local b = find(Cards[pick.id].name, layer("fight")); press(b); task.wait(0) end
				uiPlays += 1
			else press(find("End turn", layerF)) end
		elseif v.phase == "reward" then
			assert(layer("panel"), "no reward panel"); dump(if v.reward.trinket then 'elite_reward' else 'reward'); press(find(if math.random() < 0.2 then "Skip" else cache["ReplicatedStorage.Shared.Data.Cards"][1][v.reward.cards[1]].name, layer("panel")))
		elseif v.phase == "won" or v.phase == "dead" then
			print(`game {g}: {v.phase} on floor {v.floor}, {#v.trinkets} trinkets, score {v.score}, {steps} steps`)
			press(find("Return to the lobby", layer("panel"))); settle(); break
		else
			local k = v.room
			rooms[k.kind] = true
			if last ~= v.pos then
				last = v.pos
				-- stand at the centrepiece and use the real prompt
				hrp.CFrame = roblox.CFrame.new(0, 503, -4)
				sig(game:GetService("RunService"), "Heartbeat"):Fire(1 / 60); task.wait(0)
				local hint; for _, c in canvas:GetChildren() do if c.ClassName == "TextButton" then hint = c end end
				if hint.Visible then
					press(hint); task.wait(0)
					local p = layer("panel")
					dump(k.kind)
					if p then local b = find("Take", p) or find("Offer", p) or find("Pull", p) or find("🪙", p) or p:FindFirstChildWhichIsA("Frame"):FindFirstChildWhichIsA("TextButton"); if k.kind == "event" then for _, q in p:GetDescendants() do if q.ClassName == "TextButton" and #q.Text > 3 then b = q end end end; press(b) end
					settle()
				end
			end
			v = wire.state
			if v.phase == "map" then
				if v.room.kind == "boss" and v.floor == 1 then act:FireServer({ a = "descend" }) else
				local prev, q, goal, boss, qi = { [v.pos] = "" }, { v.pos }, nil, nil, 1
				while q[qi] do
					local key = q[qi]; qi += 1
					local c = v.map[key]
					if not c.seen then if c.kind == "boss" then boss = key else goal = goal or key end
					else for _, d in { "n", "e", "s", "w" } do local m = `{c.x + dirs[d][1]},{c.y + dirs[d][2]}`; if v.map[m] and not prev[m] then prev[m] = key; table.insert(q, m) end end end
				end
				goal = goal or boss
				while prev[goal] ~= v.pos and prev[goal] ~= "" do goal = prev[goal] end
				for d, o in dirs do if `{v.room.x + o[1]},{v.room.y + o[2]}` == goal then act:FireServer({ a = "move", d = d }) end end end
			end
		end
		settle()
		if wire.count == n0 and steps > 1 then clock += 3 end
		peak = math.max(peak, #env.workspace:GetDescendants())
		report()
	end
end
settle(); report()
-- leave the server in the middle of a run, rejoin, and carry on from the same room
wire.state = nil
for _ = 1, 100 do if find('Descend', layer('lobby')) then break end; settle() end
press(find('Descend', layer('lobby'))); settle()
local fightNow = wire.state
for _, d in { "n", "e", "s", "w" } do act:FireServer({ a = "move", d = d }) end; settle()
local mid = wire.state
local Players = game:GetService("Players")
sig(Players, "PlayerRemoving"):Fire(me); task.wait(0.05)
local saved = serde.decode("json", db.p1)
assert(saved.run and saved.run.pos == mid.pos and saved.lock == nil, "run not saved, or session lock not released")
assert(saved.deaths + (next(saved.wins) and 1 or 0) >= 1 and saved.fights > 0, "progress not saved")
wire.state = nil
sig(Players, "PlayerAdded"):Fire(me); task.wait(0.05)
act:FireServer({ a = "continue" }); settle()
assert(wire.state and wire.state.pos == mid.pos and wire.state.hp == mid.hp and #wire.state.deck == #mid.deck, "run did not resume")
report(); print("save, leave, rejoin and resume: OK")
local seen = {}; for k in rooms do table.insert(seen, k) end; table.sort(seen)
print(`OK. {uiPlays} cards played through the interface; room types used: {table.concat(seen, ", ")}`)
print(`largest network message {wire.size} bytes; most world instances at once {peak}; save size {#(db.p1 or "")} bytes; daily scores saved {next(daily) ~= nil}`)
process.exit(0)
