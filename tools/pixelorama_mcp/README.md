# Pixelorama connector

Lets Claude draw in the Pixelorama open on this computer. Two parts: an extension inside Pixelorama (`extension/`) and a
small MCP server Claude starts (`server/`). They talk over 127.0.0.1.

**Never install the original, [abidoo22/Pixelorama-MCP](https://github.com/abidoo22/Pixelorama-MCP).** It answers anybody
who can reach its port, tells browsers that every web page is welcome (`Access-Control-Allow-Origin: *`) and has a
command that runs any script it is sent. With it running, a web page you visit can run code on your computer. The setup
page of the `pixelorama-skills` skill installs it: skip that page.

## Set it up (once per computer that draws)

Needs Pixelorama 1.2.5, Node 20 or newer and Godot. Only for people who want Claude to draw; the game does not need it.
From the game repo (or ask Claude to "set up the Pixelorama connector"):

1. `tools/pixelorama_mcp/install.sh`: does every terminal step and ends with `INSTALL_DONE` and the path of the extension.
   Safe to run again.
2. In Pixelorama: Edit > Preferences > Extensions > Add Extension, choose that file, enable it. Keep the file's name,
   Pixelorama goes by it.
3. With Pixelorama open, `node tools/pixelorama_mcp/tests/security_check.mjs --live`: the same attacks on the running
   Pixelorama. Must end with `SECURITY_CHECK_PASSED`.
4. Start a new Claude Code session in this checkout.

What `install.sh` runs, one by one:

- `tests/security_check.mjs`: must pass, or nothing is set up.
- `setup.mjs`: makes this computer's secret (never commit or share it) and allows drawing in this checkout. For a
  worktree: `node tools/pixelorama_mcp/setup.mjs --project <its folder>`; run it again to switch, it is used at once.
- `build_extension.sh`: writes `../spirit-bakery-builds/pixelorama/SpiritBakeryBridge.pck`.
- `claude mcp add --scope local pixelorama -- node "$PWD/tools/pixelorama_mcp/server/index.mjs"`.

After a change to `extension/`: repeat 1 to 3. After a crash Pixelorama may set the extension aside as suspicious: add it
again. To remove everything: `claude mcp remove pixelorama`, uninstall the extension in Pixelorama, delete
`~/.spirit-bakery/pixelorama_mcp.json`.

## What keeps it safe

| The original | Here |
| --- | --- |
| No password | A random 256-bit secret per computer, in a file only you can read, never sent: it signs every request (good once, for 30 seconds) and every answer |
| Any web page may call it | A request with any browser header (`Origin`, `Referer`, `Sec-...`) is refused, no CORS answer exists |
| Any host name | `Host` must be exactly `127.0.0.1:<port>` (stops DNS rebinding); it listens on 127.0.0.1 only |
| `eval_gdscript` runs any script | There is no such command. `extension/commands.json` is the whole list; anything else is refused |
| Reads and writes nearly any path | Reads `assets/art` and `concept_art`, writes `assets/art`, only `.pxo` and `.png`; no `..`, no links |
| Replaces files | Replaces only a file it wrote itself and nobody changed since. Opens a file as a copy |
| Opens any project file | Lets in only projects made of plain data (`pxo_check.gd`): no scenes, effects, tilesets or objects, another way to run code |
| Requests to 4 MB, canvases to 4096 px | Requests to 1 MB, heads to 8 KB, canvases to 1024 px, 200 frames, 64 layers |
| Any colour | Only the colours of `concept_art/color_palette/spirit-bakery.gpl` |
| About 90 npm packages | None: only what Node has built in, so there is nothing to pin or install |

Another program that takes the port while Pixelorama is closed learns no secret and is not believed; it does see the
drawing command sent to it. After `setup.mjs --new-token` nothing needs a restart.

It does not protect against a program already running as you: that one can read the secret, and your files, anyway. The
pictures Claude looks at are sent to Claude.

## Files

- `extension/`: `Main.gd` (the listener), `request_guard.gd` (judges a request's head before reading its body),
  `pxo_check.gd` (what a project file may hold),
  `command_table.gd` + `commands.json` (every command and the check of its parameters), `art_paths.gd`, `palette.gd`,
  `bridge_config.gd`, `draw_commands.gd` (the only file that touches Pixelorama), `pack.gd`.
- `server/`: `index.mjs` (MCP over stdin and stdout), `bridge.mjs`, `settings.mjs`.
- `tests/security_check.mjs`: the attacks; `stub_bridge.gd` runs the real listener with a stub instead of Pixelorama,
  `pxo_attacks.gd` tries booby-trapped project files.

A new command: an entry in `commands.json`, a branch in `draw_commands.gd`, and an attack in the check if it takes a new
kind of parameter. Never one that takes code, a command line or a free path.

## Where it comes from

Derived from pix-MCP (`LICENSE`, MIT), commit `6eeebb6d08f218a8f50d17bfbfb78d539b99e139`. Kept, in shorter form: the
one-request HTTP bridge, the packing as a Pixelorama extension, and the code for cels, undo, layers, frames, tags and
saving. Rewritten: the listener, all checks, the MCP server. Left out: the roughly 100 other tools, the ready-built
`.pck` files (they cannot be checked against their source), its start script (it kills every Pixelorama and deletes its
backups) and its tests. Its large command file was read where code was kept and searched for code execution, file and
network access elsewhere; none of the rest is here.

The general skill `.claude/skills/pixelorama-skills` is an unchanged copy of
[seiya058904/Pixelorama-Skills](https://github.com/seiya058904/Pixelorama-Skills) (MIT, version 1.1.0), commit
`d1e0271f578a9bc50feb77de61248038666a9d22`, read in full. `shasum -a 256 -c .claude/skills/pixelorama-skills.sha256` from
the repo root proves it is still that copy.
