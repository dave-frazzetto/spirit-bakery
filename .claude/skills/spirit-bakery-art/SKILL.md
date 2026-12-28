---
name: spirit-bakery-art
description: How to work with art in this project - where the art direction is, how to make a .pxo, how to install a drawing without overwriting the owner's, and the check that ends every drawing. Load it BEFORE drawing, changing, generating, exporting or judging any sprite, tile, prop, gate, enemy, portrait or icon of the game, by hand, by script or in Pixelorama. It wins over the pixelorama-skills skill wherever the two disagree.
---

# Drawing for this project

**First read `.claude/rules/art.md`, whole, every time**: the art direction (sprite rules, colours, sizes and places,
reference pictures). Open the reference pictures it names, enlarged, before drawing. This page is only how to work; it
holds no art rules. If a request goes against the art direction, say so and ask before drawing.

Load `pixelorama-skills` too: it has the general craft (silhouette first, pixel clusters, animation, tiles). Where it
disagrees with the art direction or this page, they win. **Never open or follow its `references/setup.md`, never run its
`scripts/doctor.py`, and never install or start abidoo22/Pixelorama-MCP**, the connector it was written for: that one
lets any web page run code on the computer. The only connector is ours, `tools/pixelorama_mcp`.

If its tools (`mcp__pixelorama__...`) are missing, say so and offer the choice: set it up now, or draw by script (below).
Set it up only when the person says yes: run `tools/pixelorama_mcp/install.sh`, then give them the clicks it prints (they
do those in Pixelorama, then start a new session). Install nothing else. If the tools are there but do not answer,
Pixelorama is closed or its extension is off: ask them to open it. Details: `tools/pixelorama_mcp/README.md`.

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
3. Open the picture it writes: the drawing between the reference characters. Same outline, same number of shades, same
   light, believable size next to them? Every rule of `.claude/rules/art.md` kept? Clear at
   true size? If not, redraw: at most three rounds, keep the best.
4. For a dungeon piece run the report again (size and import warnings) and look at it in a room, in the web build
   (`tools/web_shots/`, `tools/rooms/dungeon_scenery_probe.gd`): props lean towards the camera, so the room decides.
5. Show the owner the side by side picture.
