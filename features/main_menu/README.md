# Main menu

Scene ids (`SceneRouter.SCENES`): `main_menu`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## Buttons

- Continue shows only with a save and routes to the saved scene.
- The save is loaded at launch.
- New Game resets `GameState` and starts the prologue.
- With a save, New Game needs a two-press confirm that deletes it.
- Grimoire opens the card browser.
- Settings shows the `SettingsPanel` over the menu; Back or Esc closes it.
- Quit leaves the game.
- A small Debug button sits in the bottom-right corner, outside the button column.
- The Debug button is in every build during the prototype, and the column's layout never depends on it.

- The column and the title sign stand on the left, so the bakery in the background stays free.

## The street

- The background is `street/menu_street.tscn`, a pixel drawing in pieces (ADR `the-main-menu-is-a-drawn-night-street-in-pieces-at-the-pixel-size-of-the-ui`).
- It fills any screen shape: a wider screen shows more street, a taller one more sky. No piece is ever scaled to fit.
- The chimney smokes and the shop windows flicker, both on one timer (`smoke_step_sec`, `flicker_chance`).
- The drawings come from `tools/art/street/build.sh`.

## Notices

- A one-time notice appears when an old save was discarded.
