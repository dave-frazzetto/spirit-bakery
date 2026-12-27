---
name: spirit-bakery-art
description: How sprites are drawn for Spirit Bakery - rules, sizes, file places, references, how to make a .pxo and the check that ends every drawing. Load it BEFORE drawing, changing, generating, exporting or judging any sprite, tile, prop, gate, enemy, portrait or icon of the game, by hand, by script or in Pixelorama. It wins over the pixelorama-skills skill wherever the two disagree.
---

# Drawing for Spirit Bakery

Load `pixelorama-skills` too: it has the general craft (silhouette first, pixel clusters, animation, tiles). Where it
disagrees with this page, this page wins. **Never open or follow its `references/setup.md`, never run its
`scripts/doctor.py`, and never install or start abidoo22/Pixelorama-MCP**, the connector it was written for: that one
lets any web page run code on the computer. The only connector is ours, `tools/pixelorama_mcp`.

If its tools (`mcp__pixelorama__...`) are missing, say so and offer the choice: set it up now, or draw by script (below).
Set it up only when the person says yes: run `tools/pixelorama_mcp/install.sh`, then give them the clicks it prints (they
do those in Pixelorama, then start a new session). Install nothing else. If the tools are there but do not answer,
Pixelorama is closed or its extension is off: ask them to open it. Details: `tools/pixelorama_mcp/README.md`.

## The game is 2.5D

A 3D world with 2D pixel sprites standing in it. Positions, camera, depth, physics and the invisible collision walls stay
3D; only the art you see is flat. These rules are about new drawings: they are no reason to strip lights, fog, bloom or 3D
shapes from a scene. The abyss background, the bakery and the cafe keep their look until a task says to convert them.

## Rules for a sprite

1. **Flat.** A drawn sprite or a flat textured piece, never a modelled shape.
2. **Its own colours.** Draw it as it should look on screen, without counting on a light to finish it. The game may still
   fade it, flash it on a hit, grey it out once used or lay fog over it.
3. **Light from the top left**, painted in: lighter shades on upper left faces, darker ones lower right. A drawing is never
   mirrored or turned to stand for another side: the other side is its own drawing, lit from the top left again. The
   witch's left directions are the example: a flipped copy with its light and shadow painted again (ADR
   `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`). Movement (a hop, a sway, a shake) is fine.
4. **A glow is a drawing:** the bright object, a see-through halo in two or three hard steps, and a pool on the floor where
   it stands on one. Keep glows rare.
5. **Mood comes from the art.** Cold for the dungeon, warm for the bakery. Never tint a character to fit a room.
6. **Hard pixels.** Clear steps of colour: no smooth gradients, no blur, no half-covered edge pixels. Only glows, fog and
   shadows are see-through.
7. **Doors face the camera.** A gate is drawn from the front.
8. **32 pixels per metre, never rescaled.** Draw at the true size. Bosses and minibosses are enlarged in the room
   (`BOSS_SCALE`, `MINIBOSS_SCALE` in `features/dungeon/world/world_enemy.gd`): the one written exception.

## Colours

