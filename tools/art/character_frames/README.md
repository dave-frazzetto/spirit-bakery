# Character frames

A walking character (the witch) is drawn by hand in Pixelorama, one project per drawn direction. This tool exports
the frames the game plays (ADR `the-witch-is-hand-drawn-frames-in-five-directions-three-mirrored`). It only reads
the `.pxo` files: they are the source of truth and are retouched by hand.

## Files of one character

```text
assets/art/characters/<id>/
  <id>_main.pxo         front          (all 24 x 32, 32 px = 1 m, feet on the bottom row,
  <id>_front_side.pxo   front_side      tags "idle" and "walk"; the side ones face screen right,
  <id>_side.pxo         side            the game mirrors them for left)
  <id>_back_side.pxo    back_side
  <id>_back.pxo         back
  frames/               generated, do not edit: <anim>_<direction>.png strips
data/world/sprites/<id>_frames.tres     generated SpriteFrames, looping "idle_front" ... "walk_back"
```

## Build

```sh
tools/art/character_frames/build.sh witch
```

Run it after changing any drawing. Visible layers are flattened per frame (hidden reference layers are ignored), a
frame's Pixelorama duration is kept, and pixels outside the palette are reported as a warning. The playback speed in
the game comes from `data/world/witch_look.tres`, not from the project's fps.
