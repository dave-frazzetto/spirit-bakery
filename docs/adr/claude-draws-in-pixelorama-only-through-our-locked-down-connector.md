---
type: Architecture Decision Record
title: Claude draws in Pixelorama only through our locked-down connector, and our art skill wins
description: Claude draws in Pixelorama through tools/pixelorama_mcp, a reduced derivative of pix-MCP with a per-computer secret, no browser access, no script execution and art folders only; the third-party Pixelorama skill is vendored unchanged and our own spirit-bakery-art skill wins over it; drawings by script never overwrite a file.
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-26T19:06:10Z
status: stable
lifecycle: accepted
deciders: []
---

# Claude draws in Pixelorama only through our locked-down connector, and our art skill wins

## Status

Accepted

## Context

The dungeon's sprites are about to be drawn, many of them by Claude, and the owner retouches them in Pixelorama. A
community connector (abidoo22/Pixelorama-MCP, MIT) lets an assistant draw in the open editor, but it answers anybody on
its port, invites every web page (`Access-Control-Allow-Origin: *`) and has `eval_gdscript`, which runs any script it is
sent. Any web page open on that computer can therefore run code there. Agents in this repo run without permission
prompts, so a warning alone is weak protection. A general Pixelorama skill exists too (seiya058904/Pixelorama-Skills,
MIT); its setup page installs that connector. Rules, sizes and places of our own art were spread over ADRs and tools.

## Decision

- **Our own connector, `tools/pixelorama_mcp`,** derived from pix-MCP and reduced to 17 drawing commands. A secret per
  computer that never travels: it signs every request (time, one-use number, body) and every answer, so a program that
  takes the port learns nothing and is not believed; requests with browser headers or a foreign `Host` refused; 127.0.0.1 only; a fixed command
  list with no command that takes code; files only in `assets/art` (and `concept_art` to read), never through links;
  size limits; a project file is opened only when every string in it is a known text or a plain
  literal (a list of what is allowed: searching for dangerous words can be tricked); no npm packages. The original is
  never installed.
- **`tests/security_check.mjs` proves it:** it attacks the real listener with a stub instead of Pixelorama, and with
  `--live` the running one. It is run at every set-up and after every change to the connector.
- **Nothing is installed by the repo.** The README gives the owner the steps; the extension is packed from source there.
- **The general skill is vendored unchanged** in `.claude/skills/pixelorama-skills`, pinned by commit and checksums.
  `CLAUDE.md` and our skill say to skip its setup page.
- **Our skill `spirit-bakery-art` is loaded before any sprite and wins.** It holds how to work (connector,
  scripts, installing, the final check). Amended: the art direction (sprite rules, colours, sizes, places, references) is
  `.claude/rules/art.md`, loaded in every session; the skill points to it.
- **The owner's files are never overwritten.** The connector replaces only what it wrote itself and nobody changed;
  `tools/art/new_pxo.gd` makes only new projects.
- **`tools/art/check_sprite.gd` ends every drawing:** palette, size, a hint about the light, and a picture side by side
  with the witch and Obi.

## Consequences

- Drawing needs a set-up on each computer; without it Claude draws by script and says so.
- Fewer tools than the original (no gradients, dithering, text, GIF export). Rows of characters cover pixel art; a tool is
  added when a drawing needs it.
- The connector is written for Pixelorama 1.2.5 (extension API 10) and refuses to load in another API version: a
  Pixelorama update may need a change here.
- A program already running as the user can read the secret; the connector does not defend against that.
- The setup page of the vendored skill stays readable in the repo; the rule to skip it is the only thing against it.
- Rejected: the original with an added password (its script command and 90 packages stay); deleting the setup page (the
  owner wants the skill unchanged, so that it can be compared with its source).
