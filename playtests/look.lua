-- Drives the real pointer path (MOUSE_FAKE) for screenshots: hover a block,
-- carry ECHO slowly onto the keyboard's out (the dotted hint), let go, then
-- bring the speaker to ECHO and play while the cables pulse. Each state holds
-- ~2s so CHOR_SNAP frames can catch it. Run with
-- CHOR_SNAP=/path/s CHOR_SNAP_AT=300,420,... playtests/run.sh playtests/look.lua 26
TT = { t0 = -1, plan = nil, i = 1, ts = 0 }

-- A fake pointer aimed at world point (x, y, z), pressed or not.
function tt_aim(x, y, z, down)
	local dx = x - TBL.cam.x
	local dy = y - TBL.cam.y
	local dz = z - TBL.cam.z
	local l = sqrt(dx * dx + dy * dy + dz * dz)
	MOUSE_FAKE = { x = 0.5, y = 0.5, vx = dx / l, vy = dy / l, vz = dz / l, m1 = down, m2 = false, m3 = false, scroll = 0 }
end

function TEST_HOOK(dt)
	local n = now()
	if TT.t0 < 0 then
		TT.t0 = n
		patch_reset()
		local e = PATCH.by.echo
		local sp = PATCH.by.spkr
		-- {seconds, from {x, y}, to {x, y}, pressed, note}
		TT.plan = {
			{ 1.5, { sp.x, sp.y }, { sp.x, sp.y }, false, "hover speaker" },
			{ 2.0, { sp.x, sp.y }, { 9.8, 5.0 }, true, "speaker aside" },
			{ 1.0, { 9.8, 5.0 }, { e.x, e.y }, false, "to echo" },
			{ 2.0, { e.x, e.y }, { 3.6, 2.6 }, true, "carry echo" },
			{ 1.5, { 3.6, 2.6 }, { 5.9, 2.0 }, true, "echo near" },
			{ 3.0, { 5.9, 2.0 }, { 5.9, 2.0 }, true, "echo hint" },
			{ 1.5, { 5.9, 2.0 }, { 5.9, 2.0 }, false, "echo cabled" },
			{ 1.0, { 5.9, 2.0 }, { 9.8, 5.0 }, false, "to speaker" },
			{ 2.5, { 9.8, 5.0 }, { 8.3, 2.6 }, true, "speaker hint" },
			{ 6.0, { 8.3, 2.6 }, { 8.3, 2.6 }, false, "play" },
			{ 1.0, { 8.3, 2.6 }, { 8.3, 2.6 }, false, "end" },
		}
		TT.ts = 0
	end
	local t = n - TT.t0
	local p = TT.plan[TT.i]
	if p == nil then
		quit()
		return
	end
	local k = (t - TT.ts) / p[1]
	if k >= 1 then
		print(string.format("%.1f %s | links %d hint %s", t, p[5], #PATCH.links, tostring(PATCH.hint ~= nil)))
		TT.ts = t
		TT.i = TT.i + 1
		return
	end
	local x = p[2][1] + (p[3][1] - p[2][1]) * k
	local y = p[2][2] + (p[3][2] - p[2][2]) * k
	tt_aim(x, y, TBL.floor + 0.45, p[4])
	if p[5] == "play" and flr(t * 4) ~= TT.beat then
		TT.beat = flr(t * 4)
		keys_play(TT.beat % 10 + 1)
	end
end
