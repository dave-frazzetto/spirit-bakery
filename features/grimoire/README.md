# Grimoire

Scene ids (`SceneRouter.SCENES`): `grimoire`.
Rules for every feature are in [CLAUDE.md](../../CLAUDE.md), the shared loop in [docs/game-loop.md](../../docs/game-loop.md).

## What it owns

- Read-only card browser: every `CardData` in `data/cards` (ADR `grimoire-lists-every-card-by-scanning-data-cards`),
  search / school (Basic / Dreams) / kind / rarity filters and sort in the node-free `GrimoireQuery` (`logic/`),
- which hides tokens (as do the debug menu's Cards tab and the Combat Test's "All cards" deck), a detail panel with
  flavour text and keywords
- Back or Esc returns to the main menu
- The Oni cards (`data/cards/oni`) are not listed, so her school is not a filter.
