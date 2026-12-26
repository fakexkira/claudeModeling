--!strict
-- Small seeded generator whose whole state is one number, so a run can be saved and resumed.
local Rng = {}
export type Rng = { s: number }

function Rng.new(seed: number): Rng
	return { s = bit32.band(seed * 7919 + 104729, 0xffffffff) }
end
function Rng.float(r: Rng): number
	r.s = bit32.band(r.s + 0x6D2B79F5, 0xffffffff)
	local t = r.s
	t = bit32.bxor(t, bit32.rshift(t, 15))
	t = bit32.band((t % 65536) * 40503 + bit32.lshift((t // 65536) * 40503 % 65536, 16), 0xffffffff)
	t = bit32.bxor(t, bit32.rshift(t, 13))
	t = bit32.band((t % 65536) * 60493 + bit32.lshift((t // 65536) * 60493 % 65536, 16), 0xffffffff)
	t = bit32.bxor(t, bit32.rshift(t, 16))
	return t / 4294967296
end
function Rng.int(r: Rng, a: number, b: number): number
	return a + math.floor(Rng.float(r) * (b - a + 1))
end
function Rng.pick(r: Rng, list: { any }): any
	return list[Rng.int(r, 1, #list)]
end
function Rng.shuffle(r: Rng, list: { any })
	for i = #list, 2, -1 do
		local j = Rng.int(r, 1, i)
		list[i], list[j] = list[j], list[i]
	end
end
-- items: { {value, weight} }
function Rng.weighted(r: Rng, items: { { any } }): any
	local total = 0
	for _, it in items do total += it[2] end
	local x = Rng.float(r) * total
	for _, it in items do
		x -= it[2]
		if x <= 0 then return it[1] end
	end
	return items[#items][1]
end
return Rng
