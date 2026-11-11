-- A live view of what's sounding, read from the engine's sounds() snapshot:
-- each running sequence as a row that bumps on its notes and pulses on its
-- beat, a level meter per channel, and the voices sounding now. Tab toggles it.
--
-- sounds(S) refills the same flat number array every frame (no garbage); the
-- layout is in the engine's guide/sounds.md. The LIVE_* helpers below are the
-- decoding, kept separate from the drawing so the editor can reuse them.

local min, max = math.min, math.max

LIVE = { on = false, S = nil, bump = {}, hits = {}, names = {} }
LIVE_SEQ = 9 -- numbers per sequence record
LIVE_VOICE = 7 -- numbers per voice record
-- Row colour by state: playing, waiting for its `after`, starting later, ending.
LIVE_STATE = { [0] = "ddd", [1] = "666", [2] = "aa7", [3] = "e88" }
LIVE_KIND = { [0] = "tone", [1] = "smpl", [2] = "sing" }

-- Name a sequence id for the list (otherwise it shows the number).
function live_name(id, name)
	LIVE.names[id] = name
end

-- Refresh the snapshot; returns it.
function live_read()
	LIVE.S = sounds(LIVE.S)
	return LIVE.S
end

-- Where the k-th (0-based) sequence / voice record starts in S.
function live_seq_at(S, k)
	return 6 + S[3] + k * LIVE_SEQ
end
function live_voice_at(S, k)
	return 6 + S[3] + S[4] * LIVE_SEQ + k * LIVE_VOICE
end

function live_toggle()
	LIVE.on = not LIVE.on
	clr()
end

local function bar(x, y, w, h, frac, fg, bg)
	gui:rect(x, y, w, h, bg)
	if frac > 0 then
		gui:rect(x, y, flr(w * min(frac, 1)), h, fg)
	end
end

function live_draw()
	if not LIVE.on then
		return
	end
	local S = live_read()
	clr()
	local x, y, row = 8, 8, 12
	local nv = min(S[5], 6)
	gui:rect(4, 4, 300, 12 + row * (2 + S[4] + nv), "0008")
	gui:text(string.format("beat %.1f   %d bpm", S[1], S[2]), x, y, "fff")
	y += row

	-- One meter per channel: its peak since the last snapshot.
	local nch = S[3]
	for c = 0, nch - 1 do
		local p = S[6 + c]
		local h = flr(min(p * 1.5, 1) * 10)
		gui:rect(x + c * 9, y + 10 - h, 7, h, p > 0.6 and "f84" or "8f8")
		gui:rect(x + c * 9, y + 10, 7, 1, "444")
	end
	y += row + 2

	-- Sequences: name, channel, pass, a progress bar through the pass, and a
	-- square that flashes on every note and pulses on every beat.
	for k = 0, S[4] - 1 do
		local r = live_seq_at(S, k)
		local id, ch, pass, loops = S[r], S[r + 1], S[r + 2], S[r + 3]
		local step, hits, phase, len, st = S[r + 4], S[r + 5], S[r + 6], S[r + 7], S[r + 8]
		if LIVE.hits[id] ~= hits then
			LIVE.hits[id] = hits
			LIVE.bump[id] = 1
		end
		local b = (LIVE.bump[id] or 0) * 0.8
		LIVE.bump[id] = b
		local pulse = 0
		if st == 0 and phase >= 0 then
			pulse = 1 - (phase % 1)
		end
		local lit = max(b, pulse * 0.5)
		local g = flr(4 + lit * 11)
		local hex = string.format("%x%x%x", g, g, flr(4 + lit * 6))
		gui:rect(x, y, 8, 8, hex)
		local name = LIVE.names[id] or tostring(id)
		local of = loops == 0 and "inf" or tostring(loops)
		gui:text(string.format("%-6s ch%d %d/%s s%d", name, ch, pass + 1, of, step), x + 12, y, LIVE_STATE[st] or "ddd")
		bar(x + 200, y + 2, 80, 4, len > 0 and phase / len or 0, "6af", "223")
		y += row
	end

	-- Voices sounding now (the first six).
	for k = 0, nv - 1 do
		local r = live_voice_at(S, k)
		local ch, lane, ins, f, lvl, kind, rel = S[r], S[r + 1], S[r + 2], S[r + 3], S[r + 4], S[r + 5], S[r + 6]
		local col = rel == 1 and "777" or "bdf"
		gui:text(string.format("ch%d.%d %s i%d %4dHz", ch, lane, LIVE_KIND[kind] or "?", ins, flr(f)), x + 12, y, col)
		bar(x + 200, y + 2, 80, 4, lvl, col, "223")
		y += row
	end
end
