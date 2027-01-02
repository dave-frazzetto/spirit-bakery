# Art tools: whose each drawing is, and how to swap one

## Swap a drawing

1. Run the report (below) and find the piece. FILE TO SAVE is the file.
2. Draw at the same size. Save the `.pxo` and export the PNG **over the old files**: same name, same place. Nothing to
   relink in Godot; open the editor (or run the game) and it picks the new drawing up.
3. That is all. The file no longer matches Claude's fingerprint, so it now counts as yours, and Claude and its tools
   will not write over it.

**Animated characters and enemies** need one more step, because the game plays frames exported from the `.pxo`: save
the `.pxo`, then run

```sh
tools/art/character_frames/build.sh witch              # or strange_creature, or another <id>
```

and commit the `.pxo` together with what it wrote. Draw in the `.pxo`, never in a `frames/` folder.

A piece that is still `missing` has no drawing yet: save the PNG at the listed path, then set it once on the listed
property in the Inspector (a new animated enemy: see [character_frames](character_frames/README.md)).

## See what is left

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . -s tools/art/art_report.gd -- --missing   # not drawn by you: still a box, or Claude's
$GODOT --headless --path . -s tools/art/art_report.gd                # everything
```

| Status | Meaning |
| --- | --- |
| `missing` | still a labelled box |
| `Claude` | drawn by Claude, free to be replaced |
| `owner` | yours |

The dungeon's scenery is read from the biomes (`data/dungeon/biomes`): GROUP names the biomes that use a piece, an empty slot is
`missing` with size `any`, and `_infected_1` / `_infected_2` get a row once the clean drawing is set. Gathering spots, the well
and the features of perk rooms are listed too; a new property of `DungeonBiome` with drawings joins `BIOME_ART`.
An optional slot may stay empty (the boss's and the sunlit depths' `column_shaft_knot`, the boss's `stones`).

Under the table it warns about a wrong size and colours outside the palette. It needs the real files: after a fresh
clone run `git lfs pull`.

## For Claude

`claude_art.txt` holds a fingerprint of every file Claude drew (rules: `art_ownership.gd`). A PNG and its `.pxo`
(generated frames too) are one piece: a change to either makes it the owner's.

```sh
$GODOT --headless --path . -s tools/art/claude_art.gd -- install <finished> <place> [<finished> <place> ...]
$GODOT --headless --path . -s tools/art/claude_art.gd -- move <old name> <new name> [<old name> <new name> ...]
$GODOT --headless --path . -s tools/art/claude_art.gd -- status <files>
```

**A new name** for a drawing: `claude_art.gd -- move <old> <new> [...]` (each PNG and `.pxo`; `git mv` the `.import` and import again). It
stays whose it is. In its builder give `piece()` the old path as `first_name`, so a rebuild draws the same picture.

**A drawing by Claude** is finished outside its place (the scratchpad, or `assets/art/_draft/`, which Godot, git and
the report ignore: the Pixelorama connector writes only inside `assets/art`) and `install` puts it there: it checks,
copies and lists in one step, all or nothing. There is no open or pending state. A file written straight into its place
is not listed, so it counts as the owner's.

Refused = the owner's: `--owner-asked` only when the owner asked for that file. The builders, the frame exporter,
`new_pxo.gd` and the storyboard scripts go through the same rules by themselves.

## The star on usable things

`$GODOT --headless --path . -s tools/art/build_interaction_star.gd` writes `assets/art/world/interaction_star_*` from the exact pixels in
`concept_art/interaction_star/interaction_star.txt`. Change the text file, never the pictures.

## The street of the main menu

`tools/art/street/build.sh` draws the pieces of the night street (`draw_street.gd`), makes their `.pxo` files and installs them in
`assets/art/street/`. `preview.gd` puts them together in one picture, to look at without the game.

## Draw scenery by script

The dungeon's flat scenery is drawn by one builder per biome in `scenery/` on shared code (`shared.gd`: what carries no biome in its name;
`sunlit_creatures.gd`: what flies in the sunlit depths). One `piece()` call writes six
files: the clean drawing and its two infected ones, each as PNG and `.pxo` (the red is a layer of its own there).

```sh
OUT=<scratchpad>/forest      # absolute, outside assets/art
$GODOT --headless --path . -s tools/art/scenery/forest.gd -- $OUT [part of a name]       # SCENERY_BUILT
$GODOT --headless --path . -s tools/art/check_scenery.gd -- $OUT                         # SCENERY_CHECK_PASSED
$GODOT --headless --path . -s tools/art/scenery/contact_sheet.gd -- $OUT/../sheet.png $OUT \
    --concept=concept_art/dungeon/pieces.png:184,344,232,164                             # CONTACT_SHEET_DONE: look at it
