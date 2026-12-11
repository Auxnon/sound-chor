-- Codex 4.0.0 "Asparagus"
-- The table everything sits on: a stone floor (the maze's tiles), the camera
-- looking down over it, the hand that follows the pointer, and the cables
-- drawn between blocks. Pointer picking is a ray from the camera onto a flat
-- plane, since everything here rests on the table top.
--
-- Art: blocks.16.png and shadow.png come from the maze game in
-- petrichor-games (by @MakeAvoy): stone tiles 8/12/13, the hand is tile 9,
-- the blue and red stars (2 and 3) mark a block's in and out.

TBL = {
	cam = { x = 0.4, y = -7, z = 11 },
	yaw = tau / 4,
	pitch = -0.76,
	floor = -0.2, -- the table top; keys and blocks stand on it
	x0 = -14, x1 = 15, y0 = -4, y1 = 12,
	hx = 0, hy = 0, -- where the pointer meets the table (block-top height)
	hand = nil,
	shadow = nil,
	cables = nil,
}

-- Palette for the cables, one texel each (u = (i + 0.5) / 4).
PAL_IDLE = 0
PAL_LIVE = 1
PAL_HINT = 2
PAL_HOT = 3

function pal_uv(i)
	return { (i + 0.5) / 4, 0.5 }
end

function table_init()
	sky:fill("0b0d1a")
	local pal = img("pal", 4, 1)
	pal:pixel(0, 0, "4a4458")
	pal:pixel(1, 0, "7de08a")
	pal:pixel(2, 0, "f4f0d8")
	pal:pixel(3, 0, "f0a050")
	tex(pal)

	-- The floor: one mesh of unit quads, each a random stone from the sheet.
	local stones = { "blocks13", "blocks8", "blocks12", "blocks13", "blocks13" }
	local p, f, ft, fc = {}, {}, {}, {}
	local uv = { { 0, 1 }, { 1, 1 }, { 1, 0 }, { 0, 0 } }
	local z = TBL.floor
	for y = TBL.y0, TBL.y1 - 1 do
		for x = TBL.x0, TBL.x1 - 1 do
			local n = #p
			p[n + 1] = { x, y, z }
			p[n + 2] = { x + 1, y, z }
			p[n + 3] = { x + 1, y + 1, z }
			p[n + 4] = { x, y + 1, z }
			f[#f + 1] = { n + 1, n + 2, n + 3, n + 4 }
			ft[#ft + 1] = stones[irnd(1, #stones + 1)]
			fc[#fc + 1] = uv
		end
	end
	mod("floor", { p = p, f = f, ft = ft, fc = fc })
	make("floor", 0, 0, 0)

	-- The hand floats over the pointer with its shadow on the table under it.
	mod("shadow", { t = { "shadow" }, q = { { 0, 1, 0 }, { 1, 1, 0 }, { 1, 0, 0 }, { 0, 0, 0 } } })
	TBL.shadow = make("shadow", 0, 0, TBL.floor + 0.01)
	TBL.shadow.offset = { -0.5, -0.5, 0 }
	TBL.hand = make("blocks9", 0, 0, 1, 1.1)

	cables_draw({}, nil)
	TBL.cables = make("cables", 0, 0, 0)
	table_cam()
end

function table_cam()
	cam({ pos = { TBL.cam.x, TBL.cam.y, TBL.cam.z }, rot = { TBL.yaw, TBL.pitch } })
end

-- Where the pointer ray meets the plane z = h, or nil if it points away.
function table_ray(m, h)
	if m.vz > -0.0001 then
		return nil, nil
	end
	local t = (h - TBL.cam.z) / m.vz
	return TBL.cam.x + m.vx * t, TBL.cam.y + m.vy * t
end

-- Move the hand to the pointer. `holding` lowers it onto what it carries.
function hand_follow(m, holding)
	local h = TBL.floor + 0.45
	local x, y = table_ray(m, h)
	if x == nil then
		return
	end
	if x < TBL.x0 then x = TBL.x0 end
	if x > TBL.x1 then x = TBL.x1 end
	if y < TBL.y0 then y = TBL.y0 end
	if y > TBL.y1 then y = TBL.y1 end
	TBL.hx = x
	TBL.hy = y
	local lift = 1.1
	if holding then
		lift = 0.95
	end
	TBL.hand.x = x + 0.25
	TBL.hand.y = y - 0.1
	TBL.hand.z = TBL.floor + lift
	TBL.shadow.x = x
	TBL.shadow.y = y
end

-- One cable from a to b ({x, y, z} each): a sagging run of segments, solid,
-- or dashed when it's only a hint of where a cable would go.
function cable_add(l, lu, a, b, col, dashed)
	local dx = b[1] - a[1]
	local dy = b[2] - a[2]
	local dz = b[3] - a[3]
	local len = sqrt(dx * dx + dy * dy)
	local n = 10
	local sag = 0.12 + len * 0.08
	if dashed then
		n = flr(len / 0.18) + 2
		sag = 0
	end
	local uv = pal_uv(col)
	local px, py, pz = a[1], a[2], a[3]
	for k = 1, n do
		local t = k / n
		local x = a[1] + dx * t
		local y = a[2] + dy * t
		local z = a[3] + dz * t - sag * sin(t * pi)
		if not dashed or k % 2 == 1 then
			l[#l + 1] = { px, py, pz }
			l[#l + 1] = { x, y, z }
			lu[#lu + 1] = uv
		end
		px, py, pz = x, y, z
	end
end

-- Rebuild the cable mesh: `runs` is a list of {a, b, col}, `hint` one dashed
-- {a, b} or nil. Cheap enough to do every frame.
function cables_draw(runs, hint)
	-- A hidden stub, so the mesh is never empty.
	local l = { { 0, 0, -50 }, { 0, 0.01, -50 } }
	local lu = { pal_uv(PAL_IDLE) }
	for i = 1, #runs do
		local r = runs[i]
		cable_add(l, lu, r[1], r[2], r[3], false)
	end
	if hint ~= nil then
		cable_add(l, lu, hint[1], hint[2], PAL_HINT, true)
	end
	mod("cables", { l = l, lw = 0.07, lu = lu, t = "pal" })
end
