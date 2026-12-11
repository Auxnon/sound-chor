# sound-chor

A sound workbench for [Petrichor64](https://github.com/Auxnon/petrichor64),
written in Petrichor Lua.

Today it's a patch table: blocks on a stone table that you pick up with the
hand and set down by each other. Bring one block's red star near another's
blue star and a dotted line shows; let go and they're cabled, drag them apart
and the cable snaps. Sound runs from the sources (the keyboard at the front,
the mic, a chopped amen break) through instruments (saw, bell, voice) and
effects (crush, grit, low-pass, echo, reverb) to the speaker, and the blocks
and cables pulse with what's playing. Scroll over a block to turn its knob;
`Backspace` puts the table back.

The keyboard plays from the number keys `1`–`0` too (chords work), `q`–`p`
sing syllables, and `j` plays a 172bpm jungle track built on the engine's
sequencer (a chopped amen, sub bass, electric piano, pad, arp and a sung
vocal). `k` makes it talk like an Animal Crossing villager, `l` the same
spelled out letter by letter, and `Tab` lists what's playing. It's growing
into a tool for making instruments, effects and songs for Petrichor games.

The MIC block needs an engine with `hear()` (petrichor64 `feat/mic-live`) and
only opens the microphone while it's cabled to a speaker. Use headphones, or
it feeds back.

The table's art (the stone tiles, the hand, the stars) is from the maze game in
[petrichor-games](https://github.com/Auxnon/petrichor-example-games), by @MakeAvoy.

```sh
chor ~/projects/sound-chor        # native
chor -w ~/projects/sound-chor     # in the browser
```

Sound files go in `sounds/` as `.ogg` (see `sounds/README.md`).

Working on it, or pointing an agent at it: read `AGENTS.md`.
