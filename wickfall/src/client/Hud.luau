-- All interface, built in code. One virtual canvas is scaled to fit phones, desktops and TVs.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage").Shared
local Cards = require(Shared.Data.Cards)
local Trinkets = require(Shared.Data.Trinkets)
local Meta = require(Shared.Data.Meta)
local Combat = require(Shared.Combat)
local Rig = require(script.Parent.Rig)
local Hud = {}
local C = {
	ink = Color3.fromRGB(12, 26, 32), panel = Color3.fromRGB(22, 42, 50), raise = Color3.fromRGB(36, 64, 74), line = Color3.fromRGB(214, 160, 72),
	text = Color3.fromRGB(250, 240, 220), soft = Color3.fromRGB(172, 196, 198), gold = Color3.fromRGB(255, 200, 96), red = Color3.fromRGB(236, 86, 78), blue = Color3.fromRGB(108, 178, 230), green = Color3.fromRGB(122, 214, 150),
}
Hud.colors = C
local TAG = { none = { Color3.fromRGB(150, 150, 142), "🕯" }, flame = { Color3.fromRGB(240, 104, 56), "🔥" }, wax = { Color3.fromRGB(232, 190, 110), "🍯" }, smoke = { Color3.fromRGB(142, 120, 196), "💨" }, brass = { Color3.fromRGB(204, 146, 62), "⚙" }, bell = { Color3.fromRGB(84, 186, 176), "🔔" } }
local STATUS = { scorch = "🔥", soften = "💧", dim = "🌑", temper = "⚔", smoke = "💨" }
local HELP = "🛡 Guard blocks damage until your next turn.   🔥 Scorch burns each turn, then fades by 1.   💧 Soften: takes 50% more attack damage.   🌑 Dim: deals 25% less.   ⚔ Temper: deals that much more.   💨 Smoke: 60% chance to dodge a hit, uses one."

local gui = Instance.new("ScreenGui"); gui.Name = "Wickfall"; gui.IgnoreGuiInset = false; gui.ResetOnSpawn = false; gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local canvas = Instance.new("Frame"); canvas.BackgroundTransparency = 1; canvas.AnchorPoint = Vector2.new(0.5, 0.5); canvas.Position = UDim2.fromScale(0.5, 0.5); canvas.Parent = gui
local scaler = Instance.new("UIScale"); scaler.Parent = canvas
local function fit()
	local v = gui.AbsoluteSize
	if v.X < 10 then return end
	local s = math.clamp(math.min(v.X / 1030, v.Y / 575), 0.42, 1.8) -- the largest panel is 1010 x 560
	scaler.Scale = s
	canvas.Size = UDim2.fromOffset(v.X / s, v.Y / s)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit); fit()

Hud.canvas = canvas

local function new(class, props, parent)
	local i = Instance.new(class)
	for k, v in props do i[k] = v end
	i.Parent = parent
	return i
end
local function round(p, r) new("UICorner", { CornerRadius = UDim.new(0, r or 10) }, p) end
local function stroke(p, color, w) return new("UIStroke", { Color = color or C.line, Thickness = w or 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p) end
local function label(parent, text, size, pos, dim, color, extra)
	local l = new("TextLabel", { BackgroundTransparency = 1, Text = text, TextSize = size, Position = pos, Size = dim, TextColor3 = color or C.text, Font = Enum.Font.GothamMedium, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center }, parent)
	for k, v in extra or {} do l[k] = v end
	return l
end
local TITLE = { Font = Enum.Font.FredokaOne }
local function off(x, y) return UDim2.fromOffset(x, y) end
local function button(parent, text, pos, size, cb, color, enabled)
	local b = new("TextButton", { Text = text, Position = pos, Size = size, BackgroundColor3 = if enabled == false then C.panel else color or C.raise, TextColor3 = if enabled == false then C.soft else C.text, TextSize = 18, Font = Enum.Font.GothamBold, AutoButtonColor = enabled ~= false, Active = true, TextWrapped = true, Selectable = enabled ~= false }, parent)
	round(b); stroke(b, if enabled == false then C.raise else C.line, 1.5)
	if enabled ~= false then b.Activated:Connect(cb) end
	return b
end
Hud.button = button

-- A small still picture of any model.
local function picture(parent, model, pos, size, zoom)
	local v = new("ViewportFrame", { BackgroundTransparency = 1, Position = pos, Size = size, Ambient = Color3.fromRGB(150, 150, 160), LightColor = Color3.fromRGB(255, 236, 200), LightDirection = Vector3.new(-1, -1, 1) }, parent)
	local r = Rig.new(model, v, 1)
	r.still = true
	Rig.place(r, CFrame.identity, {})
	local cf, s = r.model:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 30 }, v)
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.45, 0.35, -1).Unit * s.Magnitude * (zoom or 1.9), cf.Position)
	v.CurrentCamera = cam
	return v
