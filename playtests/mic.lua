-- The MIC block, live: cable it to the speaker (hear() opens the mic), hold,
-- then pull it away (the cable snaps and the mic closes). Feed the input a
-- tone meanwhile and the recording should carry it only while cabled.
-- Run with playtests/run.sh playtests/mic.lua 14
TT = { t0 = -1, step = 0, at = 1 }

function tt_mic_level()
	local S = sounds(PATCH.S)
	PATCH.S = S
	local v = 6 + S[3] + S[4] * 9 + S[5] * 7
	return S[v], S[v + 1]
end

function TEST_HOOK(dt)
	local n = now()
	if TT.t0 < 0 then
		TT.t0 = n
	end
	local t = n - TT.t0
	if t < TT.at then
		return
	end
	TT.step = TT.step + 1
	local s = TT.step
	TT.at = t + 1
	if s == 1 then
		patch_reset()
		local sp = PATCH.by.spkr
		local m = PATCH.by.mic
		patch_grab(m.x, m.y)
		patch_move(sp.x - 2 * PORT_X - 0.3, sp.y)
		patch_drop()
		print(string.format("t=%.1f cabled: mic=%s", t, tostring(PATCH.mic)))
	elseif s >= 2 and s <= 4 then
		local ch, lvl = tt_mic_level()
		print(string.format("t=%.1f live ch=%d mic level=%.3f mic peak ch11=%.3f", t, ch, lvl, PATCH.S[6 + 11]))
	elseif s == 5 then
		patch_grab(PATCH.by.mic.x, PATCH.by.mic.y)
		patch_move(-7.6, 6.2)
		patch_drop()
		print(string.format("t=%.1f pulled away: mic=%s", t, tostring(PATCH.mic)))
	elseif s == 6 or s == 7 then
		local ch, lvl = tt_mic_level()
		print(string.format("t=%.1f after: live ch=%d mic level=%.3f", t, ch, lvl))
	elseif s == 8 then
		quit()
	end
end
