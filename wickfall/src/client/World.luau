-- Draws the lobby and exactly one room at a time.
local Rig = require(script.Parent.Rig)
local World = { origin = Vector3.new(0, 500, 0), half = 22 }
World.dir = { n = Vector3.new(0, 0, -1), s = Vector3.new(0, 0, 1), e = Vector3.new(1, 0, 0), w = Vector3.new(-1, 0, 0) }
local FLOOR = { { Color3.fromRGB(52, 78, 86), Color3.fromRGB(38, 56, 66), Color3.fromRGB(255, 176, 92) }, { Color3.fromRGB(62, 58, 88), Color3.fromRGB(44, 40, 64), Color3.fromRGB(150, 140, 255) } }
local GLOW = { boss = Color3.fromRGB(255, 60, 70), treasure = Color3.fromRGB(255, 206, 90), shop = Color3.fromRGB(120, 230, 160), altar = Color3.fromRGB(255, 100, 150), curse = Color3.fromRGB(180, 60, 200), gamble = Color3.fromRGB(90, 200, 255), elite = Color3.fromRGB(255, 130, 50), hidden = Color3.fromRGB(240, 240, 255) }
World.glow = GLOW
local function block(parent, size, cf, color, mat, solid)
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Color, p.Material = true, size, cf, color, mat or Enum.Material.Slate
	p.CanCollide, p.CanTouch = solid ~= false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function light(part, color, range, bright)
	local l = Instance.new("PointLight"); l.Color, l.Range, l.Brightness, l.Shadows = color, range, bright or 1, false; l.Parent = part
end
local function prop(parent, name, cf, scale)
	local r = Rig.new(name, parent, scale or 1)
	Rig.place(r, cf, {})
	return r
end
World.prop = prop

function World.room(view, isDoor)
	if World.folder then World.folder:Destroy() end
	local f = Instance.new("Folder"); f.Name = "Room"
	local o, h = World.origin, World.half
	local c = FLOOR[view.floor] or FLOOR[1]
	local rng = Random.new(view.seed % 100000 + view.room.x * 71 + view.room.y * 913 + view.floor * 7)
	block(f, Vector3.new(h * 2 + 4, 2, h * 2 + 4), CFrame.new(o - Vector3.new(0, 1, 0)), c[1])
	for _ = 1, 14 do -- worn tiles
		local s = rng:NextNumber(3, 7)
		block(f, Vector3.new(s, 0.12, s), CFrame.new(o + Vector3.new(rng:NextNumber(-18, 18), 0.02, rng:NextNumber(-18, 18))), c[1]:Lerp(c[2], rng:NextNumber(0.2, 0.9)), nil, false)
	end
	World.doors, World.walls = {}, {}
	for d, v in World.dir do
		local kind = isDoor(d)
		local face = CFrame.lookAt(o + v * h, o)
		if kind then
			local side = (h * 2 - 6) / 2
			for _, s in { -1, 1 } do block(f, Vector3.new(side, 14, 2), face * CFrame.new(s * (3 + side / 2), 7, 1), c[2]) end
			block(f, Vector3.new(6, 6.5, 2), face * CFrame.new(0, 10.75, 1), c[2])
			prop(f, "door", face * CFrame.new(0, 0, 0))
			local glow = GLOW[kind] or Color3.fromRGB(16, 30, 36)
			local portal = block(f, Vector3.new(6, 8, 0.4), face * CFrame.new(0, 4, 2.4), glow, if GLOW[kind] then Enum.Material.Neon else Enum.Material.SmoothPlastic, true)
			portal.Transparency = if GLOW[kind] then 0.35 else 0
			if GLOW[kind] then light(portal, glow, 14, 1.4) end
			World.doors[d] = o + v * (h - 0.5)
		else
			block(f, Vector3.new(h * 2, 14, 2), face * CFrame.new(0, 7, 1), c[2])
			World.walls[d] = o + v * (h - 1)
		end
		block(f, Vector3.new(h * 2, 0.8, 0.8), face * CFrame.new(0, 13.6, -0.2), Color3.fromRGB(214, 160, 72), Enum.Material.Metal, false)
	end
	for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local at = o + Vector3.new(s[1] * (h - 3.5), 0, s[2] * (h - 3.5))
		local pick = rng:NextInteger(1, 3)
		local r = prop(f, if pick == 3 then "rubble" else "wickpile", CFrame.new(at) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), if pick == 3 then 1.6 else 1.8)
		if pick ~= 3 then light(r.list[1], c[3], 18, 0.9) end
	end
	if rng:NextNumber() < 0.45 then prop(f, "bigbell", CFrame.new(o + Vector3.new(rng:NextNumber(-10, 10), 9, -14))) end
	-- centrepiece
	local k = view.room.kind
	World.focus = nil
	local centre = CFrame.lookAt(o + Vector3.new(0, 0, -5), o + Vector3.new(0, 0, 20))
	local names = { shop = "merchant", altar = "altar", gamble = "gamble", treasure = "pedestal", hidden = "pedestal", curse = "pedestal", event = "bigbell" }
	if k == "boss" and view.room.clear then prop(f, "stairs", centre, 1.4); World.focus = o + Vector3.new(0, 0, -5)
	elseif names[k] then
		prop(f, names[k], if k == "event" then centre * CFrame.new(0, 1, 0) else centre, if k == "merchant" then 1.2 else 1)
		if view.room.item and not view.room.taken then prop(f, "tk_" .. view.room.item, centre * CFrame.new(0, 2.7, 0), 1.6) end
		World.focus = o + Vector3.new(0, 0, -5)
	end
	local dust = block(f, Vector3.new(40, 1, 40), CFrame.new(o + Vector3.new(0, 9, 0)), c[1], nil, false)
	dust.Transparency, dust.CanQuery = 1, false
	local e = Instance.new("ParticleEmitter"); e.Rate, e.Lifetime, e.Speed, e.LightEmission = 5, NumberRange.new(5, 8), NumberRange.new(0.2, 0.7), 0.6
	e.Size = NumberSequence.new(0.09); e.Color = ColorSequence.new(c[3]); e.EmissionDirection = Enum.NormalId.Bottom; e.Parent = dust
	f.Parent = workspace
	World.folder = f
end
function World.clear() if World.folder then World.folder:Destroy(); World.folder = nil end end

function World.lobby()
	local f = Instance.new("Folder"); f.Name = "Lobby"
	local wall, trim = Color3.fromRGB(38, 56, 66), Color3.fromRGB(214, 160, 72)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		local cf = CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -42)
		block(f, Vector3.new(17.5, 24, 3), cf * CFrame.new(0, 12, 0), wall)
		block(f, Vector3.new(17.5, 1, 1), cf * CFrame.new(0, 16, 1.8), trim, Enum.Material.Metal, false)
		if i % 2 == 0 then local r = prop(f, "wickpile", cf * CFrame.new(0, 0, 6), 2.4); if i % 4 == 0 then light(r.list[1], Color3.fromRGB(255, 176, 92), 30, 1.2) end end
	end
	prop(f, "stairs", CFrame.new(0, 0, 0), 3)
	prop(f, "bigbell", CFrame.new(0, 12, 0), 2.6)
	prop(f, "door", CFrame.new(0, 0, -36), 1.6)
	f.Parent = workspace
	return f
end
return World