end

local function cardFace(parent, card, text, cost, w)
	w = w or 150
	local d = Cards[card.id]
	local t = TAG[d.tag]
	local b = new("TextButton", { Text = "", Size = off(w, w * 1.42), BackgroundColor3 = C.panel, AutoButtonColor = false, Active = true }, parent)
	round(b, 12); local s = stroke(b, t[1], 3)
	local top = new("Frame", { Size = UDim2.new(1, 0, 0.36, 0), BackgroundColor3 = t[1], BorderSizePixel = 0 }, b); round(top, 12)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 130)) }, top)
	label(top, t[2], w * 0.27, UDim2.fromScale(0, 0.12), UDim2.fromScale(1, 0.9), nil, { TextXAlignment = Enum.TextXAlignment.Center })
	local orb = new("TextLabel", { Text = if d.kind == "junk" and cost == nil then "1" else tostring(cost or d.cost), Size = off(w * 0.24, w * 0.24), Position = off(-8, -8), BackgroundColor3 = C.gold, TextColor3 = C.ink, Font = Enum.Font.FredokaOne, TextSize = w * 0.16 }, b); round(orb, 40)
	label(b, d.name .. (if card.up then "+" else ""), w * 0.105, UDim2.fromScale(0.04, 0.36), UDim2.fromScale(0.92, 0.13), if card.up then C.green else C.text, { Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center })
	local body = label(b, text or Combat.text(card), w * 0.108, UDim2.fromScale(0.07, 0.49), UDim2.fromScale(0.86, 0.42), C.text, { TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top })
	label(b, d.kind, w * 0.075, UDim2.fromScale(0, 0.91), UDim2.fromScale(1, 0.07), C.soft, { TextXAlignment = Enum.TextXAlignment.Center })
	return b, body, s
end

local layers = {}
local function layer(name)
	if layers[name] then layers[name]:Destroy() end
	local f = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, canvas)
	layers[name] = f
	return f
end
function Hud.close(name) if layers[name] then layers[name]:Destroy(); layers[name] = nil end end
function Hud.isOpen(name) return layers[name] ~= nil end
local function focus(b)
	if b and UserInputService:GetLastInputType().Name:find("Gamepad") then GuiService.SelectedObject = b end
end
local function panel(name, title, w, h, onClose)
	local f = layer(name); f.ZIndex = 20
	new("TextButton", { Text = "", AutoButtonColor = false, Selectable = false, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Size = UDim2.fromScale(1, 1), BorderSizePixel = 0 }, f)
	local p = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = off(w, h), BackgroundColor3 = C.ink }, f)
	round(p, 16); stroke(p, C.line, 3)
	label(p, title, 30, off(26, 14), off(w - 120, 40), C.gold, TITLE)
	if onClose then button(p, "X", off(w - 58, 14), off(42, 42), onClose) end
	return p
end
local function scroll(parent, pos, size, cell)
	local s = new("ScrollingFrame", { Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, CanvasSize = off(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y }, parent)
	new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12) }, s)
	new("UIGridLayout", { CellSize = cell, CellPadding = off(14, 16) }, s)
	return s
end

