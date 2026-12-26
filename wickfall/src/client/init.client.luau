-- Client: draws what the server decided, plays fight events in order, and sends the player's choices.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")
local StarterGui = game:GetService("StarterGui")
local me = Players.LocalPlayer
local net = ReplicatedStorage:WaitForChild("Net")
local MapGen = require(ReplicatedStorage.Shared.MapGen)
local Cards = require(ReplicatedStorage.Shared.Data.Cards)
local Rig = require(script.Rig)
local Candle = require(script.Candle)
local World = require(script.World)
local Hud = require(script.Hud)
local camera = workspace.CurrentCamera
local C = Hud.colors

for _, t in { Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack } do pcall(function() StarterGui:SetCoreGuiEnabled(t, false) end) end
pcall(function() me:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor end)
World.lobby()

local view = nil
local ui = { selected = nil, target = nil, busy = false }
local foes = {} -- uid -> { rig, cf, foe }
local inFight, moving, leaving = false, false, false
local lookChar = "stub"
local function send(m) net.Act:FireServer(m) end

local controls
task.spawn(function() controls = require(me:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule")):GetControls() end)
local function setControl(on) if controls then if on then controls:Enable() else controls:Disable() end end end
local function sound(id, pitch)
	local s = Instance.new("Sound"); s.SoundId = "rbxasset://sounds/" .. id; s.Volume = 0.35; s.PlaybackSpeed = pitch or 1; s.Parent = workspace
	s:Play(); task.delay(2, s.Destroy, s)
end
local function rootPart() return me.Character and me.Character:FindFirstChild("HumanoidRootPart") end
local function teleport(cf) local r = rootPart(); if r then r.AssemblyLinearVelocity = Vector3.zero; r.CFrame = cf + Vector3.new(0, 3, 0) end end

-- Every player is drawn as a candle ------------------------------------------
local bodies = {}
local folder = Instance.new("Folder"); folder.Name = "Candles"; folder.Parent = workspace
local function hide(char)
	local function one(d) if d:IsA("BasePart") or d:IsA("Decal") then d.Transparency = 1 end end
	for _, d in char:GetDescendants() do one(d) end
	char.DescendantAdded:Connect(one)
	local h = char:WaitForChild("Humanoid", 10)
	if h then h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff; h.WalkSpeed = 20 end
end
local function draught() return if view then view.draught else 0 end
local function dress(plr)
	local ids = string.split(plr:GetAttribute("Looks") or "", ",")
	if ids[1] == "" then ids = {} end
	if bodies[plr] then Rig.destroy(bodies[plr]) end
	local char = if plr == me and not view then lookChar else plr:GetAttribute("Char")
	bodies[plr] = Candle.build(folder, char, ids, if plr == me then draught() else 0)
end
local function addPlayer(plr)
	dress(plr)
	for _, a in { "Looks", "Char" } do plr:GetAttributeChangedSignal(a):Connect(function() dress(plr) end) end
	plr.CharacterAdded:Connect(function(ch)
		hide(ch)
		if plr == me and view then task.wait(0.2); teleport(CFrame.new(World.origin + Vector3.new(0, 0, 8))) end
	end)
	if plr.Character then task.spawn(hide, plr.Character) end
end
for _, p in Players:GetPlayers() do task.spawn(addPlayer, p) end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(p) if bodies[p] then Rig.destroy(bodies[p]); bodies[p] = nil end end)
Hud.onPick = function(id) lookChar = id; dress(me) end

-- Fight staging ----------------------------------------------------------------
local STAGE = World.origin
local PLAYER_CF = CFrame.lookAt(STAGE + Vector3.new(-9, 0, 2), STAGE + Vector3.new(4, 0, 2))
local shake = 0
local function flamePart(rig) for _, e in rig.parts do if e.tag == "eye" then return e.part end end return rig.list[1] end
local function actorPart(id) if id == 0 then return bodies[me] and flamePart(bodies[me]) end return foes[id] and foes[id].rig.list[1] end
local function seat(i, n) return CFrame.lookAt(STAGE + Vector3.new(4.5 + (i - 1) * 5.2 - math.max(0, n - 3) * 1.6, 0, if i % 2 == 0 then -2.5 else 2), STAGE + Vector3.new(-9, 0, 2)) end
local render
local function addFoe(uid, id, gild, slot, n)
	local rig = Rig.new(id, folder, if gild then 1.35 elseif id == "verdigris" or id == "hush" then 1.25 else 1.2)
	if gild then for _, e in rig.parts do if e.tag ~= "eye" then e.color = e.color:Lerp(Color3.fromRGB(255, 190, 60), 0.42); e.part.Color = e.color end end end
	local cf = seat(slot, n)
	foes[uid] = { rig = rig, cf = cf, slot = slot }
	Rig.place(rig, cf, {})
	local _, size = rig.model:GetBoundingBox()
	Hud.bill(uid, rig.list[1], math.min(size.Y * 0.62, 4) + 1.2, function()
		if ui.busy or not view or not view.fight then return end
		ui.target = uid
		if ui.selected and Cards[view.fight.hand[ui.selected].id].aim then
			local i = ui.selected
			ui.selected, ui.busy = nil, true
			send({ a = "play", i = i, t = uid })
		end
		render()
	end)
end
local function freeSlot() local used = {}; for _, f in foes do used[f.slot] = true end; for i = 1, 8 do if not used[i] then return i end end return 1 end
local function clearFoes() for _, f in foes do Rig.destroy(f.rig) end; foes = {}; Hud.clearBills() end

local function play()
	if ui.busy or not ui.selected then return end
	local i = ui.selected
	local k = view.fight.hand[i]
	if not k then return end
	if k.cost > view.fight.p.spark then Hud.toast("Not enough Sparks."); return end
	ui.selected, ui.busy = nil, true
	send({ a = "play", i = i, t = if Cards[k.id].aim then ui.target else nil })
end
local function endTurn() if not ui.busy and view and view.phase == "fight" then ui.selected, ui.busy = nil, true; send({ a = "endturn" }); render() end end
render = function()
	if not view or not view.fight or view.phase ~= "fight" then return end
	local alive = false
	for _, f in view.fight.foes do if f.uid == ui.target then alive = true end end
	if not alive and view.fight.foes[1] then ui.target = view.fight.foes[1].uid end
	for _, f in view.fight.foes do Hud.updateBill(f.uid, f, f.uid == ui.target) end
	Hud.fight(view, ui, { endTurn = endTurn, card = function(i)
		if ui.busy then return end
		if ui.selected == i then play() else ui.selected = i; sound("clickfast.wav", 1.2); render() end
	end })
end

local ST = { scorch = "Scorch", soften = "Soften", dim = "Dim", temper = "Temper", smoke = "Smoke" }
local hpNow = 0
local function playEvents(ev)
	for _, e in ev do
		local rig = if e.id == 0 then bodies[me] elseif e.id and foes[e.id] then foes[e.id].rig else nil
		local part = e.id and actorPart(e.id)
		if e.t == "play" then
			if bodies[me] then Rig.act(bodies[me], if e.k == "attack" then "atk" else "cast") end
			sound(if e.k == "attack" then "swordslash.wav" else "electronicpingshort.wav", 1.1); task.wait(0.17)
		elseif e.t == "act" then if rig then Rig.act(rig, if e.k == "atk" then "atk" else "cast") end; task.wait(0.22)
		elseif e.t == "hit" then
			if rig then Rig.flash(rig, Color3.new(1, 1, 1)); if rig.action ~= "atk" then Rig.act(rig, "hit") end end
			Hud.float(part, tostring(e.n), if e.k == "scorch" then Color3.fromRGB(255, 140, 50) else C.red, e.n >= 15)
			shake = math.min(1, 0.15 + e.n / 40)
			if e.id == 0 then hpNow = math.max(0, hpNow - e.n); Hud.setHp(hpNow) end
			sound("snap.mp3", 0.8 + math.random() * 0.3); task.wait(0.12)
		elseif e.t == "block" then Hud.float(part, `🛡 {e.n}`, C.blue); task.wait(0.06)
		elseif e.t == "guard" then Hud.float(part, `+{e.n} 🛡`, C.blue); task.wait(0.05)
		elseif e.t == "heal" then Hud.float(part, `+{e.n}`, C.green); if e.id == 0 then hpNow += e.n; Hud.setHp(hpNow) end
		elseif e.t == "st" then Hud.float(part, `+{e.n} {ST[e.s]}`, C.gold); task.wait(0.05)
		elseif e.t == "dodge" then Hud.float(part, "Dodge!", C.soft); task.wait(0.12)
		elseif e.t == "steal" then Hud.float(part, `-{e.n} 🪙`, C.gold)
		elseif e.t == "junk" then Hud.float(part, "Cold Wax added", C.soft); task.wait(0.15)
		elseif e.t == "echo" then Hud.float(actorPart(0), "Twice!", C.gold, true); task.wait(0.15)
		elseif e.t == "revive" then Hud.toast("Your Spare Flame catches!", true); hpNow = 20; Hud.setHp(20); task.wait(0.4)
		elseif e.t == "phase" then Hud.toast(e.text, true); shake = 1
			if rig then for _, q in rig.parts do if q.tag == "crack" then q.alpha = 0; q.part.Transparency = 0 end end end
			task.wait(0.6)
		elseif e.t == "die" or e.t == "flee" then if rig then Rig.act(rig, "die"); Hud.dropBill(e.id) end; task.wait(0.1)
		elseif e.t == "spawn" then addFoe(e.id, e.foe, false, freeSlot(), 3); task.wait(0.15)
		elseif e.t == "enemies" then task.wait(0.1) end
	end
end

-- State from the server ----------------------------------------------------------
local shownRoom, shownDraught
local function doorKind(v, d)
	local k = v.map[MapGen.neighbour(v.room, d)]
	return k and k.kind
end
local function roomKey(v)
	local s = `{v.floor}|{v.pos}|{v.room.taken}|{v.room.kind == "boss" and v.phase ~= "fight"}`
	for _, d in { "n", "e", "s", "w" } do s ..= tostring(doorKind(v, d)) end
	return s
end
local function show(v, ev, notes, got)
	local entered = not view or view.pos ~= v.pos or view.floor ~= v.floor
	local old = view
	view = v
	Hud.close("lobby")
	if entered or v.phase ~= old.phase then Hud.close("deck"); Hud.close("menu") end
	if entered then
		Hud.fade(true)
		clearFoes(); inFight = false
		World.room(v, function(d) return doorKind(v, d) end); shownRoom = roomKey(v)
		local at = Vector3.new(0, 0, 9)
		if v.from and old then at = -World.dir[v.from] * (World.half - 5) end
		teleport(CFrame.lookAt(World.origin + at, World.origin))
	end
	if shownDraught ~= v.draught or not old then shownDraught = v.draught; dress(me) end
	if v.phase == "fight" and not inFight then
		inFight, ui.selected, ui.target = true, nil, nil
		setControl(false)
		teleport(PLAYER_CF)
		clearFoes()
		hpNow = v.fight.p.hp
		for i, f in v.fight.foes do addFoe(f.uid, f.id, f.gild, i, #v.fight.foes) end
		Hud.run(v, World.glow, send)
		if entered then Hud.fade(false) end
	else
		if entered then Hud.run(v, World.glow, send); Hud.fade(false) end
		if #ev > 0 and inFight then ui.busy = true; playEvents(ev) end
	end
	for _, n in notes do Hud.toast(n) end
	for _, a in got do Hud.toast(`Achievement: {a.name}` .. (if a.gives then `. Unlocked {a.gives}!` else ""), true) end
	if v.phase == "fight" then
		hpNow = v.fight.p.hp
		local live = {}
		for _, f in v.fight.foes do live[f.uid] = true; if not foes[f.uid] then addFoe(f.uid, f.id, f.gild, freeSlot(), 3) end end
		for uid, f in foes do if not live[uid] then Hud.dropBill(uid); if f.rig.action ~= "die" then Rig.destroy(f.rig); foes[uid] = nil end end end
	end
	Hud.run(v, World.glow, send)
	ui.busy = false
	local again = Hud.isOpen("panel")
	if v.phase == "fight" then render()
	else
		if inFight then task.wait(0.35); inFight = false; clearFoes(); Hud.close("fight") end
		if roomKey(v) ~= shownRoom then World.room(v, function(d) return doorKind(v, d) end); shownRoom = roomKey(v) end
		if v.phase == "reward" then Hud.reward(v, send)
		elseif v.phase == "won" or v.phase == "dead" then Hud.ending(v, send)
		else
			Hud.close("panel"); setControl(true)
			if again and not v.room.taken and (v.room.kind == "shop" or v.room.kind == "gamble") then Hud.interact(v, send) end
		end
	end
	moving = false
end
local queue, working = {}, false
net.State.OnClientEvent:Connect(function(v, ev, notes, got)
	if not v then return end
	table.insert(queue, { v, ev, notes, got })
	if working then return end
	working, leaving = true, false
	while queue[1] do
		local q = table.remove(queue, 1)
		if not leaving then
			local ok, err = pcall(show, q[1], q[2], q[3], q[4])
			if not ok then warn("[Wickfall]", err); ui.busy, moving = false, false end
		end
	end
	working = false
end)
Hud.onLeave = function()
	leaving = true
	view, shownRoom, shownDraught, inFight, moving = nil, nil, nil, false, false
	table.clear(queue)
	clearFoes(); World.clear(); setControl(true)
	for _, n in { "run", "fight", "panel", "deck" } do Hud.close(n) end
	dress(me)
	Hud.lobby(nil, send)
end
Hud.lobby(nil, send) -- before connecting: a queued profile is delivered immediately
net.Profile.OnClientEvent:Connect(function(p)
	if not view then Hud.lobby(p, send) end
end)

-- Walking: doors, wall knocking and the thing in the middle of the room -------------
local hint = Hud.button(Hud.canvas, "", UDim2.new(0.5, -130, 1, -84), UDim2.fromOffset(260, 54), function() end, Color3.fromRGB(150, 78, 40))
hint.Visible = false
local hintAct
local function useHint() if hintAct and hint.Visible then hintAct() end end
hint.Activated:Connect(useHint)
ContextActionService:BindAction("WickUse", function(_, s) if s == Enum.UserInputState.Begin and hint.Visible then useHint(); return Enum.ContextActionResult.Sink end return Enum.ContextActionResult.Pass end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
local KEYS = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7, Eight = 8, Nine = 9, Zero = 10 }
local function cycle(step)
	local l = view.fight.foes
	for i, f in l do if f.uid == ui.target then ui.target = l[(i - 1 + step) % #l + 1].uid; break end end
	render()
end
ContextActionService:BindAction("WickFight", function(_, s, o)
	if s ~= Enum.UserInputState.Begin or not view or view.phase ~= "fight" or ui.busy then return Enum.ContextActionResult.Pass end
	local k = o.KeyCode
	if k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonY then endTurn()
	elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.ButtonL1 then cycle(-1)
	elseif k == Enum.KeyCode.R or k == Enum.KeyCode.ButtonR1 then cycle(1)
	elseif k == Enum.KeyCode.Return then play()
	elseif KEYS[k.Name] and view.fight.hand[KEYS[k.Name]] then
		if ui.selected == KEYS[k.Name] then play() else ui.selected = KEYS[k.Name]; render() end
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.Space, Enum.KeyCode.Return, Enum.KeyCode.Q, Enum.KeyCode.R, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine, Enum.KeyCode.Zero)

local USE = { shop = "Trade", altar = "Approach the altar", gamble = "Play", event = "Look closer", boss = "Go down", treasure = "Open", hidden = "Open", curse = "Open" }
local movedAt = 0
RunService.Heartbeat:Connect(function()
	hintAct = nil
	local r = rootPart()
	if view and r and view.phase == "map" and not working and not Hud.isOpen("panel") and not Hud.isOpen("deck") and not Hud.isOpen("menu") then
		if moving and os.clock() - movedAt > 3 then moving = false end
		local p = r.Position
		if p.Y < World.origin.Y - 20 then teleport(CFrame.new(World.origin)) end
		for d, at in World.doors or {} do
			if not moving and (Vector3.new(p.X, at.Y, p.Z) - at).Magnitude < 3 then moving, movedAt = true, os.clock(); send({ a = "move", d = d }) end
		end
		if World.focus and (Vector3.new(p.X, World.focus.Y, p.Z) - World.focus).Magnitude < 8 and not (view.room.kind ~= "shop" and view.room.taken) then
			hint.Text = USE[view.room.kind] or "Use"
			hintAct = function() Hud.interact(view, send) end
		else
			for d, at in World.walls or {} do
				if (Vector3.new(p.X, at.Y, p.Z) - at).Magnitude < 5 then
					hint.Text = "Knock on the wall (-2 wax)"
					hintAct = function() if os.clock() - movedAt > 0.6 then movedAt = os.clock(); sound("snap.mp3", 0.5); send({ a = "search", d = d }) end end
				end
			end
		end
	end
	hint.Visible = hintAct ~= nil
end)

RunService:BindToRenderStep("WickCandles", Enum.RenderPriority.Camera.Value + 1, function(dt)
	for plr, rig in bodies do
		local ch = plr.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local visible = r ~= nil and (plr == me or not plr:GetAttribute("InRun"))
		if visible then
			local hum = ch:FindFirstChildOfClass("Humanoid")
			local v = r.AssemblyLinearVelocity
			local cf = r.CFrame * CFrame.new(0, -((hum and hum.HipHeight or 2) + r.Size.Y / 2), 0)
			if plr == me and inFight then cf = PLAYER_CF end
			Rig.place(rig, cf, Rig.pose(rig, dt, if plr == me and inFight then 0 else Vector3.new(v.X, 0, v.Z).Magnitude))
			if rig.light then rig.light.Brightness = 1.5 + math.noise(rig.t * 5) * 0.5 end
		end
		local want = if visible then folder else nil
		if rig.model.Parent ~= want then rig.model.Parent = want end
	end
	for uid, f in foes do
		Rig.place(f.rig, f.cf, Rig.pose(f.rig, dt))
		if f.rig.gone then Rig.destroy(f.rig); foes[uid] = nil end
	end
	shake = math.max(0, shake - dt * 3)
	if inFight then
		camera.CameraType = Enum.CameraType.Scriptable
		local portrait = camera.ViewportSize.X / math.max(1, camera.ViewportSize.Y)
		local dist = if portrait < 1.4 then 1.4 else 1
		local goal = CFrame.lookAt(STAGE + Vector3.new(0.5, 8.5 * dist, 20.5), STAGE + Vector3.new(0.5, 1.2, 0))
		camera.FieldOfView = if dist > 1 then 78 else 58
		camera.CFrame = camera.CFrame:Lerp(goal, math.min(1, dt * 7)) * CFrame.new((math.random() - 0.5) * shake * 0.4, (math.random() - 0.5) * shake * 0.4, 0)
	elseif camera.CameraType == Enum.CameraType.Scriptable then
		camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
	end
end)
