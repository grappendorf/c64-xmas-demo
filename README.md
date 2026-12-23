# XMAS64 – a Christmas demo for the Commodore 64

A modern answer to the classic Christmas demos of the old days: nine scenes,
a custom SID player with filter, vibrato and sampled drums, up to 104 sprites
in a single frame, and two scenes that sneak in from disk without you noticing.
Written for a PAL C64 with a 1541 drive, so far only tested in VICE.

![Six scenes from XMAS64: village, tree, picture, snowstorm, Holy Night, finale](screenshots/xmas64.png)

## Who made this?

**This demo was built by Claude, Anthropic's AI model, running in Claude Code –
all by itself.** Claude wrote every line of 6510 assembler and Python, drew the
graphics with code, arranged the music, wrote the disk loader and did the
testing and debugging in the emulator.

Three Claude models worked on it, one after the other:

- **Opus 5.5** built the first version.
- **Fable 5.2** corrected the music and added the "Holy Night" scene.
- **Opus 5.6** did the big rebuild: the snowstorm, the big picture, the disk
  loader, the sampled drums and the English translation.

The human part: asking for a Christmas demo, watching and listening, and saying
in plain words what should be better. No code was written by hand.

## Running it

```sh
x64sc xmas64.d64
```

On the C64: `LOAD"XMAS64",8,1` and `RUN`. The demo loads for about 20 seconds
at the start, but it is already snowing and a music box is playing by then.
After that there are no loading pauses.

`xmas64.prg` also runs on its own, but without the two scenes from disk
(the big picture and the snowstorm).

## The scenes

| # | Scene | Music | What happens |
|---|-------|-------|--------------|
| 0 | **Christmas BASIC** | Intro | A fake start-up screen ("64K COOKIE SYSTEM") types `LOAD` and `RUN` all by itself. Then the whole screen collapses: every letter falls down with real gravity, piles up and turns into snow. After that: giant letters. |
| 1 | **Winter village** | Jingle Bells | Snow in three layers (two character layers with sprite flakes in front), a raster gradient sky, flickering windows, a moon. After a while a sleigh passes in front of the moon as a silhouette – the only place where you can see it. |
| 2 | **Tree of lights** | Deck the Halls | The tree grows from the bottom up. Then 226 lights dance: waves, rainbows, sparkles – and in **equalizer mode** the three parts of the tree react to the three SID voices. The star spins and flashes with the snare, presents drop in and bounce. |
| 8 | **The big picture** | O Christmas Tree | *From disk.* A window at night, as a real bitmap. It starts out dark, then the candle is lit and its flickering light fills the room. Snow is falling outside. |
| 3 | **Sleigh ride** | Carol of the Bells | A parallax landscape with four layers, each with its own speed and colours (mountains, hills, forest, fence). Galloping reindeer, a trail of stardust behind the sleigh, stars twinkling to the bells. |
| 7 | **Snowstorm** | We Wish You a Merry Christmas | *From disk.* Up to 104 sprites (13 rows of 8) in one frame, right across all four screen borders, with waving words and full-width colour bars. |
| 4 | **Plasma bauble** | Silent Night | A giant bauble swings on its thread, filled with a 3D-shaded plasma (changing between red, blue, gold and green). Below it, **karaoke**: the lyrics light up syllable by syllable, exactly with the melody. |
| 6 | **Holy Night** | Silent Night, second verse | Follows right after the bauble (before the finale). The stable in the light of the Star of Bethlehem, shepherds at their campfire, sheep, palm trees, the town in the distance. Angels cross the sky, waves of light run down the beam, the star flashes to the beat. The karaoke goes on, a whole tone higher and with a gentle beat. |
| 5 | **Finale** | Jingle Bells (in D) | A giant scroller with see-through letters – raster bars shine through the text. Fireworks to the beat of the kick drum, a conga line of bouncing gingerbread men, 32 sprites reaching into the upper and lower border, credits. Then it is back to the village. |

The table lists the scenes in the order they are shown.

Between scenes the **snow globe is shaken**: the screen wobbles, a flurry of
snow covers everything, the next scene is built behind it and reappears cell by
cell.

## Building

You need Python 3, [ACME](https://sourceforge.net/projects/acme-crossass/) and
`c1541` from VICE (for the D64).
For the video you also need `Xvfb` and `ffmpeg`.

```sh
python3 build.py              # builds xmas64.prg and xmas64.d64
python3 build.py --scene 3    # starts directly at scene 3 (for testing)
python3 build.py --scene 7    # 7 and 8 then need the D64, not the PRG
tools/shot.sh 30 shot.png     # screenshot after 30 seconds (VICE, headless)
tools/video.sh                # records xmas64-demo.mp4 (about 5 minutes)
```

Code comments and build messages are in German.

## Layout

```
build.py          generates all data, runs ACME and c1541
tools/gfx.py      character sets, sprites and screen maps (procedural)
tools/music.py    songs, arrangement, instruments -> data stream
tools/copper.py   raster lists per scene (checks the timing rules)
tools/picture.py  paints the big picture and converts it to C64 colours
tools/storm.py    rows, waves and colours for the snowstorm
tools/digi.py     drum samples
tools/pack.py     packer for the main file
tools/disk.py     writes the D64
src/defs.asm      memory layout, zero page, variables
src/core.asm      start-up, raster IRQ, main loop, scene changes, helpers
src/player.asm    SID player
src/scene0..6.asm the scenes kept in memory
src/bild.asm      scene 8 (the picture), loaded later
src/sturm.asm     scene 7 (the storm), loaded later
src/boot.asm      boot program with snow and music box
src/loader.asm    background loader, C64 side
src/drive.asm     background loader, program inside the 1541 drive
gen/              generated files (do not edit by hand)
screenshots/      picture for this README
```

### A few tricks

- **Raster "copper"**: every scene has a list (raster line, VIC register,
  value). A single IRQ works through it and writes each value at the end of the
  previous line, hidden in the border. This creates the gradients, the split
  scroll areas and the bars in the finale. The scenes simply change values in
  their list.
- **104 sprites**: the VIC can only do 8 sprites. As soon as one has been drawn
  it is placed again 21 lines further down, 13 times per frame. Depending on how
  far the snow has fallen, that makes 104, 96 or 88. This leaves 46 cycles per
  raster line, which also have to cover the colour bars and the open side
  border. So the code is cycle-exact and sits unrolled in memory.
- **Loading without a pause**: a custom program runs inside the drive. The C64
  fetches the bytes in small bites whenever it has nothing else to do. If fast
  loading does not work at the start, the Kernal loads the file `SLOW` instead,
  without the two disk scenes.
- **Drums as a fourth voice**: kick and snare are small samples, calculated
  in Python and played through the volume register `$d418`. All three SID voices
  stay free for the music.
- **Memory**: the VIC sees the bank `$C000–$FFFF`. It holds five character sets,
  and 64 sprites sit *underneath* the I/O area at `$D000`.
- **Music**: a custom player with waveform tables (arpeggio chords and drums on
  one voice), pulse width modulation, vibrato, a filter envelope on the bass and
  hard restart. The player reports kick, snare and notes to the scenes – that is
  why the tree, the fireworks and the gingerbread men dance to the beat.
- **Karaoke**: `music.py` creates the melody and the syllable table from the
  same list, so they can never drift apart.

The songs are in the public domain (Jingle Bells, Deck the Halls,
O Christmas Tree, Shchedryk / Carol of the Bells, We Wish You a Merry Christmas,
Silent Night with its traditional English lyrics). Arrangement, graphics and
code are new.