-- Messages ---------------------------------------------------------------
local toasts = new("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 84), Size = off(560, 300), ZIndex = 40 }, canvas)
new("UIListLayout", { Padding = UDim.new(0, 8), HorizontalAlignment = Enum.HorizontalAlignment.Center }, toasts)
function Hud.toast(text, gold)
	local l = new("TextLabel", { Text = text, TextSize = 18, Font = Enum.Font.GothamBold, TextWrapped = true, TextColor3 = if gold then C.ink else C.text, BackgroundColor3 = if gold then C.gold else C.panel, Size = off(540, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 40 }, toasts)
	new("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, l)
	round(l)
	task.delay(if gold then 5 else 3.2, function() TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play(); task.wait(0.4); l:Destroy() end)
end
local curtain = new("Frame", { BackgroundColor3 = Color3.fromRGB(4, 12, 16), BackgroundTransparency = 1, Size = UDim2.fromScale(1.2, 1.2), Position = UDim2.fromScale(-0.1, -0.1), ZIndex = 60, BorderSizePixel = 0 }, gui)
function Hud.fade(on)
	local t = TweenService:Create(curtain, TweenInfo.new(0.16), { BackgroundTransparency = if on then 0 else 1 })
	t:Play(); t.Completed:Wait()
end

-- Always-visible run info --------------------------------------------------
local MAPC = { unknown = Color3.fromRGB(96, 120, 126), fight = Color3.fromRGB(110, 132, 138), start = Color3.fromRGB(150, 170, 170), event = Color3.fromRGB(150, 150, 230) }
function Hud.run(v, glow, send)
	local f = layer("run")
	local p = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, Position = off(12, 8), Size = off(330, 112) }, f); round(p, 14); stroke(p, C.raise)
	local hp = if v.fight and v.phase == "fight" then v.fight.p.hp else v.hp
	local max = if v.fight and v.phase == "fight" then v.fight.p.max else v.max
	local bar = new("Frame", { Position = off(12, 12), Size = off(306, 26), BackgroundColor3 = C.panel }, p); round(bar, 8)
	local fill = new("Frame", { Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1), BackgroundColor3 = C.red }, bar); round(fill, 8)
	Hud.hpFill, Hud.hpMax = fill, max
	Hud.hpText = label(bar, `Wax {hp} / {max}`, 16, off(0, 0), UDim2.fromScale(1, 1), nil, { TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold })
	label(p, `🪙 {v.coins}     Floor {v.floor}` .. (if v.depth > 0 then `     Depth {v.depth}` else "") .. (if v.daily then "     Daily" else ""), 17, off(14, 42), off(300, 24))
	label(p, "Draught", 15, off(14, 72), off(70, 24), C.soft)
	for i = 1, 15 do round(new("Frame", { Position = off(76 + i * 15, 77), Size = off(12, 14), BackgroundColor3 = if i <= v.draught then Color3.fromRGB(130, 210, 255) else C.panel, BorderSizePixel = 0 }, p), 4) end
	-- trinkets
	local row = new("ScrollingFrame", { Position = off(12, 126), Size = off(330, 54), BackgroundTransparency = 1, ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.X, CanvasSize = off(0, 0), ScrollingDirection = Enum.ScrollingDirection.X }, f)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6) }, row)
	for _, id in v.trinkets do
		local t = Trinkets.list[id]
		local b = new("TextButton", { Text = "", Size = off(46, 46), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2 }, row); round(b); stroke(b, TAG[t.tag][1])
		picture(b, "tk_" .. id, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		b.Activated:Connect(function() Hud.toast(`{t.name} ({t.tag}): {t.text}`) end)
	end
	-- map
	local m = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = off(190, 150), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, ClipsDescendants = true }, f); round(m, 14); stroke(m, C.raise)
	for key, k in v.map do
		local x, y = 95 + (k.x - v.room.x) * 24, 75 - (k.y - v.room.y) * 20
		local cell = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = off(x, y), Size = off(20, 16), BackgroundColor3 = glow[k.kind] or MAPC[k.kind] or C.soft, BackgroundTransparency = if k.seen then 0 else 0.5, BorderSizePixel = 0 }, m); round(cell, 4)
		if key == v.pos then stroke(cell, Color3.new(1, 1, 1), 2) end
	end
	button(f, `Deck {#v.deck}`, UDim2.new(1, -110, 0, 166), off(98, 38), function() Hud.deck(v) end)
	button(f, "Menu", UDim2.new(1, -212, 0, 166), off(96, 38), function() Hud.menu(send) end)
	return f
