# Grimoire

Scene ids (`SceneRouter.SCENES`): `grimoire`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## The card browser

- It is a read-only browser of every `CardData` in `data/cards` (ADR
  `grimoire-lists-every-card-by-scanning-data-cards`).
- Its panels, buttons and fields are the plain kinds of the UI set (`core/ui/UI_SET.md`); it has no look of its own.
- The filters are search, school (Basic / Dreams), kind (what the symbol tells, `CardKindPalette.role_of`) and rarity, with a sort.
- The filtering is in the node-free `GrimoireQuery` (`logic/`).
- `GrimoireQuery` hides tokens.
- The debug menu's Cards tab and the Combat Test's "All cards" deck hide tokens too.
- A detail panel shows the kind with its symbol (`CardKindLine`), flavour text and keywords.
- Back or Esc returns to the main menu.
- The Oni cards (`data/cards/oni`) are not listed, so her school is not a filter.
