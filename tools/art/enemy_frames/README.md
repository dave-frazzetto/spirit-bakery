# Enemy animation frames

Pixel art enemies are drawn once in Pixelorama; this tool turns the drawing into the frames the game plays
(ADR `enemy-animations-are-pixel-art-frames-built-from-one-drawing-into-spriteframes`).

## Files of one enemy

```text
assets/art/enemies/<id>/
  <id>.pxo                 the drawing (edit this; 64 x 80, 80 px = 1 m, feet on the bottom row)
  parts/                   eye overlays on the full canvas, only the changed pixels (edit to restyle a blink or glow;
                           delete one to have it made again from the drawing). Not imported by Godot (.gdignore)
    eyes_half.png  eyes_closed.png                     the creature's own eyes
    crown_eye_half.png  crown_eye_closed.png           the parasite's eye
    crown_eye_glow1.png  crown_eye_glow2.png           its glow, two strengths
  frames/                  generated, do not edit (a rebuild overwrites it)
    idle.png  attack.png  hit.png  death.png           one strip per animation, 64 x 88 per frame (8 rows headroom)
    <id>_frames.pxo        every frame in one Pixelorama project, one tag per animation, to watch them play
  <id>.png                 generated still (first idle frame): EnemyData.sprite, the 2D Combat Test
data/enemies/sprites/<id>_frames.tres                   generated SpriteFrames: EnemyData.sprite_frames
```

## Build

```sh
tools/art/enemy_frames/build.sh strange_creature
```

It builds the frames, imports them (lossless, never VRAM-compressed in 3D), and writes the SpriteFrames. Then set
`sprite` and `sprite_frames` on the enemy's `data/enemies/<id>.tres` (once).

## Animations

| Name | Frames | FPS | What it does |
| --- | --- | --- | --- |
| idle | 48 | 12 | slow sway and breath, the parasite's eye glows in and out, one blink of each eye; loops, each actor from a random frame |
| attack | 12 | 20 | rears back, springs, strikes towards the viewer, settles (with the lunge) |
| hit | 8 | 20 | squashed, eyes shut, wobbles back (with the red flash and shake) |
| death | 18 | 18 | a gasp, then it melts into a puddle; the game fades it out after |

The motion is the table in `_motion()` of `build_enemy_frames.gd` (heights, widths, lean, wobble, which eye overlay
per frame). The eyes are found by colour the first time: near-white pixels are the creature's eyes, yellow ones the
parasite's eye. A new enemy with another body shape may need its own table.