end
function Hud.setHp(hp)
	if Hud.hpFill and Hud.hpFill.Parent then
		TweenService:Create(Hud.hpFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(hp / Hud.hpMax, 0, 1), 1) }):Play()
		Hud.hpText.Text = `Wax {hp} / {Hud.hpMax}`
	end
end
function Hud.menu(send)
	local p = panel("menu", "Paused", 460, 330, function() Hud.close("menu") end)
	label(p, HELP, 14, off(26, 62), off(408, 150), C.soft)
	button(p, "Save and return to lobby", off(26, 220), off(408, 44), function() Hud.close("menu"); Hud.onLeave(); send({ a = "leave" }) end)
	local sure = false
	local b
	b = button(p, "Give up this run", off(26, 272), off(408, 40), function() if sure then Hud.close("menu"); send({ a = "abandon" }) else sure = true; b.Text = "Tap again to give up for good" end end, Color3.fromRGB(110, 44, 44))
end
function Hud.deck(v, title, onPick, filter)
	local p = panel("deck", title or `Your deck ({#v.deck})`, 900, 560, function() Hud.close("deck") end)
	local s = scroll(p, off(14, 62), off(872, 484), off(150, 213))
	for _, k in v.deck do
		if not filter or filter(k) then
			local b = cardFace(s, k)
			if onPick then b.Activated:Connect(function() Hud.close("deck"); onPick(k) end) end
		end
	end
end

-- Fight --------------------------------------------------------------------
local bills = {}
function Hud.clearBills() for _, b in bills do b.gui:Destroy() end; bills = {} end
function Hud.dropBill(uid) if bills[uid] then bills[uid].gui:Destroy(); bills[uid] = nil end end
local function statusText(st, guard)
	local s = if guard > 0 then `🛡{guard} ` else ""
	for _, k in { "temper", "scorch", "soften", "dim", "smoke" } do if (st[k] or 0) > 0 then s ..= `{STATUS[k]}{st[k]} ` end end
	return s
end
local function intentText(f)
	local i, s = f.intent, ""
	if i.boom then s = `💥 {f.dmg}` elseif i.n then s = `⚔ {f.dmg}` .. (if i.times then `x{i.times}` else "") end
	if i.fuse then s ..= ` ⏳{i.fuse}` elseif i.wait then s ..= " winding up" end
	if i.guard then s ..= " 🛡" end
	if i.drain then s ..= " 🩸" end
	if i.steal then s ..= " 🪙" end
	if i.ap then s ..= " " .. STATUS[i.ap[1]] end
	if i.self then s ..= " ⬆" end
	if i.junk then s ..= " 🃏" end
	if i.summon then s ..= " calls help" end
	if i.flee then s ..= " fleeing!" end
	return s
end
function Hud.bill(uid, adornee, height, onTap)
	local g = new("BillboardGui", { Adornee = adornee, Size = UDim2.fromOffset(170, 200), StudsOffsetWorldSpace = Vector3.new(0, height, 0), AlwaysOnTop = true, Active = true, ResetOnSpawn = false, LightInfluence = 0 }, gui.Parent)
	local sc = new("UIScale", { Scale = math.clamp(scaler.Scale, 0.6, 1.3) }, g)
	local tap = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Selectable = false }, g)
	tap.Activated:Connect(onTap)
	local b = { gui = g, sc = sc }
	b.intent = new("TextLabel", { Position = off(10, 22), Size = off(150, 26), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2, TextColor3 = C.gold, TextSize = 17, Font = Enum.Font.GothamBold, Text = "" }, g); round(b.intent, 8)
	b.name = label(g, "", 13, off(0, 48), off(170, 18), C.text, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4 })
	local bar = new("Frame", { Position = off(20, 68), Size = off(130, 14), BackgroundColor3 = C.ink }, g); round(bar, 6)
	b.fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.red }, bar); round(b.fill, 6)
	b.hp = label(bar, "", 12, off(0, 0), UDim2.fromScale(1, 1), nil, { TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBold })
	b.st = label(g, "", 15, off(0, 84), off(170, 20), nil, { TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.4 })
	bills[uid] = b
	return b
