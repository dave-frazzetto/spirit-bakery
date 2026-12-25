# Night shift music build (song, chart, jingles)

Since PRD `pastry-time-timing-bar` (kept by `pastry-time-heat-and-stir`) Pastry Time is no rhythm game: it plays the two song stems together as one plain
loop (`music` / `music_melody` in `data/night_shift/pastry_time_settings.tres`) and the results screen plays the
jingles. The chart, `song.tres` and the miss sound are no longer read by the game and are written only with
`--with-rhythm-data`; the sections below about them describe the retired rhythm game.

Offline build step for the Bakery Night Shift rhythm game (SDD sections 13 and 14.3b). It turns the designer's MIDI
theme into a looping song, the scored chart and the two celebration jingles. Python 3 standard library only: no numpy,
no MIDI library, no FluidSynth or soundfont. The outputs are committed, so the game never needs this tool to run.

## Run

From the repository root:

```sh
python3 tools/music/build_song.py                           # rebuilds every committed output (about 40 s)
python3 tools/music/build_song.py --bpm 100 --scored-bars 12 # new tempo / length, no code changes
python3 tools/music/build_song.py --root /tmp/try --bpm 100 # write the whole output tree somewhere else to compare
```

The defaults reproduce the committed files byte for byte (the build is deterministic).

| Output | What it is |
| --- | --- |
| `assets/audio/music/night_shift_song.wav` (+ `.import`, forward loop) | ONE seamless loop of `loop_bars` bars, 44.1 kHz 16-bit stereo: the backing (everything but the main theme) |
| `assets/audio/music/night_shift_melody.wav` (+ `.import`, forward loop) | the main theme stem, sample-aligned with the backing; the game plays it only while the player hits |
| `assets/audio/sfx/rhythm_miss.wav` (+ `.import`) | muffled wrong note played on a miss |
| `data/night_shift/chart.tres` | `ChartData.note_beats`: scored note beats from the start of the scored part, played once |
| `data/night_shift/song.tres` | `SongData`: audio, bpm, beats per bar, offset 0, loop bars, scored bars, calibration bars, chart |
| `assets/audio/music/jingle_good.wav`, `jingle_perfect.wav` (+ `.import`, no loop) | one jingle, two tempos |

The results screen of a shift with no jinxed slot plays `jingle_clean` in `data/night_shift/pastry_time_settings.tres`
(`jingle_good.wav`); `jingle_perfect.wav` is unused.

## Parameters

| Flag | Default | Meaning |
| --- | --- | --- |
| `--midi` | `SDDs/3_rhythm_game/spirit_theme_pastry.MID` | designer theme (format 0 or 1; tempo, time signature, notes) |
| `--bpm` | MIDI tempo + `--tempo-offset` (104) | tempo override; the arrangement is in beats, so everything follows |
| `--tempo-offset` | -8 | BPM added to the MIDI tempo when `--bpm` is not given |
| `--scored-bars` | 8 | `SongData.scored_bars`, scored bars after calibration (18.5 s + 2 calibration bars = 23.1 s); independent of the 16-bar audio loop |
| `--calibration-bars` | 2 | `SongData.calibration_bars` |
| `--transpose` | 12 | semitones added to the melody (moves it into a bright piano register) |
| `--jingle-good-bpm`, `--jingle-perfect-bpm` | `jingle_good_bpm` / `jingle_perfect_bpm` in `rhythm_balance.tres` (130 / 175) | jingle tempos |
| `--root` | repository root | where the output paths below are written |
| `--out-wav`, `--out-song`, `--out-chart`, `--out-jingle-good`, `--out-jingle-perfect` | the paths in the table above | output paths relative to `--root` (also the `res://` paths written into the `.tres`) |
| `--skip-song`, `--skip-jingles` | off | build only one part |

## How it works

1. **Read the MIDI** (`parse_midi`): a small Standard MIDI File reader for tempo, time signature and note on/off.
2. **Tempo and loop length**: the song plays at the MIDI tempo + `--tempo-offset` (default -8: 112 -> 104 BPM, a
   designer request). The theme's length rounded up to whole bars (30 beats -> 8 bars) is one section; the loop is two
   sections, A + B = 16 bars = 64 beats (36.923 s at 104 BPM).
3. **Harmony** (`infer_chords`, `b_section_chords`): one triad per bar, scored from the melody notes sounding in it
   (duration-weighted, beats 1 and 3 count more), with a prior for the major key of the theme's last note (Eb) and a
   smaller one for chords borrowed from the parallel minor. A: Eb | Ab | Gb | Eb | Eb | Ebm | Gb | Eb. B recolours a
   repeated tonic as vi and ends on V to turn back to the top: Eb | Ab | Gb | Eb | Cm | Ebm | Gb | Bb.
