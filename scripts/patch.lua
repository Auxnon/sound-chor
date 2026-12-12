-- Codex 4.0.0 "Asparagus"
-- The patch: blocks on the table, picked up with the hand and set down by each
-- other. A block's out (red star, right side) near another's in (blue star,
-- left side) shows a dotted line; let go and they're cabled. Drag them too far
-- apart and the cable snaps.
--
-- Sound flows from sources (the keyboard, the mic, a drum break) down the chain
-- to a speaker. Each source owns an engine channel, and what it passes through
-- on the way is applied to that channel: effects (crush, grit, low-pass, echo,
-- reverb), and for the keyboard the instrument it plays. A source whose chain
-- doesn't reach a speaker is silent; the mic only opens while it does.
--
-- Scroll over a block to turn its knob. The layout saves itself (stow).

PATCH = {
	nodes = {}, -- every block, in BLOCK_ORDER
	by = {}, -- kind -> node
	links = {}, -- {a = node, b = node}: a's out cabled to b's in
	held = nil, -- the node in the hand
	offx = 0, offy = 0,
	hint = nil, -- {a, b} a cable letting go would make
	hover = nil,
	m1 = false,
	S = nil, -- sounds() snapshot, refilled each frame
	mic = false, -- hear() is on
	beat = false, -- the break is playing
	beat_hits = -1,
	dirty = false, -- save when the hand is next empty
}

BLOCK_W = 1.4
BLOCK_D = 1.0
BLOCK_H = 0.45
PORT_X = 0.86
SNAP = 1.7 -- ports this close show a hint and connect on release
BREAK = 3.2 -- cabled ports further apart than this snap
BEAT_SEQ = 60
UI_CH = 14 -- clicks and snaps

-- role: src (out only), ins/fx (in and out), out (in only). ch: a source's channel.
BLOCK_KINDS = {
	keys = { name = "KEYS", role = "src", ch = 2, color = "2f6b45", p = 1 },
	mic = { name = "MIC", role = "src", ch = 11, color = "2f6b45", p = 0.7, knob = "GAIN" },
	beat = { name = "BEAT", role = "src", ch = 12, color = "2f6b45", p = 0.55, knob = "TEMPO" },
	saw = { name = "SAW", role = "ins", color = "2d4f8a", p = 0 },
	bell = { name = "BELL", role = "ins", color = "2d4f8a", p = 0 },
	voice = { name = "VOICE", role = "ins", color = "2d4f8a", p = 0 },
	crush = { name = "CRUSH", role = "fx", color = "6a3a8a", p = 0.5, knob = "BITS" },
	grit = { name = "GRIT", role = "fx", color = "6a3a8a", p = 0.5, knob = "DRIVE" },
	low = { name = "LOW", role = "fx", color = "6a3a8a", p = 0.4, knob = "CUTOFF" },
	echo = { name = "ECHO", role = "fx", color = "6a3a8a", p = 0.45, knob = "TIME" },
	verb = { name = "VERB", role = "fx", color = "6a3a8a", p = 0.5, knob = "ROOM" },
	spkr = { name = "SPKR", role = "out", color = "8a4a24", p = 0.8, knob = "VOLUME" },
}
BLOCK_ORDER = { "keys", "mic", "beat", "saw", "bell", "voice", "crush", "grit", "low", "echo", "verb", "spkr" }

-- Where each block starts on a fresh table (the keys are the keyboard itself).
BLOCK_HOME = {
	beat = { -7.6, 3.4 },
	mic = { -7.6, 6.2 },
	saw = { -3.6, 3.4 },
	bell = { -1.6, 3.4 },
	voice = { 0.4, 3.4 },
	crush = { -4.4, 7.4 },
	grit = { -2.2, 7.4 },
	low = { 0.0, 7.4 },
	echo = { 2.2, 7.4 },
	verb = { 4.4, 7.4 },
	spkr = { 7.4, 3.0 },
}
BLOCK_LINKS = { { "keys", "spkr" } }

