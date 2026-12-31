# Godot tech test game project

Project-specific instructions. General Godot practices are in `.claude/CLAUDE.md`.

## Project Goal

This project is to implement the videogame defined in https://trello.com/b/a2Pv0fLZ/spirit-bakery-title-tbd



## Development Principles

- This game is done in Godot. The engine is /Applications/Godot.app; scripts call its binary /Applications/Godot.app/Contents/MacOS/Godot (see CLAUDE.md "Running")
- This is a prototype videogame, no production-quality code
- Refactoring is always done by AI and it is cheap
- Code does not need to be retrocompatible, breaking changes are acceptable
- godot mcp server available and connected to use
- godot skills available and usable

## Decision and Requirement Records (arkouda)

`arkouda` v0.8.0 is installed at `~/.cargo/bin/arkouda` (on PATH via `~/.cargo/env` in `~/.zshrc`/`~/.zprofile`). There is
no prebuilt binary for Intel Macs, so it was built from source with Rust (rustup in `~/.cargo`):
`cargo install --locked --git https://github.com/manuelmauro/arkouda --tag <version>`.

Use the `arkouda` tool, via the `use-arkouda` skill, as needed and exactly as
that skill instructs, every time development work happens in this repo:

- Before committing to a non-trivial design decision (a library, datastore,
  transport, schema/layout change, naming convention, or trade-off), check
  whether it's already been decided (`arkouda list`, `arkouda section`), and
  if not, capture the new decision as an ADR (`arkouda new`) once made.
- Before starting non-trivial feature work, check whether a PRD already
  defines its scope and non-goals.
- Run `arkouda check` after scaffolding or editing any ADR/PRD to keep the
  collection valid.

This applies on every branch/slice of work, not just when explicitly asked.

Always keep at the root readme.MD a table with the history of arkouda decisions and their corresponding ADRs description title.

## Git Workflow

Standing process for every change:

1. For every slice make a merge request, then you can approve and merge to main yourself
2. **Every PR targets `main`, never another feature branch.** Do not stack PRs: a PR whose base is another slice branch lands
   in that branch, and if that branch was already merged the work never reaches `main`. If a slice depends on an unmerged one, either
   merge the first PR before opening the second, or branch from the first and open the second PR against `main` only after the
   first has merged. After merging, check that the work is on `main` (`git fetch && git merge-base --is-ancestor origin/<branch> origin/main`)
   and that the PR's base was `main` before reporting it done.


The user has given standing approval for this workflow to be performed autonomously,
without re-asking each time.

3. **No screenshots in PRs; the reviewer gets a "What to review" note instead.** The PR body and the Trello comment (below) say
   where to go in the game, what to look for, what might be wrong and what was not checked. Claude's own screenshots
   (`tools/web_shots/`, see `.claude/CLAUDE.md`) are only its own check of a visible change: one export at the end, once the logic is
   right, not uploaded; a second one only if something was wrong. Nothing visible changed: none. A sprite is checked on its enlarged drawing.

### Trello workflow (every task)

Board: https://trello.com/b/a2Pv0fLZ/spirit-bakery

1. When work starts, move the card to In Progress. A task given without a card gets one, in In Progress, right away.
2. Review and merge the PR as usual, without waiting for the developer. The exception is work the developer asked to approve first.
3. When the whole card is merged and checked, move it to To Review and add a comment that tags (`@username`) the developer who should review it,
   usually the one who gave the task, with the "What to review" note. A partly finished card stays in In Progress.
   Also attach the label "Review: <name>" of every developer who should review it: a Trello automation then adds them as members of
   the card (the Trello connector cannot). The right developer is the one who gave the task; if a card gave it and it is unclear
   who asked, the one who created the card; if still unclear, ask instead of guessing. Usernames: Davide `@dj_dave`, Ferdinánd `@ferdinandt`,
   Gedl `@manuel137`, Noel `@noeltoivio`, Manuel `@manuelmauro1`.
4. The reviewer moves the card to Done, not Claude.

### Parallel sessions: one worktree per session

Several Claude sessions can work on this repository at the same time. They must never share a working tree: a shared
tree means one checked-out branch, one set of uncommitted files and one Godot import cache for everybody.

1. **Worktrees are for development only.** Create one only when the session will write new code or content that goes
   into a commit and a PR (features, fixes, data, tests). Everything else runs in the main checkout without one:
   questions, reading code, exports and builds (e.g. a web build for itch.io), running the game or the tests,
   screenshots. Builds go to a folder outside the repo (e.g. `../spirit-bakery-builds/`) so the checkout stays clean.
   For development, check whether the session is already in a linked worktree (`git rev-parse --git-dir` differs from
   `git rev-parse --git-common-dir` there, and equals it in the main checkout); if not, create one and work only inside
   it: use the `EnterWorktree` tool, or `git fetch origin && git worktree add ../spirit-bakery-<topic> -b <branch> origin/main`
   and `cd` into it.
2. **One worktree, one branch, one slice.** Branches are `slice-N-<name>` (or `fix-<name>` for a fix).
3. **Never touch what is not yours.** Do not switch branches, reset, clean, stash or `git checkout --` in the main checkout or
   in another session's worktree. Never discard uncommitted changes in files this session did not write: they belong to the
   owner or to another session. Revert only files you can show you changed. Godot rewrites `.tres`/`.tscn` files with
   `uid=` entries when it imports, so run it, and look at `git status`, only inside your own worktree.
4. **Local-only files live in the main checkout.** The `.godot` import cache is gitignored, so a new worktree does not
   have it (see 5). `arkouda` is installed per machine (on macOS at `~/.cargo/bin/arkouda`, on PATH), not in the repo, so
   it works from any worktree. Edit a shared local file in place only if no other session is using it, and say so in the hand-over.
5. **Import twice per new worktree.** A new worktree has no import cache: run `$GODOT --headless --path . --import` twice
   before the first test or export (the first run empties Dialogic's `[dialogic]` directories in `project.godot`, the
   second restores them; never commit the emptied section, see CLAUDE.md "Running"), and run tests and builds from inside
   the worktree.
6. **Finish cleanly.** Merge through a pull request as above, then `git worktree remove ..` and delete the branch. Base new worktrees on `origin/main` after a fetch, since the main checkout's `main` can lag.
   Then, and whenever a session's work ends, run `tools/web_shots/clean_orphans.sh`: it stops only the headless Chromes left behind by
   screenshot runs that died. Never kill Chrome by name (`pkill Chrome`): other sessions and the owner use it.