4. **Arrangement** (`arrange_song`). The designer's theme is a starting proposal, so the loop develops it:
   - A: soft piano theme, rolling harp eighths, a three-voice string pad with smooth voice leading, pizzicato bass on 1
     and 3.
   - B: the theme moves to the flute an octave up, the piano harmonises it a chord tone below, the pad gains an add9,
     the harp pattern changes and moves up an octave, the bass walks towards each next chord, and a celesta answers
     every long melody note with a small chord-tone figure.
   - Pulse: no metronome tick. Playful hand percussion carries the beat: a soft frame drum on 1 and 3, temple blocks
     on every beat (two pitches), light bongo pickups, a seed shaker on the eighths (offbeats louder), a tambourine
     backbeat in B, a triangle at the start of every phrase and a bongo/block fill closing each 4-bar phrase.
5. **Synth** (`synth.py`, own code): piano, harp, celesta, pizzicato, mallet, temple blocks and the jingle bells are sums of exponentially decaying sine
   partials (recursive resonator oscillators, piano partials slightly inharmonic); strings and flute are band-limited
   wavetables with slow attack and a little vibrato. Drums and shakers are pitch-dropping sines and seeded noise bursts. Every instrument goes through a one-pole low-pass, then a small
   Freeverb-style reverb (4 damped combs + 2 allpasses per side).
6. **Seamless loop**: all instrument buffers wrap (a note tail past the loop end is added to the loop start), filters run
   twice around the loop, and the reverb is warmed up on the last 4 s of the loop before processing it, so the loop end
   flows into its start exactly as it does in looped playback. The `.import` sets `edit/loop_mode=2` (forward),
   `loop_begin=0`, `loop_end=-1`.
7. **Chart** (`build_chart`): the hand-designed `CHART_PATTERN` table in `build_song.py`, one row of beat offsets per
   scored bar, cycled for `--scored-bars` and played once. With 2 calibration bars scored bar 1 sounds at audio bar 3,
   so the rows were picked against the theme notes there: mostly on melody notes (a hit keeps the theme flowing), with
   syncopated entries (bars 5 and 7 skip the downbeat), hits on beats 2 and 4, eighth pairs and a closing eighth run
   (26 notes over 8 bars). Beats only, so the chart survives a BPM change. Designers may edit `chart.tres` by hand (it
   is overwritten by the next build) or the table. When the note count changes, check that `meter_fill_per_hit` in
   `rhythm_balance.tres` still lets a clean run reach Perfect (`test_perfect_is_reachable_by_hitting_every_note`).
8. **Jingle** (`arrange_jingle`): a slot-machine jackpot, deliberately busy (designer request: "crazier, like a slot
   machine, lots of things happening"). 7.5 beats: reels spin up (accelerating 32nd-note arcade blips over a snare roll
   and a rising siren whistle), three bell "clunks" as the reels stop, then the payout (alternating ding-ding bells, 36
   coin pickups at deterministic pseudo-random times, slide whistles up and down, a piano + blip fanfare over I-IV-V-I
   with snare on every half beat), and a final crash with a celesta trill and a harp sweep. Arcade voices (`blip`,
   `bell`, `coin`, `glide`, `snare`, `crash`) are in `synth.py`; noise is a seeded LCG so builds stay byte-identical.
   Rendered at both tempos from the same events plus 1.2 s of tail. Not looped. 130 BPM = 4.7 s, 175 BPM = 3.8 s.

## Main theme stem and misses

Events carry a `stem`: the theme voices (piano theme in A; flute, piano harmony and doubling in B) go to
`night_shift_melody.wav`, everything else to `night_shift_song.wav`. Both stems are rendered unnormalized and scaled by
one shared factor (`synth.normalize_together`) so their sum sounds exactly like the full mix. In game each scored chart
note owns the theme until the next one: a hit keeps it playing, a miss mutes it and plays `rhythm_miss.wav` (a minor
second + tritone piano cluster under a heavy low-pass, with a thud). Fade, muted volume and the miss sound's volume and
pitch spread are in `rhythm_balance.tres` (group "Main theme gating").

## Licence

All sound is generated by the code in this folder: no samples, soundfonts or third-party audio. The melody is the
designer's own theme. The outputs are free to use in the game.

## Honest caveat

The agent that wrote this cannot listen to audio. The outputs are verified by structure only: the loop length is exact to
the sample (`loop_bars * beats_per_bar * 60 / bpm`), the last sample flows into the first, the chart is sorted and inside
the loop, and beats carry more energy than the off-beats. How it sounds (balance, mood, the chosen chords) needs a
designer's ear; the mix gains are the `MIX` table in `build_song.py` and the instrument voices are in `synth.py`.
