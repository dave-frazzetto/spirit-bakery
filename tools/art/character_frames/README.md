# Character and enemy frames

Characters and enemies are drawn by hand in Pixelorama, frame by frame, at 32 px per metre. This tool exports the
frames the game plays. It only reads the `.pxo` files: they are the source of truth and are retouched by hand. Its PNGs go through
`../art_ownership.gd`: a frame retouched by hand beside an unchanged drawing of Claude's is left alone (see
[../README.md](../README.md)).

Two layouts, told apart by where the id's folder is: a walking character (the witch: one project per direction,
ADR `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`) and an enemy (one project, one tag per
animation, ADR `enemies-are-hand-drawn-frames-with-one-tag-per-animation`).

## Files of one character

```text
assets/art/characters/<id>/
  <id>_main.pxo         front          (all 24 x 32, 32 px = 1 m, feet on the bottom row,
  <id>_front_side.pxo   front_side      tags "idle" and "walk"; the plain side ones
  <id>_side.pxo         side            face screen right)
  <id>_back_side.pxo    back_side
  <id>_back.pxo         back
  <id>_back_side_left.pxo    back_side_left    (the left ones face screen left: their own
  <id>_side_left.pxo         side_left          drawings, lit from the top left like all the
  <id>_front_side_left.pxo   front_side_left    others; the game never mirrors a character)
  frames/               generated, do not edit: <anim>_<direction>.png strips
data/world/sprites/<id>_frames.tres     generated SpriteFrames, looping "idle_front" ... "walk_back"
```

## Files of one enemy

```text
assets/art/enemies/<id>/
  <id>.pxo              the drawing, feet on the bottom row; tags "idle", "attack", "hit", "death";
                        drawn facing left: the 2D Combat Test shows it unmirrored, facing the party
  frames/               generated, do not edit: <tag>.png strips
  <id>.png              generated still (first idle frame): EnemyData.sprite, the 2D Combat Test
data/enemies/sprites/<id>_export.tres   edit: frames per second of each animation and which ones loop
data/enemies/sprites/<id>_frames.tres   generated SpriteFrames: EnemyData.sprite_frames
```

The Strange Creature: 40 x 56 px, idle 6 fps looping; attack 12, hit 12 and death 10 fps play once (death holds its
last frame while the game fades it). A new enemy also gets, once, `sprite`, `sprite_frames` and `sprite_scale`
(width in pixels / 32 / 0.8) on its `data/enemies/<id>.tres`.

## Build

```sh
tools/art/character_frames/build.sh witch
tools/art/character_frames/build.sh strange_creature
```

Run it after changing any drawing or export settings. Visible layers are flattened per frame (hidden reference layers are ignored), a
frame's Pixelorama duration is kept, and pixels outside the palette are reported as a warning. The project's fps is not
what the game plays: the witch's speeds come from `data/world/witch_look.tres`, an enemy's from its export settings.
