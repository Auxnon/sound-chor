-- The live panel over the jungle song: opens it, starts the song, and logs a
-- few snapshots so the sequence rows can be checked without looking. Run with
-- playtests/run.sh playtests/live.lua 30
TT = { t0 = -1, step = 0, next = 2 }

function TEST_HOOK(dt)
	local n = now()
	if TT.t0 < 0 then
		TT.t0 = n
	end
	local t = n - TT.t0
	if TT.step == 0 and t > 0.5 then
		TT.step = 1
		live_toggle()
		jungle_start()
	elseif TT.step == 1 and t > TT.next then
		TT.next = TT.next + 3
		local S = LIVE.S
		if S ~= nil then
			local line = string.format("t=%.1f beat=%.2f bpm=%d nseq=%d nvoice=%d", t, S[1], S[2], S[4], S[5])
			for k = 0, S[4] - 1 do
				local r = live_seq_at(S, k)
				line = line .. string.format(" | %s p%d s%d h%d ph%.2f st%d", LIVE.names[S[r]] or S[r], S[r + 2], S[r + 4], S[r + 5], S[r + 6], S[r + 8])
			end
			print(line)
		end
		if t > 24 then
			TT.step = 2
			jungle_stop()
			quit()
		end
	end
end
