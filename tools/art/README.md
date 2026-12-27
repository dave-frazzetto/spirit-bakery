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

Under the table it warns about a wrong size and colours outside the palette. It needs the real files: after a fresh
clone run `git lfs pull`.

## For Claude

`claude_art.txt` holds a fingerprint of every file Claude drew (rules: `art_ownership.gd`). A PNG and its `.pxo`
(generated frames too) are one piece: a change to either makes it the owner's.

```sh
$GODOT --headless --path . -s tools/art/claude_art.gd -- begin <files>      # before drawing over or making a file
$GODOT --headless --path . -s tools/art/claude_art.gd -- register <files>   # after it
$GODOT --headless --path . -s tools/art/claude_art.gd -- status <files>
```

Refused = the owner's: `--owner-asked` only when the owner asked for that file. The `build_*.gd` scripts, the frame
exporter and the storyboard scripts check by themselves.