tools/art/install_locked.sh $OUT [part of a name]                                        # INSTALL_LOCKED_DONE
```

Then point the piece's `SceneryArt` (`texture`, `infected_1`, `infected_2`, `size_px`) at the files, and commit the PNG, its
`.import`, the `.pxo` and `claude_art.txt`.

**A builder** extends `scenery/scenery_builder.gd` and lists its pieces in `_draw_all()`; `forest.gd` is the example.

- `piece("walls/forest_low_wall_1", Vector2i(52, 34), _low_wall_1)`: place under `assets/art/dungeon`, true size, a
  `func _low_wall_1(c: Canvas) -> void`. Fourth argument `false` = no infected drawings (tiles, shadows, clusters, and always
  for what the witch can use and gates: tick `usable` on their `SceneryArt`);
  fifth a `Parasite.Options`.
- `strip(path, frame_size, frames, draw)`: an animated piece, `func(c: Canvas, frame: int)`, never infected.
- The seed is the piece's path, so a rebuild gives the same picture. Use `c.rng`, never `randf()`.

**The canvas** (`scenery/scenery_canvas.gd`): make a mask, then paint it; what is painted later stands in front.

| Masks | |
| --- | --- |
| `limb(path, radii)` | root, branch, tentacle: a smooth line with a changing thickness |
| `thorn(root, tip, width, bend)`, `blob(middle, radii, wobble, lumps)` | thorn or blade of grass, boulder |
| `polygon(points)`, `ellipse(middle, radii, turn)`, `rect(area)` | rocks, holes, planks |
| `Canvas.join / cut / overlap(a, b)`, `c.grow / shrink(mask, pixels)` | put masks together |

| Paint | |
| --- | --- |
| `form(mask, ramp, light, dark, step)` | a solid piece: outline, light upper left edge, dark right side; `step` -1 = a shade darker, for what stands behind |
| `column(mask, ramp, step)` | a round trunk or pillar, shaded across its width |
| `coat(mask, on, ramp)` | moss or the like lying on a piece, no outline |
| `patch(mask, colour, on)`, `line(points, colour, on)`, `dot`, `stamp(at, rows, key)` | a flat facet, a crack, pixels by hand |

Leave one pixel round the shape for the outline; the bottom row is left to it by itself (`c.grounded = false` for what hangs).
`c.repeat_y = true` for a column's shaft, both `repeat_x` and `repeat_y` for a tile: shapes and shading go on over the edge.

**The parasite** (`scenery/parasite.gd`) finds its places by itself. It never covers clear pixels (a growth may reach 2 or 5
pixels out), hollows, vivid pixels (flame, open gate), or the last 3 pixels at an edge where a piece goes on into the next one (an
edge the drawing touches without an outline). Look at every infected drawing; if one is poor, change its `Options`:
`seed_value` first, then `heavy_at` / `light_at` (where the big growth sits), `growth_scale`, `growths`, `cover`, `eye`,
`keep_clear`. `shape` is what the growth round the eye looks like (a heap, drips, a root, horns, creeping flat); by itself the
seed picks. Neighbours should differ, and none may look like an animal's head. The golden bell needs `over_vivid`.

**The parasite's eye** (`scenery/parasite_eye.gd`) is read from `concept_art/parasite_eye/parasite_eye.txt` and stamped, never drawn. After
installing a piece with an eye run `$GODOT --headless --path . -s tools/art/scenery/write_eyes.gd` (EYES_WRITTEN): it notes the
places in the `SceneryArt`, so the game can make them blink.

**`check_scenery.gd`** takes files and folders, installed or not: palette, half-covered pixels, muted ramps only, the size in the
piece's `SceneryArt`, and that an infected drawing is its clean one plus red. Parasite red passes only in an `_infected_` file
(and in growths, altar, well and pentagram). A drawing with a flame or other vivid accent needs its name in `ACCENTS` there.

**`install_locked.sh`** is how several agents install side by side: it holds a lock in the worktree's git folder (`ART_LOCK` moves
it), installs, imports, and skips drawings that did not change. It also takes pairs, like `claude_art.gd -- install`. Do not
call `claude_art.gd -- install` directly while others draw.
