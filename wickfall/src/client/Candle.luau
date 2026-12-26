-- The player's candle: body + every trinket held, stacked, plus transformations and the Draught burning it down.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Trinkets = require(Shared.Data.Trinkets)
local Meta = require(Shared.Data.Meta)
local Rig = require(script.Parent.Rig)
local Candle = {}
local SOCKET = { head = Vector3.new(0, 2.2, 0), face = Vector3.new(0, 1.42, -0.75), back = Vector3.new(0, 1.2, 0.74), hand = Vector3.new(1.05, 0.72, -0.2), belt = Vector3.new(0, 0.75, 0), feet = Vector3.zero }
local HATS = { thimble = 0.72, meltcrown = 0.28, chimney = 1.0 }
local function rgb(c) return Color3.fromRGB(c[1], c[2], c[3]) end

function Candle.build(parent, charId, ids, draught)
	local ch = Meta.characters[charId] or Meta.characters.stub
	local rig = Rig.new(if ch.twin then "twin" else "candle", parent, 1)
	local wax, flame, fat, tall, flameScale, ghost, metal, halo = ch.wax, nil, 1, 1, 1, 0, false, false
	local count, stack, orbs = {}, 0, 0
	local function apply(l)
		wax, flame = l.wax or wax, l.flame or flame
		fat *= l.fat or 1; tall *= l.tall or 1; flameScale *= l.flameScale or 1
		ghost = math.max(ghost, l.ghost or 0); metal = metal or l.metal; halo = halo or l.halo
	end
	for _, id in ids do
		local t = Trinkets.list[id]
		if t then
			local slot = t.look.slot
			count[t.tag] = (count[t.tag] or 0) + 1
			if slot == "orbit" then
				orbs += 1
				local j = "orb" .. orbs
				rig.joints[j] = Vector3.zero
				Rig.add(rig, "tk_" .. id, Vector3.zero, j, false)
			elseif slot == "head" then
				Rig.add(rig, "tk_" .. id, SOCKET.head + Vector3.new(0, stack, 0), "body", false)
				stack += HATS[id] or 0
			else
				-- a second item in one hand goes to the other
				local at = SOCKET[slot]
				if slot == "hand" and count.hand then at = Vector3.new(-at.X, at.Y, at.Z) end
				if slot == "hand" then count.hand = 1 end
				Rig.add(rig, "tk_" .. id, at, "body", slot == "belt" or slot == "feet")
			end
			apply(t.look)
		end
	end
	for tag, set in Trinkets.sets do if (count[tag] or 0) >= 3 then apply(set.look) end end
	Rig.tint(rig, "wax", rgb(wax))
	if flame then Rig.tint(rig, "flame", rgb(flame)) end
	for _, e in rig.parts do
		if e.j == "flame" then e.pos += Vector3.new(0, stack, 0); e.grow = flameScale end
		if e.tag == "wick" then e.pos += Vector3.new(0, stack, 0) end
		if metal and e.tag == "wax" then e.part.Material = Enum.Material.Metal end
		if ghost > 0 and e.tag == "wax" then e.alpha = ghost; e.part.Transparency = ghost end
	end
	if halo then
		orbs += 1
		rig.joints["orb" .. orbs] = Vector3.zero
		Rig.add(rig, "tk_hollowchime", Vector3.new(0, 1.2, 0), "orb" .. orbs, false)
	end
	Rig.shape(rig, fat, tall * (1 - 0.022 * math.min(20, draught or 0)))
	-- one warm light and a few embers follow the flame
	for _, e in rig.parts do
		if e.tag == "flame" then
			local light = Instance.new("PointLight"); light.Range, light.Brightness = 26 + 6 * flameScale, 1.6; light.Color = e.part.Color; light.Shadows = true; light.Parent = e.part
			rig.light = light
			local p = Instance.new("ParticleEmitter"); p.Rate, p.Lifetime, p.Speed, p.SpreadAngle = 4, NumberRange.new(0.5, 0.9), NumberRange.new(1, 2), Vector2.new(20, 20)
			p.Size = NumberSequence.new(0.14, 0); p.Color = ColorSequence.new(e.part.Color); p.LightEmission = 1; p.Parent = e.part
			break
		end
	end
	return rig
end
return Candle
