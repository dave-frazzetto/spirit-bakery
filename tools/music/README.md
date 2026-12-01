# Night shift music build (song, chart, jingles)

Offline build step for the Bakery Night Shift rhythm game (SDD sections 13 and 14.3b). It turns the designer's MIDI
theme into a looping song, the scored chart and the two celebration jingles. Python 3 standard library only: no numpy,
no MIDI library, no FluidSynth or soundfont. The outputs are committed, so the game never needs this tool to run.

## Run

From the repository root:

```sh
python3 tools/music/build_song.py                           # rebuilds every committed output (about 40 s)
python3 tools/music/build_song.py --bpm 100 --loops 3       # new tempo / length, no code changes
python3 tools/music/build_song.py --root /tmp/try --bpm 100 # write the whole output tree somewhere else to compare
```

The defaults reproduce the committed files byte for byte (the build is deterministic).

| Output | What it is |
| --- | --- |
| `assets/audio/music/night_shift_song.wav` (+ `.import`, forward loop) | ONE seamless loop of `loop_bars` bars, 44.1 kHz 16-bit stereo |
| `data/night_shift/chart.tres` | `ChartData.note_beats`: scored note beats of one loop |
| `data/night_shift/song.tres` | `SongData`: audio, bpm, beats per bar, offset 0, loop bars, loop count, calibration bars, chart |
| `assets/audio/music/jingle_good.wav`, `jingle_perfect.wav` (+ `.import`, no loop) | one jingle, two tempos |

The jingles still have to be assigned to `jingle_good` / `jingle_perfect` in `data/night_shift/rhythm_balance.tres`.

## Parameters

| Flag | Default | Meaning |
| --- | --- | --- |
| `--midi` | `SDDs/3_rhythm_game/spirit_theme_pastry.MID` | designer theme (format 0 or 1; tempo, time signature, notes) |
| `--bpm` | MIDI tempo (112) | tempo override; the arrangement is in beats, so everything follows |
| `--loops` | 2 | `SongData.loop_count`, scored loops after calibration (2 x 17.1 s + 2 calibration bars = 38.6 s) |
| `--density` | 0.5 | chart upbeats per bar on top of beats 1 and 3 (0 none, 1 one in every bar) |
| `--calibration-bars` | 2 | `SongData.calibration_bars` |
| `--transpose` | 12 | semitones added to the melody (moves it into a bright piano register) |
| `--jingle-good-bpm`, `--jingle-perfect-bpm` | `jingle_good_bpm` / `jingle_perfect_bpm` in `rhythm_balance.tres` (130 / 175) | jingle tempos |
| `--root` | repository root | where the output paths below are written |
| `--out-wav`, `--out-song`, `--out-chart`, `--out-jingle-good`, `--out-jingle-perfect` | the paths in the table above | output paths relative to `--root` (also the `res://` paths written into the `.tres`) |
| `--skip-song`, `--skip-jingles` | off | build only one part |

## How it works

1. **Read the MIDI** (`parse_midi`): a small Standard MIDI File reader for tempo, time signature and note on/off.
2. **Loop length**: the theme's length rounded up to whole bars (the 30-beat theme becomes 8 bars = 32 beats). At 112 BPM
   one beat is exactly 23625 samples, so the loop is exactly 756000 samples (17.143 s).
3. **Harmony** (`infer_chords`): one triad per bar, scored from the melody notes sounding in it (duration-weighted,
   beats 1 and 3 count more), with a prior for the major key of the theme's last note (Eb) and a smaller one for chords
   borrowed from the parallel minor. Result for the theme: Eb | Ab | Gb | Eb | Eb | Ebm | Gb | Eb.
4. **Arrangement** (`arrange_song`): soft piano melody (a quiet flute doubles it in the second half), rolling harp eighth
   notes, a light three-voice string pad (two detuned soft saws per voice) with smooth voice leading, a celesta / music-box sparkle every bar, and the
   pulse: a pizzicato bass and a soft mallet knock on every beat (stronger on beat 1). No drums.
5. **Synth** (`synth.py`, own code): piano, harp, celesta, pizzicato and mallet are sums of exponentially decaying sine
   partials (recursive resonator oscillators, piano partials slightly inharmonic); strings and flute are band-limited
   wavetables with slow attack and a little vibrato. Every instrument goes through a one-pole low-pass, then a small
   Freeverb-style reverb (4 damped combs + 2 allpasses per side).
6. **Seamless loop**: all instrument buffers wrap (a note tail past the loop end is added to the loop start), filters run
   twice around the loop, and the reverb is warmed up on the last 4 s of the loop before processing it, so the loop end
   flows into its start exactly as it does in looped playback. The `.import` sets `edit/loop_mode=2` (forward),
   `loop_begin=0`, `loop_end=-1`.
7. **Chart** (`build_chart`): hits on beats 1 and 3 of every bar, plus `round(density * loop_bars)` upbeats (x.5),
   spread over the loop (default 4: one every second bar). The game plays chart beat `k` of each scored loop at song
   beat `calibration_beats + k`, while the audio keeps looping, so chart beat 0 sounds at audio bar 3 with 2 calibration
   bars; upbeats are therefore placed where the melody has a note at that audio position when one exists, else on the
   beat-4 pickup. Beats only, so the chart survives a BPM change. Designers may edit `chart.tres` by hand (it is
   overwritten by the next build).
8. **Jingle** (`arrange_jingle`): a slot-machine jackpot, deliberately busy (designer request: "crazier, like a slot
   machine, lots of things happening"). 7.5 beats: reels spin up (accelerating 32nd-note arcade blips over a snare roll
   and a rising siren whistle), three bell "clunks" as the reels stop, then the payout (alternating ding-ding bells, 36
   coin pickups at deterministic pseudo-random times, slide whistles up and down, a piano + blip fanfare over I-IV-V-I
   with snare on every half beat), and a final crash with a celesta trill and a harp sweep. Arcade voices (`blip`,
   `bell`, `coin`, `glide`, `snare`, `crash`) are in `synth.py`; noise is a seeded LCG so builds stay byte-identical.
   Rendered at both tempos from the same events plus 1.2 s of tail. Not looped. 130 BPM = 4.7 s, 175 BPM = 3.8 s.

## Licence

All sound is generated by the code in this folder: no samples, soundfonts or third-party audio. The melody is the
designer's own theme. The outputs are free to use in the game.

## Honest caveat

The agent that wrote this cannot listen to audio. The outputs are verified by structure only: the loop length is exact to
the sample (`loop_bars * beats_per_bar * 60 / bpm`), the last sample flows into the first, the chart is sorted and inside
the loop, and beats carry more energy than the off-beats. How it sounds (balance, mood, the chosen chords) needs a
designer's ear; the mix gains are the `MIX` table in `build_song.py` and the instrument voices are in `synth.py`.