-- A box with the label image on top and stone sides, origin at the centre of
-- its base.
function block_mesh(name, top)
	local w, d, h = BLOCK_W / 2, BLOCK_D / 2, BLOCK_H
	local side = "blocks11"
	local uv = { { 0, 1 }, { 1, 1 }, { 1, 0 }, { 0, 0 } }
	mod(name, {
		p = {
			{ -w, -d, 0 }, { w, -d, 0 }, { w, d, 0 }, { -w, d, 0 },
			{ -w, -d, h }, { w, -d, h }, { w, d, h }, { -w, d, h },
		},
		f = { { 5, 6, 7, 8 }, { 1, 2, 6, 5 }, { 3, 4, 8, 7 }, { 2, 3, 7, 6 }, { 4, 1, 5, 8 } },
		ft = { top, side, side, side, side },
		fc = { uv, uv, uv, uv, uv },
	})
end

-- Draw a block's top: its name, and its knob as a bar.
function block_label(n)
	local im = n.lbl
	local dark = "141018"
	im:fill(n.k.color)
	im:rect(0, 0, 48, 2, dark)
	im:rect(0, 30, 48, 2, dark)
	im:rect(0, 0, 2, 32, dark)
	im:rect(46, 0, 2, 32, dark)
	local w = #n.k.name * 8
	im:text(n.k.name, flr((48 - w) / 2), 6, "f4f0d8")
	if n.k.knob ~= nil then
		im:rect(6, 21, 36, 5, dark)
		im:rect(6, 21, flr(36 * n.p + 0.5), 5, "f0c060")
	end
	tex(im)
end

