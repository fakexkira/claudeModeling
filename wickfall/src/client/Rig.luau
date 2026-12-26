-- Builds models from the generated manifest and animates them in code. Anchored parts, one BulkMoveTo per frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Models = require(ReplicatedStorage.Shared.Models)
local kit = ReplicatedStorage:WaitForChild("Kit")
local Rig = {}
local CYL = CFrame.Angles(0, 0, math.pi / 2)
local function v3(t) return Vector3.new(t[1], t[2], t[3]) end

local function makePart(d)
	local src = kit:FindFirstChild(d[1])
	local p, turn
	if src then
		p = src:Clone()
	else
		p = Instance.new("Part")
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		if d[7] == "Cylinder" then p.Shape = Enum.PartType.Cylinder; turn = CYL
		elseif d[7] == "Ball" then local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Sphere; m.Parent = p end
	end
	p.Name = d[1]
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Massless = true, false, false, false, true
	p.Color, p.Material, p.Transparency = Color3.fromRGB(d[5][1], d[5][2], d[5][3]), Enum.Material[d[6]], d[8]
	p.CastShadow = d[6] ~= "Neon" and math.max(d[4][1], d[4][2], d[4][3]) > 0.6
	return p, turn
end
local function resize(e, s) e.part.Size = if e.turn then Vector3.new(s.Y, s.X, s.Z) else s end

function Rig.new(name, parent, scale)
	local m = Instance.new("Model"); m.Name = name
	local rig = { name = name, model = m, parts = {}, joints = {}, scale = scale or 1, fat = 1, tall = 1, squash = 1, t = math.random() * 10, list = {}, cfs = {} }
	Rig.add(rig, name)
	m.Parent = parent
	return rig
end
-- offset moves the piece; joint overrides which joint it follows; soft pieces stretch with the body.
function Rig.add(rig, name, offset, joint, soft)
	local src = Models[name]
	offset = offset or Vector3.zero
	if not joint then for j, p in src.joints do rig.joints[j] = v3(p) end end
	local added = {}
	for _, d in src.parts do
		local p, turn = makePart(d)
		local e = { part = p, turn = turn, pos = v3(d[3]) + offset, size = v3(d[4]), j = joint or d[2], tag = d[9], color = p.Color, alpha = d[8], soft = soft ~= false }
		table.insert(rig.parts, e); table.insert(rig.list, p); table.insert(added, e)
		p.Parent = rig.model
	end
	Rig.shape(rig, rig.fat, rig.tall)
	return added
end
function Rig.shape(rig, fat, tall)
	rig.fat, rig.tall = fat, tall
	for _, e in rig.parts do
		local s = e.size * rig.scale
		resize(e, if e.soft and e.j ~= "flame" then Vector3.new(s.X * fat, s.Y * tall, s.Z * fat) else s * (e.grow or 1))
	end
end
function Rig.tint(rig, tag, color)
	for _, e in rig.parts do if e.tag == tag then e.color = color; e.part.Color = color end end
end
function Rig.flash(rig, color)
	for _, e in rig.parts do e.part.Color = color end
	task.delay(0.09, function() for _, e in rig.parts do e.part.Color = e.color end end)
end
function Rig.fade(rig, a) -- 0 solid .. 1 gone
	for _, e in rig.parts do e.part.Transparency = e.alpha + (1 - e.alpha) * a end