Only those of `concept_art/color_palette/spirit-bakery.gpl`. Read the file each time: its colour names say what each ramp
is for, and it changes. Never copy its values here, into a script or into a note; scripts take colours by name through
`tools/art/art_palette.gd`. What a colour means (what is dangerous, what is the witch's) is the colour rule in `CLAUDE.md`.

## Sizes and places

Sizes are one frame, in pixels. The report is the truth, not this table:
`$GODOT --headless --path . -s tools/art/art_report.gd` prints every piece's size, the file to save and where it is
set, and whose it is.

| Kind | Size | Where | Goes into the game |
| --- | --- | --- | --- |
| Floor tile, lip, overlay | 32x32; tiles repeat with no seam | `assets/art/dungeon/floor/` | `texture` of its `SceneryArt` |
| Inner wall or giant pillar piece | see the report; 64 wide: end 16, repeating middle 32, end 16 | `assets/art/dungeon/walls/` | `texture` of its `SceneryArt` |
| Gate | see the report | `assets/art/dungeon/gates/` | `texture` of its `SceneryArt` |
| Glow | see the report; a strip of frames, small to large | `assets/art/dungeon/glow/` | `halo` / `pool` of its `GlowLook` |
| Dungeon prop | see the report (width and height in metres x 32) | `assets/art/dungeon/props/` | `texture` of its `CosmeticProp` |
| Other thing in a room | its block in metres x 32, settled to whole pixels first | `assets/art/dungeon/<kind>/` | its scene |
| Walking character | 24x32, feet on the bottom row | `assets/art/characters/<id>/` | `tools/art/character_frames` |
| Enemy | its own, feet on the bottom row, facing left | `assets/art/enemies/<id>/<id>.pxo` | `tools/art/character_frames` |
| Portrait | 64x80 | `assets/art/characters/<id>/portraits/` | the character's `.dch` |
| Ingredient, pastry, drink, status icon | 128x128 | `assets/art/<kind>/` | the resource's icon |

- An enemy needs the tags `idle`, `attack`, `hit` and `death`; a character `idle` and `walk`. See
  `tools/art/character_frames/README.md`. Its `frames/` folders are generated: never draw there.
- Keep the `.pxo` beside its PNG. PNGs under `assets/` go through Git LFS (`git lfs status` before committing).

## References: look before drawing

Open these pictures, enlarged, before every drawing:

- The witch in the game: `assets/art/characters/witch/frames/idle_front.png` (strip of 24x32), portraits in
  `assets/art/characters/witch/portraits/`.
- Obi: `concept_art/characters/obi/obi-A.png`, 64x80. That is portrait size, not his size in the room.
- An enemy: `assets/art/enemies/strange_creature/strange_creature.png`, 40x56.

What they share: a dark one-pixel outline all round, rounded shapes, three or four shades of one ramp per material with a
light edge on the upper left, big plain areas, few details, a readable outline at true size.

## Never over the owner's work

The owner retouches drawings by hand and swaps one by saving over it. Whose a file is comes from
`tools/art/claude_art.txt`, a fingerprint of every file you drew: listed and unchanged is yours, anything else is the
owner's. A PNG and its `.pxo` (generated frames too) are one piece. See `tools/art/README.md`.

- **Never draw into the file's place.** Finish the drawing in the scratchpad (connector: `assets/art/_draft/`), then
  `$GODOT --headless --path . -s tools/art/claude_art.gd -- install <finished> <place> [...]` (all the files of a piece
  in one call, the `.pxo` and its PNG). It checks, copies and lists in one step. A refusal means the file is the
  owner's: install under a new name (`bone_pile_v2.pxo`) and say so. `--owner-asked` only when the owner asked for that
  file. Delete your drafts afterwards.
- Never edit the list by hand.
- Through the connector: `open_project` opens a copy, and `save_project` / `export_png` refuse to replace a file the
  connector did not write itself. Take a refusal as an answer: a new name, not a deleted file. Save and export into
  `assets/art/_draft/`, then `install`.
- By script: draw the frames as PNGs in the scratchpad, then make the project with
  `$GODOT --headless --path . -s tools/art/new_pxo.gd -- <new .pxo> <frame1.png> [...] [--tag=idle:1-4]`.
  It refuses a name that exists and ends with `NEW_PXO_DONE` (under `assets/art` it lists a new project as yours; to
  replace one of yours, make it in the scratchpad and `install` it). Never write a `.pxo` any other way.
- A new art builder writes through `ArtOwnership.save_png` (`tools/art/art_ownership.gd`), never `Image.save_png`.

## With the connector

`status`, then `new_project` at the true size, one layer per part, `draw_grid` (rows of characters, one per pixel, with
palette names as colours), `view` after each step and correct what you see, `save_project`, `export_png`. Every change is
one undo step in Pixelorama. Only projects made or opened through the connector can be changed. `save_project` and
`export_png` go to `assets/art/_draft/`; `install` puts them in place.

## The check that ends every drawing

```sh
$GODOT --headless --path . -s tools/art/check_sprite.gd -- <drawing.png> <width>x<height> <scratchpad>/side_by_side.png
```

1. It must end with `SPRITE_CHECK_PASSED` (only palette colours, right size).
2. Its light line is a hint: "LOOK" is fine for a flame or a flat tile, a mistake for anything solid.
3. Open the picture it writes: witch, drawing, Obi. Same outline, same number of shades, same light, believable size next
   to the witch? Clear at true size? If not, redraw: at most three rounds, keep the best.
4. For a dungeon piece run the report again (size and import warnings) and look at it in a room, in the web build
   (`tools/web_shots/`, `tools/rooms/dungeon_scenery_probe.gd`): props lean towards the camera, so the room decides.
5. Show the owner the side by side picture.
