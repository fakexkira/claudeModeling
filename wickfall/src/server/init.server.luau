-- Server: owns every run, validates every action, saves progress.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PhysicsService = game:GetService("PhysicsService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Run = require(Shared.Run)
local Meta = require(Shared.Data.Meta)
local AssetIds = require(Shared.AssetIds)
local Store = require(script.Store)

local net = Instance.new("Folder"); net.Name = "Net"
local actRemote = Instance.new("RemoteEvent"); actRemote.Name = "Act"; actRemote.Parent = net
local stateRemote = Instance.new("RemoteEvent"); stateRemote.Name = "State"; stateRemote.Parent = net
local profileRemote = Instance.new("RemoteEvent"); profileRemote.Name = "Profile"; profileRemote.Parent = net

-- Lobby floor. All decoration is drawn by clients.
local floor = Instance.new("SpawnLocation")
floor.Name, floor.Size, floor.Position, floor.Anchored, floor.Neutral = "LobbyFloor", Vector3.new(90, 2, 90), Vector3.new(0, -1, 0), true, true
floor.Duration, floor.Material, floor.Color = 0, Enum.Material.Slate, Color3.fromRGB(44, 66, 74)
floor.TopSurface = Enum.SurfaceType.Smooth
floor.Parent = workspace
PhysicsService:RegisterCollisionGroup("Candles")
PhysicsService:CollisionGroupSetCollidable("Candles", "Candles", false)

-- Uploaded meshes, if there are any. The client falls back to simple shapes for anything missing.
local kit = Instance.new("Folder"); kit.Name = "Kit"
if AssetIds.kit ~= 0 then
	local ok, model = pcall(function() return game:GetService("InsertService"):LoadAsset(AssetIds.kit) end)
	if ok then
		for _, d in model:GetDescendants() do if d:IsA("MeshPart") then d:ClearAllChildren(); d.Parent = kit end end
		print(`[Wickfall] loaded {#kit:GetChildren()} meshes`)
	else warn("[Wickfall] could not load the model kit, using stand-in shapes:", model) end
end
kit.Parent = ReplicatedStorage
net.Parent = ReplicatedStorage

local sessions = {}
local function today() return os.date("!%Y-%m-%d") end
local topCache = { at = 0, day = "", list = {} }
local function top()
	if os.clock() - topCache.at > 60 or topCache.day ~= today() then
		topCache.at, topCache.day = os.clock(), today()
		topCache.list = Store.topDaily(topCache.day)
	end
	return topCache.list
end
local function sendProfile(plr, s)
	local p = s.profile
	profileRemote:FireClient(plr, { done = p.done, wins = p.wins, bestDepth = p.bestDepth, canSave = s.canSave, daily = p.daily == today(), hasRun = p.run ~= nil, seen = p.seen, top = topCache.list })
end
local function dress(plr, run)
	plr:SetAttribute("InRun", run ~= nil)
	if run then plr:SetAttribute("Char", run.char) end
	plr:SetAttribute("Looks", if run then table.concat(run.trinkets, ",") else "")
end
-- Moves new progress from the run into the profile; safe to call repeatedly.
local function bank(p, r)
	r.banked = r.banked or { fights = 0, secrets = 0, kills = {} }
	local b = r.banked
	p.fights += r.stats.fights - b.fights; b.fights = r.stats.fights
	p.secrets += r.stats.secrets - b.secrets; b.secrets = r.stats.secrets
	for id, n in r.stats.kills do p.kills[id] = (p.kills[id] or 0) + n - (b.kills[id] or 0); b.kills[id] = n end
	for _, id in r.trinkets do p.seen[id] = true end
end
local function achievements(s, r)
	local got = {}
	for _, a in Meta.achievements do
		if not s.profile.done[a.id] and a.test(s.profile, r) then
			s.profile.done[a.id] = true
			if r and not r.daily then r.unlocked[a.id] = true end
			table.insert(got, { name = a.name, text = a.text, gives = a.gives })
		end
	end
	return got
end
local function push(plr, s, ev, notes, got)
	stateRemote:FireClient(plr, if s.profile.run then Run.view(s.profile.run) else nil, ev or {}, notes or {}, got or {})
end
local function finish(plr, s, r)
	local p = s.profile
	if r.phase == "won" then
		p.wins[r.char] = (p.wins[r.char] or 0) + 1
		p.bestDepth = math.max(p.bestDepth, r.depth)
	else p.deaths += 1 end
	if r.daily then
		task.spawn(Store.postDaily, r.daily, plr.UserId, Run.score(r))
		topCache.at = 0
	end
end

local lobby = {}
function lobby.new(plr, s, m)
	local p = s.profile
	if p.run then return end
	local char = m.char
	local ch = type(char) == "string" and Meta.characters[char]
	if not ch or (ch.lock and not p.done[ch.lock]) then return end
	local depth = m.depth
	if type(depth) ~= "number" or depth % 1 ~= 0 or depth < 0 or depth > math.min(5, p.bestDepth + 1) then depth = 0 end
	local unlocked, daily, seed = table.clone(p.done), nil, math.random(1, 2 ^ 30)
	if m.daily == true then
		if p.daily == today() then return end
		daily = today(); p.daily = daily
		char, depth, seed = "stub", 0, tonumber((string.gsub(daily, "-", "")))
		for _, a in Meta.achievements do unlocked[a.id] = true end -- same loot pool for everyone
	end
	p.run = Run.new({ seed = seed, char = char, depth = depth, daily = daily, unlocked = unlocked })
	s.playing = true
	dress(plr, p.run)
	push(plr, s)
end
function lobby.continue(plr, s)
	if not s.profile.run then return end
	s.playing = true
	dress(plr, s.profile.run)
	push(plr, s)
end
function lobby.leave(plr, s)
	local r = s.profile.run
	if r and (r.phase == "won" or r.phase == "dead") then s.profile.run = nil end
	s.playing = false
	dress(plr, nil)
	if plr.Character then plr.Character:PivotTo(CFrame.new(math.random(-8, 8), 4, math.random(14, 22))) end
	task.spawn(function() top(); if sessions[plr] == s then sendProfile(plr, s) end end)
end

actRemote.OnServerEvent:Connect(function(plr, m)
	local s = sessions[plr]
	if not s or type(m) ~= "table" or type(m.a) ~= "string" then return end
	local now = os.clock()
	s.tokens = math.min(12, s.tokens + (now - s.at) * 8); s.at = now
	if s.tokens < 1 then -- too fast: ignore the action, but re-sync once so the client never waits forever
		if not s.resync then
			s.resync = true
			task.delay(1, function() s.resync = false; if sessions[plr] == s and s.playing then push(plr, s) end end)
		end
		return
	end
	s.tokens -= 1
	if lobby[m.a] then lobby[m.a](plr, s, m); return end
	local r = s.profile.run
	if not r or not s.playing or r.phase == "won" or r.phase == "dead" then return end
	local ok, ev, notes = Run.act(r, m)
	bank(s.profile, r)
	if ok and (r.phase == "won" or r.phase == "dead") then finish(plr, s, r) end
	local got = achievements(s, r)
	plr:SetAttribute("Looks", table.concat(r.trinkets, ","))
	push(plr, s, ev, notes, got) -- also sent when refused, so the client re-syncs
end)

local function character(char)
	for _, d in char:GetDescendants() do if d:IsA("BasePart") then d.CollisionGroup = "Candles" end end
	char.DescendantAdded:Connect(function(d) if d:IsA("BasePart") then d.CollisionGroup = "Candles" end end)
end
local function join(plr)
	if sessions[plr] then return end
	plr:SetAttribute("Char", "stub"); dress(plr, nil)
	plr.CharacterAdded:Connect(character)
	if plr.Character then character(plr.Character) end
	local profile, canSave = Store.load(plr.UserId)
	if not plr.Parent then if canSave then Store.save(plr.UserId, profile, true) end return end
	if profile.run then Run.relink(profile.run) end
	local s = { profile = profile, canSave = canSave, tokens = 12, at = os.clock(), playing = false }
	sessions[plr] = s
	sendProfile(plr, s)
	top()
	if sessions[plr] == s then sendProfile(plr, s) end
end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do task.spawn(join, p) end
Players.PlayerRemoving:Connect(function(plr)
	local s = sessions[plr]
	sessions[plr] = nil
	if s and s.canSave then Store.save(plr.UserId, s.profile, true) end
end)
task.spawn(function()
	while task.wait(60) do
		for plr, s in table.clone(sessions) do if s.canSave and sessions[plr] == s then Store.save(plr.UserId, s.profile, false) end end
	end
end)
game:BindToClose(function()
	local left = 0
	for plr, s in table.clone(sessions) do
		if s.canSave then left += 1; task.spawn(function() Store.save(plr.UserId, s.profile, true); left -= 1 end) end
	end
	local t = os.clock()
	while left > 0 and os.clock() - t < 25 do task.wait(0.1) end
end)