end
-- pose: joint -> CFrame applied around that joint's pivot; pose.body carries everything.
function Rig.place(rig, root, pose)
	local k, fat, tall = rig.scale, rig.fat, rig.tall * rig.squash
	local wide = fat * (1 + (1 - rig.squash) * 0.5)
	local jcf = {}
	local body = root * (pose.body or CFrame.identity)
	for j, pivot in rig.joints do
		local p = Vector3.new(pivot.X * wide, pivot.Y * tall, pivot.Z * wide) * k
		jcf[j] = if j == "body" or not pose[j] then body else body * CFrame.new(p) * pose[j] * CFrame.new(-p)
	end
	for i, e in rig.parts do
		local q = e.pos
		local cf = (jcf[e.j] or body) * CFrame.new(q.X * wide * k, q.Y * tall * k, q.Z * wide * k)
		rig.cfs[i] = if e.turn then cf * e.turn else cf
	end
	if rig.still then for i, p in rig.list do p.CFrame = rig.cfs[i] end return end -- pictures live outside the workspace
	workspace:BulkMoveTo(rig.list, rig.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end
function Rig.destroy(rig) rig.dead = true; rig.model:Destroy() end

local sin = math.sin
-- Looping motion by joint name, plus one-shot actions (attack, cast, hit, die).
function Rig.act(rig, kind) rig.action, rig.actAt = kind, os.clock() end
local LEN = { atk = 0.42, cast = 0.5, hit = 0.28, die = 0.55 }
function Rig.pose(rig, dt, speed)
	rig.t += dt
	local t, pose = rig.t, {}
	speed = speed or 0
	local bob = if rig.name == "moth" then sin(t * 3) * 0.22 else 0
	local lean, fwd, up, roll = 0, 0, bob, 0
	rig.squash = 1 + sin(t * 2.4) * 0.018
	if speed > 1 then up += math.abs(sin(t * 11)) * 0.18; roll = sin(t * 11) * 0.07; lean = -0.1; rig.squash = 1 + sin(t * 22) * 0.04 end
	if rig.name == "puddler" or rig.name == "dribble" then rig.squash = 1 + sin(t * 3.2) * 0.07 end
	for j in rig.joints do
		local s = if string.sub(j, -1) == "L" then -1 else 1
		if string.sub(j, 1, 4) == "wing" then pose[j] = CFrame.Angles(0, s * (0.25 + sin(t * 16) * 0.75), 0)
		elseif string.sub(j, 1, 3) == "arm" then pose[j] = if speed > 1 then CFrame.Angles(sin(t * 11) * s * 0.9, 0, 0) else CFrame.Angles(sin(t * 2 + s) * 0.12, 0, s * 0.06)
		elseif string.sub(j, 1, 4) == "foot" or string.sub(j, 1, 3) == "leg" then if speed > 1 then pose[j] = CFrame.Angles(sin(t * 11) * s * -0.8, 0, 0) end
		elseif string.sub(j, 1, 4) == "claw" then pose[j] = CFrame.Angles(sin(t * 2.2 + s) * 0.1, s * sin(t * 1.6) * 0.09, 0)
		elseif string.sub(j, 1, 5) == "shell" and #j == 6 then pose[j] = CFrame.Angles(0, 0, -s * (0.05 + math.max(0, sin(t * 1.5)) * 0.1))
		elseif j == "head" then pose[j] = CFrame.Angles(sin(t * 1.7) * 0.05, sin(t * 0.9) * 0.12, 0)
		elseif j == "tail" then pose[j] = CFrame.Angles(0, sin(t * 3) * 0.3, 0)
		elseif j == "clap" then pose[j] = CFrame.Angles(0, 0, sin(t * 1.9) * 0.18)
		elseif j == "fuse" then pose[j] = CFrame.Angles(0, 0, sin(t * 5) * 0.12)
		elseif j == "flame" then pose[j] = CFrame.Angles(speed * 0.02 + sin(t * 9) * 0.05, 0, sin(t * 13) * 0.07) * CFrame.new(0, sin(t * 17) * 0.02, 0)
		elseif string.sub(j, 1, 3) == "orb" then
			local n = tonumber(string.sub(j, 4)) or 1
			local a = t * 1.1 + n * 2.1
			pose[j] = CFrame.new(math.cos(a) * 1.55 * rig.fat, 1.7 + sin(t * 2 + n) * 0.15, sin(a) * 1.55 * rig.fat)
		end
	end
	if rig.action then
		local len = LEN[rig.action]
		local x = (os.clock() - rig.actAt) / len
		if x >= 1 then
			if rig.action == "die" then rig.gone = true end
			rig.action = nil
		else
			local arc = sin(x * math.pi)
			if rig.action == "atk" then fwd = if x < 0.3 then -x * 2.4 else arc * 3.2; lean = if x < 0.3 then 0.25 else -0.35 * arc
				for j in rig.joints do if string.sub(j, 1, 3) == "arm" or string.sub(j, 1, 4) == "claw" then pose[j] = CFrame.Angles(arc * 1.4, 0, 0) end end
			elseif rig.action == "cast" then up += arc * 0.5; rig.squash = 1 + arc * 0.14
			elseif rig.action == "hit" then fwd = -arc * 0.8; roll = sin(x * 26) * 0.12 * (1 - x); rig.squash = 1 - arc * 0.14
			elseif rig.action == "die" then rig.squash = math.max(0.08, 1 - x); roll = x * 0.5; Rig.fade(rig, x) end
		end
	end
	pose.body = CFrame.new(0, up * rig.scale, -fwd) * CFrame.Angles(lean, 0, roll)
	return pose
end
return Rig