function patch_node(kind, x, y)
	local k = BLOCK_KINDS[kind]
	local n = { kind = kind, k = k, x = x, y = y, z = TBL.floor, p = k.p, bob = 0, live = false, feeds = {} }
	if kind == "keys" then
		-- The keyboard is the block: its out is at its right-hand end.
		n.x = KEY_OUT_X - PORT_X
		n.y = KEY_Y
		n.z = 0
		n.pout = make("blocks3", KEY_OUT_X, KEY_Y, 0.25, 0.38)
	else
		local i = #PATCH.nodes + 1
		n.lbl = img("lbl" .. i, 48, 32)
		block_label(n)
		block_mesh("blk" .. i, "lbl" .. i)
		n.ent = make("blk" .. i, x, y, n.z)
		if k.role ~= "src" then
			n.pin = make("blocks2", -PORT_X, 0, 0.25, 0.38)
			lot(n.ent, n.pin)
		end
		if k.role ~= "out" then
			n.pout = make("blocks3", PORT_X, 0, 0.25, 0.38)
			lot(n.ent, n.pout)
		end
	end
	PATCH.nodes[#PATCH.nodes + 1] = n
	PATCH.by[kind] = n
	return n
end

-- A port's spot in the world: side -1 is the in, +1 the out.
function port_at(n, side)
	return { n.x + side * PORT_X, n.y, n.z + 0.25 }
end

function dist2(a, b)
	local dx = a[1] - b[1]
	local dy = a[2] - b[2]
	return sqrt(dx * dx + dy * dy)
end

function out_link(n)
	for i = 1, #PATCH.links do
		if PATCH.links[i].a == n then
			return PATCH.links[i]
		end
	end
	return nil
end

-- Does following outs from `from` reach `to`?
function reaches(from, to)
	local n = from
	for step = 1, 32 do
		if n == to then
			return true
		end
		local l = out_link(n)
		if l == nil then
			return false
		end
		n = l.b
	end
	return false
end

function linked(a, b)
	local l = out_link(a)
	return l ~= nil and l.b == b
end

function link_add(a, b)
	-- One cable per out: a new one replaces it.
	local i = 1
	while i <= #PATCH.links do
		if PATCH.links[i].a == a then
			table.remove(PATCH.links, i)
		else
			i = i + 1
		end
	end
	PATCH.links[#PATCH.links + 1] = { a = a, b = b }
end

-- Where would letting go of `n` connect? The nearest free pairing of its out
-- with another's in, or another's out with its in, that wouldn't loop.
function patch_hint(n)
	local best, bd = nil, SNAP
	if n.k.role ~= "out" then
		local o = port_at(n, 1)
		for i = 1, #PATCH.nodes do
			local m = PATCH.nodes[i]
			if m ~= n and m.k.role ~= "src" then
				local d = dist2(o, port_at(m, -1))
				if d < bd and not linked(n, m) and not reaches(m, n) then
					best, bd = { n, m }, d
				end
			end
		end
	end
	if n.k.role ~= "src" then
		local p = port_at(n, -1)
		for i = 1, #PATCH.nodes do
			local m = PATCH.nodes[i]
			if m ~= n and m.k.role ~= "out" then
				local d = dist2(port_at(m, 1), p)
				if d < bd and not linked(m, n) and not reaches(n, m) then
					best, bd = { m, n }, d
				end
			end
		end
	end
	return best
end

-- Snap any cable stretched past BREAK. Returns whether one did.
function patch_breaks()
	local broke = false
	local i = 1
	while i <= #PATCH.links do
		local l = PATCH.links[i]
		if dist2(port_at(l.a, 1), port_at(l.b, -1)) > BREAK then
			table.remove(PATCH.links, i)
			broke = true
		else
			i = i + 1
		end
	end
	return broke
end

function patch_at(x, y)
	local best = nil
	for i = 1, #PATCH.nodes do
		local n = PATCH.nodes[i]
		if n.ent ~= nil and abs(x - n.x) < BLOCK_W / 2 and abs(y - n.y) < BLOCK_D / 2 then
			best = n
		end
	end
	return best
end

function ui_click(f)
	note(f, 0.05, UI_CH, 6)
end

-- Pick up whatever block is under (x, y). Returns it, or nil.
function patch_grab(x, y)
	local n = patch_at(x, y)
	if n == nil then
		return nil
	end
	PATCH.held = n
	PATCH.offx = n.x - x
	PATCH.offy = n.y - y
	n.z = TBL.floor + 0.35
	ui_click(900)
	return n
end

function patch_move(x, y)
	local n = PATCH.held
	if n == nil then
		return
	end
	n.x = x + PATCH.offx
	n.y = y + PATCH.offy
	if patch_breaks() then
		ui_click(120)
		patch_route()
	end
	PATCH.hint = patch_hint(n)
end

function patch_drop()
	local n = PATCH.held
	if n == nil then
		return
	end
	n.z = TBL.floor
	if PATCH.hint ~= nil then
		link_add(PATCH.hint[1], PATCH.hint[2])
		ui_click(1400)
	else
		ui_click(600)
	end
	PATCH.hint = nil
	PATCH.held = nil
	PATCH.dirty = true
	patch_route()
end

function patch_turn(n, by)
	if n == nil or n.k.knob == nil then
		return
	end
	local p = n.p + by
	if p < 0 then p = 0 end
	if p > 1 then p = 1 end
	if p == n.p then
		return
	end
	n.p = p
	block_label(n)
	PATCH.dirty = true
	patch_route()
end

-- Work out every source's chain and set its channel to match.
function patch_route()
	for i = 1, #PATCH.nodes do
		local n = PATCH.nodes[i]
		n.live = false
		n.feeds = {}
	end
	for i = 1, #PATCH.nodes do
		local s = PATCH.nodes[i]
		if s.k.role == "src" then
			local path, spk = {}, nil
			local n = s
			for step = 1, 32 do
				local l = out_link(n)
				if l == nil then
					break
				end
				n = l.b
				if n.kind == "spkr" then
					spk = n
					break
				end
				path[#path + 1] = n
			end
			patch_apply(s, path, spk)
		end
	end
end

function patch_apply(s, path, spk)
	local ch = s.k.ch
	local has = {}
	for i = 1, #path do
		if has[path[i].kind] == nil then
			has[path[i].kind] = path[i]
		end
	end
	if has.crush then
		local p = has.crush.p
		crsh(ch, 12 - p * 9, 22050 - p * 18000)
	else
		crsh(ch, 0)
	end
	if has.grit then
		grit(ch, 0.1 + has.grit.p * 0.9, "soft")
	else
		grit(ch, 0)
	end
	if has.low then
		filt(ch, "low", 120 * pow(2, has.low.p * 6.8), 1.6)
	else
		filt(ch, "off")
	end
	if has.echo then
		echo(ch, 0.08 + has.echo.p * 0.5, 0.45, 0.4)
	else
		echo(ch, 0)
	end
	if has.verb then
		verb(ch, 0.35 + has.verb.p * 0.6, 0.45, 0.35)
	else
		verb(ch, 0)
	end
	local on = spk ~= nil
	local level = 0
	if on then
		level = spk.p * s.p
	end
	fade(ch, 0.06, level)

	if s.kind == "keys" then
		KEYS.instr = "pluck"
		for i = 1, #path do
			if path[i].k.role == "ins" then
				KEYS.instr = path[i].kind
				break
			end
		end
	elseif s.kind == "mic" then
		if on and not PATCH.mic then
			PATCH.mic = hear(ch)
			if not PATCH.mic then
				cout("mic: no input device (or not allowed)")
			end
		elseif not on and PATCH.mic then
			hear()
			PATCH.mic = false
		end
	elseif s.kind == "beat" then
		local t = flr(150 + s.p * 40)
		if on and (not PATCH.beat or PATCH.beat ~= t) then
			beat_play(t)
			PATCH.beat = t
		elseif not on and PATCH.beat then
			seq(BEAT_SEQ)
			PATCH.beat = false
		end
	end

	-- Mark what's carrying sound, and which channels, for the pulse.
	if on then
		s.live = true
		s.feeds[#s.feeds + 1] = ch
		spk.live = true
		spk.feeds[#spk.feeds + 1] = ch
		for i = 1, #path do
			path[i].live = true
			path[i].feeds[#path[i].feeds + 1] = ch
		end
	end
end

-- The break at tempo t: the jungle's chopped amen, pitched to fit.
function beat_play(t)
	tempo(t)
	local f = 440 * t / JG.amen_bpm
	local b1 = chop("0123456789abcdef", JG.slice, f, 0.25)
	local b2 = chop("0123456789ab4c4E", JG.slice, f, 0.25)
	local steps = join(b1, b2)
	seq(BEAT_SEQ, steps, { ch = BLOCK_KINDS.beat.ch, loop = true, choke = true, grid = 1 })
end

-- Each frame: hand, drag, hover, knobs, the pulse and the cables.
function patch_frame(m)
	local press = m.m1 and not PATCH.m1
	local release = PATCH.m1 and not m.m1
	PATCH.m1 = m.m1
	hand_follow(m, PATCH.held ~= nil)
	local x, y = TBL.hx, TBL.hy
	if press and PATCH.held == nil then
		patch_grab(x, y)
	elseif PATCH.held ~= nil and m.m1 then
		patch_move(x, y)
	elseif release then
		patch_drop()
	end
	PATCH.hover = PATCH.held or patch_at(x, y)
	if m.scroll ~= nil and m.scroll ~= 0 and PATCH.hover ~= nil then
		patch_turn(PATCH.hover, m.scroll * 0.05)
	end
	if PATCH.dirty and PATCH.held == nil then
		PATCH.dirty = false
		patch_save()
	end
	patch_pulse()
	patch_cables()
end

function patch_pulse()
	local S = sounds(PATCH.S)
	PATCH.S = S
	-- The break kicks on each of its hits.
	local nch = S[3]
	local kick = false
	for k = 0, S[4] - 1 do
		local r = 6 + nch + k * 9
		if S[r] == BEAT_SEQ then
			if S[r + 5] ~= PATCH.beat_hits then
				PATCH.beat_hits = S[r + 5]
				kick = true
			end
		end
	end
	for i = 1, #PATCH.nodes do
		local n = PATCH.nodes[i]
		local amp = 0
		for j = 1, #n.feeds do
			local a = S[6 + n.feeds[j]]
			if a ~= nil and a > amp then
				amp = a
			end
		end
		if kick and n.kind == "beat" then
			amp = 1
		end
		n.bob = n.bob * 0.82
		if amp > n.bob then
			n.bob = amp
		end
		if n.ent ~= nil then
			n.ent.x = n.x
			n.ent.y = n.y
			n.ent.z = n.z + math.min(n.bob, 1) * 0.28
		end
	end
end

function patch_cables()
	local runs = {}
	for i = 1, #PATCH.links do
		local l = PATCH.links[i]
		local col = PAL_IDLE
		if l.a.live and l.a.bob > 0.03 then
			col = PAL_LIVE
		elseif l.a.live then
			col = PAL_HOT
		end
		runs[#runs + 1] = { port_at(l.a, 1), port_at(l.b, -1), col }
	end
	local hint = nil
	if PATCH.hint ~= nil then
		hint = { port_at(PATCH.hint[1], 1), port_at(PATCH.hint[2], -1) }
	end
	cables_draw(runs, hint)
end

function patch_save()
	local blocks = {}
	for i = 1, #PATCH.nodes do
		local n = PATCH.nodes[i]
		blocks[n.kind] = { n.x, n.y, n.p }
	end
	local links = {}
	for i = 1, #PATCH.links do
		links[#links + 1] = { PATCH.links[i].a.kind, PATCH.links[i].b.kind }
	end
	-- an overlay has no saves of its own: stow and pull aren't there
	if stow ~= nil then
		stow("patch", { blocks = blocks, links = links })
	end
end

function patch_init()
	instr(6, "noise", { atk = 0.0, dec = 0.03, sus = 0.0, rel = 0.02 })
	fade(UI_CH, 0, 0.25)
	instr(8, "saw", { atk = 0.005, dec = 0.25, sus = 0.5, rel = 0.25 })
	for k = 0, 15 do
		smpl(JG.slice + k, "amen2", { from = k / 16, to = (k + 1) / 16, atk = 0.001, rel = 0.012 })
	end
	local saved = nil
	if pull ~= nil then
		saved = pull("patch")
	end
	for i = 1, #BLOCK_ORDER do
		local kind = BLOCK_ORDER[i]
		local home = BLOCK_HOME[kind] or { 0, 0 }
		local n = patch_node(kind, home[1], home[2])
		if saved ~= nil and saved.blocks ~= nil and saved.blocks[kind] ~= nil and kind ~= "keys" then
			local b = saved.blocks[kind]
			-- (One field per line: silt miscompiles `t.a, t.b = ...`.)
			n.x = b[1]
			n.y = b[2]
			n.p = b[3]
			block_label(n)
		end
	end
	local links = BLOCK_LINKS
	if saved ~= nil and saved.links ~= nil then
		links = saved.links
	end
	for i = 1, #links do
		local a = PATCH.by[links[i][1]]
		local b = PATCH.by[links[i][2]]
		if a ~= nil and b ~= nil then
			link_add(a, b)
		end
	end
	patch_route()
end

-- Put everything back where it started.
function patch_reset()
	for i = 1, #PATCH.nodes do
		local n = PATCH.nodes[i]
		local home = BLOCK_HOME[n.kind]
		if home ~= nil then
			n.x = home[1]
			n.y = home[2]
			n.p = n.k.p
			block_label(n)
		end
	end
	PATCH.links = {}
	for i = 1, #BLOCK_LINKS do
		link_add(PATCH.by[BLOCK_LINKS[i][1]], PATCH.by[BLOCK_LINKS[i][2]])
	end
	PATCH.dirty = true
	patch_route()
end