end
function Hud.updateBill(uid, f, targeted)
	local b = bills[uid]
	if not b then return end
	b.name.Text = (if targeted then "▶ " else "") .. (if f.gild then "Gilded " else "") .. f.name
	b.name.TextColor3 = if targeted then C.gold else C.text
	b.intent.Text = intentText(f)
	b.st.Text = statusText(f.st, f.guard)
	b.hp.Text = `{f.hp}/{f.max}`
	TweenService:Create(b.fill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.clamp(f.hp / f.max, 0, 1), 1) }):Play()
end
function Hud.float(part, text, color, big)
	if not part or not part.Parent then return end
	local at = new("Attachment", { WorldPosition = part.Position }, workspace.Terrain)
	local g = new("BillboardGui", { Adornee = at, Size = UDim2.fromOffset(160, 50), StudsOffsetWorldSpace = Vector3.new(math.random(-10, 10) / 10, 1.5, 0), AlwaysOnTop = true, LightInfluence = 0 }, gui.Parent)
	local l = new("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color, TextSize = if big then 36 else 25, Font = Enum.Font.FredokaOne, TextStrokeTransparency = 0.2 }, g)
	TweenService:Create(g, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = Vector3.new(0, 4.6, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(0.85, function() g:Destroy(); at:Destroy() end)
end
-- ui = { selected, target, busy }; cb.card(i), cb.endTurn()
function Hud.fight(v, ui, cb)
	local f = layer("fight")
	local F = v.fight
	local orb = new("TextLabel", { Text = tostring(F.p.spark), Position = UDim2.new(0, 24, 1, -120), Size = off(84, 84), BackgroundColor3 = C.gold, TextColor3 = C.ink, TextSize = 44, Font = Enum.Font.FredokaOne }, f); round(orb, 42); stroke(orb, Color3.fromRGB(255, 236, 170), 4)
	label(f, "Sparks", 14, UDim2.new(0, 24, 1, -34), off(84, 20), C.soft, { TextXAlignment = Enum.TextXAlignment.Center })
	label(f, statusText(F.p.st, F.p.guard), 24, UDim2.new(0, 24, 1, -164), off(420, 34), nil, { TextStrokeTransparency = 0.4, Font = Enum.Font.GothamBold })
	local pw = {}
	for k, n in F.pow do table.insert(pw, `{Cards[k].name} {n}`) end
	label(f, table.concat(pw, "   "), 14, UDim2.new(0, 24, 1, -188), off(500, 22), C.soft)
	button(f, "End turn", UDim2.new(1, -150, 1, -112), off(132, 58), cb.endTurn, Color3.fromRGB(150, 78, 40), not ui.busy)
	label(f, `Draw {F.drawN}   Discard {F.discN}`, 14, UDim2.new(1, -190, 1, -46), off(172, 22), C.soft, { TextXAlignment = Enum.TextXAlignment.Right })
	local n = #F.hand
	local gap = math.min(142, (canvas.Size.X.Offset - 330) / math.max(1, n))
	local first
	for i, k in F.hand do
		local sel = ui.selected == i
		local text = (ui.target and k.per[tostring(ui.target)]) or k.text
		local b, _, s = cardFace(f, k, text, k.cost, 146)
		b.AnchorPoint = Vector2.new(0.5, 1)
		b.Position = UDim2.new(0.5, (i - (n + 1) / 2) * gap, 1, if sel then -34 else 26 + math.abs(i - (n + 1) / 2) * 5)
		b.Rotation = if sel then 0 else (i - (n + 1) / 2) * 2
		b.ZIndex = if sel then 15 else i
		if sel then s.Color = C.gold; s.Thickness = 5 end
		if k.cost > F.p.spark then b.BackgroundColor3 = C.ink; for _, d in b:GetDescendants() do if d:IsA("TextLabel") then d.TextTransparency = 0.45 end end end
		b.Activated:Connect(function() cb.card(i) end)
		if i == (ui.selected or 1) then first = b end
	end
	if not ui.busy then focus(first) end
end

-- Panels -------------------------------------------------------------------
local function trinketTile(parent, id, x, y, action, caption, enabled)
	local t = Trinkets.list[id]
	local f = new("Frame", { Position = off(x, y), Size = off(230, 270), BackgroundColor3 = C.panel }, parent); round(f, 12); stroke(f, TAG[t.tag][1], 3)
	picture(f, "tk_" .. id, off(55, 6), off(120, 100))
	label(f, t.name, 18, off(10, 106), off(210, 26), C.gold, { Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Center })
	label(f, `{TAG[t.tag][2]} {t.tag}`, 13, off(10, 130), off(210, 18), C.soft, { TextXAlignment = Enum.TextXAlignment.Center })
	label(f, t.text, 14, off(14, 148), off(202, 66), nil, { TextXAlignment = Enum.TextXAlignment.Center })
	if action then return button(f, caption, off(15, 220), off(200, 40), action, nil, enabled) end
	return nil
end
function Hud.reward(v, send)
	local p = panel("panel", "The dark draws back", if v.reward.trinket then 900 else 640, 420)
	label(p, `+{v.reward.coins} coins. Add one card to your deck:` .. (if v.reward.trinket then "          This trinket is already yours:" else ""), 17, off(26, 54), off(if v.reward.trinket then 860 else 560, 26), C.soft)
	local first
	for i, id in v.reward.cards do
		local b = cardFace(p, { id = id }, nil, nil, 170)
		b.Position = off(36 + (i - 1) * 196, 96)
		b.Activated:Connect(function() send({ a = "pick", i = i }) end)
		first = first or b
	end
	if v.reward.trinket then trinketTile(p, v.reward.trinket, 644, 88) end
	button(p, "Skip", off(240, 360), off(160, 44), function() send({ a = "pick", i = 0 }) end)
	focus(first)
end
function Hud.interact(v, send)
	local k, close = v.room, function() Hud.close("panel") end
	local first
	if k.kind == "boss" then
		local p = panel("panel", "The stairs go down", 480, 220, close)
		label(p, "The next floor is harder. Explore anything you left behind first; the Draught resets below.", 17, off(26, 60), off(428, 70), C.soft)
		first = button(p, "Descend", off(26, 148), off(428, 50), function() close(); send({ a = "descend" }) end, Color3.fromRGB(150, 78, 40))
	elseif k.item then
		if k.taken then return Hud.toast("The pedestal is empty.") end
		local p = panel("panel", if k.kind == "curse" then "Taken with thorns" else "Something waits", 300, 390, close)
		first = trinketTile(p, k.item, 35, 84, function() close(); send({ a = "take" }) end, if k.kind == "curse" then "Take (+1 Cold Wax)" else "Take")
	elseif k.kind == "altar" then
		if k.taken then return Hud.toast("The altar has gone cold.") end
		local p = panel("panel", "Altar of Offered Wax", 540, 420, close)
		label(p, "Choose one. It costs 8 maximum health.", 17, off(26, 56), off(480, 26), C.soft)
		for i, id in k.items do local b = trinketTile(p, id, 24 + (i - 1) * 260, 100, function() close(); send({ a = "altar", i = i }) end, "Offer 8 max health", v.max > 16); first = first or b end
	elseif k.kind == "gamble" then
		if k.taken then return Hud.toast("The machine is broken.") end
		local p = panel("panel", "Lucky Clapper", 440, 230, close)
		label(p, "Could be coins, warm wax or a trinket. Usually it's nothing.", 17, off(26, 58), off(390, 50), C.soft)
		first = button(p, "Pull the lever (10 coins)", off(26, 136), off(388, 56), function() send({ a = "gamble" }) end, nil, v.coins >= 10)
	elseif k.kind == "event" then
		if k.taken then return Hud.toast("Nothing more happens here.") end
		local e = Meta.events[k.event]
		local p = panel("panel", e.title, 600, 170 + #e.choices * 62, close)
		label(p, e.text, 18, off(26, 60), off(548, 56), C.soft)
		for i, c in e.choices do local b = button(p, c.text, off(26, 66 + i * 62), off(548, 52), function() close(); send({ a = "event", i = i }) end, nil, v.coins >= (c.need or 0)); first = first or b end
	elseif k.kind == "shop" then
		local p = panel("panel", `Tallow's Stall     🪙 {v.coins}`, 1010, 560, close)
		local x = 26
		for i, it in k.shop do
			local ok = not it.sold and v.coins >= it.cost
			local text = if it.sold then "Sold" else `🪙 {it.cost}`
			local buy = function() send({ a = "buy", i = i }) end
			if it.card then
				local c = cardFace(p, { id = it.card }, nil, nil, 146); c.Position = off(x, 76)
				first = first or button(p, text, off(x, 292), off(146, 40), buy, nil, ok)
				if i > 1 then button(p, text, off(x, 292), off(146, 40), buy, nil, ok) end
				x += 162
			elseif it.trinket then trinketTile(p, it.trinket, x, 72, buy, text, ok); x += 242
			else button(p, if it.sold then "Sold" else `Warm oil: heal {it.heal}\n🪙 {it.cost}`, off(26, 400), off(300, 62), buy, nil, ok) end
		end
		button(p, `Upgrade a card\n🪙 {k.anvil}`, off(346, 400), off(300, 62), function() Hud.deck(v, "Upgrade which card?", function(c) send({ a = "anvil", uid = c.uid }) end, function(c) return not c.up and Cards[c.id].kind ~= "junk" end) end, nil, v.coins >= k.anvil)
		button(p, if k.remove then `Remove a card\n🪙 {k.remove}` else "Removal used", off(666, 400), off(300, 62), function() Hud.deck(v, "Remove which card?", function(c) send({ a = "remove", uid = c.uid }) end) end, nil, k.remove ~= nil and v.coins >= k.remove)
		label(p, "Tallow never blinks. Tallow has great prices.", 15, off(26, 490), off(900, 30), C.soft)
	end
	focus(first)
end
function Hud.ending(v, send)
	local won = v.phase == "won"
	local p = panel("panel", if won then "The bell remembers its voice" else "Your flame goes out", 620, 330)
	label(p, if won then "The Hush unravels into a heap of scarves. Far above, the great bell gives one soft note, and a crack of dawn slides down the stairwell. But the rope still hangs below you, and something is pulling it from the other end." else "Smoke curls up the stairwell. Somewhere above, another candle is lit.", 18, off(26, 62), off(568, 130), C.soft)
	label(p, `Score {v.score}     Trinkets {#v.trinkets}     Cards {#v.deck}`, 20, off(26, 200), off(568, 30), C.gold)
	focus(button(p, "Return to the lobby", off(26, 256), off(568, 50), function() Hud.onLeave(); send({ a = "leave" }) end, Color3.fromRGB(150, 78, 40)))
end

local pick = { char = "stub", depth = 0 }
function Hud.lobby(prof, send)
	Hud.close("run"); Hud.close("fight"); Hud.close("panel")
	local f = layer("lobby")
	label(f, "WICKFALL", 60, UDim2.new(0.5, -300, 0, 6), off(600, 64), C.gold, { Font = Enum.Font.FredokaOne, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.5 })
	local p = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = off(960, 268), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12 }, f); round(p, 16); stroke(p, C.line, 2)
	if not prof then label(p, "Lighting the wick...", 24, off(0, 0), UDim2.fromScale(1, 1), C.soft, { TextXAlignment = Enum.TextXAlignment.Center }); return end
	if prof.hasRun then
		label(p, "You have a run in progress.", 22, off(26, 30), off(900, 40))
		focus(button(p, "Continue your descent", off(26, 90), off(908, 70), function() send({ a = "continue" }) end, Color3.fromRGB(150, 78, 40)))
	else
		local list = {}
		for id, c in Meta.characters do table.insert(list, { id = id, c = c }) end
		table.sort(list, function(a, b) return a.c.order < b.c.order end)
		for i, e in list do
			local open = not e.c.lock or prof.done[e.c.lock]
			local need = ""
			for _, a in Meta.achievements do if a.id == e.c.lock then need = a.text end end
			local b = new("TextButton", { Text = "", Position = off(16 + (i - 1) * 234, 14), Size = off(224, 158), BackgroundColor3 = if pick.char == e.id then C.raise else C.panel, AutoButtonColor = open }, p); round(b, 12)
			stroke(b, if pick.char == e.id then C.gold else C.raise, 3)
			label(b, e.c.name, 20, off(12, 8), off(200, 26), if open then C.gold else C.soft, TITLE)
			label(b, if open then `{e.c.hp} wax. {e.c.text}` else `Locked. {need}`, 14, off(12, 38), off(200, 110), if open then C.text else C.soft, { TextYAlignment = Enum.TextYAlignment.Top })
			if open then b.Activated:Connect(function() pick.char = e.id; Hud.onPick(e.id); Hud.lobby(prof, send) end) end
		end
		local maxDepth = math.min(5, prof.bestDepth + 1)
		pick.depth = math.min(pick.depth, maxDepth)
		button(p, `Depth {pick.depth}`, off(16, 184), off(110, 66), function() pick.depth = (pick.depth + 1) % (maxDepth + 1); Hud.lobby(prof, send) end, nil, maxDepth > 0)
		label(p, if maxDepth == 0 then "Win once to unlock harder depths." else Meta.depths[pick.depth], 14, off(136, 184), off(190, 66), C.soft)
		focus(button(p, "Descend", off(336, 184), off(280, 66), function() send({ a = "new", char = pick.char, depth = pick.depth }) end, Color3.fromRGB(150, 78, 40)))
		button(p, if prof.daily then "Daily run done.\nBack tomorrow!" else "Daily run\nSame map for everyone", off(628, 184), off(314, 66), function() send({ a = "new", char = "stub", daily = true }) end, nil, not prof.daily)
	end
	button(f, "Achievements", UDim2.new(0, 14, 0, 14), off(160, 44), function()
		local n = 0; for _ in prof.done do n += 1 end
		local q = panel("deck", `Achievements {n}/{#Meta.achievements}`, 860, 540, function() Hud.close("deck") end)
		local s = scroll(q, off(14, 62), off(832, 464), off(390, 74))
		for _, a in Meta.achievements do
			local got = prof.done[a.id]
			local c = new("Frame", { BackgroundColor3 = if got then C.raise else C.panel }, s); round(c); stroke(c, if got then C.gold else C.raise)
			label(c, (if got then "★ " else "") .. a.name, 17, off(12, 6), off(366, 24), if got then C.gold else C.soft, { Font = Enum.Font.GothamBold })
			label(c, a.text .. (if a.gives then ` Unlocks {a.gives}.` else ""), 14, off(12, 30), off(366, 38), C.text)
		end
	end)
	local t = { "Daily best" }
	for i, e in prof.top or {} do if i <= 5 then table.insert(t, `{i}. {e.name}  {e.score}`) end end
	if #t == 1 then table.insert(t, "No scores yet today") end
	label(f, table.concat(t, "\n"), 15, UDim2.new(1, -224, 0, 14), off(210, 130), C.text, { TextYAlignment = Enum.TextYAlignment.Top, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6 })
	if not prof.canSave then label(f, "Saving is unavailable right now. Progress this session won't be kept.", 15, UDim2.new(0.5, -300, 0, 72), off(600, 24), C.red, { TextXAlignment = Enum.TextXAlignment.Center }) end
end
return Hud
