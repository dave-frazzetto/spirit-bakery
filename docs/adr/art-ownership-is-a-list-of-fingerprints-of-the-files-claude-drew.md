---
type: Architecture Decision Record
title: Art ownership is a list of fingerprints of the files Claude drew
description: Every drawing keeps one name and place; tools/art/claude_art.txt holds a hash of each file Claude drew, anything else or changed is the owner's (a PNG and its pxo are one piece), tools never write over it; placeholder folders are gone.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-27T14:59:47Z
status: stable
lifecycle: accepted
deciders: []
---

# Art ownership is a list of fingerprints of the files Claude drew

## Status

Accepted

## Context

The owner wants to swap any drawing Claude made by saving over the file, and to know at any time whose each drawing is.
Stand-ins were marked by sitting in a `placeholder` folder, so replacing one meant saving it elsewhere and relinking it,
and nothing covered the icons, portraits or sketches. Git authorship says nothing: every commit carries the owner's name.

## Decision

- **One name and one place per asset.** Replacing it means saving over the `.pxo` and the PNG. No `placeholder` folders.
- **A list of fingerprints**, `tools/art/claude_art.txt`: the SHA-256 of each file Claude drew. A file that does not
  match, or is not listed, is the owner's. No flag is set by hand.
- **A piece** is a PNG with the `.pxo` it comes from (generated frames belong to their project): a change to either
  makes the whole piece the owner's.
- **Tools never write over the owner** (`tools/art/art_ownership.gd`): the builders skip identical pixels and refuse an
  owner's file. The frame exporter still writes the frames of the owner's `.pxo`, saying so (that is how their change
  reaches the game), and leaves a hand-retouched PNG beside an unchanged drawing of Claude's alone.
- **One step, no open state.** A drawing is finished elsewhere (the scratchpad, `assets/art/_draft/`) and
  `claude_art.gd -- install <finished> <place>` checks, copies and lists it, all or nothing. A destination must be new
  or Claude's; a file that exists and is not listed is the owner's, committed or not. `--owner-asked` is the only way
  over an owner's file. A `begin` / `register` pair was dropped: an entry left open gave lasting permission, and a
  register step cannot tell Claude's write from the owner's save.
- **Paths** are resolved (links followed, case as on disk) and refused unless they are a plainly named `.png` or `.pxo`
  under `assets/art`. In doubt: the owner's, nothing written.
- **One report**, `tools/art/art_report.gd`, for all the art: missing, Claude's or the owner's.
- The first list came from the history (`Co-Authored-By: Claude` and the builder scripts); the five first witch projects,
  the portraits, the Strange Creature and the floor tiles are the owner's. `build_floor_tiles.gd` is removed.

## Consequences

- A file Claude writes straight into its place counts as the owner's: the safe side, undone by `--owner-asked`.
- The report needs the real files: it stops on Git LFS pointers. `.pxo` files are marked binary so their hashes do not
  depend on the platform.
- A frame PNG retouched by hand beside the owner's own `.pxo` is replaced by the next export: the `.pxo` is the source.
- Replaces the "stand-ins kept in a placeholder folder" part of
  [the scenery ADR](dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision.md).
