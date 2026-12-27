# Main menu

Scene ids (`SceneRouter.SCENES`): `main_menu`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- Continue (only with a save: routes to the saved scene, the save is loaded at launch), New Game (resets `GameState`,
  starts the prologue; with a save a two-press confirm that deletes it), a one-time notice when an old save was
  discarded, Grimoire,
- Settings (the `SettingsPanel` over the menu, Back or Esc closes it), Quit, and a small Debug button in the
  bottom-right corner outside the button column (every build during the prototype; the column's layout never depends
  on it)
