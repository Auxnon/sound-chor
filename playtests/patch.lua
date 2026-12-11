-- The patch table, driven through the same functions the hand uses: put ECHO
-- between the keyboard and the speaker, play, snap it out by dragging it away,
-- then cable the mic to the speaker. Prints the links and routing each step.
-- Run with playtests/run.sh playtests/patch.lua 26
TT = { t0 = -1, step = 0, at = 1 }

function tt_links()
	local s = ""
	for i = 1, #PATCH.links do
		s = s .. " " .. PATCH.links[i].a.kind .. ">" .. PATCH.links[i].b.kind
	end
	return s
end

function tt_log(what)
	local live = ""
	for i = 1, #PATCH.nodes do
		if PATCH.nodes[i].live then
			live = live .. " " .. PATCH.nodes[i].kind
		end
	end
	print(string.format("[%s] links:%s | live:%s | keys=%s mic=%s", what, tt_links(), live, KEYS.instr, tostring(PATCH.mic)))
end

-- Carry block `kind` so that its centre ends at (x, y), in steps like a hand.
function tt_carry(kind, x, y)
	local n = PATCH.by[kind]
	patch_grab(n.x, n.y)
	local sx, sy = n.x, n.y
	for k = 1, 12 do
		patch_move(sx + (x - sx) * k / 12, sy + (y - sy) * k / 12)
	end
	local hint = "none"
	if PATCH.hint ~= nil then
		hint = PATCH.hint[1].kind .. ">" .. PATCH.hint[2].kind
	end
	print("carry " .. kind .. " hint " .. hint)
	patch_drop()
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
	TT.at = t + 1.5
	if s == 1 then
		patch_reset()
		tt_log("start")
	elseif s == 2 then
		-- Move the speaker away: the keys-to-speaker cable snaps.
		tt_carry("spkr", 8, 5.5)
		tt_log("speaker moved off")
	elseif s == 3 then
		-- ECHO's in onto the keyboard's out.
		tt_carry("echo", KEY_OUT_X + PORT_X + 0.3, KEY_Y + 1.6)
		tt_log("echo after keys")
	elseif s == 4 then
		-- The speaker's in onto ECHO's out.
		local e = PATCH.by.echo
		tt_carry("spkr", e.x + 2 * PORT_X + 0.4, e.y + 0.6)
		tt_log("speaker after echo")
	elseif s == 5 then
		keys_play(1)
		keys_play(5)
		TT.at = t + 0.6
	elseif s == 6 then
		keys_play(8)
		TT.at = t + 2.5
	elseif s == 7 then
		tt_carry("echo", -3, 6)
		tt_log("echo pulled away")
	elseif s == 8 then
		-- The mic's out onto the speaker's in.
		local sp = PATCH.by.spkr
		tt_carry("mic", sp.x - 2 * PORT_X - 0.3, sp.y)
		tt_log("mic to speaker")
		TT.at = t + 3
	elseif s == 9 then
		tt_carry("mic", -7, 7.5)
		tt_log("mic away")
	elseif s == 10 then
		patch_reset()
		tt_log("reset")
		-- The break: cable BEAT to the speaker.
		local sp = PATCH.by.spkr
		patch_grab(PATCH.by.beat.x, PATCH.by.beat.y)
		patch_move(sp.x - 2 * PORT_X - 0.3, sp.y - 1.2)
		patch_drop()
		tt_log("beat to speaker")
		TT.at = t + 2.5
	elseif s == 11 then
		local S = sounds(PATCH.S)
		PATCH.S = S
		local found = "no"
		for k = 0, S[4] - 1 do
			local r = 6 + S[3] + k * 9
			if S[r] == BEAT_SEQ then
				found = string.format("yes, %d hits, ch %d", S[r + 5], S[r + 1])
			end
		end
		print("beat seq running: " .. found .. " tempo " .. tostring(PATCH.beat))
		quit()
	end
end
